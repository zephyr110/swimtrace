import SwiftUI

/// 空气质量分级（US AQI，与国内播报的六级口径一致）：优 / 良 / 轻度污染 / 中度污染 / 重度污染 / 严重污染
enum AirQualityRating: CaseIterable {
    case excellent
    case good
    case lightPollution
    case moderatePollution
    case heavyPollution
    case severePollution

    init(aqi: Int) {
        switch aqi {
        case ...50: self = .excellent
        case 51...100: self = .good
        case 101...150: self = .lightPollution
        case 151...200: self = .moderatePollution
        case 201...300: self = .heavyPollution
        default: self = .severePollution
        }
    }

    var title: String {
        switch self {
        case .excellent: "优"
        case .good: "良"
        case .lightPollution: "轻度污染"
        case .moderatePollution: "中度污染"
        case .heavyPollution: "重度污染"
        case .severePollution: "严重污染"
        }
    }

    /// 国标六级配色：绿 / 黄 / 橙 / 红 / 紫 / 褐红（复用指标色，只有褐红是新的）
    var color: Color {
        switch self {
        case .excellent: Theme.exerciseGreen
        case .good: Theme.metricTime
        case .lightPollution: Color(red: 1.0, green: 0.584, blue: 0.243)
        case .moderatePollution: Theme.metricHeartRate
        case .heavyPollution: Color(red: 0.749, green: 0.514, blue: 1.0)
        case .severePollution: Color(red: 0.6, green: 0.24, blue: 0.24)
        }
    }
}
