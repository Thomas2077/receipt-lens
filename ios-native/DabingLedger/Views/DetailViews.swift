import SwiftUI

struct ReceiptDetailView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var id: String
    var edit: (Draft) -> Void
    @State private var askDelete = false
    @State private var askUndo = false
    @State private var viewing = false

    var body: some View {
        let theme = store.theme
        // 在所有账本里找，免得小票属于别的账本时被误报成「已经删除」。
        if let r = store.allReceipts.first(where: { $0.id == id }) {
            List {
                Section {
                    Text("\(Fmt.fullSec(r.date)) · \(r.paymentMethod)").font(.caption)
                    HStack {
                        if r.mergeBackup != nil { Tag(text: "已合并", good: true) }
                        if r.printedTotal > 0 {
                            Tag(text: r.totalMatches ? "✓ 合计与小票一致" : "小票合计 \(Money.format(r.printedTotal))", good: r.totalMatches)
                        }
                        if r.needsReview { Tag(text: r.uncertainCount > 0 ? "\(r.uncertainCount) 项待确认" : "待确认") }
                    }
                    if let image = Images.load(r.imageUri) {
                        Button { viewing = true } label: {
                            Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 240).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                        .fullScreenCover(isPresented: $viewing) { PhotoViewer(images: [image]) }
                    }
                }
                .listRowBackground(theme.card)
                Section {
                    ForEach(r.items) { ItemLine(item: $0) }
                    if r.tax != 0 {
                        HStack {
                            Text("消费税")
                            Spacer()
                            Amount(value: r.tax, size: 15)
                        }
                    }
                    HStack {
                        Text("合计（\(r.count) 件）").bold()
                        Spacer()
                        Amount(value: r.total, size: 16)
                    }
                }
                .listRowBackground(theme.card)
                if let b = r.mergeBackup {
                    Section("这张小票是合并来的") {
                        Text("\(Fmt.full(b.at)) 合并。合并前是「\(b.previous.store)」\(Money.format(b.previous.total))\(b.removed.isEmpty ? "" : "，另外删掉了 \(b.removed.count) 张重复的")。")
                            .font(.caption)
                        Button("撤销合并，恢复原来的记录") { askUndo = true }
                    }
                    .listRowBackground(theme.card)
                }
            }
            .themed(theme)
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 12) {
                    Button("删除", systemImage: "trash") { askDelete = true }
                        .buttonStyle(BigButtonStyle(theme: theme))
                    Button("修改", systemImage: "pencil") { edit(Draft(receipt: r, isEdit: true)) }
                        .buttonStyle(BigButtonStyle(theme: theme, filled: true))
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .background(theme.background)
            }
            .navigationTitle(r.store)
            .alert("删除这张小票？", isPresented: $askDelete) {
                Button("取消", role: .cancel) {}
                Button("删除", role: .destructive) {
                    dismiss()
                    store.deleteReceipt(id)
                }
            } message: { Text("删除后不能恢复") }
            .alert("撤销合并？", isPresented: $askUndo) {
                Button("取消", role: .cancel) {}
                Button("撤销合并") { store.undoMerge(id) }
            } message: { Text("会恢复合并前的记录，以后不会再把它们当成重复提醒。") }
        } else {
            Text("这张小票已经删除了")
        }
    }
}

struct DuplicatesView: View {
    @Environment(Store.self) private var store
    @Binding var path: [Route]
    @State private var merging: [ReceiptData]?

    var body: some View {
        let groups = Duplicates.groups(store.receipts, ignored: store.ignored)
        List {
            Text("结账时间精确到秒相同、并且金额相同的小票，会被当成可能重复。合并后留一份备份，在小票详情里可以撤销。").font(.caption)
            if groups.isEmpty { Label("没有发现重复的小票", systemImage: "checkmark.circle") }
            ForEach(groups, id: \.first!.id) { group in
                Section("\(Fmt.fullSec(group[0].date)) · \(Money.format(group[0].total))") {
                    ForEach(group) { r in
                        Button { path.append(.receipt(r.id)) } label: { ReceiptRow(receipt: r) }.buttonStyle(.plain)
                    }
                    Button("不是重复") { store.ignoreDuplicates(group.map(\.id)) }
                    Button("合并…") { merging = group }
                }
                .listRowBackground(store.theme.card)
            }
        }
        .themed(store.theme)
        .navigationTitle("检查重复小票")
        .confirmationDialog("保留哪一张的内容？", isPresented: Binding(get: { merging != nil }, set: { if !$0 { merging = nil } }), titleVisibility: .visible) {
            // 已确认、商品多的排前面。
            ForEach((merging ?? []).sorted { ($0.isConfirmed ? 1 : 0, $0.count) > ($1.isConfirmed ? 1 : 0, $1.count) }) { keep in
                Button("\(keep.store) · \(keep.count) 件") {
                    store.merge(keep: keep.id, remove: (merging ?? []).map(\.id), store: keep.store)
                    merging = nil
                }
            }
        }
    }
}

private let weekdays = ["日", "一", "二", "三", "四", "五", "六"]

struct CalendarView: View {
    @Environment(Store.self) private var store
    @State var month: Date
    @Binding var path: [Route]
    @State private var day: Int?
    @State private var editing: IncomeData?

    var body: some View {
        let theme = store.theme
        let days = Stats.daily(store.receipts, store.incomes, month: month)
        let expense = days.values.reduce(0) { $0 + $1.expense }
        let earned = days.values.reduce(0) { $0 + $1.income }
        let maxDay = max(1, days.values.map(\.expense).max() ?? 1)
        let first = Calendar.current.component(.weekday, from: month) - 1
        let count = Calendar.current.range(of: .day, in: .month, for: month)!.count
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

        ScrollView {
            VStack(spacing: 14) {
                MonthStepper(label: Fmt.yearMonth(month)) { shift($0) }
                Card {
                    HStack {
                        summary("支出", expense, theme.text)
                        summary("收入", earned, theme.income)
                        summary("结余", earned - expense, earned < expense ? theme.warning : theme.text)
                    }
                }
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(weekdays, id: \.self) { Text($0).font(.caption).foregroundStyle(theme.secondary) }
                    ForEach(0..<(first + count), id: \.self) { index in
                        if index < first {
                            Color.clear.frame(height: 58)
                        } else {
                            cell(index - first + 1, days[index - first + 1], maxDay)
                        }
                    }
                }
                Text("左右滑动切换月份，点某一天查看明细").font(.caption).foregroundStyle(theme.secondary)
                if let day {
                    let total = days[day] ?? DayTotal()
                    let date = Calendar.current.date(byAdding: .day, value: day - 1, to: month)!.addingTimeInterval(43200)
                    Card {
                        Text(Fmt.dayHeader(date)).font(.headline)
                        if total.receipts.isEmpty && total.incomes.isEmpty { Text("这一天没有记录").font(.caption) }
                        ForEach(total.receipts) { r in
                            Button { path.append(.receipt(r.id)) } label: { ReceiptRow(receipt: r) }.buttonStyle(.plain)
                        }
                        ForEach(total.incomes) { i in
                            Button { editing = i } label: {
                                HStack {
                                    Text("\(i.category) \(i.note)")
                                    Spacer()
                                    Amount(value: i.amount, color: theme.income)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        Button("这一天记一笔收入", systemImage: "plus") { editing = IncomeData(amount: 0, date: date) }
                    }
                }
            }
            .padding(16)
        }
        .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { g in
            guard abs(g.translation.width) > 50, abs(g.translation.width) > abs(g.translation.height) * 1.5 else { return }
            shift(g.translation.width < 0 ? 1 : -1)
        })
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("日历")
        .sheet(item: $editing) { IncomeEditor(income: $0) }
    }

    private func shift(_ n: Int) {
        month = month.addingMonths(n)
        day = nil
    }

    private func cell(_ number: Int, _ total: DayTotal?, _ maxDay: Int) -> some View {
        let theme = store.theme
        let level = (total?.expense ?? 0) > 0 ? 0.12 + 0.78 * (Double(total!.expense) / Double(maxDay)).squareRoot() : 0
        let isToday = month.sameMonth(Date()) && number == Date().dayNumber
        let dark = level > 0.55
        return Button { day = number } label: {
            VStack(spacing: 1) {
                Text("\(number)").font(.caption.bold())
                if let t = total, t.income > 0 {
                    Text("+\(Money.compact(t.income))").foregroundStyle(dark ? theme.background : theme.income)
                }
                if let t = total, t.expense > 0 { Text(Money.compact(t.expense)) }
            }
            .font(.system(size: 9))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(dark ? theme.background : theme.text)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(level > 0 ? theme.accent.opacity(level) : theme.card, in: .rect(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(isToday || day == number ? theme.text : .clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }

    private func summary(_ title: String, _ value: Int, _ color: Color) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.caption)
            Amount(value: value, size: 16, color: color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct MonthStepper: View {
    var label: String
    var step: (Int) -> Void
    var body: some View {
        HStack {
            Button("上一个", systemImage: "chevron.left") { step(-1) }
            Spacer()
            Text(label).font(.headline)
            Spacer()
            Button("下一个", systemImage: "chevron.right") { step(1) }
        }
        .labelStyle(.iconOnly)
        .padding(.horizontal, 8)
    }
}
