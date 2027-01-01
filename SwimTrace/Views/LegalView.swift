import SwiftUI

/// 使用条款 / 隐私政策（纯本地文本，设置页“关于”进入）
enum LegalDocument: String, Hashable, Identifiable {
    case terms
    case privacy

    var id: String { rawValue }

    var title: String {
        switch self {
        case .terms: "使用条款"
        case .privacy: "隐私政策"
        }
    }

    /// 条款更新日期
    static let updatedText = "2027年1月1日"

    var sections: [Section] {
        switch self {
        case .terms: Self.termsSections
        case .privacy: Self.privacySections
        }
    }

    struct Section: Identifiable {
        var heading: String
        var paragraphs: [String]

        var id: String { heading }
    }

    private static let termsSections: [Section] = [
        Section(heading: "关于泳迹", paragraphs: [
            "泳迹是一款帮助你记录游泳训练的个人工具。使用本 App 即表示你同意本条款。"
        ]),
        Section(heading: "数据与结果仅供参考", paragraphs: [
            "训练记录来自你的手动录入、Apple 健康导入或 GPS 轨迹，GPS 距离受信号与环境影响可能存在误差。",
            "配速、个人最速、横渡海峡换算以及天气数据（来自 Open-Meteo）均为估算或参考信息，不作为训练、医疗或安全依据。"
        ]),
        Section(heading: "游泳安全", paragraphs: [
            "游泳与公开水域活动存在风险，请遵守场馆规定与当地法律法规，量力而行。",
            "记录公开水域训练时请留意周围环境，不要边游泳边操作手机。"
        ]),
        Section(heading: "使用规范", paragraphs: [
            "请勿利用本 App 从事违反法律法规或侵害他人权益的行为。"
        ]),
        Section(heading: "免责", paragraphs: [
            "本 App 按“现状”提供。在法律允许的范围内，我们不对因使用或无法使用本 App 造成的间接损失承担责任，请自行定期备份重要数据。"
        ]),
        Section(heading: "条款变更", paragraphs: [
            "本条款可能随功能更新而调整，更新后将在 App 内公布；继续使用即视为接受更新后的条款。"
        ])
    ]

    private static let privacySections: [Section] = [
        Section(heading: "我们收集什么", paragraphs: [
            "泳迹不设账号，不收集、不上传、不出售你的个人信息；App 内没有广告或第三方统计 SDK。",
            "你的训练数据只保存在自己的设备和你自己的 iCloud 中。"
        ]),
        Section(heading: "训练数据", paragraphs: [
            "日期、距离、用时、泳姿、分段、备注、游泳馆位置以及划水次数、心率、动态千卡、水温等指标保存在设备本机。",
            "开启 iCloud 后，数据经 Apple CloudKit 同步至你的私人 iCloud 数据库，开发者无法读取。"
        ]),
        Section(heading: "Apple 健康", paragraphs: [
            "仅在你点击“从 Apple 健康导入”并授权后，读取游泳训练记录（体能训练、游泳距离、划水次数、心率、动态千卡、水温）。",
            "只读不写，不会用于广告，也不会提供给任何第三方。"
        ]),
        Section(heading: "位置", paragraphs: [
            "仅在你使用“公开水域记录”或为泳池训练选择游泳馆时申请定位权限：前者用于绘制 GPS 轨迹与计算距离（包括锁屏后台记录），轨迹保存在本机或你的 iCloud；后者只用于按当前位置查找或反查游泳馆，场馆位置随训练记录保存在本机或你的 iCloud。",
            "保存公开水域记录后，App 会把轨迹中位点的经纬度与时间发送给第三方天气服务 Open-Meteo（api.open-meteo.com、marine-api.open-meteo.com），用于获取当时当地气温与海表温度；该请求不包含任何身份信息。"
        ]),
        Section(heading: "你的选择", paragraphs: [
            "你可以随时在系统“设置”中撤销健康、定位与 iCloud 权限。",
            "删除 App 会移除本机数据；iCloud 中的数据可在 iCloud 设置中管理。"
        ]),
        Section(heading: "联系我们", paragraphs: [
            "如对本政策有疑问，请通过 App Store 产品页上的开发者联系方式与我们联系。"
        ])
    ]
}

struct LegalDocumentView: View {
    let document: LegalDocument

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(document.title)
                        .font(.title2.weight(.bold))
                    Text("更新日期：\(LegalDocument.updatedText)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 4)

                ForEach(document.sections) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(section.heading)
                            .font(.title3.weight(.bold))
                        ForEach(section.paragraphs, id: \.self) { paragraph in
                            Text(paragraph)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .navigationTitle(document.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
