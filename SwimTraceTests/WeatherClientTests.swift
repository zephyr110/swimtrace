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
        XCTAssertTrue(airItems.contains(URLQueryItem(name: "hourly", value: "temperature_2m")))
        XCTAssertTrue(airItems.contains(URLQueryItem(name: "start_date", value: "2026-12-29")))
        XCTAssertTrue(airItems.contains(URLQueryItem(name: "end_date", value: "2026-12-29")))
        XCTAssertTrue(airItems.contains(URLQueryItem(name: "timezone", value: "GMT")))
        XCTAssertTrue(airItems.contains(URLQueryItem(name: "latitude", value: "22.2500")))

        let marine = WeatherClient.marineURL(spot)
        XCTAssertEqual(marine?.host, "marine-api.open-meteo.com")
        XCTAssertEqual(marine?.path, "/v1/marine")
        let seaItems = URLComponents(url: marine!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertTrue(seaItems.contains(URLQueryItem(name: "hourly", value: "sea_surface_temperature")))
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
