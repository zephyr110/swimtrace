import MapKit

/// 横渡海峡中卡的取景与路线投影：App 侧按同一取景预渲染底图，小组件按同一画布把路线点归一化
enum WidgetStraitStrip {
    /// 预渲染画布（pt），比例贴着全出血中卡（真机约 346×160），其他比例用 aspect-fill 裁切
    static let canvasSize = CGSize(width: 396, height: 183)
    /// 路线中心落在画布宽的 78% 处（同 App 横渡卡），左侧留给文字
    static let centerXFraction: CGFloat = 0.78

    /// 画布按 aspect-fill 铺进内容区时的矩形（居中裁切）：底图与路线点必须走同一变换
    static func fillRect(for size: CGSize) -> CGRect {
        let scale = max(size.width / canvasSize.width, size.height / canvasSize.height)
        let fitted = CGSize(width: canvasSize.width * scale, height: canvasSize.height * scale)
        return CGRect(
            x: (size.width - fitted.width) / 2,
            y: (size.height - fitted.height) / 2,
            width: fitted.width,
            height: fitted.height
        )
    }

    /// 取景同 App 横渡卡：横渡线包围盒放大 4 倍，路线中心落在 centerXFraction、高度居中
    static func region(for route: [SwimRoutePoint]) -> MKCoordinateRegion {
        guard let box = RouteCalculator.boundingBox(of: route) else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 0, longitude: 0),
                span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
            )
        }
        let latDelta = max(box.latDelta * 4.0, 0.002)
        let lonDelta = max(box.lonDelta * 4.0, 0.002)
        let ySpan = MapProjection.mercatorY(box.centerLat + latDelta / 2) - MapProjection.mercatorY(box.centerLat - latDelta / 2)
        let scale = min(canvasSize.width / lonDelta, canvasSize.height / ySpan)
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(
                latitude: box.centerLat,
                longitude: box.centerLon - (canvasSize.width * centerXFraction - canvasSize.width / 2) / scale
            ),
            span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
        )
    }

    /// 画布上的归一化路线点（0...1）
    static func normalizedPoints(for route: [SwimRoutePoint]) -> [CGPoint] {
        let region = region(for: route)
        return route.map { point in
            let projected = MapProjection.project(point.coordinate, in: region, size: canvasSize)
            return CGPoint(x: projected.x / canvasSize.width, y: projected.y / canvasSize.height)
        }
    }
}
