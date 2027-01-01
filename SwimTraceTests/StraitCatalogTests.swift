import XCTest
@testable import SwimTrace

final class StraitCatalogTests: XCTestCase {
    func testCatalogSortedByWidth() {
        let widths = StraitCatalog.all.map(\.widthMeters)
        XCTAssertEqual(widths, widths.sorted())
        XCTAssertEqual(Set(StraitCatalog.all.map(\.id)).count, StraitCatalog.all.count)
    }

    func testCrossingPicksWidestReachableStrait() {
        XCTAssertNil(StraitCatalog.crossing(for: 0))
        XCTAssertNil(StraitCatalog.crossing(for: 699))

        let smallest = StraitCatalog.crossing(for: 700)
        XCTAssertEqual(smallest?.strait.id, "bosphorus")
        XCTAssertEqual(smallest?.count ?? 0, 1.0, accuracy: 0.0001)

        let week = StraitCatalog.crossing(for: 3_500)
        XCTAssertEqual(week?.strait.id, "messina")
        XCTAssertEqual(week?.count ?? 0, 3_500.0 / 3_100.0, accuracy: 0.0001)

        let month = StraitCatalog.crossing(for: 20_198)
        XCTAssertEqual(month?.strait.id, "tsugaru")
        XCTAssertEqual(month?.count ?? 0, 20_198.0 / 19_500.0, accuracy: 0.0001)

        let year = StraitCatalog.crossing(for: 44_348)
        XCTAssertEqual(year?.strait.id, "molokai")
        XCTAssertEqual(year?.count ?? 0, 44_348.0 / 42_000.0, accuracy: 0.0001)
    }

    func testCrossingCountBoundary() {
        let double = StraitCatalog.crossing(for: 260_000)
        XCTAssertEqual(double?.strait.id, "taiwan")
        XCTAssertEqual(double?.count ?? 0, 2.0, accuracy: 0.0001)

        // 恰好达到下一座海峡宽度时切换过去
        let justBelow = StraitCatalog.crossing(for: 129_999)
        XCTAssertEqual(justBelow?.strait.id, "bohai")
        XCTAssertEqual(justBelow?.count ?? 0, 129_999.0 / 106_000.0, accuracy: 0.0001)

        let boundary = StraitCatalog.crossing(for: 130_000)
        XCTAssertEqual(boundary?.strait.id, "taiwan")
        XCTAssertEqual(boundary?.count ?? 0, 1.0, accuracy: 0.0001)
    }

    func testCrossingCountText() {
        XCTAssertEqual(StraitCatalog.crossing(for: 700)?.countText, "1.0")
        XCTAssertEqual(StraitCatalog.crossing(for: 3_500)?.countText, "1.1")
        XCTAssertEqual(StraitCatalog.crossing(for: 20_198)?.countText, "1.0")
        XCTAssertEqual(StraitCatalog.crossing(for: 44_348)?.countText, "1.1")
        XCTAssertEqual(StraitCatalog.crossing(for: 260_000)?.countText, "2.0")
    }

    func testRouteLengthsMatchWidths() {
        // 横渡线端点贴底图海岸线（Esri Dark Gray 对海岸有概化），与公开的最窄宽度最多差两成：博斯普鲁斯 -19%、达达尼尔 +18%
        for strait in StraitCatalog.all {
            let meters = RouteCalculator.distanceMeters(of: strait.route)
            let ratio = Double(meters) / Double(strait.widthMeters)
            XCTAssertEqual(ratio, 1.0, accuracy: 0.25, "\(strait.name) 横渡线 \(meters) 米 与最窄宽度 \(strait.widthMeters) 米差得太远")
        }
    }

    func testWidthText() {
        func text(_ id: String) -> String? {
            StraitCatalog.all.first { $0.id == id }?.widthKilometersText
        }
        XCTAssertEqual(text("bosphorus"), "0.7")
        XCTAssertEqual(text("tsugaru"), "19.5")
        XCTAssertEqual(text("qiongzhou"), "18")
        XCTAssertEqual(text("taiwan"), "130")
    }
}
