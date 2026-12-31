import Foundation

/// 公开水域训练保存后，按轨迹中位点向 Open-Meteo（免费、无需 key）取当时当地气温与海表温度
enum WeatherClient {
    struct Spot: Equatable {
        var latitude: Double
        var longitude: Double
        var date: Date
    }

    struct Snapshot: Equatable {
        var airTemperatureCelsius: Double?
        var waterTemperatureCelsius: Double?
    }

    /// 轨迹里距训练中点时刻最近的点作为取天气的位置，时间为训练中点
    static func spot(route: [SwimRoutePoint], startedAt: Date, durationSeconds: Double) -> Spot? {
        let mid = durationSeconds / 2
        guard let point = route.min(by: { abs($0.elapsedSeconds - mid) < abs($1.elapsedSeconds - mid) }) else {
            return nil
        }
        return Spot(latitude: point.latitude, longitude: point.longitude, date: startedAt.addingTimeInterval(mid))
    }

    /// 气温（陆面逐小时，任何位置都有）
    static func forecastURL(_ spot: Spot) -> URL? {
        hourlyURL(host: "api.open-meteo.com", path: "/v1/forecast", hourly: "temperature_2m", spot: spot)
    }

    /// 海表温度（只有近海/湖泊有值，内陆多是 null，返回空即表示没有）
    static func marineURL(_ spot: Spot) -> URL? {
        hourlyURL(host: "marine-api.open-meteo.com", path: "/v1/marine", hourly: "sea_surface_temperature", spot: spot)
    }

    /// timezone=GMT 让返回的逐小时时间戳可直接按 UTC 小时对齐
    private static func hourlyURL(host: String, path: String, hourly: String, spot: Spot) -> URL? {
        let utc = utcCalendar()
        let c = utc.dateComponents([.year, .month, .day], from: spot.date)
        let day = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = path
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", spot.latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", spot.longitude)),
            URLQueryItem(name: "hourly", value: hourly),
            URLQueryItem(name: "start_date", value: day),
            URLQueryItem(name: "end_date", value: day),
            URLQueryItem(name: "timezone", value: "GMT")
        ]
        return components.url
    }

    /// 解析逐小时温度（°C），取训练中点所在 UTC 小时的值；缺值或越界返回 nil
    static func temperature(from data: Data, hourlyKey: String, at date: Date) -> Double? {
        guard let response = try? JSONDecoder().decode(HourlyResponse.self, from: data) else { return nil }
        let series: [Double?]
        switch hourlyKey {
        case "temperature_2m": series = response.hourly.temperature2m ?? []
        case "sea_surface_temperature": series = response.hourly.seaSurfaceTemperature ?? []
        default: return nil
        }
        let c = utcCalendar().dateComponents([.year, .month, .day, .hour], from: date)
        let stamp = String(format: "%04d-%02d-%02dT%02d:00", c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0)
        guard let index = response.hourly.time.firstIndex(of: stamp), index < series.count,
              let value = series[index], value.isFinite, (-60...60).contains(value) else {
            return nil
        }
        return (value * 10).rounded() / 10
    }

    static func fetch(_ spot: Spot, session: URLSession = .shared) async -> Snapshot {
        async let air = fetchValue(forecastURL(spot), key: "temperature_2m", at: spot.date, session: session)
        async let sea = fetchValue(marineURL(spot), key: "sea_surface_temperature", at: spot.date, session: session)
        return Snapshot(airTemperatureCelsius: await air, waterTemperatureCelsius: await sea)
    }

    private static func fetchValue(_ url: URL?, key: String, at date: Date, session: URLSession) async -> Double? {
        guard let url, let (data, _) = try? await session.data(from: url) else { return nil }
        return temperature(from: data, hourlyKey: key, at: date)
    }

    private static func utcCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private struct HourlyResponse: Decodable {
        struct Hourly: Decodable {
            var time: [String]
            var temperature2m: [Double?]?
            var seaSurfaceTemperature: [Double?]?

            enum CodingKeys: String, CodingKey {
                case time
                case temperature2m = "temperature_2m"
                case seaSurfaceTemperature = "sea_surface_temperature"
            }
        }

        var hourly: Hourly
    }
}
