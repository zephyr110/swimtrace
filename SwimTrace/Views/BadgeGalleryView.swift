#if DEBUG
import SwiftUI

/// 奖章调试图廊（-badgeGallery）：目录徽章按已获得态排成网格，点开看 280pt 详情
/// -badgeGalleryCategory <分组标题> 只看一组；-badgeGalleryDetail <id> 自动打开详情；-badgeGalleryLocked 按未获得态渲染
struct BadgeGalleryView: View {
    @State private var selected: BadgeStatus?
    @State private var didAutoOpen = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 3)

    private var showsLocked: Bool {
        ProcessInfo.processInfo.arguments.contains("-badgeGalleryLocked")
    }

    private var categoryTitle: String? {
        DebugLaunch.badgeGalleryCategory
    }

    private var statuses: [BadgeStatus] {
        let badges = AchievementCalculator.catalog.filter { badge in
            guard let categoryTitle else { return true }
            return badge.category.title == categoryTitle
        }
        return badges.map { badge in
            BadgeStatus(badge: badge, earnedDate: showsLocked ? nil : Date(), progress: nil, progressText: nil)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("奖章图廊\(categoryTitle.map { " · \($0)" } ?? "")\(showsLocked ? " · 未解锁" : "")")
                    .font(.title3.weight(.bold))
                    .padding(.horizontal, 4)
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(statuses) { status in
                        Button {
                            selected = status
                        } label: {
                            VStack(spacing: 8) {
                                BadgeMedalView(badge: status.badge, size: 104, isEarned: status.isEarned)
                                Text(status.badge.name)
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.pressablePill)
                    }
                }
                .cardStyle()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(Theme.background)
        .fullScreenCover(item: $selected) { status in
            BadgeDetailView(status: status)
        }
        .onAppear {
            guard let id = DebugLaunch.badgeGalleryDetailID, !didAutoOpen else { return }
            didAutoOpen = true
            guard let status = statuses.first(where: { $0.badge.id == id }) else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                selected = status
            }
        }
    }
}
#endif
