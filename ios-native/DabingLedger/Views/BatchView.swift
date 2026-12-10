import SwiftUI

/// 账单截图认出的多笔交易：勾选、修改，每笔单独存一条。
struct BatchView: View {
    @Environment(Store.self) private var store
    /// 上一页手动填过的汇率：1 单位原币 = 多少记账货币
    var manualRates: [String: Double]
    var close: () -> Void
    var done: () -> Void

    private struct Row: Identifiable {
        let id = UUID()
        var entry: BillParser.Entry
        var checked: Bool
        var duplicate = false
    }

    @State private var rows: [Row]
    /// 手动改过的汇率，同样按「币种-日期」
    @State private var typed: [String: String] = [:]
    /// 按「币种-日期」查到的汇率
    @State private var fetched: [String: Double] = [:]
    /// 牌价实际的日期
    @State private var quotedDay: [String: String] = [:]
    @State private var showAllDays = false
    @State private var loading = true
    @State private var editing: Row?
    @State private var prepared = false

    init(entries: [BillParser.Entry], manualRates: [String: Double], close: @escaping () -> Void, done: @escaping () -> Void) {
        // 收款默认不记。
        _rows = State(initialValue: entries.map { Row(entry: $0, checked: !$0.isIncome) })
        self.manualRates = manualRates
        self.close = close
        self.done = done
    }

    /// 需要换算的「币种 + 交易日」，新的在前。
    private var days: [BillParser.Entry] {
        var seen: Set<String> = []
        return rows.map(\.entry)
            .filter { $0.source.currency != store.currency }
            .sorted { $0.date > $1.date }
            .filter { seen.insert(rateKey($0)).inserted }
    }
    private var chosen: [Row] { rows.filter(\.checked) }
    private var ready: Bool { !chosen.isEmpty && chosen.allSatisfy { rate($0.entry) != nil } }

    private func rateKey(_ e: BillParser.Entry) -> String { "\(e.source.currency)-\(Fmt.day(e.date))" }

    private func rate(_ e: BillParser.Entry) -> Double? {
        let code = e.source.currency
        if code == store.currency { return 1 }
        if let text = typed[rateKey(e)], !text.isEmpty {
            return Double(text.replacingOccurrences(of: ",", with: ".")).flatMap { $0 > 0 ? $0 : nil }
        }
        return fetched[rateKey(e)]
    }

    private func original(_ e: BillParser.Entry) -> String {
        "\(Money.name(e.source.currency)) \(e.amount.formatted(.number.precision(.fractionLength(0...2))))"
    }

    var body: some View {
        let theme = store.theme
        ScrollView {
            VStack(spacing: 14) {
                Text("认出 \(rows.count) 笔。收款默认不勾；点一笔可以修改。")
                    .font(.subheadline).foregroundStyle(theme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !days.isEmpty { rateCard }
                if !loading && chosen.contains(where: { rate($0.entry) == nil }) {
                    Text("拿不到汇率，请手动填写").font(.subheadline).foregroundStyle(theme.warning)
                }
                Card {
                    ForEach(rows) { row in
                        line(row)
                        if row.id != rows.last?.id { Divider() }
                    }
                }
            }
            .padding(16)
        }
        .keyboardDone()
        .safeAreaInset(edge: .bottom) {
            Button("记下 \(chosen.count) 笔", action: save)
                .buttonStyle(BigButtonStyle(theme: theme, filled: true))
                .disabled(!ready)
                .opacity(ready ? 1 : 0.4)
                .padding(16)
                .background(theme.background)
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("确认账单")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("关闭", systemImage: "xmark", action: close) } }
        .sheet(item: $editing) { row in
            BatchEditor(entry: row.entry) { next in
                guard let i = rows.firstIndex(where: { $0.id == row.id }) else { return }
                rows[i].entry = next
                Task { await fetchRates() }
            }
        }
        .task {
            if !prepared {
                prepared = true
                for e in days {
                    if let value = manualRates[e.source.currency] { typed[rateKey(e)] = String(value) }
                }
                for i in rows.indices where isRecorded(rows[i].entry) {
                    rows[i].duplicate = true
                    rows[i].checked = false
                }
            }
            await fetchRates()
        }
    }

    private var rateCard: some View {
        let theme = store.theme
        let all = days
        return Card {
            Text("汇率 · 按交易日（换成\(Money.name(store.currency))）").font(.subheadline.bold())
            ForEach(showAllDays ? all : Array(all.prefix(3)), id: \.date) { e in
                let key = rateKey(e)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("\(Fmt.monthDay(e.date)) · 1 \(Money.name(e.source.currency)) =")
                        Spacer()
                        TextField(loading ? "查询中" : "请填写", text: Binding(
                            get: { typed[key] ?? fetched[key].map { String(format: "%.6g", $0) } ?? "" },
                            set: { typed[key] = $0 }))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .fieldBox(theme)
                            .frame(width: 120)
                    }
                    .font(.subheadline)
                    if typed[key] == nil, let day = quotedDay[key], day != Fmt.day(e.date) {
                        Text("当天没有牌价，用的是 \(day.suffix(5).replacingOccurrences(of: "-", with: "/")) 的汇率")
                            .font(.caption).foregroundStyle(theme.warning)
                    }
                }
            }
            if all.count > 3 {
                Button(showAllDays ? "收起" : "显示全部 \(all.count) 天") { showAllDays.toggle() }
                    .font(.subheadline)
            }
        }
    }

    private func line(_ row: Row) -> some View {
        let theme = store.theme
        let e = row.entry
        return HStack(spacing: 10) {
            Button {
                if let i = rows.firstIndex(where: { $0.id == row.id }) { rows[i].checked.toggle() }
            } label: {
                Image(systemName: row.checked ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(row.checked ? theme.accent : theme.secondary)
                    .frame(width: 34, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(row.checked ? "不记这笔" : "记这笔")
            Button { editing = row } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(e.name).font(.system(size: 14, weight: .bold)).lineLimit(1)
                        Text(verbatim: "\(Fmt.full(e.date)) · \(catName(e.isIncome ? "收入" : e.category))")
                            .font(.caption).foregroundStyle(theme.secondary)
                        if row.duplicate { Tag(text: "可能已记过") }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        if let r = rate(e) {
                            Amount(value: Money.minor(e.amount * r, store.currency), color: e.isIncome ? theme.income : nil)
                        }
                        if e.source.currency != store.currency {
                            Text(original(e)).font(.caption).foregroundStyle(theme.secondary)
                            Text(rate(e).map { "汇率 \($0.formatted(.number.precision(.significantDigits(1...5))))" }
                                 ?? (loading ? "查汇率中…" : "没有汇率"))
                                .font(.caption2).foregroundStyle(theme.secondary)
                        }
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    /// 账本里同一天有同样原币金额的记录；淘宝订单和支付时间可能差几天。
    private func isRecorded(_ e: BillParser.Entry) -> Bool {
        let code = e.source.currency
        func near(_ date: Date, _ name: String) -> Bool {
            if Calendar.current.isDate(date, inSameDayAs: e.date) { return true }
            return ["淘宝", "天猫"].contains(where: name.contains) && abs(date.timeIntervalSince(e.date)) < 3 * 86400
        }
        func same(_ value: Double) -> Bool { abs(value - e.amount) < 0.005 }
        if e.isIncome {
            return store.incomes.contains { i in
                guard near(i.date, i.note) else { return false }
                if let o = i.orig, o.code == code { return same(o.amount) }
                return code == store.currency && same(Money.major(i.amount, code))
            }
        }
        return store.receipts.contains { r in
            guard near(r.date, r.store) else { return false }
            if let fx = r.fx, fx.code == code { return same(r.origTotal ?? r.items.reduce(0) { $0 + ($1.origPrice ?? 0) }) }
            return code == store.currency && same(Money.major(r.total, code))
        }
    }

    private func fetchRates() async {
        loading = true
        for row in rows {
            let e = row.entry
            let key = rateKey(e)
            if e.source.currency == store.currency || fetched[key] != nil { continue }
            let quote = await Rates.fetchDated(from: e.source.currency, to: store.currency, date: e.date)
            fetched[key] = quote?.rate
            quotedDay[key] = quote?.day
        }
        loading = false
    }

    private func save() {
        for row in chosen {
            let e = row.entry
            guard let rate = rate(e) else { continue }
            let value = Money.minor(e.amount * rate, store.currency)
            let converted = e.source.currency != store.currency
            if e.isIncome {
                var income = IncomeData(amount: value)
                income.date = e.date
                income.category = "其他"
                income.note = e.name
                income.account = e.source.paymentMethod
                if converted { income.orig = OrigAmount(code: e.source.currency, rate: rate, amount: e.amount) }
                store.save(income)
            } else {
                var item = ReceiptItem(originalName: e.name, translatedName: e.name, category: e.category, price: value)
                var receipt = ReceiptData()
                receipt.date = e.date
                receipt.paymentMethod = e.source.paymentMethod
                receipt.printedTotal = value
                if converted {
                    item.origPrice = e.amount
                    receipt.origTotal = e.amount
                    receipt.fx = Fx(code: e.source.currency, rate: rate)
                }
                receipt.items = [item]
                // 这里只有商家名，不进单品价格追踪。
                store.save(receipt, confirmed: true, store: e.name, trackPrices: false)
            }
        }
        done()
    }
}

private struct BatchEditor: View {
    @Environment(Store.self) private var store
    @State private var entry: BillParser.Entry
    @State private var amount: String
    var save: (BillParser.Entry) -> Void

    init(entry: BillParser.Entry, save: @escaping (BillParser.Entry) -> Void) {
        _entry = State(initialValue: entry)
        _amount = State(initialValue: Money.plain(entry.amount))
        self.save = save
    }

    private var value: Double? { Double(amount.replacingOccurrences(of: ",", with: ".")).flatMap { $0 > 0 ? $0 : nil } }

    var body: some View {
        EditorSheet(title: "修改这笔", disabled: value == nil) {
            var next = entry
            next.amount = value ?? entry.amount
            save(next)
        } content: {
            Labeled("商家") { TextField("商家", text: $entry.name).fieldBox(store.theme) }
            Labeled("金额（\(Money.name(entry.source.currency))）") {
                TextField("金额", text: $amount).keyboardType(.decimalPad).fieldBox(store.theme)
            }
            DatePicker("时间", selection: $entry.date)
            if !entry.isIncome {
                Labeled("分类") { CategoryChips(selected: entry.category) { entry.category = $0 } }
            }
        }
    }
}
