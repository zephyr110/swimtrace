import XCTest
@testable import SwimTrace

final class MapSilhouettesTests: XCTestCase {
    /// 11 枚海峡横渡徽章都有剪影：陆地非空、横渡线至少两点，坐标全在 0...1 方框内
    func testStraitBadgesAllHaveSilhouettes() {
        let ids = [
            "gibraltar", "qiongzhou", "tsugaru", "cook", "catalina", "english",
            "northChannel", "molokai", "bering", "bohai", "taiwan"
        ]
        for id in ids {
            guard let silhouette = MapSilhouettes.silhouette(for: id) else {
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
                MapSilhouettes.silhouette(for: strait.id) != nil,
                badgeIDs.contains(strait.id),
                strait.id
            )
        }
        for id in ["bosphorus", "dardanelles", "messina", "unknown"] {
            XCTAssertNil(MapSilhouettes.silhouette(for: id), id)
        }
    }

    /// 五大洋剪影：陆地非空、横渡线水平且西端在左（方位等距投影旋转后的约定）
    func testOceanSilhouettesAreHorizontalWestToEast() {
        for ocean in OceanCatalog.all {
            guard let silhouette = MapSilhouettes.silhouette(for: ocean.id) else {
                XCTFail("\(ocean.id) 缺剪影")
                continue
            }
            XCTAssertFalse(silhouette.land.isEmpty, ocean.id)
            XCTAssertGreaterThanOrEqual(silhouette.route.count, 2, ocean.id)
            for ring in silhouette.land {
                XCTAssertGreaterThanOrEqual(ring.count, 3, ocean.id)
                for point in ring {
                    XCTAssertTrue(inside(point), "\(ocean.id) 陆地越界 \(point)")
                }
            }
            for point in silhouette.route {
                XCTAssertTrue(inside(point), "\(ocean.id) 横渡线越界 \(point)")
            }
            let first = silhouette.route[0]
            let last = silhouette.route[silhouette.route.count - 1]
            XCTAssertEqual(first.y, last.y, accuracy: 0.001, "\(ocean.id) 横渡线应水平")
            XCTAssertLessThan(first.x, last.x, "\(ocean.id) 西端应在左")
        }
    }

    /// 大洋徽章与 OceanCatalog 一一对应，emblem 带的是同一批 id
    func testOceanBadgesMatchCatalog() {
        let emblemIDs = AchievementCalculator.catalog.compactMap { badge -> String? in
            guard case .ocean(let id) = badge.emblem else { return nil }
            return id
        }
        XCTAssertEqual(emblemIDs, OceanCatalog.all.map(\.id))
        XCTAssertEqual(Set(emblemIDs).count, 5)
    }

    private func inside(_ point: CGPoint) -> Bool {
        (0...1).contains(point.x) && (0...1).contains(point.y)
    }
}
