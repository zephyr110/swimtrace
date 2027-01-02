import SwiftUI
import SwiftData

/// 成就徽章页：获得概览 + 按类别分组的徽章网格，点开看详情
struct AchievementsView: View {
    @Query(sort: \SwimWorkout.date, order: .reverse) private var workouts: [SwimWorkout]
    @State private var selected: BadgeStatus?
    @State private var didAutoOpen = false

    private var sections: [BadgeSection] {
        AchievementCalculator.sections(for: workouts.map(\.snapshot))
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 3)

    var body: some View {
        let sections = sections
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    summaryCard(sections)
                    ForEach(sections) { section in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(section.category.title)
                                .font(.title3.weight(.bold))
                                .padding(.horizontal, 4)
                            LazyVGrid(columns: columns, spacing: 18) {
                                ForEach(section.statuses) { status in
                                    BadgeCell(status: status) {
                                        selected = status
                                    }
                                }
                            }
                            .cardStyle()
                        }
                        .id(section.category.title)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .onAppear {
                guard let title = DebugLaunch.achievementsCategory else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    proxy.scrollTo(title, anchor: .top)
                }
            }
        }
        .background(Theme.background)
        .navigationTitle("成就徽章")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $selected) { status in
            BadgeDetailView(status: status)
        }
        .onAppear {
            guard let id = DebugLaunch.achievementDetailID, !didAutoOpen else { return }
            didAutoOpen = true
            guard let status = sections.flatMap(\.statuses).first(where: { $0.id == id }) else { return }
            // 等导航推入动画结束再弹，否则 sheet 会和转场抢时序渲染成空页
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                selected = status
            }
        }
    }

    private func summaryCard(_ sections: [BadgeSection]) -> some View {
        let all = sections.flatMap(\.statuses)
        let earnedCount = all.filter(\.isEarned).count
        let fraction = all.isEmpty ? 0 : Double(earnedCount) / Double(all.count)
        // 没拿到但进度最高的那枚，当下一步目标
        let next = all.filter { !$0.isEarned }.max { ($0.progress ?? -1) < ($1.progress ?? -1) }
        return HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(Theme.accent.opacity(0.18), lineWidth: 7)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(Int((fraction * 100).rounded()))%")
                    .font(.metric(15))
            }
            .frame(width: 58, height: 58)
            VStack(alignment: .leading, spacing: 3) {
                Text("已获得 \(earnedCount) / \(all.count) 枚徽章")
                    .font(.headline)
                Group {
                    if let next {
                        if let text = next.progressText {
                            Text("下一枚：\(next.badge.name) · \(text)")
                        } else {
                            Text("下一枚：\(next.badge.name)")
                        }
                    } else {
                        Text("已解锁全部徽章")
                    }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .cardStyle()
        .accessibilityElement(children: .combine)
    }
}

/// 网格里的一枚徽章：奖牌 + 名称 + 获得日期 / 进度
private struct BadgeCell: View {
    let status: BadgeStatus
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 6) {
                BadgeMedalView(badge: status.badge, size: 76, isEarned: status.isEarned)
                Text(status.badge.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(subline)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if !status.isEarned, let progress = status.progress {
                    // 仿 Fitness 网格：未解锁徽章在文字下加一条细进度条
                    Capsule()
                        .fill(Theme.tertiaryFill)
                        .frame(width: 56, height: 3.5)
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(Theme.accent)
                                .frame(width: progress > 0 ? max(3, 56 * min(progress, 1)) : 0)
                        }
                        .padding(.top, 1)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressablePill)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isButton)
    }

    private var subline: String {
        if let date = status.earnedDate {
            return "\(SwimFormat.shortMonthDay(date)) 获得"
        }
        return status.progressText ?? "未解锁"
    }

    private var accessibilityText: String {
        if let date = status.earnedDate {
            return "\(status.badge.name)，\(SwimFormat.fullDate(date)) 获得"
        }
        return "\(status.badge.name)，未解锁，\(status.progressText ?? status.badge.detail)"
    }
}
