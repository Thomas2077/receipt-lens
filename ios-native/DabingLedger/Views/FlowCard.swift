import SwiftUI

/// 收入在上，像水流一样分到结余和各支出分类；线越粗、圆越大，钱越多。
struct FlowCard: View {
    @Environment(Store.self) private var store
    var month: Date
    var rows: [GroupRow]
    var pick: (String) -> Void

    var body: some View {
        let logged = Stats.incomes(store.incomes, in: month).reduce(0) { $0 + $1.amount }
        let income = logged > 0 ? logged : store.monthlyIncome
        let spent = rows.reduce(0) { $0 + $1.value }
        Card {
            Text("钱去哪了").font(.headline)
            if income > 0 {
                Streams(title: "\(Fmt.month(month))收入", income: income, branches: branches(income: income, spent: spent), pick: pick)
                    .id(month)
                if spent > income {
                    Text("支出超过收入 \(Money.format(spent - income))")
                        .font(.subheadline).foregroundStyle(store.theme.warning)
                }
            } else {
                Text("设置月收入或记一笔收入后查看")
                    .font(.subheadline).foregroundStyle(store.theme.secondary)
                    .frame(maxWidth: .infinity, minHeight: 80)
            }
        }
    }

    /// 结余在最前，然后是花得最多的几类，其余并进「其他」。超支时按总支出算占比。
    private func branches(income: Int, spent: Int) -> [Branch] {
        let total = Double(max(income, spent))
        var result: [Branch] = []
        if income > spent {
            result.append(Branch(name: "结余", value: income - spent, share: Double(income - spent) / total, group: nil))
        }
        let sorted = rows.filter { $0.value > 0 }.sorted { $0.value > $1.value }
        let main = Array(sorted.filter { $0.group != "其他" }.prefix(4))
        result += main.map { Branch(name: $0.group, value: $0.value, share: Double($0.value) / total, group: $0.group) }
        let rest = sorted.filter { row in !main.contains { $0.group == row.group } }
        let value = rest.reduce(0) { $0 + $1.value }
        if value > 0 {
            // 合并了好几类时没有单一的明细可看。
            result.append(Branch(name: "其他", value: value, share: Double(value) / total, group: rest.count == 1 ? rest[0].group : nil))
        }
        return result
    }
}

private struct Branch: Identifiable {
    var name: String
    var value: Int
    var share: Double
    var group: String?
    var id: String { name }
}

private struct Stream: Shape {
    var from: CGPoint
    var to: CGPoint
    func path(in rect: CGRect) -> Path {
        let drop = to.y - from.y
        return Path { p in
            p.move(to: from)
            p.addCurve(to: to,
                       control1: CGPoint(x: from.x, y: from.y + drop * 0.6),
                       control2: CGPoint(x: to.x, y: from.y + drop * 0.3))
        }
    }
}

private struct Streams: View {
    @Environment(Store.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var title: String
    var income: Int
    var branches: [Branch]
    var pick: (String) -> Void
    @State private var grown = false
    @State private var selected: String?

    private func color(_ b: Branch) -> Color {
        b.name == "结余" ? store.theme.income : store.theme.color(b.name)
    }

    private func percentText(_ share: Double) -> String {
        share < 0.01 ? "<1%" : "\(Int((share * 100).rounded()))%"
    }

    var body: some View {
        let theme = store.theme
        let shown = grown || reduceMotion
        VStack(spacing: 6) {
            GeometryReader { geo in
                let step = geo.size.width / CGFloat(max(branches.count, 1))
                let biggest = min(68, max(40, step * 2 - 8))
                // 起点沿收入胶囊底部按占比排开。
                let spread: CGFloat = 70
                let sum = branches.reduce(0) { $0 + $1.share }
                ZStack {
                    ForEach(Array(branches.enumerated()), id: \.element.id) { i, b in
                        let before = branches.prefix(i).reduce(0) { $0 + $1.share }
                        let startX = geo.size.width / 2 - spread / 2 + spread * CGFloat((before + b.share / 2) / max(sum, 0.001))
                        let size = 38 + (biggest - 38) * CGFloat(b.share.squareRoot())
                        let end = CGPoint(x: step * (CGFloat(i) + 0.5), y: i.isMultiple(of: 2) ? 134 : 194)
                        let stream = Stream(from: CGPoint(x: startX, y: 32), to: CGPoint(x: end.x, y: end.y - size / 2 + 4))
                        let width = max(2, CGFloat(b.share) * 24)
                        stream.trim(from: 0, to: shown ? 1 : 0)
                            .stroke(color(b).opacity(0.7), style: StrokeStyle(lineWidth: width, lineCap: .round))
                        if !reduceMotion {
                            TimelineView(.animation(minimumInterval: 1 / 30)) { time in
                                let phase = time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.6) / 1.6
                                stream.stroke(theme.card, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [1, 21], dashPhase: -22 * phase))
                            }
                            .opacity(grown ? 0.9 : 0)
                        }
                        Button {
                            selected = b.name
                            if let group = b.group { pick(group) }
                        } label: {
                            VStack(spacing: 1) {
                                Text(verbatim: catName(b.name)).font(.caption2).lineLimit(1)
                                Text(percentText(b.share)).font(theme.number(b.name == "结余" ? 14 : 11))
                            }
                            .minimumScaleFactor(0.6)
                            .padding(3)
                            .frame(width: size, height: size)
                            .background(color(b).opacity(0.2), in: .circle)
                            .background(theme.card, in: .circle)
                            .overlay(Circle().stroke(color(b), lineWidth: selected == b.name ? 2 : 0))
                        }
                        .buttonStyle(.plain)
                        .scaleEffect(shown ? 1 : 0.1)
                        .opacity(shown ? 1 : 0)
                        .animation(.spring(duration: 0.5, bounce: 0.4).delay(0.5 + Double(i) * 0.08), value: grown)
                        .position(end)
                    }
                    HStack(spacing: 6) {
                        Text(title).font(.caption2)
                        Amount(value: income, size: 13, color: theme.background)
                    }
                    .foregroundStyle(theme.background)
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(theme.accent, in: .capsule)
                    .fixedSize()
                    .position(x: geo.size.width / 2, y: 18)
                }
            }
            .frame(height: 232)
            if let b = branches.first(where: { $0.name == selected }) {
                Text(verbatim: "\(catName(b.name)) \(Money.format(b.value)) · \(percentText(b.share))").font(.subheadline.bold())
            } else {
                Text("点一个圆看金额和明细").font(.caption).foregroundStyle(theme.secondary)
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(0.2))
            withAnimation(.easeOut(duration: 0.9)) { grown = true }
        }
    }
}
