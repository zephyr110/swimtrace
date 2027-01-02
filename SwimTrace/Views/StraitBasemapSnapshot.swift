import MapKit
import UIKit

/// 横渡卡底图的离线合成：按 StraitCardView 的同一取景拉 Esri 无标注底图瓦片、擦掉地名后拼成一张图
/// （ImageRenderer 画不了 MKMapView，整页分享长图用它代替实时地图）
enum StraitBasemapSnapshot {
    /// Esri Dark Gray Canvas 底图模板（与横渡卡实时底图同一个）
    static let urlTemplate = "https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}"

    /// 瓦片服务最大缩放级
    private static let maximumZ = 16
    /// 瓦片加载失败时垫的水色（同横渡卡地图背景）
    private static let waterColor = UIColor(red: 35 / 255, green: 34 / 255, blue: 39 / 255, alpha: 1)

    private struct TileKey: Hashable {
        let x: Int
        let y: Int
    }

    /// 把 region 取景拼成 size 大小的底图；瓦片全失败也返回水色底图，不返回 nil。
    /// pointScale 默认预补偿横渡卡里地图的 1.4 倍放大，长图渲染时正好回到屏幕倍率
    static func render(region: MKCoordinateRegion, size: CGSize, pointScale: CGFloat = 3 * StraitCardView.overscale) async -> UIImage? {
        guard size.width > 0, size.height > 0 else { return nil }
        let ySpan = MapProjection.mercatorY(region.center.latitude + region.span.latitudeDelta / 2)
            - MapProjection.mercatorY(region.center.latitude - region.span.latitudeDelta / 2)
        let scale = min(size.width / region.span.longitudeDelta, size.height / ySpan)
        guard scale > 0, scale.isFinite else { return nil }

        // 瓦片按 256pt 一格选缩放级，与 MapKit 给 256pt 瓦片的密度一致
        let zoom = min(max(Int(log2(max(360 * scale / 256, 1)).rounded()), 3), maximumZ)
        let tileDegrees = 360 / Double(1 << zoom)

        // 可见范围（经度 / 墨卡托 y，与 MapProjection 同量纲）
        let centerMerc = MapProjection.mercatorY(region.center.latitude)
        let halfLon = Double(size.width) / 2 / Double(scale)
        let halfMerc = Double(size.height) / 2 / Double(scale)
        let lonMin = region.center.longitude - halfLon
        let lonMax = region.center.longitude + halfLon
        let mercMin = centerMerc - halfMerc
        let mercMax = centerMerc + halfMerc

        let maxIndex = (1 << zoom) - 1
        let xRange = max(Int(floor((lonMin + 180) / tileDegrees)), 0)...min(Int(floor((lonMax + 180) / tileDegrees)), maxIndex)
        let yRange = max(Int(floor((180 - mercMax) / tileDegrees)), 0)...min(Int(floor((180 - mercMin) / tileDegrees)), maxIndex)

        var keys: [TileKey] = []
        for ty in yRange {
            for tx in xRange {
                keys.append(TileKey(x: tx, y: ty))
            }
        }
        let images = await withTaskGroup(of: (TileKey, UIImage?).self) { group in
            for key in keys {
                group.addTask {
                    (key, await fetchTile(x: key.x, y: key.y, zoom: zoom))
                }
            }
            var result: [TileKey: UIImage] = [:]
            for await (key, image) in group {
                if let image { result[key] = image }
            }
            return result
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = pointScale
        format.opaque = true
        let tilePt = CGFloat(tileDegrees * scale)
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            waterColor.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            for (key, image) in images {
                let lonLeft = -180 + Double(key.x) * tileDegrees
                let mercTop = 180 - Double(key.y) * tileDegrees
                let sx = size.width / 2 + CGFloat(lonLeft - region.center.longitude) * scale
                let sy = size.height / 2 - CGFloat(mercTop - centerMerc) * scale
                // 外扩半像素，盖住瓦片间的抗锯齿细缝
                image.draw(in: CGRect(x: sx, y: sy, width: tilePt, height: tilePt).insetBy(dx: -0.5, dy: -0.5))
            }
        }
    }

    /// 拉一片瓦片并擦掉地名；失败返回 nil（拼图里留水色）
    private static func fetchTile(x: Int, y: Int, zoom: Int) async -> UIImage? {
        let urlString = urlTemplate
            .replacingOccurrences(of: "{z}", with: "\(zoom)")
            .replacingOccurrences(of: "{y}", with: "\(y)")
            .replacingOccurrences(of: "{x}", with: "\(x)")
        guard let url = URL(string: urlString),
              let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        return UIImage(data: TileLabelEraser.eraseLabels(in: data) ?? data)
    }
}
