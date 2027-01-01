import Foundation

/// 按位置与时刻向 Open-Meteo（免费、无需 key）取当时当地的气温、湿度、海表温度与空气质量
enum WeatherClient {
    struct Spot: Equatable {
        var latitude: Double
        var longitude: Double
        var date: Date
    }

    struct Snapshot: Equatable {
        var airTemperatureCelsius: Double?
        var waterTemperatureCelsius: Double?
        var humidityPercent: Int?
        var airQualityIndex: Int?
    }

    /// 轨迹里距训练中点时刻最近的点作为取天气的位置，时间为训练中点
    static func spot(route: [SwimRoutePoint], startedAt: Date, durationSeconds: Double) -> Spot? {
        let mid = durationSeconds / 2
        guard let point = route.min(by: { abs($0.elapsedSeconds - mid) < abs($1.elapsedSeconds - mid) }) else {
            return nil
        }
        return Spot(latitude: point.latitude, longitude: point.longitude, date: startedAt.addingTimeInterval(mid))
    }

    /// 泳池训练：按游泳馆坐标与训练中点时刻取
    static func spot(venue: PoolVenue, startedAt: Date, durationSeconds: Double) -> Spot {
        Spot(latitude: venue.latitude, longitude: venue.longitude, date: startedAt.addingTimeInterval(durationSeconds / 2))
    }

    /// 气温 + 湿度（陆面逐小时，任何位置都有）
    static func forecastURL(_ spot: Spot) -> URL? {
        hourlyURL(host: "api.open-meteo.com", path: "/v1/forecast", hourly: "temperature_2m,relative_humidity_2m", spot: spot)
    }

    /// 海表温度（只有近海/湖泊有值，内陆多是 null，返回空即表示没有）
    static func marineURL(_ spot: Spot) -> URL? {
        hourlyURL(host: "marine-api.open-meteo.com", path: "/v1/marine", hourly: "sea_surface_temperature", spot: spot)
    }

    /// 空气质量（美国 AQI 指数）
    static func airQualityURL(_ spot: Spot) -> URL? {
        hourlyURL(host: "air-quality-api.open-meteo.com", path: "/v1/air-quality", hourly: "us_aqi", spot: spot)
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

    /// 解析逐小时序列并取训练中点所在 UTC 小时的值；缺值或不在合理范围内返回 nil
    static func hourlyValue(from data: Data, hourlyKey: String, at date: Date, range: ClosedRange<Double>) -> Double? {
        guard let response = try? JSONDecoder().decode(HourlyResponse.self, from: data) else { return nil }
        let series: [Double?]
        switch hourlyKey {
        case "temperature_2m": series = response.hourly.temperature2m ?? []
        case "sea_surface_temperature": series = response.hourly.seaSurfaceTemperature ?? []
        case "relative_humidity_2m": series = response.hourly.relativeHumidity2m ?? []
        case "us_aqi": series = response.hourly.usAqi ?? []
        default: return nil
        }
        let c = utcCalendar().dateComponents([.year, .month, .day, .hour], from: date)
        let stamp = String(format: "%04d-%02d-%02dT%02d:00", c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0)
        guard let index = response.hourly.time.firstIndex(of: stamp), index < series.count,
              let value = series[index], value.isFinite, range.contains(value) else {
            return nil
        }
        return value
    }

    /// 解析逐小时温度（°C），取训练中点所在 UTC 小时的值；缺值或越界返回 nil
    static func temperature(from data: Data, hourlyKey: String, at date: Date) -> Double? {
        hourlyValue(from: data, hourlyKey: hourlyKey, at: date, range: -60...60).map { ($0 * 10).rounded() / 10 }
    }

    /// 相对湿度（%）
    static func humidity(from data: Data, at date: Date) -> Int? {
        hourlyValue(from: data, hourlyKey: "relative_humidity_2m", at: date, range: 0...100).map { Int($0.rounded()) }
    }

    /// 空气质量指数（US AQI）
    static func airQuality(from data: Data, at date: Date) -> Int? {
        hourlyValue(from: data, hourlyKey: "us_aqi", at: date, range: 0...500).map { Int($0.rounded()) }
    }

    static func fetch(_ spot: Spot, session: URLSession = .shared) async -> Snapshot {
        async let forecast = fetchData(forecastURL(spot), session: session)
        async let marine = fetchData(marineURL(spot), session: session)
        async let aqi = fetchData(airQualityURL(spot), session: session)
        let (forecastData, marineData, aqiData) = await (forecast, marine, aqi)
        return Snapshot(
            airTemperatureCelsius: forecastData.flatMap { temperature(from: $0, hourlyKey: "temperature_2m", at: spot.date) },
            waterTemperatureCelsius: marineData.flatMap { temperature(from: $0, hourlyKey: "sea_surface_temperature", at: spot.date) },
            humidityPercent: forecastData.flatMap { humidity(from: $0, at: spot.date) },
            airQualityIndex: aqiData.flatMap { airQuality(from: $0, at: spot.date) }
        )
    }

    /// 把快照写回训练：只补还空着的项，不覆盖手填或已有的值；返回是否写入了任何字段
    @discardableResult
    static func apply(_ snapshot: Snapshot, to workout: SwimWorkout) -> Bool {
        var applied = false
        if workout.airTemperatureCelsius == nil, let air = snapshot.airTemperatureCelsius {
            workout.airTemperatureCelsius = air
            applied = true
        }
        if workout.waterTemperatureCelsius == nil, let water = snapshot.waterTemperatureCelsius {
            workout.waterTemperatureCelsius = water
            applied = true
        }
        if workout.humidityPercent == nil, let humidity = snapshot.humidityPercent {
            workout.humidityPercent = humidity
            applied = true
        }
        if workout.airQualityIndex == nil, let aqi = snapshot.airQualityIndex {
            workout.airQualityIndex = aqi
            applied = true
        }
        return applied
    }

    private static func fetchData(_ url: URL?, session: URLSession) async -> Data? {
        guard let url, let (data, _) = try? await session.data(from: url) else { return nil }
        return data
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
            var relativeHumidity2m: [Double?]?
            var usAqi: [Double?]?

            enum CodingKeys: String, CodingKey {
                case time
                case temperature2m = "temperature_2m"
                case seaSurfaceTemperature = "sea_surface_temperature"
                case relativeHumidity2m = "relative_humidity_2m"
                case usAqi = "us_aqi"
            }
        }

        var hourly: Hourly
    }
}
