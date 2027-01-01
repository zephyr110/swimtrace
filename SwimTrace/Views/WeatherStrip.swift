import SwiftUI

/// 一次训练的天气（地图卡底部天气条用）：气温 / 湿度 / 空气质量，取不到的位 nil
struct WorkoutWeather {
    var temperatureCelsius: Double?
    var humidityPercent: Int?
    var airQualityIndex: Int?

    init(temperatureCelsius: Double?, humidityPercent: Int?, airQualityIndex: Int?) {
        self.temperatureCelsius = temperatureCelsius
        self.humidityPercent = humidityPercent
        self.airQualityIndex = airQualityIndex
    }

    init(workout: SwimWorkout) {
        self.init(
            temperatureCelsius: workout.airTemperatureCelsius,
            humidityPercent: workout.humidityPercent,
            airQualityIndex: workout.airQualityIndex
        )
    }

    var isEmpty: Bool {
        temperatureCelsius == nil && humidityPercent == nil && airQualityIndex == nil
    }
}

/// 地图卡底部的天气条：内分隔线 + 气温 / 湿度 / 空气质量三列；全缺时不占位
struct WeatherStrip: View {
    let weather: WorkoutWeather

    var body: some View {
        if !weather.isEmpty {
            VStack(spacing: 12) {
                Hairline()
                HStack(alignment: .top, spacing: 0) {
                    if let temperature = weather.temperatureCelsius {
                        cell(
                            icon: "thermometer.medium",
                            tint: Theme.metricTime,
                            title: "气温",
                            value: "\(SwimFormat.temperatureValue(temperature))°C"
                        )
                    }
                    if let humidity = weather.humidityPercent {
                        cell(icon: "humidity.fill", tint: Theme.metricDistance, title: "湿度", value: "\(humidity)%")
                    }
                    if let aqi = weather.airQualityIndex {
                        let rating = AirQualityRating(aqi: aqi)
                        cell(icon: "aqi.medium", tint: rating.color, title: "空气质量", value: "\(aqi) \(rating.title)")
                    }
                }
            }
        }
    }

    private func cell(icon: String, tint: Color, title: String, value: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
