import SwiftUI

/// 设置页里的「固定支出」：列出规则，点一条修改，末尾可以新加。
struct RecurringSection: View {
    @Environment(Store.self) private var store
    @State private var editing: RecurringRule?

    var body: some View {
        let theme = store.theme
        Labeled("固定收支（到日子自动记账）") {
            VStack(spacing: 8) {
                ForEach(store.recurring) { rule in
                    Button { editing = rule } label: {
                        Card {
                            HStack(spacing: 12) {
                                if rule.isIncome {
                                    Image(systemName: "arrow.down.left").foregroundStyle(theme.income).frame(width: 28)
                                } else {
                                    SpriteIcon(category: rule.category, size: 28)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rule.name).font(.system(size: 15, weight: .semibold))
                                    Text("每月 \(rule.day) 号").font(.caption).foregroundStyle(theme.secondary)
                                }
                                Spacer()
                                Amount(value: rule.amount, size: 15, color: rule.isIncome ? theme.income : theme.text)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                Button("添加固定支出", systemImage: "plus") {
                    editing = RecurringRule()
                }
                .buttonStyle(BigButtonStyle(theme: theme))
                if store.recurring.isEmpty {
                    Text("例如房租、手机话费、订阅，也可以设每月工资。设好后每月到那一天会自动记一笔，几个月没打开 App 也会补上。")
                        .font(.caption).foregroundStyle(theme.secondary)
                }
            }
        }
        .sheet(item: $editing) { RecurringEditor(rule: $0) }
    }
}

struct RecurringEditor: View {
    @Environment(Store.self) private var store
    @State var rule: RecurringRule
    @State private var amount = ""

    private var exists: Bool { store.recurring.contains { $0.id == rule.id } }

    var body: some View {
        let theme = store.theme
        EditorSheet(title: exists ? "修改固定支出" : "添加固定支出",
                    disabled: Money.parse(amount) <= 0 || rule.name.trimmingCharacters(in: .whitespaces).isEmpty,
                    delete: exists ? { store.deleteRecurring(rule.id) } : nil,
                    confirm: {
                        var next = rule
                        next.name = rule.name.trimmingCharacters(in: .whitespaces)
                        next.amount = Money.parse(amount)
                        store.save(next)
                    }) {
            Labeled("类型") {
                Chips(options: ["支出", "收入"], selected: { ($0 == "收入") == rule.isIncome }) { picked in
                    let income = picked == "收入"
                    guard income != rule.isIncome else { return }
                    rule.income = income ? true : nil
                    rule.category = income ? "工资" : "房租"
                    if rule.name.isEmpty || ["房租", "工资"].contains(rule.name) { rule.name = rule.category }
                }
            }
            Labeled("名称") { TextField(rule.isIncome ? "例如 工资" : "例如 房租", text: $rule.name).fieldBox(theme) }
            Labeled("金额（\(Money.name(Money.home))）") {
                TextField("0", text: $amount).keyboardType(.decimalPad).fieldBox(theme)
            }
            Labeled("每月几号") {
                Picker("每月几号", selection: $rule.day) {
                    ForEach(1...28, id: \.self) { Text("每月 \($0) 号").tag($0) }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fieldBox(theme)
            }
            Labeled(rule.isIncome ? "类别" : "分类") {
                if rule.isIncome {
                    Chips(options: incomeCategories, selected: { $0 == rule.category }) { rule.category = $0 }
                } else {
                    CategoryChips(selected: rule.category) { picked in
                        // 名称还是上一个分类的名字（或没填）时，跟着换。
                        if rule.name.isEmpty || rule.name == rule.category { rule.name = picked }
                        rule.category = picked
                    }
                }
            }
            Labeled(rule.isIncome ? "收进哪个账户" : "支付方式") {
                Chips(options: paymentMethods, selected: { $0 == rule.paymentMethod }) { rule.paymentMethod = $0 }
            }
        }
        .onAppear { amount = rule.amount > 0 ? Money.input(rule.amount) : "" }
    }
}
