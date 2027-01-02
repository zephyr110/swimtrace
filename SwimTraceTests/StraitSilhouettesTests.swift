import XCTest
@testable import SwimTrace

final class StraitSilhouettesTests: XCTestCase {
    /// 11 枚海峡横渡徽章都有剪影：陆地非空、横渡线至少两点，坐标全在 0...1 方框内
    func testStraitBadgesAllHaveSilhouettes() {
        let ids = [
            "gibraltar", "qiongzhou", "tsugaru", "cook", "catalina", "english",
            "northChannel", "molokai", "bering", "bohai", "taiwan"
        ]
        for id in ids {
            guard let silhouette = StraitSilhouettes.silhouette(for: id) else {
                XCTFail("\(id) 缺剪影")
                continue
            }
            XCTAssertFalse(silhouette.land.isEmpty, id)
            XCTAssertGreaterThanOrEqual(silhouette.route.count, 2, id)
            for ring in silhouette.land {
                XCTAssertGreaterThanOrEqual(ring.count, 3, id)
                for point in ring {
                    XCTAssertTrue(inside(point), "\(id) 陆地越界 \(point)")
                }
            }
            for point in silhouette.route {
                XCTAssertTrue(inside(point), "\(id) 横渡线越界 \(point)")
            }
        }
    }

    /// 剪影表与横渡徽章一一对应；太窄、不设徽章的三条海峡没有剪影
    func testSilhouettesExistOnlyForBadgedStraits() {
        let badgeIDs = Set(
            AchievementCalculator.catalog
                .filter { $0.id.hasPrefix("strait-") }
                .compactMap { badge -> String? in
                    guard case .strait(let id) = badge.emblem else { return nil }
                    return id
                }
        )
        XCTAssertEqual(badgeIDs.count, 11)
        for strait in StraitCatalog.all {
            XCTAssertEqual(
                StraitSilhouettes.silhouette(for: strait.id) != nil,
                badgeIDs.contains(strait.id),
                strait.id
            )
        }
        for id in ["bosphorus", "dardanelles", "messina", "unknown"] {
            XCTAssertNil(StraitSilhouettes.silhouette(for: id), id)
        }
    }

    private func inside(_ point: CGPoint) -> Bool {
        (0...1).contains(point.x) && (0...1).contains(point.y)
    }
}
