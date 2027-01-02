import SwiftUI

/// 泳姿徽标：泳姿英文名排成双行字标（窄体特粗斜体 + 压紧行距），下方刻奥运项目距离 "50M"
struct StrokeWordmarkView: View {
    let glyph: BadgeGlyph
    /// 奥运项目距离（米）
    let distance: Int
    /// 徽章边长：字号与行距按它等比缩放
    let size: CGFloat

    var body: some View {
        let lines = glyph.wordmarkLines
        let fontSize = size * 0.20 * glyph.wordmarkScale
        VStack(spacing: size * 0.03) {
            VStack(spacing: -fontSize * 0.50) {
                text(lines.top, fontSize: fontSize)
                text(lines.bottom, fontSize: fontSize)
            }
            Text("\(distance)M")
                .font(.custom("AvenirNextCondensed-HeavyItalic", fixedSize: size * 0.155))
                .kerning(size * 0.008)
                .fixedSize()
        }
        .frame(width: size, height: size)
    }

    private func text(_ word: String, fontSize: CGFloat) -> some View {
        Text(word)
            .font(.custom("AvenirNextCondensed-HeavyItalic", fixedSize: fontSize))
            .kerning(fontSize * 0.03)
            .fixedSize()
    }
}

extension BadgeGlyph {
    /// 泳姿英文名的双行拆法（词根 / 词尾），宽度按 Avenir Next Condensed Heavy Italic 的实测字宽适配各自轮廓
    var wordmarkLines: (top: String, bottom: String) {
        switch self {
        case .freestyle: ("FREE", "STYLE")
        case .breaststroke: ("BREAST", "STROKE")
        case .backstroke: ("BACK", "STROKE")
        case .butterfly: ("BUTTER", "FLY")
        }
    }

    /// 长词（BREAST STROKE / BUTTER）按需微缩，避免行尾压到三角盾收窄的内沿
    var wordmarkScale: CGFloat {
        switch self {
        case .freestyle, .backstroke: 1.0
        case .breaststroke: 0.95
        case .butterfly: 0.88
        }
    }
}
