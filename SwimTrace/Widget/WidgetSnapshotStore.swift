import Foundation
import UIKit

/// App 与小组件共用的 App Group 存储：JSON 快照放 UserDefaults，横渡条底图按海峡 id 存 PNG
enum WidgetSnapshotStore {
    static let appGroup = "group.com.zephyr.swimtrace"
    static let snapshotKey = "widgetSnapshot.v1"
    private static let basemapPrefix = "strait-"

    static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    static func load() -> WidgetSnapshot? {
        guard let data = defaults?.data(forKey: snapshotKey) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    static func save(_ snapshot: WidgetSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults?.set(data, forKey: snapshotKey)
    }

    /// 没拿到 App Group 容器时返回 nil（未授权 / 非模拟器未配好），调用方按无底图处理
    private static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
    }

    static func basemapURL(for straitID: String) -> URL? {
        containerURL?.appendingPathComponent("\(basemapPrefix)\(straitID).png")
    }

    static func basemapImage(for straitID: String) -> UIImage? {
        guard let url = basemapURL(for: straitID), let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    /// 写入当前海峡的底图，顺手清掉其他海峡的旧文件
    static func saveBasemap(_ data: Data, for straitID: String) {
        guard let dir = containerURL else { return }
        let targetName = "\(basemapPrefix)\(straitID).png"
        let fm = FileManager.default
        if let files = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
            for file in files where file.lastPathComponent.hasPrefix(basemapPrefix) && file.lastPathComponent != targetName {
                try? fm.removeItem(at: file)
            }
        }
        try? data.write(to: dir.appendingPathComponent(targetName), options: .atomic)
    }
}
