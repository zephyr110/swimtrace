import Foundation
import UIKit
import WidgetKit

/// App 侧把目标与训练写入 App Group 快照并刷新小组件时间线
enum WidgetSync {
    /// 数据变化时调用：快照内容没变就不写不重载；今年横渡海峡的底图缺了就在后台补渲染
    static func refresh(workouts: [SwimWorkout], goals: SwimGoals?) {
        let now = Date()
        let widgetGoals = WidgetGoals(
            weeklyMeters: goals?.weeklyMeters ?? 0,
            monthlyMeters: goals?.monthlyMeters ?? 0,
            yearlyMeters: goals?.yearlyMeters ?? 0
        )
        let snapshot = WidgetSnapshotBuilder.build(workouts: workouts.map(\.snapshot), goals: widgetGoals, now: now)
        if snapshot != WidgetSnapshotStore.load() {
            WidgetSnapshotStore.save(snapshot)
            WidgetCenter.shared.reloadAllTimelines()
        }
        let model = WidgetRenderModel(snapshot: snapshot, now: now)
        guard let strait = model.straitState?.strait, !hasBasemap(for: strait) else { return }
        Task.detached(priority: .utility) {
            if await ensureBasemapIfNeeded(for: strait) {
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
    }

    /// 底图缓存不存在就渲染一张（拉 Esri 无标注瓦片 + 擦标注）；返回是否新写了文件
    @discardableResult
    nonisolated static func ensureBasemapIfNeeded(for strait: Strait) async -> Bool {
        if hasBasemap(for: strait) { return false }
        let image = await StraitBasemapSnapshot.render(
            region: WidgetStraitStrip.region(for: strait.route),
            size: WidgetStraitStrip.canvasSize,
            pointScale: 3
        )
        guard let image, let data = image.pngData() else { return false }
        WidgetSnapshotStore.saveBasemap(data, for: strait.id)
        return true
    }

    private nonisolated static func hasBasemap(for strait: Strait) -> Bool {
        guard let url = WidgetSnapshotStore.basemapURL(for: strait.id) else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }
}
