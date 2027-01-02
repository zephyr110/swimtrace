#if DEBUG
import SwiftUI

/// 月度徽章调试图廊（-monthlyGallery）：2026 年 1–12 月排成网格，点开看 280pt 详情
/// 配合 -monthlyGalleryMonth <月> 自动打开某月大图；-monthlyGalleryLocked 按未获得态渲染
struct MonthlyBadgeGalleryView: View {
    @State private var selected: BadgeStatus?
    @State private var didAutoOpen = false

    private let year = 2026
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 3)

    private var showsLocked: Bool {
        ProcessInfo.processInfo.arguments.contains("-monthlyGalleryLocked")
    }

    private var statuses: [BadgeStatus] {
        let calendar = Calendar(identifier: .gregorian)
        return (1...12).map { month in
            let badge = AchievementCalculator.monthlyBadge(year: year, month: month)
            let earned = calendar.date(from: DateComponents(year: year, month: month, day: 15, hour: 12))
            return BadgeStatus(badge: badge, earnedDate: showsLocked ? nil : earned, progress: nil, progressText: nil)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("月度挑战 · \(String(year))\(showsLocked ? " · 未解锁" : "")")
                    .font(.title3.weight(.bold))
                    .padding(.horizontal, 4)
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(statuses) { status in
                        Button {
                            selected = status
                        } label: {
                            VStack(spacing: 8) {
                                BadgeMedalView(badge: status.badge, size: 104, isEarned: status.isEarned)
                                Text("\(status.badge.monthlyYearMonth?.month ?? 0) 月")
                                    .font(.caption.weight(.semibold))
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
            guard let month = DebugLaunch.monthlyGalleryMonth, !didAutoOpen else { return }
            didAutoOpen = true
            guard let status = statuses.first(where: { $0.badge.monthlyYearMonth?.month == month }) else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                selected = status
            }
        }
    }
}
#endif
