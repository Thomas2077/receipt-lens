import Charts
import SwiftUI

/// 饼图四周的分类名和占比，用细线连到对应扇区。扇区从 12 点方向顺时针排。
private struct PieLabels: View {
    @Environment(Store.self) private var store
    var rows: [GroupRow]
    var radius: CGFloat

    private struct Mark: Identifiable {
        var id: String
        var share: Double
        var angle: Double
        var right: Bool
        var y: CGFloat
    }

    /// y 是相对圆心的位置；同一侧的标签至少隔开一个标签高。
    private var marks: [Mark] {
        let total = Double(rows.reduce(0) { $0 + $1.value })
        guard total > 0 else { return [] }
        var sum = 0.0
        let all = rows.map { row -> Mark in
            let angle = (sum + Double(row.value) / 2) / total * 2 * .pi - .pi / 2
            sum += Double(row.value)
            return Mark(id: row.group, share: Double(row.value) / total, angle: angle,
                        right: cos(angle) >= 0, y: CGFloat(sin(angle)) * (radius + 14))
        }
        return [true, false].flatMap { side -> [Mark] in
            var list = all.filter { $0.right == side }.sorted { $0.y < $1.y }
            let gap: CGFloat = 30
            for i in list.indices.dropFirst() { list[i].y = max(list[i].y, list[i - 1].y + gap) }
            // 往下挤出界了再从底部往回推。
            var limit = radius + 28
            for i in list.indices.reversed() {
                list[i].y = min(list[i].y, limit)
                limit = list[i].y - gap
            }
            return list
        }
    }

    var body: some View {
        let theme = store.theme
        GeometryReader { geo in
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            ForEach(marks) { m in
                let side: CGFloat = m.right ? 1 : -1
                let start = CGPoint(x: center.x + CGFloat(cos(m.angle)) * (radius - 4), y: center.y + CGFloat(sin(m.angle)) * (radius - 4))
                let elbow = CGPoint(x: center.x + CGFloat(cos(m.angle)) * (radius + 12), y: center.y + m.y)
                let end = CGPoint(x: center.x + side * (radius + 18), y: center.y + m.y)
                Path { p in
                    p.move(to: start)
                    p.addLine(to: elbow)
                    p.addLine(to: end)
                }
                .stroke(theme.color(m.id), lineWidth: 1)
                VStack(alignment: m.right ? .leading : .trailing, spacing: 0) {
                    Text(verbatim: catName(m.id))
                    Text(m.share < 0.01 ? "<1%" : "\(Int((m.share * 100).rounded()))%").foregroundStyle(theme.secondary)
                }
                .font(.caption2)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: max(0, geo.size.width / 2 - radius - 22), alignment: m.right ? .leading : .trailing)
                .position(x: end.x + side * (geo.size.width / 2 - radius - 18) / 2, y: end.y)
            }
        }
        .allowsHitTesting(false)
    }
}

/// 月度分类饼图、年度趋势、年度汇总。
struct StatsView: View {
    @Environment(Store.self) private var store
    @State var month: Date
    @Binding var path: [Route]
    /// 从底栏进来时自己画大标题（那里没有导航栏）；从首页点进来时用导航栏。
    var isTab = false
    @State private var tab = 0
    @State private var year = Date().yearNumber
    @State private var group: String?
    @State private var picked: Set<String>?
    @State private var angle: Double?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if isTab { Text("统计").font(.title.bold()).frame(maxWidth: .infinity, alignment: .leading) }
                PillPicker(options: ["月度分类", "年度趋势", "年度汇总"], selection: $tab)
                if tab == 0 {
                    monthly
                } else {
                    MonthStepper(label: T("\(String(year))年")) { year = min(Date().yearNumber, year + $0) }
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
        let prevTitle = samePeriod ? T("上月同期") : T("上月")
        let thisTitle = T("本月")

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
            // 本月按已经过的天数算，过去的月份按整月算。
            if total > 0 {
                let days = Calendar.current.range(of: .day, in: .month, for: month)?.count ?? 30
                let daily = total / max(1, samePeriod ? Date().dayNumber : days)
                Divider()
                HStack {
                    Text("日均 \(Money.format(daily))")
                    Spacer()
                    if samePeriod { Text("预计本月 \(Money.format(daily * days))") }
                }
                .font(.caption).foregroundStyle(store.theme.secondary)
            }
        }
        SectionTitle("日历")
        CalendarGrid(month: month, path: $path)
        SavingsCard(month: month)
        FlowCard(month: month, rows: rows) { group = $0 }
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
                    Text(active.map { "\(catName($0.group)) · \(Int(($0.share * 100).rounded()))%" } ?? T("总支出")).font(.caption)
                    Amount(value: active?.value ?? total, size: 22)
                }
            }
            .frame(width: 170, height: 170)
            .frame(maxWidth: .infinity, minHeight: 250)
            .overlay { PieLabels(rows: rows.filter { $0.value > 0 }, radius: 85) }
        }
        if !rows.isEmpty {
            Card {
                Text("分类对比：本月和\(prevTitle)").font(.caption)
                Chart {
                    ForEach(rows) { row in
                        BarMark(x: .value("分类", catName(row.group)), y: .value("金额", Money.major(row.prev)))
                            .foregroundStyle(by: .value("月份", prevTitle))
                            .position(by: .value("月份", prevTitle))
                        BarMark(x: .value("分类", catName(row.group)),y: .value("金额", Money.major(row.value)))
                            .foregroundStyle(by: .value("月份", thisTitle))
                            .position(by: .value("月份", thisTitle))
                    }
                }
                .chartForegroundStyleScale([prevTitle: store.theme.secondary.opacity(0.4), thisTitle: store.theme.accent])
                .frame(height: 180)
            }
        }
        rowList(rows, previous: prevTitle) { group = group == $0 ? nil : $0 }
        if let group {
            let items = current.flatMap { r in r.items.filter { groupOf($0.category) == group }.map { (r, $0) } }
                .sorted { $0.1.price > $1.1.price }
            SectionTitle("\(catName(group))明细（\(items.count) 件）")
            Card {
                ForEach(items, id: \.1.id) { r, item in
                    Button { path.append(.receipt(r.id)) } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(item.shownName + (item.quantity > 1 ? " ×\(item.quantity)" : "")).lineLimit(1)
                                Text("\(catName(item.category)) · \(r.store) · \(Fmt.monthDay(r.date))").font(.caption).foregroundStyle(store.theme.secondary)
                            }
                            Spacer()
                            Amount(value: item.price, size: 14)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        let shops = Stats.storeVisits(current.filter { !$0.store.isEmpty })
            .sorted { ($0.visits, $0.total) > ($1.visits, $1.total) }
            .prefix(5)
        if !shops.isEmpty {
            SectionTitle("常去店铺")
            Card {
                ForEach(shops, id: \.store) { shop in
                    HStack {
                        Text(verbatim: shop.store).lineLimit(1)
                        Text("\(shop.visits) 次").font(.caption).foregroundStyle(store.theme.secondary)
                        Spacer()
                        Amount(value: shop.total, size: 14)
                    }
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
        Chips(options: allGroups, selected: shown.contains, tap: { g in
            var next = shown
            if next.remove(g) == nil { next.insert(g) }
            picked = next
        }, icons: { $0 })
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
            Text("\(String(year))年总支出").font(.caption)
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
            Text(percent(rate)).font(.caption.bold()).foregroundStyle((rate * 100).rounded() == 0 ? store.theme.secondary : rate > 0 ? store.theme.warning : store.theme.income)
        }
    }

    private func reportRow(_ title: LocalizedStringKey, _ now: Int, _ before: Int, upIsBad: Bool) -> some View {
        GridRow {
            Text(title).font(.subheadline)
            Amount(value: now, size: 15)
            Amount(value: before, size: 13, color: store.theme.secondary)
            // 上月是 0 或负数时百分比没有意义。
            if before > 0 {
                let rate = Double(now - before) / Double(before)
                Text(percent(rate)).font(.caption.bold())
                    .foregroundStyle((rate * 100).rounded() == 0 ? store.theme.secondary : (rate > 0) == upIsBad ? store.theme.warning : store.theme.income)
            } else {
                Text("—").font(.caption).foregroundStyle(store.theme.secondary)
            }
        }
    }

    @ViewBuilder private func rowList(_ rows: [GroupRow], previous: String = T("上一年"), tap: @escaping (String) -> Void) -> some View {
        if rows.isEmpty {
            Text("还没有支出").foregroundStyle(store.theme.secondary)
        } else {
            Card {
                ForEach(rows) { row in
                    Button { tap(row.group) } label: {
                        HStack {
                            Circle().fill(store.theme.color(row.group)).frame(width: 10, height: 10)
                            Text(verbatim: catName(row.group))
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
