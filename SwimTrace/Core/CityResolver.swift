import Foundation
import CoreLocation
import MapKit

/// 训练详情头部的城市名：泳池训练从游泳馆地址解析，解析不到或公开水域按坐标反查
enum CityResolver {
    /// 从中文地址抠出城市名：“杭州市西湖区黄龙路 1 号” → “杭州市”；
    /// 带省份或自治区的完整地址取其后部分（“广西壮族自治区南宁市…” → “南宁市”）；没有“市”返回 nil
    static func city(fromAddress address: String) -> String? {
        var text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("中国") { text.removeFirst(2) }
        guard let end = text.firstIndex(of: "市") else { return nil }
        let head = text[..<end]
        let start: String.Index
        if let province = head.lastIndex(of: "省") {
            start = head.index(after: province)
        } else if head.contains("自治区"), let region = head.lastIndex(of: "区") {
            start = head.index(after: region)
        } else {
            // 直辖市与常见城市名最多四个字，免得把街道名带进来
            start = head.index(end, offsetBy: -min(4, head.count))
        }
        // 旧接口的 title 可能带前导逗号空格（“, 杭州市”）
        let city = text[start...end].trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ",，")))
        return city.isEmpty ? nil : city
    }

    /// 坐标反查缓存：详情页反复进入同一坐标不必重复请求
    @MainActor private static var reverseCache: [String: String] = [:]

    /// 坐标反查城市名（iOS 26 起用 MKReverseGeocodingRequest，之前退回 CLGeocoder）；失败返回 nil
    @MainActor
    static func city(at coordinate: CLLocationCoordinate2D) async -> String? {
        let key = String(format: "%.4f,%.4f", coordinate.latitude, coordinate.longitude)
        if let cached = reverseCache[key] { return cached }
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        let resolved: String?
        if #available(iOS 26.0, *) {
            if let request = MKReverseGeocodingRequest(location: location),
               let items = try? await request.mapItems,
               let item = items.first {
                if let city = item.addressRepresentations?.cityName?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !city.isEmpty {
                    resolved = city
                } else {
                    resolved = city(fromAddress: item.address?.fullAddress ?? "")
                }
            } else {
                resolved = nil
            }
        } else {
            resolved = await legacyCity(at: location)
        }
        if let resolved { reverseCache[key] = resolved }
        return resolved
    }

    @available(iOS, deprecated: 26.0, message: "iOS 18–25 的 CLGeocoder 旧接口")
    private static func legacyCity(at location: CLLocation) async -> String? {
        guard let placemark = try? await CLGeocoder().reverseGeocodeLocation(location).first else { return nil }
        return placemark.locality
    }
}
