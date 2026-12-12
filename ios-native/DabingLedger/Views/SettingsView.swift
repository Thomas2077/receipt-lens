import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(Store.self) private var store
    @Binding var path: [Route]
    @State private var budget = ""
    @State private var busy = false
    @State private var message: String?
    @State private var newCurrency: String?
    @State private var askExport = false
    @State private var shareURL: URL?
    @State private var csvURL: URL?
    @State private var importing = false
    @State private var backup: BackupFile?
    @State private var askReplace: BackupFile?
    @State private var askClear = false
    /// 抽屉里点了哪一类，这一页就只显示那一类。
    var tab = 0

    static let tabs: [(name: String, icon: String)] = [
        ("外观", "paintpalette"), ("收支", "yensign.circle"), ("账本", "receipt"),
        ("大饼", "sparkles"), ("数据", "externaldrive"),
    ]

    var body: some View {
        let theme = store.theme
        HStack(spacing: 0) {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if tab == 0 {
                Labeled("语言") {
                    Chips(options: AppLanguage.allCases.map { $0 == .system ? T("跟随系统") : $0.label },
                          selected: { $0 == (store.language == .system ? T("跟随系统") : store.language.label) }) { name in
                        store.language = AppLanguage.allCases.first { ($0 == .system ? T("跟随系统") : $0.label) == name } ?? .system
                    }
                }
                Labeled("界面风格") {
                    HStack(alignment: .top, spacing: 12) {
                        themeOption(cyber: false, name: "普通", desc: "奶油色底、咖啡棕，温暖可爱")
                        themeOption(cyber: true, name: "赛博", desc: "深蓝网格、霓虹发光，未来感")
                    }
                }
                }
                if tab == 1 {
                Card { RecurringSection() }
                Card {
                Labeled(busy ? "记账货币（正在处理…）" : "记账货币") {
                    Chips(options: Money.all.map(\.name), selected: { $0 == Money.name(store.currency) }) { name in
                        let code = Money.all.first { $0.name == name }?.code
                        if !busy && code != store.currency { newCurrency = code }
                    }
                }
                Labeled("每月预算（\(Money.name(store.currency))）") {
                    TextField("预算", text: $budget)
                        .keyboardType(.decimalPad)
                        .fieldBox(theme)
                        .onChange(of: budget) {
                            let value = Money.parse(budget)
                            if value > 0 { store.monthlyBudget = value }
                        }
                }
                CategoryBudgetSection()
                }
                }
                if tab == 2 { LedgerSection() }
                if tab == 3 { ModelSettings() }
                if tab == 4 {
                Labeled("备份（共 \(store.allReceipts.count) 张小票、\(store.incomes.count) 笔收入，只保存在这台手机上。删除 App 或换手机前请先导出）") {
                    Button("导出备份", systemImage: "square.and.arrow.up") { askExport = true }
                        .buttonStyle(BigButtonStyle(theme: theme))
                    if let shareURL { ShareLink("分享 \(shareURL.lastPathComponent)", item: shareURL) }
                    Button("从备份恢复", systemImage: "square.and.arrow.down") { importing = true }
                        .buttonStyle(BigButtonStyle(theme: theme))
                    Button("导出 CSV（Excel 能打开）", systemImage: "tablecells") {
                        do { csvURL = try store.exportCSV() } catch { message = T("导出失败：\(error.localizedDescription)") }
                    }
                    .buttonStyle(BigButtonStyle(theme: theme))
                    if let csvURL { ShareLink("分享 \(csvURL.lastPathComponent)", item: csvURL) }
                    Text("每天第一次打开 App 会自动备份一份，保存在「文件」App →「我的 iPhone」→「大饼记账」→「自动备份」，只留最近 7 份。")
                        .font(.caption).foregroundStyle(theme.secondary)
                }
                Labeled("重复小票") {
                    Button("检查全部重复", systemImage: "square.on.square") { path.append(.duplicates) }
                        .buttonStyle(BigButtonStyle(theme: theme))
                }
                Labeled("危险操作") {
                    Button("清空所有数据", systemImage: "trash") { askClear = true }
                        .buttonStyle(BigButtonStyle(theme: theme))
                }
                }
            }
            .padding(16)
        }
        }
        .keyboardDone()
        .themed(store.theme)
        .navigationTitle(LocalizedStringKey(Self.tabs[tab].name))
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
            Text("小票 \(file.receipts.count) 张，收入 \(file.incomes?.count ?? 0) 笔，固定收支 \(file.recurring?.count ?? 0) 条，账户 \(file.accounts?.count ?? 0) 个，分类预算 \(file.categoryBudgets?.count ?? 0) 个。\n「合并」只加入新记录；「覆盖」会换掉手机上的 \(store.allReceipts.count) 张小票和 \(store.incomes.count) 笔收入。")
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

    /// 用那个风格自己的颜色和字体画一张小预览。
    private func themeOption(cyber: Bool, name: String, desc: LocalizedStringKey) -> some View {
        let t = cyber ? Theme.cyber : Theme.normal
        let active = store.cyber == cyber
        let current = store.theme
        let localizedName = T(LocalizedStringResource(String.LocalizationValue(name)))
        return Button { store.cyber = cyber } label: {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        CatAvatar(size: 22, variant: cyber)
                        Text("大饼记账").font(.system(size: 11, weight: .black)).foregroundStyle(t.text)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("本月支出").font(.system(size: 9)).foregroundStyle(t.secondary)
                        Text("¥48,230").font(t.number(17)).foregroundStyle(t.text)
                            .shadow(color: cyber ? Color(hex: 0xFF3DA8) : .clear, radius: 4)
                        Capsule().fill(t.track).frame(height: 4)
                            .overlay(alignment: .leading) { Capsule().fill(t.accent).frame(width: 80, height: 4) }
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(t.card, in: .rect(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(cyber ? t.accent.opacity(0.45) : t.divider))
                    HStack(spacing: 6) {
                        Paw(size: 12, color: t.accent)
                        Capsule().fill(t.color("食品")).frame(height: 3)
                    }
                }
                .padding(8)
                .background(t.background, in: .rect(cornerRadius: 10))
                Label(LocalizedStringKey(name), systemImage: active ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 15, weight: .semibold))
                Text(desc).font(.system(size: 12)).foregroundStyle(current.secondary)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(current.card, in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(active ? current.accent : current.divider, lineWidth: active ? 2 : 1))
            .shadow(color: active && current.dark ? current.accent.opacity(0.7) : .clear, radius: 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(T("\(localizedName)风格"))
        .accessibilityAddTraits(active ? .isSelected : [])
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
        catch { message = T("导出失败：\(error.localizedDescription)") }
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
            message = (replace ? T("已恢复 \(added.receipts) 张小票、\(added.incomes) 笔收入。") : T("新加入 \(added.receipts) 张小票、\(added.incomes) 笔收入。"))
                + "\n" + T("现在有固定收支 \(store.recurring.count) 条、账户 \(store.accounts.count) 个、分类预算 \(store.categoryBudgets.count) 个。")
                + (groups > 0 ? "\n" + T("发现 \(groups) 组可能重复的小票，可以在「检查全部重复」里处理。") : "")
        } catch {
            message = error.localizedDescription
        }
    }
}
