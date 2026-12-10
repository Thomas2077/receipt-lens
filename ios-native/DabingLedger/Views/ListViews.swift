import Charts
import SwiftUI

/// 明细：按天分组，待确认筛选，关键字和标签搜索。
struct DetailsView: View {
    @Environment(Store.self) private var store
    @Binding var path: [Route]
    @State private var query = ""
    @State private var tag: String?
    @State private var reviewOnly = false
    @State private var showFilter = false
    @State private var fromDate: Date?
    @State private var toDate: Date?
    @State private var minText = ""
    @State private var maxText = ""

    private var filtering: Bool { fromDate != nil || toDate != nil || !minText.isEmpty || !maxText.isEmpty }

    /// 日期范围和金额范围（按整张小票的合计）。
    private func inRange(_ r: ReceiptData) -> Bool {
        let day = Calendar.current.startOfDay(for: r.date)
        if let fromDate, day < Calendar.current.startOfDay(for: fromDate) { return false }
        if let toDate, day > Calendar.current.startOfDay(for: toDate) { return false }
        let low = Money.parse(minText), high = Money.parse(maxText)
        if !minText.isEmpty, r.total < low { return false }
        if !maxText.isEmpty, high > 0, r.total > high { return false }
        return true
    }

    private func dateRow(_ title: String, _ date: Binding<Date?>) -> some View {
        HStack {
            Text(title).font(.system(size: 14))
            Spacer()
            if let value = date.wrappedValue {
                DatePicker("", selection: Binding(get: { value }, set: { date.wrappedValue = $0 }), displayedComponents: .date).labelsHidden()
                Button("清除") { date.wrappedValue = nil }.font(.caption)
            } else {
                Button("不限") { date.wrappedValue = Date() }.font(.system(size: 14)).foregroundStyle(store.theme.secondary)
            }
        }
    }

    private func hit(_ r: ReceiptData, _ i: ReceiptItem) -> Bool {
        (tag == nil || i.category == tag) && (query.isEmpty || i.matches(query) || normalized(catName(i.category)).contains(normalized(query)) || normalized(r.store).contains(normalized(query)))
    }

    var body: some View {
        let searching = !query.isEmpty || tag != nil
        let list = store.receipts.filter { r in
            (!reviewOnly || r.needsReview) && inRange(r) && (!searching || r.items.contains { hit(r, $0) })
        }
        let hits = searching ? list.flatMap { r in r.items.filter { hit(r, $0) } } : []
        let days = Dictionary(grouping: list) { Calendar.current.startOfDay(for: $0.date) }.sorted { $0.key > $1.key }
        let tags = allCategories

        List {
            Section {
                Text("明细").font(.title.bold())
                SearchField(prompt: "搜索店名、商品或标签，例如 日用品", text: $query)
                if !tags.isEmpty {
                    Chips(options: tags, selected: { $0 == tag }, tap: { tag = tag == $0 ? nil : $0 }, icons: { $0 }, oneLine: true)
                }
                PillPicker(options: ["全部 \(store.receipts.count)", "待确认 \(store.receipts.filter(\.needsReview).count)"],
                           selection: Binding(get: { reviewOnly ? 1 : 0 }, set: { reviewOnly = $0 == 1 }))
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { showFilter.toggle() }
                } label: {
                    Label(filtering ? "筛选（已开启）" : "筛选：日期、金额", systemImage: "line.3.horizontal.decrease.circle")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(filtering ? store.theme.accent : store.theme.secondary)
                }
                .buttonStyle(.plain)
                if showFilter {
                    VStack(spacing: 10) {
                        dateRow("从", $fromDate)
                        dateRow("到", $toDate)
                        HStack(spacing: 8) {
                            Text("金额").font(.system(size: 14))
                            Spacer()
                            TextField("最低", text: $minText).keyboardType(.decimalPad).multilineTextAlignment(.trailing).fieldBox(store.theme).frame(width: 96)
                            Text("–")
                            TextField("最高", text: $maxText).keyboardType(.decimalPad).multilineTextAlignment(.trailing).fieldBox(store.theme).frame(width: 96)
                        }
                        if filtering {
                            Button("清除全部筛选") { fromDate = nil; toDate = nil; minText = ""; maxText = "" }.font(.caption)
                        }
                    }
                }
                if searching || filtering {
                    HStack {
                        if searching {
                            Text("\(list.count) 张小票里有 \(hits.count) 件相关商品").font(.caption)
                            Spacer()
                            Amount(value: hits.reduce(0) { $0 + $1.price })
                        } else {
                            Text("\(list.count) 张小票").font(.caption)
                            Spacer()
                            Amount(value: list.reduce(0) { $0 + $1.total })
                        }
                    }
                }
                if list.isEmpty {
                    Text(searching || filtering ? "没有找到相关的小票" : reviewOnly ? "没有需要确认的小票" : "还没有小票")
                        .foregroundStyle(store.theme.secondary)
                }
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            // 和下面的卡片左右对齐。
            .listRowInsets(EdgeInsets(top: 6, leading: 1, bottom: 6, trailing: 1))
            ForEach(days, id: \.key) { day, receipts in
                Section {
                    ForEach(receipts) { r in
                        Button { path.append(.receipt(r.id)) } label: { ReceiptRow(receipt: r) }.buttonStyle(.plain)
                    }
                    .listRowBackground(store.theme.card)
                } header: {
                    HStack {
                        Text(day.yearNumber == Date().yearNumber ? Fmt.dayHeader(day) : "\(day.yearNumber)年\(Fmt.dayHeader(day))")
                        Spacer()
                        Text(Money.format(receipts.reduce(0) { $0 + $1.total }))
                    }
                    .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 6, trailing: 4))
                }
            }
        }
        // 左右边距和价格页一致。
        .contentMargins(.horizontal, 20, for: .scrollContent)
        .scrollDismissesKeyboard(.immediately)
        .themed(store.theme)
    }
}

/// 单品价格追踪。
struct PricesView: View {
    @Environment(Store.self) private var store
    @State private var query = ""
    @State private var selected: String?

    var body: some View {
        let all = Stats.products(store.receipts)
        let k = normalized(query)
        let results = k.isEmpty ? [] : all.filter { normalized("\($0.name)|\($0.chineseName)|\($0.category)|\(groupOf($0.category))|\(catName($0.category))|\(catName(groupOf($0.category)))").contains(k) }
        // 默认展示价格变化最大的常买商品。
        let featured = all.filter { Stats.recent($0.history).count >= 3 }
            .max { abs(Stats.priceChange(Stats.recent($0.history)) ?? 0) < abs(Stats.priceChange(Stats.recent($1.history)) ?? 0) }
        let product = all.first { $0.id == selected } ?? featured ?? all.first

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("价格追踪").font(.title.bold())
                SearchField(prompt: "搜索商品名或标签，例如 日用品", text: $query)
                if !k.isEmpty {
                    Text(results.isEmpty ? "没有找到「\(query)」" : "找到 \(results.count) 样商品").font(.caption)
                    ForEach(results) { row($0) }
                } else if let product {
                    detail(product)
                    SectionTitle("常买的商品")
                    ForEach(all.filter { $0.id != product.id }.prefix(8)) { row($0) }
                } else {
                    Text("保存几张小票之后，这里会显示商品的价格变化和哪家最便宜").foregroundStyle(store.theme.secondary)
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    private func row(_ p: Product) -> some View {
        Button {
            selected = p.id
            query = ""
        } label: {
            Card {
                HStack {
                    if store.cyber {
                        PixelShape(rows: Pixel.category(p.category))
                            .fill(store.theme.accent)
                            .frame(width: 24, height: 24)
                            .padding(.trailing, 6)
                    }
                    VStack(alignment: .leading) {
                        Text(p.name).lineLimit(1)
                        Text("\(p.chineseName) · \(catName(p.category)) · \(p.history.count) 次").font(.caption).foregroundStyle(store.theme.secondary)
                    }
                    Spacer()
                    Amount(value: p.history.last?.price ?? 0)
                }
            }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private func detail(_ p: Product) -> some View {
        let shown = Stats.display(p)
        let series = Stats.monthly(shown.history, anchor: shown.anchor)
        Card {
            Text(p.name).font(.headline)
            Text(T("\(p.chineseName) · \(catName(p.category)) · \(shown.recent ? T("近 6 个月") : T("截至 \(Fmt.yearMonth(shown.anchor))")) · 买了 \(shown.history.count) 次"))
                .font(.caption).foregroundStyle(store.theme.secondary)
            if let change = Stats.priceChange(shown.history, anchor: shown.anchor), Int((change * 100).rounded()) != 0 {
                let percent = abs(Int((change * 100).rounded()))
                Tag(text: change > 0 ? "涨了 \(percent)%" : "降了 \(percent)%", good: change < 0)
            }
            HStack(alignment: .firstTextBaseline) {
                Amount(value: shown.history.last?.price ?? 0, size: 30)
                Text("最近一次").font(.caption)
            }
            Chart {
                ForEach(series, id: \.month) { point in
                    if let price = point.price {
                        LineMark(x: .value("月份", Fmt.month(point.month)), y: .value("单价", Money.major(price)))
                        PointMark(x: .value("月份", Fmt.month(point.month)), y: .value("单价", Money.major(price)))
                    }
                }
            }
            .chartXScale(domain: series.map { Fmt.month($0.month) })
            .frame(height: 140)
        }
        SectionTitle("哪家最便宜")
        let stores = Stats.cheapest(shown.history)
        ForEach(stores, id: \.store) { s in
            Card {
                HStack {
                    Text(s.store)
                    Spacer()
                    if s.store == stores.first?.store && stores.count > 1 {
                        Text("最低").font(.caption.bold()).foregroundStyle(store.theme.accent)
                    }
                    Amount(value: s.price)
                }
            }
        }
    }
}
