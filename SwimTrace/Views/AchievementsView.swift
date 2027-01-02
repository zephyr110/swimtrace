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
                            if section.category == .stroke {
                                StrokeBadgeList(statuses: section.statuses) {
                                    selected = $0
                                }
                            } else {
                                LazyVGrid(columns: columns, spacing: 18) {
                                    ForEach(section.statuses) { status in
                                        BadgeCell(status: status) {
                                            selected = status
                                        }
                                    }
                                }
                                .cardStyle()
                            }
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

/// 泳姿分组：竞速徽章按奥运米数收成可展开的卡片（默认全收起），全能泳士单列一张卡
private struct StrokeBadgeList: View {
    let statuses: [BadgeStatus]
    var onSelect: (BadgeStatus) -> Void

    /// 已展开的米数；-achievementExpandedDistance 指定初始展开项（截图用）
    @State private var expanded: Set<Int> = DebugLaunch.achievementExpandedDistance.map { Set([$0]) } ?? []

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 3)

    var body: some View {
        VStack(spacing: 10) {
            ForEach(groups) { group in
                StrokeDistanceCard(
                    group: group,
                    isExpanded: expanded.contains(group.distanceMeters),
                    onToggle: { toggle(group.distanceMeters) },
                    onSelect: onSelect
                )
            }
            let standalone = statuses.filter { $0.badge.strokePaceDistance == nil }
            if !standalone.isEmpty {
                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(standalone) { status in
                        BadgeCell(status: status) { onSelect(status) }
                    }
                }
                .cardStyle()
            }
        }
    }

    private func toggle(_ distance: Int) {
        withAnimation(.snappy(duration: 0.3)) {
            if expanded.contains(distance) {
                expanded.remove(distance)
            } else {
                expanded.insert(distance)
            }
        }
    }

    /// 按米数升序分组：每组内泳姿按目录顺序各占一行，行内铜 → 银 → 金
    private var groups: [StrokeDistanceGroup] {
        var buckets: [Int: (order: [BadgeGlyph], rows: [BadgeGlyph: [BadgeStatus]])] = [:]
        for status in statuses {
            guard case .glyph(let glyph, let distance) = status.badge.emblem else { continue }
            var bucket = buckets[distance] ?? (order: [], rows: [:])
            if bucket.rows[glyph] == nil { bucket.order.append(glyph) }
            bucket.rows[glyph, default: []].append(status)
            buckets[distance] = bucket
        }
        return buckets.keys.sorted().map { distance in
            let bucket = buckets[distance]!
            return StrokeDistanceGroup(
                distanceMeters: distance,
                rows: bucket.order.map { StrokeDistanceGroup.Row(glyph: $0, statuses: bucket.rows[$0] ?? []) }
            )
        }
    }
}

/// 同一米数下的一组泳姿竞速徽章：每个泳姿一行
private struct StrokeDistanceGroup: Identifiable {
    struct Row: Identifiable {
        let glyph: BadgeGlyph
        /// 铜 → 银 → 金
        let statuses: [BadgeStatus]

        var id: String { glyph.rawValue }
        var strokeName: String { SwimStroke(rawValue: glyph.rawValue)?.displayName ?? glyph.rawValue }
    }

    let distanceMeters: Int
    let rows: [Row]

    var id: Int { distanceMeters }
    var statuses: [BadgeStatus] { rows.flatMap(\.statuses) }
    var earnedCount: Int { statuses.filter(\.isEarned).count }
}

/// 米数分组卡：头部是米数、泳姿与获得进度，点按展开该米数的各泳姿徽章
private struct StrokeDistanceCard: View {
    let group: StrokeDistanceGroup
    let isExpanded: Bool
    var onToggle: () -> Void
    var onSelect: (BadgeStatus) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onToggle) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("\(group.distanceMeters) 米")
                                .font(.title3.weight(.bold))
                                .monospacedDigit()
                            Text(group.rows.map(\.strokeName).joined(separator: " · "))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        Text("已获得 \(group.earnedCount) / \(group.statuses.count)")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.pressablePill)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(group.distanceMeters) 米，\(group.rows.map(\.strokeName).joined(separator: "、"))")
            .accessibilityValue("已获得 \(group.earnedCount) / \(group.statuses.count)")
            .accessibilityHint(isExpanded ? "收起" : "展开")
            .accessibilityAddTraits(.isButton)

            if isExpanded {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(group.rows) { row in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(row.strokeName)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                            HStack(alignment: .top, spacing: 8) {
                                ForEach(row.statuses) { status in
                                    BadgeCell(status: status, title: status.badge.strokePaceGrade ?? status.badge.name) {
                                        onSelect(status)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.top, 16)
                .transition(.opacity)
            }
        }
        .cardStyle()
    }
}

/// 网格里的一枚徽章：奖牌 + 名称 + 获得日期 / 进度
private struct BadgeCell: View {
    let status: BadgeStatus
    /// 分组内用短标题（如 "金海豚"）；nil 用徽章全名
    var title: String? = nil
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 6) {
                BadgeMedalView(badge: status.badge, size: 76, isEarned: status.isEarned)
                Text(title ?? status.badge.name)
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
