import SwiftUI
import WidgetKit
import UIKit

@main
struct SwimTraceWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodaySummaryWidget()
        MonthGoalWidget()
        YearGoalWidget()
        GoalOverviewWidget()
        MonthCalendarWidget()
        StraitCrossingWidget()
    }
}

// MARK: - 小卡 1 今日总结

struct TodaySummaryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TodaySummaryWidget", provider: WidgetSnapshotProvider()) { entry in
            TodaySummaryWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("今日总结")
        .description("今天的距离、用时，以及百米配速、划水次数、平均心率。")
        .supportedFamilies([.systemSmall])
    }
}

private struct TodaySummaryWidgetEntryView: View {
    let entry: WidgetEntry

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                TodaySummaryWidgetContent(model: WidgetRenderModel(snapshot: snapshot, now: entry.date))
            } else {
                WidgetEmptyStateContent(title: "今日总结")
            }
        }
        .widgetSurface()
    }
}

// MARK: - 小卡 2 月目标

struct MonthGoalWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MonthGoalWidget", provider: WidgetSnapshotProvider()) { entry in
            GoalWidgetEntryView(entry: entry, period: .month, emptyTitle: "本月目标")
        }
        .configurationDisplayName("本月目标")
        .description("本月里程目标的开口环进度与剩余天数。")
        .supportedFamilies([.systemSmall])
    }
}

// MARK: - 小卡 3 年目标

struct YearGoalWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "YearGoalWidget", provider: WidgetSnapshotProvider()) { entry in
            GoalWidgetEntryView(entry: entry, period: .year, emptyTitle: "今年目标")
        }
        .configurationDisplayName("今年目标")
        .description("今年里程目标的开口环进度与剩余天数。")
        .supportedFamilies([.systemSmall])
    }
}

private struct GoalWidgetEntryView: View {
    let entry: WidgetEntry
    let period: GoalPeriod
    let emptyTitle: String

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                GoalWidgetContent(model: WidgetRenderModel(snapshot: snapshot, now: entry.date), period: period)
            } else {
                WidgetEmptyStateContent(title: emptyTitle)
            }
        }
        .widgetSurface()
    }
}

// MARK: - 中卡 1 月度概览

struct MonthCalendarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MonthCalendarWidget", provider: WidgetSnapshotProvider()) { entry in
            MonthCalendarWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("月度概览")
        .description("当月日历，以及本月累计里程与用时。")
        .supportedFamilies([.systemMedium])
    }
}

private struct MonthCalendarWidgetEntryView: View {
    let entry: WidgetEntry

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                MonthCalendarWidgetContent(model: WidgetRenderModel(snapshot: snapshot, now: entry.date))
            } else {
                WidgetEmptyStateContent(title: "月度概览")
            }
        }
        .widgetSurface()
    }
}

// MARK: - 中卡 2 目标总览

struct GoalOverviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GoalOverviewWidget", provider: WidgetSnapshotProvider()) { entry in
            GoalOverviewWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("目标总览")
        .description("本周、本月、今年三个目标的完成进度与剩余天数。")
        .supportedFamilies([.systemMedium])
    }
}

private struct GoalOverviewWidgetEntryView: View {
    let entry: WidgetEntry

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                GoalOverviewWidgetContent(model: WidgetRenderModel(snapshot: snapshot, now: entry.date))
            } else {
                WidgetEmptyStateContent(title: "目标总览")
            }
        }
        .widgetSurface()
    }
}

// MARK: - 中卡 3 横渡海峡

struct StraitCrossingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StraitCrossingWidget", provider: WidgetSnapshotProvider()) { entry in
            StraitCrossingWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("横渡海峡")
        .description("今年累计里程换算成已横渡的海峡，配路线地图。")
        .supportedFamilies([.systemMedium])
        // 地图铺满整个容器，关掉系统 16pt 内容边距
        .contentMarginsDisabled()
    }
}

private struct StraitCrossingWidgetEntryView: View {
    let entry: WidgetEntry

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                let model = WidgetRenderModel(snapshot: snapshot, now: entry.date)
                StraitCrossingWidgetContent(model: model, basemap: basemap(for: model))
            } else {
                WidgetEmptyStateContent(title: "横渡海峡")
            }
        }
        .widgetSurface()
    }

    private func basemap(for model: WidgetRenderModel) -> UIImage? {
        guard let strait = model.straitState?.strait else { return nil }
        return WidgetSnapshotStore.basemapImage(for: strait.id)
    }
}

private extension View {
    /// 小组件统一黑底；SwiftUI 层再锁一次深色，浅色系统下 .primary/.secondary 才不会翻成黑字（扩展的 Info.plist 也锁了）
    func widgetSurface() -> some View {
        containerBackground(for: .widget) { Theme.background }
            .environment(\.colorScheme, .dark)
    }
}
