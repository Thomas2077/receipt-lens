import SwiftUI

struct HomeView: View {
    @Environment(Store.self) private var store
    @Binding var path: [Route]
    var showAll: () -> Void
    @State private var month = Date().startOfMonth
    @State private var editing: IncomeData?

    private var months: [Date] {
        var set = Set((0..<12).map { Date().addingMonths(-$0) })
        store.receipts.forEach { set.insert($0.date.startOfMonth) }
        store.incomes.forEach { set.insert($0.date.startOfMonth) }
        return set.sorted(by: >)
    }

    var body: some View {
        let theme = store.theme
        let list = Stats.receipts(store.receipts, in: month)
        let total = list.reduce(0) { $0 + $1.total }
        let incomes = Stats.incomes(store.incomes, in: month)
        let earned = incomes.reduce(0) { $0 + $1.amount }
        let remaining = store.monthlyBudget - total
        let groups = Stats.groupTotals(list).filter { $0.value > 0 }.sorted { $0.value > $1.value }
        let isCurrent = month.sameMonth(Date())

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    CatAvatar(size: 44)
                    VStack(alignment: .leading) {
                        Text("大饼记账").font(store.cyber ? Theme.pixel(24) : .title3.weight(.black))
                        Menu {
                            ForEach(months, id: \.self) { m in Button(Fmt.yearMonth(m)) { month = m } }
                        } label: {
                            Label("\(Fmt.yearMonth(month))\(isCurrent ? " · 本月" : "")", systemImage: "chevron.down")
                                .font(.caption).foregroundStyle(theme.secondary)
                        }
                    }
                    Spacer()
                    Button("设置", systemImage: "gearshape") { path.append(.settings) }
                        .labelStyle(.iconOnly)
                        .frame(width: 40, height: 40)
                        .foregroundStyle(store.cyber ? store.theme.accent : store.theme.text)
                        .background(store.theme.card, in: .circle)
                        .overlay(Circle().stroke(store.theme.divider))
                }

                Card {
                    Text("\(isCurrent ? "本月收支" : "\(Fmt.yearMonth(month))收支") · 支出").font(.caption).foregroundStyle(theme.secondary)
                    HStack {
                        Amount(value: total, size: 38)
                        if let rate = Stats.changeRate(store.receipts, month: month) {
                            Text("比上月 \(percent(rate))").font(.caption.bold())
                                .foregroundStyle(rate > 0 ? theme.warning : theme.income)
                        }
                    }
                    HStack {
                        stat("收入", earned, theme.income)
                        stat("结余（收入 − 支出）", earned - total, earned < total ? theme.warning : theme.text)
                    }
                    PawBar(fraction: Double(total) / Double(max(1, store.monthlyBudget)),
                           color: remaining < 0 ? theme.warning : theme.accent, height: 10, gradient: remaining >= 0)
                        .padding(.vertical, 6)
                    HStack {
                        Text("预算")
                        Amount(value: store.monthlyBudget, size: 12)
                        Spacer()
                        Text(remaining >= 0 ? "还剩" : "超支")
                            .foregroundStyle(remaining >= 0 ? theme.text : theme.warning)
                        Amount(value: abs(remaining), size: 12, color: remaining >= 0 ? theme.text : theme.warning)
                    }
                    .font(.caption)
                    Divider().overlay(theme.divider).padding(.vertical, 2)
                    AccountsCard()
                }
                .overlay(alignment: .top) { PeekHead().offset(y: -74) }
                .padding(.top, 54)

                header("分类", "统计图表") { path.append(.stats(month)) }
                if groups.isEmpty {
                    empty("这个月还没有记录")
                } else {
                    Card {
                        ForEach(groups, id: \.key) { group, value in
                            let limit = store.categoryBudgets[group] ?? 0
                            let over = limit > 0 && value > limit
                            VStack(alignment: .trailing, spacing: 2) {
                                HStack {
                                    SpriteIcon(category: group, size: 22)
                                    Text(group).font(.system(size: 14)).frame(width: 64, alignment: .leading)
                                    // 有预算的按预算算进度，没有的按最大的一类比。
                                    PawBar(fraction: limit > 0 ? min(1, Double(value) / Double(limit)) : Double(value) / Double(max(1, groups[0].value)),
                                           color: over ? theme.warning : theme.color(group))
                                    Amount(value: value, size: 14).frame(width: 90, alignment: .trailing)
                                }
                                if limit > 0 {
                                    Text(over ? "超了 \(Money.format(value - limit))（预算 \(Money.format(limit))）" : "预算 \(Money.format(limit))，还剩 \(Money.format(limit - value))")
                                        .font(.system(size: 11))
                                        .foregroundStyle(over ? theme.warning : theme.secondary)
                                }
                            }
                        }
                    }
                }

                header("收入", "+ 记一笔") {
                    // 看别的月份时默认记在那个月 1 号。
                    editing = IncomeData(amount: 0, date: isCurrent ? Date() : month.addingTimeInterval(43200))
                }
                if incomes.isEmpty { empty("这个月还没有记收入") }
                ForEach(incomes) { income in
                    Button { editing = income } label: {
                        Card {
                            HStack(spacing: 14) {
                                Image(systemName: "arrow.down.left")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(theme.income)
                                    .frame(width: 36, height: 36)
                                    .background(theme.income.opacity(0.1), in: .rect(cornerRadius: 10))
                                VStack(alignment: .leading) {
                                    Text(income.category).font(.system(size: 15, weight: .semibold))
                                    Text("\(Fmt.monthDay(income.date)) \(income.note)").font(.caption).foregroundStyle(theme.secondary)
                                }
                                Spacer()
                                HStack(spacing: 2) {
                                    Text("+").font(theme.number(16)).foregroundStyle(theme.income)
                                    Amount(value: income.amount, size: 16, color: theme.income)
                                }
                                .fixedSize()
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }

                header("最近小票", "全部", showAll)
                if list.isEmpty {
                    if let latest = store.receipts.first?.date.startOfMonth {
                        Card {
                            Text("\(Fmt.yearMonth(month))还没有小票。小票按上面印的购物日期记账，最近一张是 \(Fmt.yearMonth(latest)) 的。")
                                .font(.system(size: 14))
                            Button("查看 \(Fmt.yearMonth(latest))") { month = latest }
                        }
                    } else {
                        empty("点下方猫爪按钮，拍第一张小票")
                    }
                }
                ForEach(list.prefix(5)) { r in
                    Button { path.append(.receipt(r.id)) } label: { Card { ReceiptRow(receipt: r) } }.buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .sheet(item: $editing) { IncomeEditor(income: $0) }
    }

    private func stat(_ title: String, _ value: Int, _ color: Color) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.caption).foregroundStyle(store.theme.secondary)
            Amount(value: value, size: 17, color: color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    private func header(_ title: String, _ link: String, _ action: @escaping () -> Void) -> some View {
        HStack(spacing: 6) {
            SectionTitle(title)
            Button(link, action: action).font(.subheadline)
        }
    }
    private func empty(_ text: String) -> some View {
        Text(text).font(.subheadline).foregroundStyle(store.theme.secondary)
    }
}

struct IncomeEditor: View {
    @Environment(Store.self) private var store
    @State var income: IncomeData
    @State private var amount = ""

    private var exists: Bool { store.incomes.contains { $0.id == income.id } }

    var body: some View {
        let theme = store.theme
        EditorSheet(title: exists ? "修改收入" : "记一笔收入",
                    disabled: Money.parse(amount) <= 0,
                    delete: exists ? { store.deleteIncome(income.id) } : nil,
                    confirm: {
                        var next = income
                        let value = Money.parse(amount)
                        // 改了金额，原币金额就作废。
                        if value != next.amount { next.orig = nil }
                        next.amount = value
                        store.save(next)
                    }) {
            Labeled("金额（\(Money.name(Money.home))）") {
                TextField("0", text: $amount).keyboardType(.decimalPad).fieldBox(theme)
            }
            DatePicker("日期", selection: $income.date, displayedComponents: .date)
            Labeled("类别") { Chips(options: incomeCategories, selected: { $0 == income.category }) { income.category = $0 } }
            Labeled("收进哪个账户（可以不选）") {
                Chips(options: paymentMethods, selected: { $0 == income.account }) { income.account = income.account == $0 ? nil : $0 }
            }
            Labeled("备注（可以不填）") { TextField("例如 12月工资", text: $income.note).fieldBox(theme) }
        }
        .onAppear { amount = income.amount > 0 ? Money.input(income.amount) : "" }
    }
}
