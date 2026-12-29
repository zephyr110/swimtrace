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
    @State private var path: [LegalDocument] = DebugLaunch.legalDocument.map { [$0] } ?? []

    @State private var isImporting = false
    @State private var alertMessage = ""
    @State private var showAlert = false

    private let importer = HealthKitImporter()

    var body: some View {
        NavigationStack(path: $path) {
            Form {
                goalSection
                healthSection
                icloudSection
                aboutSection
            }
            .navigationDestination(for: LegalDocument.self) { document in
                LegalDocumentView(document: document)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .scrollDismissesKeyboard(.interactively)
            .keyboardDoneToolbar()
            .interactiveDismissDisabled()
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
            .alert("Apple 健康", isPresented: $showAlert) {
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
            Text("周从周一开始计算。")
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
        }
    }

    private func runHealthImport() {
        isImporting = true
        Task { @MainActor in
            defer { isImporting = false }
            do {
                let result = try await importer.importWorkouts(into: context)
                lastImportSummary = "\(SwimFormat.monthDay(Date())) · \(result.message)"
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
                    Text(appVersion)
                        .foregroundStyle(.secondary)
                }
                NavigationLink(value: LegalDocument.terms) {
                    Text("使用条款")
                }
                NavigationLink(value: LegalDocument.privacy) {
                    Text("隐私政策")
                }
            }
            .listRowBackground(Theme.card)
        }
    }

    // MARK: - 逻辑

    /// "1.0 (1)"：版本号 + 构建号，来自 Info.plist
    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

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
