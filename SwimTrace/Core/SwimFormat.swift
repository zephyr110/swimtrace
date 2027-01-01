import Foundation

/// 中文日期与运动数据的统一格式化（不随系统语言漂移）。
enum SwimFormat {
    private static var calendar: Calendar { Calendar.autoupdatingCurrent }

    /// "12月29日"
    static func monthDay(_ date: Date) -> String {
        let c = calendar.dateComponents([.month, .day], from: date)
        return "\(c.month ?? 1)月\(c.day ?? 1)日"
    }

    /// "12/29"
    static func shortMonthDay(_ date: Date) -> String {
        let c = calendar.dateComponents([.month, .day], from: date)
        return "\(c.month ?? 1)/\(c.day ?? 1)"
    }

    /// "2026年12月"
    static func yearMonth(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month], from: date)
        return "\(c.year ?? 0)年\(c.month ?? 1)月"
    }

    /// "2026年12月29日"
    static func fullDate(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 0)年\(c.month ?? 1)月\(c.day ?? 1)日"
    }

    /// "周二"
    static func weekday(_ date: Date) -> String {
        let names = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        let w = calendar.component(.weekday, from: date)
        return names[max(0, min(6, w - 1))]
    }

    /// 时刻 "07:10"（固定 24 小时制，不随系统设置漂移）
    static func timeOfDay(_ date: Date) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    /// 训练时段 "14:00–14:33"
    static func timeRange(from start: Date, durationSeconds: Double) -> String {
        "\(timeOfDay(start))–\(timeOfDay(start.addingTimeInterval(durationSeconds)))"
    }

    /// 分段与均值的差值："-1.2" / "+0.8" / "±0.0"，单位秒
    static func splitDelta(_ delta: Double) -> String {
        if abs(delta) < 0.05 { return "±0.0" }
        return String(format: "%+.1f", delta)
    }

    /// 配速 "1:52"（秒 → 分:秒，四舍五入到秒）
    static func pace(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// 用时 "28:05"
    static func duration(_ seconds: Double) -> String {
        pace(seconds)
    }

    /// 累计用时：满 1 小时 "1:23:05"，否则 "23:05"
    static func durationLong(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%d:%02d", m, s)
    }

    /// 成绩（百分之一秒）：<1 分钟 "32.50"；<1 小时 "1:32.50"；否则 "1:05:32.50"
    static func raceTime(_ seconds: Double) -> String {
        let cs = Int((seconds * 100).rounded())
        let h = cs / 360000
        let m = (cs % 360000) / 6000
        let s = (cs % 6000) / 100
        let frac = cs % 100
        if h > 0 {
            return String(format: "%d:%02d:%02d.%02d", h, m, s, frac)
        } else if m > 0 {
            return String(format: "%d:%02d.%02d", m, s, frac)
        } else {
            return String(format: "%d.%02d", s, frac)
        }
    }

    /// 温度数值：整度 "26"，否则保留一位小数 "26.5"（°C 作单位排小号字）
    static func temperatureValue(_ celsius: Double) -> String {
        let rounded = (celsius * 10).rounded() / 10
        if rounded == rounded.rounded() {
            return "\(Int(rounded))"
        }
        return String(format: "%.1f", rounded)
    }

    /// 里程 "12,400"
    static func meters(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        formatter.usesGroupingSeparator = true
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}
