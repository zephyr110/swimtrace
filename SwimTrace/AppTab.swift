import Foundation

enum AppTab: Int, Hashable, CaseIterable {
    case summary = 0
    case history
    case data
    case records
}

/// 添加训练请求：带上表单的默认日期（历史页按所选日期预填）
struct NewWorkoutRequest: Identifiable {
    let id = UUID()
    var date: Date
}

/// 调试启动参数（截图 / 深链验证用）
enum DebugLaunch {
    static var initialTab: AppTab {
        if let value = value(after: "-tab"), let raw = Int(value), let tab = AppTab(rawValue: raw) {
            return tab
        }
        if recordDetailDistance != nil { return .records }
        if opensAchievements || achievementDetailID != nil { return .records }
        if historyDetailWorkoutID != nil { return .history }
        return .summary
    }

    static var showsAddWorkout: Bool {
        ProcessInfo.processInfo.arguments.contains("-showAddWorkout")
    }

    static var opensSettings: Bool {
        ProcessInfo.processInfo.arguments.contains("-openSettings")
    }

    /// 配合 -openSettings：自动推入使用条款 / 隐私政策
    static var legalDocument: LegalDocument? {
        value(after: "-legal").flatMap(LegalDocument.init(rawValue:))
    }

    /// 摘要页横渡卡初始选中的周期（默认今年）
    static var straitPeriod: GoalPeriod? {
        value(after: "-crossingPeriod").flatMap(GoalPeriod.init(rawValue:))
    }

    /// 摘要页耗能评级卡初始选中的周期（默认本周）
    static var energyPeriod: GoalPeriod? {
        value(after: "-energyPeriod").flatMap(GoalPeriod.init(rawValue:))
    }

    static var historyShowsYear: Bool {
        ProcessInfo.processInfo.arguments.contains("-historyYear")
    }

    /// 训练详情自动弹出分享预览（配合 -historyDetail）
    static var showsSharePreview: Bool {
        ProcessInfo.processInfo.arguments.contains("-sharePoster")
    }

    /// 摘要页自动打开公开水域记录页
    static var opensOpenWaterRecorder: Bool {
        ProcessInfo.processInfo.arguments.contains("-openWaterRecord")
    }

    /// 配合 -openWaterRecord：进入记录页后自动开始记录
    static var autoStartsOpenWaterRecording: Bool {
        ProcessInfo.processInfo.arguments.contains("-openWaterStart")
    }

    /// 自动弹出地图大窗（公开水域轨迹 / 横渡海峡卡，按当前页面决定）
    static var opensExpandedMap: Bool {
        ProcessInfo.processInfo.arguments.contains("-openMap")
    }

    static var recordDetailDistance: Int? {
        value(after: "-recordDetail").flatMap(Int.init)
    }

    /// 纪录页自动推入成就徽章页
    static var opensAchievements: Bool {
        ProcessInfo.processInfo.arguments.contains("-achievements")
    }

    /// 配合 -achievements：推入后自动弹出该徽章的详情
    static var achievementDetailID: String? {
        value(after: "-achievementDetail")
    }

    /// 配合 -achievements：滚到该分组标题（如「泳姿」），截屏看列表下半部用
    static var achievementsCategory: String? {
        value(after: "-achievementsCategory")
    }

    /// 配合 -achievements：泳姿分组里初始展开的米数（如 100），截图用
    static var achievementExpandedDistance: Int? {
        value(after: "-achievementExpandedDistance").flatMap(Int.init)
    }

    /// 徽章详情页的初始翻转角（度），截图看背面 / 侧转用
    static var badgeYaw: Double? {
        value(after: "-badgeYaw").flatMap(Double.init)
    }

    static var historyDetailWorkoutID: UUID? {
        value(after: "-historyDetail").flatMap(UUID.init(uuidString:))
    }

    /// 小组件调试图廊（-widgetGallery）
    static var showsWidgetGallery: Bool {
        ProcessInfo.processInfo.arguments.contains("-widgetGallery")
    }

    /// 调试图廊的数据变体：live（默认）/ rich（把时钟拨到 2026-12-31）/ empty / noGoal / zero（有目标没训练）
    static var widgetGalleryVariant: String? {
        value(after: "-widgetGalleryVariant")
    }

    /// 调试图廊初始滚到底部（截屏看最底下的横渡海峡中卡）
    static var widgetGalleryScrollsToBottom: Bool {
        ProcessInfo.processInfo.arguments.contains("-widgetGalleryBottom")
    }

    /// 月度徽章调试图廊（-monthlyGallery）：2026 年 1–12 月全部排出
    static var showsMonthlyGallery: Bool {
        ProcessInfo.processInfo.arguments.contains("-monthlyGallery")
    }

    /// 配合 -monthlyGallery：进入后自动打开该月份的详情大图
    static var monthlyGalleryMonth: Int? {
        value(after: "-monthlyGalleryMonth").flatMap(Int.init)
    }

    /// 奖章调试图廊（-badgeGallery）：全部目录徽章按已获得态排出
    static var showsBadgeGallery: Bool {
        ProcessInfo.processInfo.arguments.contains("-badgeGallery")
    }

    /// 配合 -badgeGallery：只看某分组（按 BadgeCategory.title，如「里程碑」）
    static var badgeGalleryCategory: String? {
        value(after: "-badgeGalleryCategory")
    }

    /// 配合 -badgeGallery：进入后自动打开该徽章 id 的详情
    static var badgeGalleryDetailID: String? {
        value(after: "-badgeGalleryDetail")
    }

    private static func value(after flag: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: flag), index + 1 < args.count else { return nil }
        return args[index + 1]
    }
}
