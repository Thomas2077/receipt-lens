import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(Store.self) private var store
    @Binding var path: [Route]
    @State private var budget = ""
    @State private var apiKey = ""
    @State private var hasKey = Claude.configured
    @State private var busy = false
    @State private var message: String?
    @State private var newCurrency: String?
    @State private var askExport = false
    @State private var shareURL: URL?
    @State private var importing = false
    @State private var backup: BackupFile?
    @State private var askReplace: BackupFile?
    @State private var askClear = false

    var body: some View {
        @Bindable var store = store
        Form {
            Section("界面风格") {
                Picker("风格", selection: $store.cyber) {
                    Text("普通").tag(false)
                    Text("赛博").tag(true)
                }
                .pickerStyle(.segmented)
            }
            Section("记账货币\(busy ? "（正在处理…）" : "")") {
                Picker("货币", selection: Binding(get: { store.currency }, set: { newCurrency = $0 })) {
                    ForEach(Money.all, id: \.code) { Text($0.name).tag($0.code) }
                }
                .disabled(busy)
            }
            Section("每月预算（\(Money.name(store.currency))）") {
                TextField("预算", text: $budget)
                    .keyboardType(.decimalPad)
                    .onChange(of: budget) {
                        let value = Money.parse(budget)
                        if value > 0 { store.monthlyBudget = value }
                    }
            }
            Section {
                SecureField(hasKey ? "已保存（输入新的可替换）" : "sk-ant-…", text: $apiKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("保存 Key") {
                    Keychain.save(apiKey)
                    apiKey = ""
                    hasKey = Claude.configured
                }
                .disabled(apiKey.isEmpty)
                if hasKey {
                    Button("删除 Key", role: .destructive) {
                        Keychain.save("")
                        hasKey = false
                    }
                }
            } header: {
                Text("Claude API Key")
            } footer: {
                Text("只保存在这台手机的钥匙串里，用于识别小票和跟大饼对话。")
            }
            Section("备份（\(store.receipts.count) 张小票、\(store.incomes.count) 笔收入）") {
                Button("导出备份", systemImage: "square.and.arrow.up") { askExport = true }
                if let shareURL { ShareLink("分享 \(shareURL.lastPathComponent)", item: shareURL) }
                Button("从备份恢复", systemImage: "square.and.arrow.down") { importing = true }
            }
            Section("重复小票") {
                Button("检查全部重复", systemImage: "square.on.square") { path.append(.duplicates) }
            }
            Section("危险操作") {
                Button("清空所有数据", systemImage: "trash", role: .destructive) { askClear = true }
            }
        }
        .keyboardDone()
        .themed(store.theme)
        .navigationTitle("设置")
        .onAppear { budget = Money.input(store.monthlyBudget) }
        .alert("改用\(Money.name(newCurrency ?? ""))记账？", isPresented: presented($newCurrency), presenting: newCurrency) { code in
            Button("取消", role: .cancel) {}
            Button("换算") { change(to: code) }
        } message: { _ in Text("历史记录按消费当天的汇率换算，预算按今天的汇率换算。原金额会保留，可以随时换回来。") }
        .confirmationDialog("导出备份", isPresented: $askExport, titleVisibility: .visible) {
            Button("包含图片") { export(images: true) }
            Button("只导出数据") { export(images: false) }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { read($0) }
        .alert("从备份恢复？", isPresented: presented($backup), presenting: backup) { file in
            Button("合并") { restore(file, replace: false) }
            Button("覆盖现有数据", role: .destructive) { askReplace = file }
            Button("取消", role: .cancel) {}
        } message: { file in
            Text("小票 \(file.receipts.count) 张，收入 \(file.incomes?.count ?? 0) 笔。\n「合并」只加入新记录；「覆盖」会换掉手机上的 \(store.receipts.count) 张小票和 \(store.incomes.count) 笔收入。")
        }
        .alert("确定覆盖？", isPresented: presented($askReplace), presenting: askReplace) { file in
            Button("取消", role: .cancel) {}
            Button("覆盖", role: .destructive) { restore(file, replace: true) }
        } message: { _ in Text("手机上现有的数据会被备份里的替换，不能恢复。") }
        .alert("清空所有数据？", isPresented: $askClear) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) {
                store.clearAll()
                budget = Money.input(store.monthlyBudget)
            }
        } message: { Text("小票、收入和图片都会删除，不能恢复。建议先导出备份。") }
        .alert("提示", isPresented: presented($message)) {
            Button("好") {}
        } message: { Text(message ?? "") }
    }

    private func presented<T>(_ value: Binding<T?>) -> Binding<Bool> {
        Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
    }

    private func change(to code: String) {
        busy = true
        Task {
            do {
                try await store.changeCurrency(to: code)
                budget = Money.input(store.monthlyBudget)
            } catch {
                message = error.localizedDescription
            }
            busy = false
        }
    }

    private func export(images: Bool) {
        do { shareURL = try store.exportBackup(includeImages: images) }
        catch { message = "导出失败：\(error.localizedDescription)" }
    }

    private func read(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            backup = try BackupFile.parse(Data(contentsOf: url))
        } catch {
            message = error.localizedDescription
        }
    }

    private func restore(_ file: BackupFile, replace: Bool) {
        do {
            let added = try store.importBackup(file, replace: replace)
            budget = Money.input(store.monthlyBudget)
            let groups = Duplicates.groups(store.receipts, ignored: store.ignored).count
            message = "\(replace ? "已恢复" : "新加入") \(added.receipts) 张小票、\(added.incomes) 笔收入。"
                + (groups > 0 ? "\n发现 \(groups) 组可能重复的小票，可以在「检查全部重复」里处理。" : "")
        } catch {
            message = error.localizedDescription
        }
    }
}
