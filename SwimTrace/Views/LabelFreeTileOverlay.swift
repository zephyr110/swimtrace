import MapKit
import ImageIO
import UniformTypeIdentifiers

/// 无标注深色瓦片：Esri Dark Gray Canvas 各缩放级都烤死了地名（z8 有 HAWAII/TAIWAN、z13 有镇名），
/// 载入后把瓦片上的地名擦成背景色再交给 MapKit
final class LabelFreeTileOverlay: MKTileOverlay {
    override func loadTile(at path: MKTileOverlayPath, result: @escaping (Data?, (any Error)?) -> Void) {
        let url = url(forTilePath: path)
        URLSession.shared.dataTask(with: url) { data, _, error in
            guard let data else {
                result(nil, error)
                return
            }
            // 滤镜失败就回退原瓦片，别让地图开天窗
            result(TileLabelEraser.eraseLabels(in: data) ?? data, nil)
        }.resume()
    }
}

/// 瓦片去标注滤镜（规则在 Python 原型上对 z8–z13 瓦片逐像素校准过）：
/// 地名是独立的小亮块，路网是长连通分量，按连通域形态区分——
/// 取亮度 ≥78 的 8-连通分量里 bbox ≤28 且面积 ≤420 的小块，按周围底色（水面/陆地）整块擦回背景色，
/// 连同抗锯齿灰晕一起抹掉；再清一轮水面上峰值 <60 的淡残影（斜体小字可能不到 78）
enum TileLabelEraser {
    private static let water: (UInt8, UInt8, UInt8) = (35, 34, 39)
    private static let land: (UInt8, UInt8, UInt8) = (71, 71, 73)

    /// RGB 和当亮度用（0…765），与原型阈值同一量纲
    private static let brightCore = 234        // ≥78
    private static let waterHalo = 232         // ≤77.5
    private static let landHaloLow = 221       // ≥73.5
    private static let landHaloHigh = 233      // <78
    private static let dimMask = 112           // ≥37.2
    private static let dimMax = 180            // <60
    private static let backgroundCut = 159     // 环中位数 <53 → 水面

    /// JPEG/PNG 瓦片 → 擦掉标注后的 PNG
    static func eraseLabels(in data: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }

        let width = image.width
        let height = image.height
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        // 复制出来改，改完拷回 context 出图
        var pixels = Array(UnsafeBufferPointer(start: context.data!.assumingMemoryBound(to: UInt8.self), count: width * height * 4))
        for _ in 0..<4 {
            if brightPass(&pixels, width: width, height: height) == 0 { break }
        }
        for _ in 0..<3 {
            if dimPass(&pixels, width: width, height: height) == 0 { break }
        }
        pixels.withUnsafeBytes { context.data!.copyMemory(from: $0.baseAddress!, byteCount: pixels.count) }

        guard let processed = context.makeImage() else { return nil }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, processed, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return out as Data
    }

    // MARK: - 两轮擦除

    /// 亮核小连通域：擦掉块本身 + 膨胀 3px 内的灰晕
    private static func brightPass(_ pixels: inout [UInt8], width: Int, height: Int) -> Int {
        let lum = luminance(pixels)
        let found = components(lum: lum, threshold: brightCore, width: width, height: height)
        var changed = 0
        for comp in found.comps where comp.bboxMax <= 28 && comp.pixels.count <= 420 {
            let waterBG = ringMedian(of: comp, lum: lum, labels: found.labels, width: width, height: height) < backgroundCut
            if waterBG {
                for idx in comp.pixels { changed += fill(&pixels, idx, water) }
                forEachDilatedPixel(of: comp, radius: 3, width: width, height: height) { idx in
                    if lum[idx] <= waterHalo { changed += fill(&pixels, idx, water) }
                }
            } else {
                for idx in comp.pixels { changed += fill(&pixels, idx, land) }
                forEachDilatedPixel(of: comp, radius: 3, width: width, height: height) { idx in
                    if lum[idx] >= landHaloLow && lum[idx] <= landHaloHigh { changed += fill(&pixels, idx, land) }
                }
            }
        }
        return changed
    }

    /// 水面上的淡残影（峰值 <60，够不到亮核阈值）：只在水面背景擦
    private static func dimPass(_ pixels: inout [UInt8], width: Int, height: Int) -> Int {
        let lum = luminance(pixels)
        let found = components(lum: lum, threshold: dimMask, width: width, height: height)
        var changed = 0
        for comp in found.comps where comp.bboxMax <= 32 && comp.pixels.count <= 420 && comp.maxLum < dimMax {
            let waterBG = ringMedian(of: comp, lum: lum, labels: found.labels, width: width, height: height) < backgroundCut
            guard waterBG else { continue }
            for idx in comp.pixels { changed += fill(&pixels, idx, water) }
            forEachDilatedPixel(of: comp, radius: 2, width: width, height: height) { idx in
                if lum[idx] <= dimMax { changed += fill(&pixels, idx, water) }
            }
        }
        return changed
    }

    // MARK: - 连通域

    private struct Component {
        let id: Int32
        var pixels: [Int] = []
        var minX = Int.max
        var maxX = 0
        var minY = Int.max
        var maxY = 0
        var maxLum = 0
        var bboxMax: Int { max(maxX - minX + 1, maxY - minY + 1) }
    }

    private static func luminance(_ pixels: [UInt8]) -> [Int] {
        var lum = [Int](repeating: 0, count: pixels.count / 4)
        for i in 0..<lum.count {
            lum[i] = Int(pixels[i * 4]) + Int(pixels[i * 4 + 1]) + Int(pixels[i * 4 + 2])
        }
        return lum
    }

    /// 亮度 ≥ threshold 的 8-连通分量；labels 记每个像素所属分量（0 = 无）
    private static func components(lum: [Int], threshold: Int, width: Int, height: Int) -> (labels: [Int32], comps: [Component]) {
        var labels = [Int32](repeating: 0, count: lum.count)
        var comps: [Component] = []
        var stack: [Int] = []
        for start in 0..<lum.count where labels[start] == 0 && lum[start] >= threshold {
            let id = Int32(comps.count + 1)
            var comp = Component(id: id)
            labels[start] = id
            stack.append(start)
            while let idx = stack.popLast() {
                comp.pixels.append(idx)
                let x = idx % width
                let y = idx / width
                comp.minX = min(comp.minX, x)
                comp.maxX = max(comp.maxX, x)
                comp.minY = min(comp.minY, y)
                comp.maxY = max(comp.maxY, y)
                comp.maxLum = max(comp.maxLum, lum[idx])
                for dy in -1...1 {
                    let ny = y + dy
                    guard ny >= 0, ny < height else { continue }
                    for dx in -1...1 {
                        let nx = x + dx
                        guard nx >= 0, nx < width else { continue }
                        let n = ny * width + nx
                        if labels[n] == 0 && lum[n] >= threshold {
                            labels[n] = id
                            stack.append(n)
                        }
                    }
                }
            }
            comps.append(comp)
        }
        return (labels, comps)
    }

    /// 分量外扩 2px 的环里的亮度中位数：判断底子是水面还是陆地
    private static func ringMedian(of comp: Component, lum: [Int], labels: [Int32], width: Int, height: Int) -> Int {
        let x0 = max(0, comp.minX - 2)
        let x1 = min(width - 1, comp.maxX + 2)
        let y0 = max(0, comp.minY - 2)
        let y1 = min(height - 1, comp.maxY + 2)
        var ring: [Int] = []
        for y in y0...y1 {
            for x in x0...x1 {
                let idx = y * width + x
                if labels[idx] != comp.id { ring.append(lum[idx]) }
            }
        }
        guard !ring.isEmpty else { return 213 }
        ring.sort()
        return ring[ring.count / 2]
    }

    /// 遍历分量按 radius 膨胀（切比雪夫距离）后的所有像素；重叠重复访问无妨，擦除是幂等的
    private static func forEachDilatedPixel(of comp: Component, radius: Int, width: Int, height: Int, _ body: (Int) -> Void) {
        for idx in comp.pixels {
            let cx = idx % width
            let cy = idx / width
            for dy in -radius...radius {
                let ny = cy + dy
                guard ny >= 0, ny < height else { continue }
                for dx in -radius...radius {
                    let nx = cx + dx
                    guard nx >= 0, nx < width else { continue }
                    body(ny * width + nx)
                }
            }
        }
    }

    /// 像素改成指定背景色，返回是否真的改了
    private static func fill(_ pixels: inout [UInt8], _ idx: Int, _ rgb: (UInt8, UInt8, UInt8)) -> Int {
        let base = idx * 4
        if pixels[base] == rgb.0 && pixels[base + 1] == rgb.1 && pixels[base + 2] == rgb.2 { return 0 }
        pixels[base] = rgb.0
        pixels[base + 1] = rgb.1
        pixels[base + 2] = rgb.2
        return 1
    }
}
