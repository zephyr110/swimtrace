import WidgetKit
import SwiftUI

/// 小组件时间线条目：快照只在 App 写入后变化，entry.date 决定“今天/本月/今年”怎么算
struct WidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct WidgetSnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> WidgetEntry {
        WidgetEntry(date: Date(), snapshot: .sample())
    }

    func getSnapshot(in context: Context, completion: @escaping (WidgetEntry) -> Void) {
        let snapshot = WidgetSnapshotStore.load() ?? (context.isPreview ? WidgetSnapshot.sample() : nil)
        completion(WidgetEntry(date: Date(), snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WidgetEntry>) -> Void) {
        let now = Date()
        let snapshot = WidgetSnapshotStore.load()
        let calendar = GoalCalculator.makeCalendar()
        let today = calendar.startOfDay(for: now)
        var entries = [WidgetEntry(date: now, snapshot: snapshot)]
        // 今天 + 往后 7 天的零点：周期与日历随 entry.date 现算，跨天自动翻页，不用等 App 刷新
        for offset in 1...7 {
            if let day = calendar.date(byAdding: .day, value: offset, to: today) {
                entries.append(WidgetEntry(date: day, snapshot: snapshot))
            }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}
