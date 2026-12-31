import XCTest
import ImageIO
import UniformTypeIdentifiers
@testable import SwimTrace

final class TileLabelEraserTests: XCTestCase {
    private let water: (UInt8, UInt8, UInt8) = (35, 34, 39)
    private let land: (UInt8, UInt8, UInt8) = (71, 71, 73)

    // MARK: - 造合成瓦片

    private func makeTile(fill: (UInt8, UInt8, UInt8), _ paint: (inout [UInt8]) -> Void) -> Data {
        var pixels = [UInt8](repeating: 255, count: 256 * 256 * 4)
        for i in 0..<(256 * 256) {
            pixels[i * 4] = fill.0
            pixels[i * 4 + 1] = fill.1
            pixels[i * 4 + 2] = fill.2
        }
        paint(&pixels)
        let context = CGContext(
            data: &pixels,
            width: 256,
            height: 256,
            bitsPerComponent: 8,
            bytesPerRow: 256 * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        let out = NSMutableData()
        let dest = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, context.makeImage()!, nil)
        CGImageDestinationFinalize(dest)
        return out as Data
    }

    private func paintRect(_ pixels: inout [UInt8], x: ClosedRange<Int>, y: ClosedRange<Int>, _ color: (UInt8, UInt8, UInt8)) {
        for row in y {
            for col in x {
                let i = (row * 256 + col) * 4
                pixels[i] = color.0
                pixels[i + 1] = color.1
                pixels[i + 2] = color.2
            }
        }
    }

    /// 只画方框的 1px 描边（模拟真实瓦片上细笔画的字形）
    private func paintRectOutline(_ pixels: inout [UInt8], x: ClosedRange<Int>, y: ClosedRange<Int>, _ color: (UInt8, UInt8, UInt8)) {
        for row in y {
            for col in x where row == y.lowerBound || row == y.upperBound || col == x.lowerBound || col == x.upperBound {
                let i = (row * 256 + col) * 4
                pixels[i] = color.0
                pixels[i + 1] = color.1
                pixels[i + 2] = color.2
            }
        }
    }

    private func pixels(of data: Data) -> [UInt8] {
        let source = CGImageSourceCreateWithData(data as CFData, nil)!
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil)!
        let context = CGContext(
            data: nil,
            width: image.width,
            height: image.height,
            bitsPerComponent: 8,
            bytesPerRow: image.width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let buffer = context.data!.bindMemory(to: UInt8.self, capacity: image.width * image.height * 4)
        return Array(UnsafeBufferPointer(start: buffer, count: image.width * image.height * 4))
    }

    private func rgb(_ pixels: [UInt8], _ x: Int, _ y: Int) -> (UInt8, UInt8, UInt8) {
        let i = (y * 256 + x) * 4
        return (pixels[i], pixels[i + 1], pixels[i + 2])
    }

    private func XCTAssertColor(_ pixels: [UInt8], _ x: Int, _ y: Int, _ expected: (UInt8, UInt8, UInt8), file: StaticString = #filePath, line: UInt = #line) {
        let actual = rgb(pixels, x, y)
        XCTAssertTrue(actual == expected, "像素 (\(x),\(y)) = \(actual)，期望 \(expected)", file: file, line: line)
    }

    // MARK: - 测试

    /// 水面上的小亮块（地名）连灰晕一起擦成水色。
    /// 字形按真实瓦片用 1px 描边空心框模拟——实心方块的外扩环全是晕，环中位数看不出底子
    func testErasesSmallLabelOnWaterWithHalo() {
        let tile = makeTile(fill: water) { pixels in
            paintRectOutline(&pixels, x: 99...112, y: 99...112, (70, 69, 74))   // 1px 灰晕（lum≈71）
            paintRectOutline(&pixels, x: 100...111, y: 100...111, (230, 230, 230))  // 亮核描边
        }
        let out = pixels(of: TileLabelEraser.eraseLabels(in: tile)!)
        for (x, y) in [(100, 100), (105, 100), (111, 111), (99, 99), (112, 112), (99, 105), (112, 105), (105, 105)] {
            XCTAssertColor(out, x, y, water)
        }
    }

    /// 陆地上的小亮块擦成陆地底色，长路网（大分量）原样保留
    func testErasesLabelOnLandButKeepsRoad() {
        let road: (UInt8, UInt8, UInt8) = (96, 96, 99)
        let tile = makeTile(fill: land) { pixels in
            paintRect(&pixels, x: 100...111, y: 100...111, (230, 230, 230))
            paintRect(&pixels, x: 20...220, y: 50...51, road)
        }
        let out = pixels(of: TileLabelEraser.eraseLabels(in: tile)!)
        XCTAssertColor(out, 105, 105, land)
        XCTAssertColor(out, 100, 100, land)
        XCTAssertColor(out, 120, 50, road)
        XCTAssertColor(out, 220, 51, road)
    }

    /// 水面上峰值 <60 的淡字形（斜体小字）也能清掉
    func testErasesDimGhostOnWater() {
        let tile = makeTile(fill: water) { pixels in
            paintRect(&pixels, x: 120...140, y: 60...70, (42, 42, 46))  // lum≈43
        }
        let out = pixels(of: TileLabelEraser.eraseLabels(in: tile)!)
        XCTAssertColor(out, 130, 65, water)
        XCTAssertColor(out, 120, 60, water)
    }

    /// 大块亮区（岛屿/城区）不是字，不能误擦
    func testKeepsLargeBrightArea() {
        let island: (UInt8, UInt8, UInt8) = (82, 82, 85)
        let tile = makeTile(fill: water) { pixels in
            paintRect(&pixels, x: 60...140, y: 60...140, island)
        }
        let out = pixels(of: TileLabelEraser.eraseLabels(in: tile)!)
        XCTAssertColor(out, 100, 100, island)
        XCTAssertColor(out, 60, 60, island)
    }
}
