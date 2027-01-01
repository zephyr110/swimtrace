import XCTest
@testable import SwimTrace

final class CityResolverTests: XCTestCase {
    func testCityFromShortChineseAddress() {
        XCTAssertEqual(CityResolver.city(fromAddress: "杭州市西湖区黄龙路 1 号"), "杭州市")
        XCTAssertEqual(CityResolver.city(fromAddress: "上海市浦东新区世纪大道 100 号"), "上海市")
        XCTAssertEqual(CityResolver.city(fromAddress: "北京市朝阳区"), "北京市")
    }

    func testCityFromFullProvinceAddress() {
        XCTAssertEqual(CityResolver.city(fromAddress: "中国浙江省杭州市拱墅区体育场路 169 号"), "杭州市")
        XCTAssertEqual(CityResolver.city(fromAddress: "浙江省宁波市鄞州区"), "宁波市")
        XCTAssertEqual(CityResolver.city(fromAddress: "中国北京市朝阳区"), "北京市")
    }

    func testCityFromAutonomousRegionAddress() {
        XCTAssertEqual(CityResolver.city(fromAddress: "广西壮族自治区南宁市青秀区"), "南宁市")
        XCTAssertEqual(CityResolver.city(fromAddress: "中国内蒙古自治区呼和浩特市新城区"), "呼和浩特市")
        XCTAssertEqual(CityResolver.city(fromAddress: "新疆维吾尔自治区乌鲁木齐市天山区"), "乌鲁木齐市")
    }

    func testCityTrimsLeadingPunctuationFromLegacyTitle() {
        XCTAssertEqual(CityResolver.city(fromAddress: ", 杭州市"), "杭州市")
        XCTAssertEqual(CityResolver.city(fromAddress: "，杭州市"), "杭州市")
    }

    func testCityMissingReturnsNil() {
        XCTAssertNil(CityResolver.city(fromAddress: "黄龙路 1 号"))
        XCTAssertNil(CityResolver.city(fromAddress: ""))
    }
}
