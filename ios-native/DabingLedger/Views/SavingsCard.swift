import Charts
import SwiftUI

/// 爪印从中间散开，大饼夸一句。
private struct Celebration: View {
    @Environment(Store.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var burst = false

    var body: some View {
        let theme = store.theme
        HStack(spacing: 8) {
            CatAvatar(size: 32)
                .scaleEffect(burst || reduceMotion ? 1 : 0.3)
            Text("储蓄率提高啦，大饼为你开心！").font(.subheadline.bold()).foregroundStyle(theme.accent)
        }
        .frame(maxWidth: .infinity, minHeight: 40)
        .overlay {
            if !reduceMotion {
                ZStack {
                    ForEach(0..<10, id: \.self) { i in
                        let angle = Double(i) / 10 * 2 * .pi
                        Paw(size: 14, color: i.isMultiple(of: 2) ? theme.accent : theme.warning)
                            .rotationEffect(.degrees(Double(i) * 36 + 90))
                            .offset(x: burst ? cos(angle) * 140 : 0, y: burst ? sin(angle) * 90 : 0)
                            .opacity(burst ? 0 : 1)
                    }
                }
                .allowsHitTesting(false)
            }
        }
        .task {
            // 等页面转场完再放。
            try? await Task.sleep(for: .seconds(0.4))
            withAnimation(.easeOut(duration: 1.4)) { burst = true }
        }
    }
}

/// 储蓄率 =（收入 − 支出）÷ 收入。当月记了收入按记录算，没记的用设置的月收入。
struct SavingsCard: View {
    @Environment(Store.self) private var store
    var month: Date
    @State private var editing = false
    @State private var text = ""

    private struct Point: Identifiable {
        var month: Date
        var income: Int
        var spent: Int
        var recorded: Bool
        var id: Date { month }
        /// 没有收入，或这个月什么都没记，就没有储蓄率。
        var rate: Double? {
            income > 0 && (recorded || spent > 0) ? Double(income - spent) / Double(income) : nil
        }
    }

    private func point(_ m: Date) -> Point {
        let logged = Stats.incomes(store.incomes, in: m).reduce(0) { $0 + $1.amount }
        let spent = Stats.receipts(store.receipts, in: m).reduce(0) { $0 + $1.total }
        return Point(month: m, income: logged > 0 ? logged : store.monthlyIncome, spent: spent, recorded: logged > 0)
    }

    private func label(_ rate: Double) -> String { String(format: "%.1f%%", rate * 100) }

    var body: some View {
        let theme = store.theme
        let points = (-5...0).map { point(month.addingMonths($0)) }
        let now = points[5]
        Card {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("储蓄率").font(.headline)
                    Text("结余 ÷ 收入").font(.caption).foregroundStyle(theme.secondary)
                }
                Spacer()
                Button("设置月收入 ›") {
                    text = store.monthlyIncome > 0 ? Money.input(store.monthlyIncome) : ""
                    editing = true
                }
                .font(.subheadline)
            }
            if let rate = now.rate {
                gauge(rate, previous: points[4].rate, overspent: now.spent - now.income)
                // 月份过完了才庆祝，月中的储蓄率还会往下掉。
                if !month.sameMonth(Date()), rate > 0, let before = points[4].rate, rate > before {
                    Celebration().id(month)
                }
                HStack(alignment: .top) {
                    figure("收入", now.income, note: now.recorded ? "按记录的收入" : "按设置的月收入")
                    figure("支出", now.spent)
                    figure("结余", now.income - now.spent)
                }
                Divider()
                trend(points)
            } else {
                Text(now.income > 0 ? "这个月还没有记录" : "设置月收入或记一笔收入后查看")
                    .font(.subheadline).foregroundStyle(theme.secondary)
                    .frame(maxWidth: .infinity, minHeight: 80)
            }
        }
        .alert("每月收入", isPresented: $editing) {
            TextField("金额", text: $text).keyboardType(.decimalPad)
            Button("取消", role: .cancel) {}
            Button("保存") { store.monthlyIncome = max(0, Money.parse(text)) }
        } message: {
            Text("当月记了收入就按记录算；没记的月份用这个数。留空表示不设置。")
        }
    }

    /// 270° 圆弧；超支时圆弧为空。
    private func gauge(_ rate: Double, previous: Double?, overspent: Int) -> some View {
        let theme = store.theme
        let style = StrokeStyle(lineWidth: 10, lineCap: .round)
        return ZStack {
            Circle().trim(from: 0, to: 0.75).stroke(theme.divider, style: style).rotationEffect(.degrees(135))
            if rate > 0 {
                Circle().trim(from: 0, to: 0.75 * min(rate, 1)).stroke(theme.accent, style: style).rotationEffect(.degrees(135))
            }
            VStack(spacing: 4) {
                if rate < 0 {
                    // 超支时百分比会大得没法理解，直接说多花了多少。
                    Text("支出超过收入").font(.subheadline).foregroundStyle(theme.secondary)
                    Amount(value: overspent, size: 26)
                } else {
                    Text(label(rate)).font(theme.number(34)).lineLimit(1).minimumScaleFactor(0.5)
                }
                if rate >= 0, let previous, previous >= 0 {
                    let change = (rate - previous) * 100
                    Text("比上月 \(String(format: "%+.1f", change)) 个百分点")
                        .font(.caption)
                        .foregroundStyle(change < 0 ? theme.warning : theme.income)
                }
            }
            .padding(.horizontal, 12)
        }
        .frame(width: 180, height: 180)
        .frame(maxWidth: .infinity)
    }

    private func figure(_ title: LocalizedStringKey, _ value: Int, note: LocalizedStringKey? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(store.theme.secondary)
            Amount(value: value, size: 15)
            if let note { Text(note).font(.caption2).foregroundStyle(store.theme.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func trend(_ points: [Point]) -> some View {
        let theme = store.theme
        // 严重超支的月份图上最低画到 -100%，免得把其他月份压平。
        let floor = points.compactMap(\.rate).map { max($0, -1) }.min() ?? 0
        return VStack(spacing: 6) {
            Chart(points) { p in
                if let rate = p.rate.map({ max($0, -1) }) {
                    AreaMark(x: .value("月", Fmt.month(p.month)), yStart: .value("底", floor - 0.15), yEnd: .value("储蓄率", rate))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(LinearGradient(colors: [theme.accent.opacity(0.22), theme.accent.opacity(0)], startPoint: .top, endPoint: .bottom))
                    LineMark(x: .value("月", Fmt.month(p.month)), y: .value("储蓄率", rate))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(theme.accent)
                    PointMark(x: .value("月", Fmt.month(p.month)), y: .value("储蓄率", rate))
                        .foregroundStyle(theme.accent)
                }
            }
            .chartXScale(domain: points.map { Fmt.month($0.month) })
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .chartYScale(domain: (floor - 0.15)...1.1)
            .frame(height: 90)
            // 和图上的点一一对齐：每个月占一等份。
            HStack(spacing: 0) {
                ForEach(points) { p in
                    VStack(spacing: 2) {
                        Text(p.rate.map { $0 < 0 ? "超支" : "\(Int(($0 * 100).rounded()))%" } ?? "—")
                        Text(Fmt.month(p.month)).foregroundStyle(theme.secondary)
                    }
                    .font(.caption2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }
}
