#if DEBUG
import SwiftUI
import SwiftData
import UIKit

/// 小组件调试图廊（-widgetGallery）：按真实小组件尺寸列出各款；横渡海峡和真机一样关掉了内容边距
struct WidgetGalleryView: View {
    @Query(sort: \SwimWorkout.date, order: .reverse) private var workouts: [SwimWorkout]
    @Query private var goalsList: [SwimGoals]
    @State private var basemap: UIImage?
    @State private var loadedBasemapID: String?

    private enum Variant: String {
        case live, rich, empty, noGoal, zero
    }

    private var variant: Variant {
        Variant(rawValue: DebugLaunch.widgetGalleryVariant ?? "") ?? .live
    }

    /// rich 变体把时钟拨到 2026-12-31：种子数据在 12 月有多天记录，周目标正好 100%
    private var now: Date {
        if variant == .rich {
            return Self.fixedDate(year: 2026, month: 12, day: 31, hour: 12)
        }
        return Date()
    }

    private var goals: WidgetGoals {
        guard variant != .empty, variant != .noGoal, let goals = goalsList.first else { return .zero }
        return WidgetGoals(weeklyMeters: goals.weeklyMeters, monthlyMeters: goals.monthlyMeters, yearlyMeters: goals.yearlyMeters)
    }

    private var snapshot: WidgetSnapshot {
        let source = variant == .empty || variant == .zero ? [] : workouts.map(\.snapshot)
        return WidgetSnapshotBuilder.build(workouts: source, goals: goals, now: now)
    }

    var body: some View {
        let model = WidgetRenderModel(snapshot: snapshot, now: now)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header
                HStack(alignment: .top, spacing: 12) {
                    smallBox("今日总结") { TodaySummaryWidgetContent(model: model) }
                    smallBox("本月目标") { GoalWidgetContent(model: model, period: .month) }
                }
                HStack(alignment: .top, spacing: 12) {
                    smallBox("今年目标") { GoalWidgetContent(model: model, period: .year) }
                    smallBox("空态") { WidgetEmptyStateContent(title: "今日总结") }
                }
                mediumBox("月度概览") {
                    MonthCalendarWidgetContent(model: model)
                }
                mediumBox("目标总览") {
                    GoalOverviewWidgetContent(model: model)
                }
                mediumBox("横渡海峡", contentPadding: 0) {
                    StraitCrossingWidgetContent(model: model, basemap: currentBasemap(for: model))
                }
            }
            .padding(16)
        }
        .defaultScrollAnchor(DebugLaunch.widgetGalleryScrollsToBottom ? .bottom : nil)
        .background(Theme.background)
        .task(id: "\(variant.rawValue)-\(workouts.count)-\(goals.weeklyMeters)-\(goals.monthlyMeters)-\(goals.yearlyMeters)") {
            if variant == .live {
                WidgetSync.refresh(workouts: workouts, goals: goalsList.first)
            }
            guard let strait = WidgetRenderModel(snapshot: snapshot, now: now).straitState?.strait else { return }
            _ = await WidgetSync.ensureBasemapIfNeeded(for: strait)
            loadedBasemapID = strait.id
            basemap = WidgetSnapshotStore.basemapImage(for: strait.id)
        }
    }

    private func currentBasemap(for model: WidgetRenderModel) -> UIImage? {
        guard let strait = model.straitState?.strait, loadedBasemapID == strait.id else { return nil }
        return basemap
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("小组件")
                .font(.title3.weight(.bold))
            Spacer()
            Text("\(variant.rawValue) · \(SwimFormat.fullDate(now))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func smallBox<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        widgetBox(title: title, width: 170, height: 170, content: content)
    }

    private func mediumBox<Content: View>(_ title: String, contentPadding: CGFloat = 16, @ViewBuilder content: () -> Content) -> some View {
        widgetBox(title: title, width: 364, height: 170, contentPadding: contentPadding, content: content)
    }

    private func widgetBox<Content: View>(title: String, width: CGFloat, height: CGFloat, contentPadding: CGFloat = 16, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            content()
                .padding(contentPadding)
                .frame(width: width, height: height)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .background(Theme.background, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(Theme.hairline, lineWidth: 0.5)
                }
        }
    }

    private static func fixedDate(year: Int, month: Int, day: Int, hour: Int) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        return GoalCalculator.makeCalendar().date(from: components) ?? Date()
    }
}
#endif
