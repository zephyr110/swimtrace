import MapKit

/// 横渡海峡中卡的取景与路线投影：App 侧按同一取景预渲染底图，小组件按同一画布把路线点归一化
enum WidgetStraitStrip {
    /// 预渲染画布（pt），约等于中卡内容区 332×138 的 2.4:1，瓦片选级够用且清晰
    static let canvasSize = CGSize(width: 396, height: 165)
    /// 条的宽高比：底图与条同比例，归一化路线点直接乘条尺寸就对齐
    static let aspectRatio: CGFloat = canvasSize.width / canvasSize.height
    /// 路线中心落在画布宽的 74% 处，左侧留给文字
    static let centerXFraction: CGFloat = 0.74

    /// 取景：横渡线包围盒放大 2.2 倍，路线中心落在 centerXFraction、高度居中
    static func region(for route: [SwimRoutePoint]) -> MKCoordinateRegion {
        guard let box = RouteCalculator.boundingBox(of: route) else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 0, longitude: 0),
                span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
            )
        }
        let latDelta = max(box.latDelta * 2.2, 0.002)
        let lonDelta = max(box.lonDelta * 2.2, 0.002)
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
