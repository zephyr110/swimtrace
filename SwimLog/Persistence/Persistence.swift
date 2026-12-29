import Foundation
import SwiftData

enum Persistence {
    /// 是否成功以 CloudKit 模式打开（模拟器未登录 iCloud / 无开发者配置时为 false）
    private(set) static var isCloudKitActive = false

    static let schema = Schema([SwimWorkout.self, SwimGoals.self])

    static func makeContainer() -> ModelContainer {
        do {
            let config = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
            let container = try ModelContainer(for: schema, configurations: config)
            isCloudKitActive = true
            return container
        } catch {
            // CloudKit 不可用（未登录 iCloud、entitlement 未配置）时回落本机存储
            do {
                let config = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
                let container = try ModelContainer(for: schema, configurations: config)
                isCloudKitActive = false
                return container
            } catch {
                fatalError("无法创建数据容器: \(error)")
            }
        }
    }

    static func makeInMemoryContainer() -> ModelContainer {
        do {
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            return try ModelContainer(for: schema, configurations: config)
        } catch {
            fatalError("无法创建内存数据容器: \(error)")
        }
    }
}
