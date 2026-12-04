import Charts
import SwiftUI

/// 月度分类饼图、年度趋势、年度汇总。
struct StatsView: View {
    @Environment(Store.self) private var store
    @State var month: Date
    @Binding var path: [Route]
    @State private var tab = 0
    @State private var year = Date().yearNumber
    @State private var group: String?
    @State private var picked: Set<String>?
    @State private var angle: Double?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                PillPicker(options: ["月度分类", "年度趋势", "年度汇总"], selection: $tab)
                if tab == 0 {
                    monthly
                } else {
                    MonthStepper(label: "\(year)年") { year = min(Date().yearNumber, year + $0) }
                    if tab == 1 { trend } else { yearly }
                }
            }
            .padding(20)
        }
        .background(store.theme.background.ignoresSafeArea())
        .navigationTitle("统计")
        .onAppear { year = month.yearNumber }
    }

    private func inYear(_ y: Int) -> [ReceiptData] { store.receipts.filter { $0.date.yearNumber == y } }

    @ViewBuilder private var monthly: some View {
        let samePeriod = month.sameMonth(Date())
        let current = Stats.receipts(store.receipts, in: month)
        let previous = Stats.receipts(store.receipts, in: month.addingMonths(-1), upTo: samePeriod ? Date().dayNumber : nil)
        let rows = Stats.compare(current, previous)
        let total = rows.reduce(0) { $0 + $1.value }
        let prevTotal = rows.reduce(0) { $0 + $1.prev }
        let active = rows.first { $0.group == group }
        let income = Stats.incomes(store.incomes, in: month).reduce(0) { $0 + $1.amount }
        let prevIncome = Stats.incomes(store.incomes, in: month.addingMonths(-1))
            .filter { !samePeriod || $0.date.dayNumber <= Date().dayNumber }
            .reduce(0) { $0 + $1.amount }
        let prevTitle = samePeriod ? "上月同期" : "上月"

        MonthStepper(label: Fmt.yearMonth(month)) {
            month = month.addingMonths($0)
            group = nil
        }
        Card {
            Grid(alignment: .trailing, horizontalSpacing: 12, verticalSpacing: 10) {
                GridRow {
                    Text("月度报表").font(.headline).gridColumnAlignment(.leading)
                    Text("本月")
                    Text(prevTitle)
                    Text("变化")
                }
                .font(.caption)
                reportRow("支出", total, prevTotal, upIsBad: true)
                reportRow("收入", income, prevIncome, upIsBad: false)
                reportRow("结余", income - total, prevIncome - prevTotal, upIsBad: false)
            }
            .frame(maxWidth: .infinity)
        }
        Card {
            Chart(rows.filter { $0.value > 0 }) { row in
                SectorMark(angle: .value("金额", row.value), innerRadius: .ratio(0.64), angularInset: 1.5)
                    .foregroundStyle(store.theme.color(row.group))
                    .opacity(group == nil || group == row.group ? 1 : 0.35)
            }
            .chartAngleSelection(value: $angle)
            .onChange(of: angle) {
                guard let angle else { return }
                var sum = 0.0
                for row in rows where row.value > 0 {
                    sum += Double(row.value)
                    if angle <= sum {
                        group = row.group
                        break
                    }
                }
            }
            .chartBackground { _ in
                VStack {
                    Text(active.map { "\($0.group) · \(Int(($0.share * 100).rounded()))%" } ?? "总支出").font(.caption)
                    Amount(value: active?.value ?? total, size: 22)
                }
            }
            .frame(height: 220)
        }
        if !rows.isEmpty {
            Card {
                Text("分类对比：本月和\(prevTitle)").font(.caption)
                Chart {
                    ForEach(rows) { row in
                        BarMark(x: .value("分类", row.group), y: .value("金额", Money.major(row.prev)))
                            .foregroundStyle(by: .value("月份", prevTitle))
                            .position(by: .value("月份", prevTitle))
                        BarMark(x: .value("分类", row.group), y: .value("金额", Money.major(row.value)))
                            .foregroundStyle(by: .value("月份", "本月"))
                            .position(by: .value("月份", "本月"))
                    }
                }
                .chartForegroundStyleScale([prevTitle: store.theme.secondary.opacity(0.4), "本月": store.theme.accent])
                .frame(height: 180)
            }
        }
        rowList(rows, previous: prevTitle) { group = group == $0 ? nil : $0 }
        if let group {
            let items = current.flatMap { r in r.items.filter { groupOf($0.category) == group }.map { (r, $0) } }
            SectionTitle("\(group)明细（\(items.count) 件）")
            Card {
                ForEach(items, id: \.1.id) { r, item in
                    Button { path.append(.receipt(r.id)) } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(item.translatedName + (item.quantity > 1 ? " ×\(item.quantity)" : "")).lineLimit(1)
                                Text("\(item.category) · \(r.store) · \(Fmt.monthDay(r.date))").font(.caption).foregroundStyle(store.theme.secondary)
                            }
                            Spacer()
                            Amount(value: item.price, size: 14)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder private var trend: some View {
        let list = inYear(year)
        let byMonth = (1...12).map { m in Stats.groupTotals(list.filter { $0.date.monthNumber == m }) }
        let totals = Stats.groupTotals(list)
        // 默认显示花得最多的 3 类。
        let shown = picked ?? Set(totals.sorted { $0.value > $1.value }.prefix(3).map(\.key))
        Chips(options: allGroups, selected: shown.contains) { g in
            var next = shown
            if next.remove(g) == nil { next.insert(g) }
            picked = next
        }
        Card {
            if shown.isEmpty {
                Text("选一个或几个分类看每月走势")
            } else {
                Chart {
                    ForEach(allGroups.filter(shown.contains), id: \.self) { g in
                        ForEach(0..<12, id: \.self) { m in
                            LineMark(x: .value("月", m + 1), y: .value("金额", Money.major(byMonth[m][g] ?? 0)),
                                     series: .value("分类", g))
                                .foregroundStyle(store.theme.color(g))
                        }
                    }
                }
                .chartXScale(domain: 1...12)
                .frame(height: 240)
            }
        }
    }

    @ViewBuilder private var yearly: some View {
        let rows = Stats.compare(inYear(year), inYear(year - 1))
        let total = rows.reduce(0) { $0 + $1.value }
        let prev = rows.reduce(0) { $0 + $1.prev }
        Card {
            Text("\(year)年总支出").font(.caption)
            Amount(value: total, size: 30)
            HStack {
                Text("上一年 \(Money.format(prev))").font(.caption)
                Spacer()
                change(prev > 0 ? Double(total - prev) / Double(prev) : nil)
            }
        }
        rowList(rows) { _ in }
    }

    @ViewBuilder private func change(_ rate: Double?) -> some View {
        if let rate {
            Text(percent(rate)).font(.caption.bold()).foregroundStyle(rate > 0 ? store.theme.warning : store.theme.income)
        }
    }

    private func reportRow(_ title: String, _ now: Int, _ before: Int, upIsBad: Bool) -> some View {
        GridRow {
            Text(title).font(.subheadline)
            Amount(value: now, size: 15)
            Amount(value: before, size: 13, color: store.theme.secondary)
            // 上月是 0 或负数时百分比没有意义。
            if before > 0 {
                let rate = Double(now - before) / Double(before)
                Text(percent(rate)).font(.caption.bold())
                    .foregroundStyle((rate > 0) == upIsBad ? store.theme.warning : store.theme.income)
            } else {
                Text("—").font(.caption).foregroundStyle(store.theme.secondary)
            }
        }
    }

    @ViewBuilder private func rowList(_ rows: [GroupRow], previous: String = "上一年", tap: @escaping (String) -> Void) -> some View {
        if rows.isEmpty {
            Text("还没有支出").foregroundStyle(store.theme.secondary)
        } else {
            Card {
                ForEach(rows) { row in
                    Button { tap(row.group) } label: {
                        HStack {
                            Circle().fill(store.theme.color(row.group)).frame(width: 10, height: 10)
                            Text(row.group)
                            Text("\(Int((row.share * 100).rounded()))%").font(.caption).foregroundStyle(store.theme.secondary)
                            Spacer()
                            VStack(alignment: .trailing) {
                                Amount(value: row.value, size: 14)
                                if row.prev == 0 {
                                    Text("新增").font(.caption)
                                } else {
                                    HStack(spacing: 4) {
                                        Text("\(previous) \(Money.format(row.prev))").font(.caption).foregroundStyle(store.theme.secondary)
                                        change(row.change)
                                    }
                                }
                            }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
