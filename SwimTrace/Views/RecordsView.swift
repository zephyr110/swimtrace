import SwiftUI
import SwiftData

struct RecordsView: View {
    @Query(sort: \SwimWorkout.date, order: .reverse) private var workouts: [SwimWorkout]
    @State private var path: [Int] = DebugLaunch.recordDetailDistance.map { [$0] } ?? []
    @State private var showAchievements: Bool = DebugLaunch.opensAchievements
    @State private var selectedBadge: BadgeStatus?
    @State private var sharePayload: SharePosterPayload?

    private var bests: [Int: PersonalBest] {
        let list = PersonalBestCalculator.personalBests(from: workouts.map(\.snapshot))
        return Dictionary(uniqueKeysWithValues: list.map { ($0.distanceMeters, $0) })
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                pageContent()
            }
            .background(Theme.background)
            .navigationTitle("纪录")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        prepareShare()
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("分享纪录")
                }
            }
            .navigationDestination(for: Int.self) { distance in
                RecordDetailView(distance: distance)
            }
            .navigationDestination(isPresented: $showAchievements) {
                AchievementsView()
            }
            .sheet(item: $selectedBadge) { status in
                BadgeDetailSheet(status: status)
            }
            .sheet(item: $sharePayload) { payload in
                SharePreviewSheet(image: payload.image, accessibilityLabel: "纪录分享预览", isLongImage: true)
            }
        }
    }

    /// 整页内容：屏幕滚动区与分享长图共用
    private func pageContent(forShare: Bool = false) -> some View {
        VStack(spacing: 16) {
            achievementsCard
            personalBestCard(forShare: forShare)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 24)
    }

    /// 整页长图离屏渲染，成功后弹预览
    private func prepareShare() {
        guard let image = PageShareRenderer.render(pageContent(forShare: true)) else { return }
        sharePayload = SharePosterPayload(image: image)
    }

    /// 成就入口：最近获得的几枚徽章 + 全部入口
    private var achievementsCard: some View {
        let sections = AchievementCalculator.sections(for: workouts.map(\.snapshot))
        let earned = AchievementCalculator.earnedBadges(in: sections)
        let total = sections.reduce(0) { $0 + $1.statuses.count }
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("成就徽章")
                    .font(.title3.weight(.bold))
                Spacer()
                Button {
                    showAchievements = true
                } label: {
                    HStack(spacing: 3) {
                        Text("已获 \(earned.count) / \(total)")
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                }
                .accessibilityLabel("查看全部成就，已获得 \(earned.count) / \(total)")
            }
            if earned.isEmpty {
                HStack(spacing: 12) {
                    BadgeMedalView(badge: AchievementCalculator.catalog[0], size: 44, isEarned: false)
                    Text("完成第一次训练即可解锁“初次下水”")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
            } else {
                HStack(alignment: .top, spacing: 4) {
                    ForEach(earned.prefix(4)) { status in
                        Button {
                            selectedBadge = status
                        } label: {
                            VStack(spacing: 6) {
                                BadgeMedalView(badge: status.badge, size: 58)
                                Text(status.badge.name)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .cardStyle()
    }

    private func personalBestCard(forShare: Bool) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(PersonalBestCalculator.distances.enumerated()), id: \.element) { index, distance in
                if index > 0 {
                    Rectangle()
                        .fill(Theme.hairline)
                        .frame(height: 0.5)
                        .padding(.horizontal, 16)
                }
                // 离屏渲染没有 NavigationStack，NavigationLink 会把内容画成禁用的发暗态
                if forShare {
                    PBRow(distance: distance, best: bests[distance])
                } else {
                    NavigationLink(value: distance) {
                        PBRow(distance: distance, best: bests[distance])
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .cardSurface()
    }
}

private struct PBRow: View {
    let distance: Int
    let best: PersonalBest?

    var body: some View {
        HStack(spacing: 12) {
            MetricValue(
                value: "\(distance)",
                unit: "米",
                font: .metric(20),
                unitFont: .caption.weight(.semibold)
            )
            .frame(width: 84, alignment: .leading)
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                if let best {
                    Text(SwimFormat.raceTime(best.timeSeconds))
                        .font(.metric(20))
                    Text("\(SwimFormat.monthDay(best.date)) · \(SwimFormat.pace(best.pacePer100))/100米")
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                } else {
                    Text("暂无成绩")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }
}
