import SwiftUI

/// 首页铅笔打开的「每月预算」。
struct BudgetEditor: View {
    @Environment(Store.self) private var store
    @State private var text = ""

    var body: some View {
        EditorSheet(title: "每月预算",
                    disabled: Money.parse(text) <= 0,
                    confirm: { store.monthlyBudget = Money.parse(text) }) {
            Labeled("每月预算（\(Money.name(store.currency))）") {
                TextField("预算", text: $text).keyboardType(.decimalPad).fieldBox(store.theme)
            }
        }
        .onAppear { text = Money.input(store.monthlyBudget) }
        // 内容很少，只占半屏，输入框和按钮落在拇指够得到的地方。
        .presentationDetents([.medium])
    }
}

/// 设置页的「分类预算」：给每个大类设一个月预算，首页超了会变红。
struct CategoryBudgetSection: View {
    @Environment(Store.self) private var store

    var body: some View {
        Labeled("分类预算（\(Money.name(store.currency))，留空表示不限）") {
            VStack(spacing: 8) {
                ForEach(allGroups, id: \.self) { group in
                    CategoryBudgetRow(group: group)
                }
                Text("设了预算的分类，首页会显示还剩多少；超了会变红。")
                    .font(.caption).foregroundStyle(store.theme.secondary)
            }
        }
    }
}

private struct CategoryBudgetRow: View {
    @Environment(Store.self) private var store
    let group: String
    @State private var text = ""

    var body: some View {
        HStack(spacing: 10) {
            SpriteIcon(category: group, size: 24)
            Text(verbatim: catName(group)).font(.system(size: 15))
            Spacer()
            TextField("不限", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 120)
                .fieldBox(store.theme)
        }
        .onAppear {
            if let value = store.categoryBudgets[group], value > 0 { text = Money.input(value) }
        }
        .onChange(of: text) {
            let value = Money.parse(text)
            if value > 0 { store.categoryBudgets[group] = value } else { store.categoryBudgets[group] = nil }
        }
    }
}
