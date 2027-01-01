import XCTest
@testable import SwimTrace

final class WeatherClientTests: XCTestCase {
    private func utcDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    func testSpotPicksPointNearestMidTime() {
        let route = [
            SwimRoutePoint(latitude: 30.0, longitude: 120.0, elapsedSeconds: 0),
            SwimRoutePoint(latitude: 30.5, longitude: 120.5, elapsedSeconds: 500),
            SwimRoutePoint(latitude: 30.9, longitude: 120.9, elapsedSeconds: 1000)
        ]
        let startedAt = utcDate(2026, 12, 29, 8)
        let spot = WeatherClient.spot(route: route, startedAt: startedAt, durationSeconds: 1000)
        XCTAssertEqual(spot?.latitude, 30.5)
        XCTAssertEqual(spot?.longitude, 120.5)
        XCTAssertEqual(spot?.date, startedAt.addingTimeInterval(500))
        XCTAssertNil(WeatherClient.spot(route: [], startedAt: startedAt, durationSeconds: 1000))
    }

    func testURLsUseUTCDayAndGMTHourly() {
        let spot = WeatherClient.Spot(latitude: 22.25, longitude: 114.15, date: utcDate(2026, 12, 29, 23, 40))
        let forecast = WeatherClient.forecastURL(spot)
        XCTAssertEqual(forecast?.host, "api.open-meteo.com")
        XCTAssertEqual(forecast?.path, "/v1/forecast")
        let airItems = URLComponents(url: forecast!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertTrue(airItems.contains(URLQueryItem(name: "hourly", value: "temperature_2m,relative_humidity_2m")))
        XCTAssertTrue(airItems.contains(URLQueryItem(name: "start_date", value: "2026-12-29")))
        XCTAssertTrue(airItems.contains(URLQueryItem(name: "end_date", value: "2026-12-29")))
        XCTAssertTrue(airItems.contains(URLQueryItem(name: "timezone", value: "GMT")))
        XCTAssertTrue(airItems.contains(URLQueryItem(name: "latitude", value: "22.2500")))

        let marine = WeatherClient.marineURL(spot)
        XCTAssertEqual(marine?.host, "marine-api.open-meteo.com")
        XCTAssertEqual(marine?.path, "/v1/marine")
        let seaItems = URLComponents(url: marine!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertTrue(seaItems.contains(URLQueryItem(name: "hourly", value: "sea_surface_temperature")))

        let airQuality = WeatherClient.airQualityURL(spot)
        XCTAssertEqual(airQuality?.host, "air-quality-api.open-meteo.com")
        XCTAssertEqual(airQuality?.path, "/v1/air-quality")
        let aqiItems = URLComponents(url: airQuality!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertTrue(aqiItems.contains(URLQueryItem(name: "hourly", value: "us_aqi")))
        XCTAssertTrue(aqiItems.contains(URLQueryItem(name: "start_date", value: "2026-12-29")))
    }

    func testSpotForPoolVenueUsesMidTime() {
        let venue = PoolVenue(name: "黄龙体育中心游泳馆", address: "杭州市西湖区黄龙路 1 号", latitude: 30.2709, longitude: 120.1364)
        let startedAt = utcDate(2026, 12, 30, 16)
        let spot = WeatherClient.spot(venue: venue, startedAt: startedAt, durationSeconds: 1800)
        XCTAssertEqual(spot.latitude, 30.2709)
        XCTAssertEqual(spot.longitude, 120.1364)
        XCTAssertEqual(spot.date, startedAt.addingTimeInterval(900))
    }

    func testParsesHumidityAndAirQualityAtMatchingUTCHour() {
        let forecast = Data("""
        {"hourly":{"time":["2026-12-29T00:00","2026-12-29T01:00","2026-12-29T02:00"],"relative_humidity_2m":[78.4,62.6,null]}}
        """.utf8)
        XCTAssertEqual(WeatherClient.humidity(from: forecast, at: utcDate(2026, 12, 29, 0)), 78)
        XCTAssertEqual(WeatherClient.humidity(from: forecast, at: utcDate(2026, 12, 29, 1)), 63)
        // 缺值 / 小时对不上返回 nil
        XCTAssertNil(WeatherClient.humidity(from: forecast, at: utcDate(2026, 12, 29, 2)))
        XCTAssertNil(WeatherClient.humidity(from: forecast, at: utcDate(2026, 12, 29, 5)))
        // 超出 0...100 的脏值不要
        let bogus = Data("""
        {"hourly":{"time":["2026-12-29T00:00"],"relative_humidity_2m":[142]}}
        """.utf8)
        XCTAssertNil(WeatherClient.humidity(from: bogus, at: utcDate(2026, 12, 29, 0)))

        let airQuality = Data("""
        {"hourly":{"time":["2026-12-29T00:00","2026-12-29T01:00"],"us_aqi":[71.6,null]}}
        """.utf8)
        XCTAssertEqual(WeatherClient.airQuality(from: airQuality, at: utcDate(2026, 12, 29, 0)), 72)
        XCTAssertNil(WeatherClient.airQuality(from: airQuality, at: utcDate(2026, 12, 29, 1)))
        // 空气质量接口的响应里没有气温字段
        XCTAssertNil(WeatherClient.temperature(from: airQuality, hourlyKey: "temperature_2m", at: utcDate(2026, 12, 29, 0)))
    }

    func testApplyFillsOnlyMissingFields() {
        let workout = SwimWorkout(date: utcDate(2026, 12, 29, 8), distanceMeters: 1000, durationSeconds: 1200, isOpenWater: true, airTemperatureCelsius: 7.0)
        let snapshot = WeatherClient.Snapshot(
            airTemperatureCelsius: 9.8,
            waterTemperatureCelsius: 12.5,
            humidityPercent: 62,
            airQualityIndex: 72
        )
        XCTAssertTrue(WeatherClient.apply(snapshot, to: workout))
        // 手填过的气温不动，缺的补上
        XCTAssertEqual(workout.airTemperatureCelsius, 7.0)
        XCTAssertEqual(workout.waterTemperatureCelsius, 12.5)
        XCTAssertEqual(workout.humidityPercent, 62)
        XCTAssertEqual(workout.airQualityIndex, 72)

        // 全部已有值时不再写
        XCTAssertFalse(WeatherClient.apply(snapshot, to: workout))
    }

    func testApplySkipsSeaTemperatureForPoolWorkouts() {
        let workout = SwimWorkout(date: utcDate(2026, 12, 29, 8), distanceMeters: 1000, durationSeconds: 1200)
        let snapshot = WeatherClient.Snapshot(waterTemperatureCelsius: 12.5, humidityPercent: 62)
        XCTAssertTrue(WeatherClient.apply(snapshot, to: workout))
        XCTAssertNil(workout.waterTemperatureCelsius)
        XCTAssertEqual(workout.humidityPercent, 62)
    }

    func testParsesTemperatureAtMatchingUTCHour() {
        let air = Data("""
        {"hourly":{"time":["2026-12-29T00:00","2026-12-29T01:00","2026-12-29T02:00"],"temperature_2m":[0.7,4.1,6.7]}}
        """.utf8)
        XCTAssertEqual(WeatherClient.temperature(from: air, hourlyKey: "temperature_2m", at: utcDate(2026, 12, 29, 1, 20)), 4.1)
        // 小时对不上返回 nil
        XCTAssertNil(WeatherClient.temperature(from: air, hourlyKey: "temperature_2m", at: utcDate(2026, 12, 29, 5)))
        // key 不匹配返回 nil
        XCTAssertNil(WeatherClient.temperature(from: air, hourlyKey: "sea_surface_temperature", at: utcDate(2026, 12, 29, 1)))

        // 内陆水域海温全是 null，取不到值
        let inlandSea = Data("""
        {"hourly":{"time":["2026-12-29T00:00","2026-12-29T01:00"],"sea_surface_temperature":[null,null]}}
        """.utf8)
        XCTAssertNil(WeatherClient.temperature(from: inlandSea, hourlyKey: "sea_surface_temperature", at: utcDate(2026, 12, 29, 1)))

        let coastalSea = Data("""
        {"hourly":{"time":["2026-12-29T00:00","2026-12-29T01:00"],"sea_surface_temperature":[19.94,20.04]}}
        """.utf8)
        XCTAssertEqual(WeatherClient.temperature(from: coastalSea, hourlyKey: "sea_surface_temperature", at: utcDate(2026, 12, 29, 0)), 19.9)
        XCTAssertEqual(WeatherClient.temperature(from: coastalSea, hourlyKey: "sea_surface_temperature", at: utcDate(2026, 12, 29, 1)), 20.0)
    }
}
