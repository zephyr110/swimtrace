import XCTest
@testable import SwimLog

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
        XCTAssertEqual(smallest?.count, 1)

        let week = StraitCatalog.crossing(for: 3_500)
        XCTAssertEqual(week?.strait.id, "messina")
        XCTAssertEqual(week?.count, 1)

        let month = StraitCatalog.crossing(for: 20_198)
        XCTAssertEqual(month?.strait.id, "tsugaru")
        XCTAssertEqual(month?.count, 1)

        let year = StraitCatalog.crossing(for: 44_348)
        XCTAssertEqual(year?.strait.id, "molokai")
        XCTAssertEqual(year?.count, 1)
    }

    func testCrossingCountFloors() {
        let double = StraitCatalog.crossing(for: 260_000)
        XCTAssertEqual(double?.strait.id, "taiwan")
        XCTAssertEqual(double?.count, 2)

        // 恰好达到下一座海峡宽度时切换过去
        let justBelow = StraitCatalog.crossing(for: 129_999)
        XCTAssertEqual(justBelow?.strait.id, "bohai")
        XCTAssertEqual(justBelow?.count, 1)

        let boundary = StraitCatalog.crossing(for: 130_000)
        XCTAssertEqual(boundary?.strait.id, "taiwan")
        XCTAssertEqual(boundary?.count, 1)
    }

    func testRouteLengthsMatchWidths() {
        for strait in StraitCatalog.all {
            let meters = RouteCalculator.distanceMeters(of: strait.route)
            let ratio = Double(meters) / Double(strait.widthMeters)
            XCTAssertEqual(ratio, 1.0, accuracy: 0.05, "\(strait.name) 横渡线 \(meters) 米 ≠ 最窄宽度 \(strait.widthMeters) 米")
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
