import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Query private var goalsList: [SwimGoals]
    @AppStorage("lastHealthImportSummary") private var lastImportSummary: String = ""

    @State private var weeklyText = ""
    @State private var monthlyText = ""
    @State private var yearlyText = ""
    @State private var loaded = false

    @State private var isImporting = false
    @State private var alertMessage = ""
    @State private var showAlert = false

    private let importer = HealthKitImporter()

    var body: some View {
        NavigationStack {
            Form {
                goalSection
                healthSection
                icloudSection
                aboutSection
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        saveGoals()
                        dismiss()
                    }
                    .font(.headline)
                }
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                if let goals = goalsList.first {
                    weeklyText = Self.text(from: goals.weeklyMeters)
                    monthlyText = Self.text(from: goals.monthlyMeters)
                    yearlyText = Self.text(from: goals.yearlyMeters)
                }
            }
            .alert("提示", isPresented: $showAlert) {
                Button("好", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
        }
    }

    // MARK: - 里程目标

    private var goalSection: some View {
        Section {
            Group {
                goalRow(label: "周目标", text: $weeklyText)
                goalRow(label: "月目标", text: $monthlyText)
                goalRow(label: "年目标", text: $yearlyText)
            }
            .listRowBackground(Theme.card)
        } header: {
            Text("里程目标")
        } footer: {
            Text("留空表示不设该目标。周从周一开始计算。")
        }
    }

    private func goalRow(label: String, text: Binding<String>) -> some View {
        HStack {
            Text(label)
            Spacer()
            TextField("未设定", text: text)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 90)
                .monospacedDigit()
            Text("米")
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Apple 健康

    private var healthSection: some View {
        Section {
            Group {
                Button {
                    runHealthImport()
                } label: {
                    HStack {
                        Label("从 Apple 健康导入", systemImage: "heart.text.square.fill")
                            .foregroundStyle(Theme.accent)
                        Spacer()
                        if isImporting {
                            ProgressView()
                        }
                    }
                }
                .disabled(isImporting)
                if !lastImportSummary.isEmpty {
                    Text(lastImportSummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .listRowBackground(Theme.card)
        } header: {
            Text("Apple 健康")
        } footer: {
            Text("读取 Apple 健康中的游泳训练（距离、用时与分段），已导入过的训练会自动跳过。")
        }
    }

    private func runHealthImport() {
        isImporting = true
        Task { @MainActor in
            defer { isImporting = false }
            do {
                let result = try await importer.importWorkouts(into: context)
                lastImportSummary = "\(SwimFormat.monthDay(Date()))导入：新增 \(result.imported) 条，跳过 \(result.skippedExisting) 条"
                alertMessage = result.message
            } catch let error as HealthImportError {
                alertMessage = error.errorDescription ?? "导入失败"
            } catch {
                alertMessage = "导入失败：\(error.localizedDescription)"
            }
            showAlert = true
        }
    }

    // MARK: - iCloud

    private var icloudSection: some View {
        Section("iCloud") {
            HStack {
                Text("iCloud 同步")
                Spacer()
                Text(Persistence.isCloudKitActive ? "已启用" : "未启用 · 仅本机存储")
                    .foregroundStyle(.secondary)
            }
            .listRowBackground(Theme.card)
        }
    }

    // MARK: - 关于

    private var aboutSection: some View {
        Section("关于") {
            Group {
                HStack {
                    Text("版本")
                    Spacer()
                    Text("1.0")
                        .foregroundStyle(.secondary)
                }
                Text("泳迹用来记录每一次游泳：日历回顾、里程目标、配速曲线与个人最速。数据保存在本机，并通过 iCloud 在你的设备间同步。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .listRowBackground(Theme.card)
        }
    }

    // MARK: - 逻辑

    private func saveGoals() {
        let goals = goalsList.first ?? {
            let new = SwimGoals()
            context.insert(new)
            return new
        }()
        goals.weeklyMeters = Int(weeklyText) ?? 0
        goals.monthlyMeters = Int(monthlyText) ?? 0
        goals.yearlyMeters = Int(yearlyText) ?? 0
        goals.updatedAt = Date()
        try? context.save()
    }

    private static func text(from value: Int) -> String {
        value > 0 ? "\(value)" : ""
    }
}
