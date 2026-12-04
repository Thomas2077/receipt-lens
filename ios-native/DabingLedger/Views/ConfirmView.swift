import SwiftUI

/// 确认 / 修改小票。
struct ConfirmView: View {
    @Environment(Store.self) private var store
    @State var draft: Draft
    var retake: () -> Void
    /// 关闭；保存了就带上小票 ID。
    var done: (String?) -> Void

    @State private var editingItem: ReceiptItem?
    @State private var editingInfo = false
    @State private var editingCurrency = false
    @State private var viewing = false
    @State private var expanded = false
    @State private var removed: [ReceiptItem]?
    @State private var duplicateCandidates: [ReceiptData] = []
    @State private var pendingConfirmed = true
    @State private var showDuplicates = false
    @State private var askDiscard = false
    @State private var askKeepOverlaps = false

    private var receipt: ReceiptData { draft.receipt }

    var body: some View {
        let theme = store.theme
        let items = receipt.items
        let overlaps = items.filter { $0.maybeDuplicate == true }
        let collapse = !expanded && items.count > 6
        // 不确定、可能重复的不折叠。
        let shown = collapse ? items.enumerated().filter { $0.offset < 5 || $0.element.isUncertain || $0.element.maybeDuplicate == true }.map(\.element) : items
        let hidden = items.count - shown.count

        List {
            Section {
                HStack(spacing: 14) {
                    thumbnail
                    Button { editingInfo = true } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Label(receipt.store.isEmpty ? "点这里填写店铺" : receipt.store, systemImage: "pencil").font(.headline)
                            Text("\(Fmt.full(receipt.date)) · \(receipt.paymentMethod)").font(.caption).foregroundStyle(theme.secondary)
                            if !items.isEmpty && receipt.printedTotal > 0 {
                                Text(receipt.totalMatches ? "✓ 合计与小票一致"
                                     : "小票合计 \(Money.format(receipt.printedTotal))，相差 \(Money.format(abs(receipt.printedTotal - receipt.total)))")
                                    .font(.caption).foregroundStyle(receipt.totalMatches ? theme.income : theme.warning)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                if !receipt.date.sameMonth(Date()) {
                    notice("这是 \(Fmt.yearMonth(receipt.date)) 的小票，会记在那个月，不算进本月支出。")
                }
                if !overlaps.isEmpty {
                    HStack {
                        notice("有 \(overlaps.count) 件可能是截图重叠造成的重复，向左划删除")
                        Spacer()
                        Button("全部删除") { remove(Set(overlaps.map(\.id))) }.buttonStyle(.borderless)
                    }
                }
                HStack {
                    Text("小票币种：\(Money.name(receipt.fx?.code ?? store.currency))\(foreign.map { "（汇率 \($0.rate)）" } ?? "")")
                        .font(.caption)
                    Spacer()
                    Button("修改") { editingCurrency = true }.buttonStyle(.borderless)
                }
            }
            .listRowBackground(theme.card)

            Section {
                if items.isEmpty { Text("还没有商品，点下面的「添加商品」").foregroundStyle(theme.secondary) }
                ForEach(shown) { item in
                    Button { editingItem = item } label: { ItemLine(item: item) }
                        .buttonStyle(.plain)
                        .swipeActions { Button("删除", role: .destructive) { remove([item.id]) } }
                }
                if hidden > 0 { Button("…展开其他 \(hidden) 件") { expanded = true } }
                Button("添加商品", systemImage: "plus") { editingItem = ReceiptItem(originalName: "", translatedName: "", price: 0) }
                HStack {
                    Text("合计（\(receipt.count) 件）").bold()
                    Spacer()
                    Amount(value: receipt.total, size: 16)
                }
                if let removed {
                    HStack {
                        Text("已删除 \(removed.count - items.count) 件").font(.caption)
                        Spacer()
                        Button("撤销") {
                            draft.receipt.items = removed
                            self.removed = nil
                        }
                        .buttonStyle(.borderless)
                    }
                }
                if receipt.uncertainCount > 0 { notice("有 \(receipt.uncertainCount) 项识别不确定，点一下就能修改") }
            }
            .listRowBackground(theme.card)
        }
        .themed(theme)
        .navigationTitle(draft.isEdit ? "修改小票" : "确认识别结果")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("返回", systemImage: "chevron.left") {
                    if draft.isEdit || items.isEmpty { done(nil) } else { askDiscard = true }
                }
            }
            if !draft.isEdit { ToolbarItem(placement: .primaryAction) { Button("重拍", action: retake) } }
        }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 12) {
                Button(draft.isEdit ? "取消" : "稍后再改") { if draft.isEdit { done(nil) } else { save(confirmed: false) } }
                    .buttonStyle(BigButtonStyle(theme: theme))
                Button("保存这张小票") { save(confirmed: true) }
                    .buttonStyle(BigButtonStyle(theme: theme, filled: true))
                    .disabled(items.isEmpty)
                    .opacity(items.isEmpty ? 0.4 : 1)
            }
            .padding(16)
            .background(theme.background)
        }
        .alert("放弃这张小票？", isPresented: $askDiscard) {
            Button("继续核对", role: .cancel) {}
            Button("放弃", role: .destructive) { done(nil) }
        } message: { Text("识别结果不会保存") }
        .alert("还有 \(overlaps.count) 件可能重复", isPresented: $askKeepOverlaps) {
            Button("回去检查", role: .cancel) {}
            Button("都保留并保存") { checkAndSave() }
        } message: { Text("直接保存的话，它们会算进支出。") }
        .sheet(item: $editingItem) { item in
            ItemEditor(item: item, fx: foreign, exists: items.contains { $0.id == item.id }) { result in
                if let result {
                    if let i = draft.receipt.items.firstIndex(where: { $0.id == result.id }) { draft.receipt.items[i] = result }
                    else { draft.receipt.items.append(result) }
                } else {
                    remove([item.id])
                }
            }
        }
        .sheet(isPresented: $editingInfo) { InfoEditor(receipt: $draft.receipt) }
        .sheet(isPresented: $editingCurrency) {
            CurrencyEditor(code: receipt.fx?.code ?? store.currency, rate: receipt.fx?.rate ?? 1, date: receipt.date) { code, rate in
                // 原来的数字不变，按新币种和汇率重新换算。
                var next = Convert.apply(receipt, from: store.currency, to: store.currency, code: code, rate: rate)
                next.fx = Fx(code: code, rate: rate)
                draft.receipt = next
                removed = nil
            }
        }
        .sheet(isPresented: $showDuplicates) {
            DuplicateSheet(incoming: receipt, candidates: duplicateCandidates) { target, name in
                finish(mergeInto: target, storeName: name)
            } keepBoth: {
                finish(notDuplicateOf: duplicateCandidates.map(\.id))
            }
        }
        .fullScreenCover(isPresented: $viewing) { PhotoViewer(images: photos) }
    }

    private var foreign: Fx? { receipt.fx.flatMap { $0.code == store.currency ? nil : $0 } }
    private var photos: [UIImage] { draft.photos.isEmpty ? [Images.load(receipt.imageUri)].compactMap { $0 } : draft.photos }

    private var thumbnail: some View {
        Button { if photos.isEmpty { editingInfo = true } else { viewing = true } } label: {
            Group {
                if let image = photos.first {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: "doc.text").font(.title)
                }
            }
            .frame(width: 70, height: 92)
            .clipShape(.rect(cornerRadius: 10))
            .overlay(alignment: .bottomTrailing) {
                if !photos.isEmpty {
                    Image(systemName: "plus.magnifyingglass").font(.caption).foregroundStyle(.white)
                        .padding(4).background(.black.opacity(0.6), in: .circle)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(photos.isEmpty ? "修改小票信息" : "放大查看照片")
    }

    private func notice(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(store.theme.warning)
    }

    private func remove(_ ids: Set<String>) {
        removed = draft.receipt.items
        draft.receipt.items.removeAll { ids.contains($0.id) }
    }

    private func save(confirmed: Bool) {
        pendingConfirmed = confirmed
        if receipt.items.contains(where: { $0.maybeDuplicate == true }) { askKeepOverlaps = true } else { checkAndSave() }
    }

    private func checkAndSave() {
        if !draft.isEdit {
            let found = Duplicates.find(for: receipt, in: store.receipts, ignored: store.ignored)
            if !found.isEmpty {
                duplicateCandidates = found
                showDuplicates = true
                return
            }
        }
        finish()
    }

    private func finish(mergeInto: String? = nil, storeName: String? = nil, notDuplicateOf: [String] = []) {
        var r = receipt
        if let data = draft.newImage { r.imageUri = Images.save(data) }
        let saved = store.save(r, confirmed: pendingConfirmed && r.uncertainCount == 0, mergeInto: mergeInto,
                               store: storeName, notDuplicateOf: notDuplicateOf)
        done(saved.id)
    }
}

struct ItemEditor: View {
    @Environment(Store.self) private var store
    var item: ReceiptItem
    var fx: Fx?
    var exists: Bool
    /// nil = 删除
    var done: (ReceiptItem?) -> Void
    @State private var name = ""
    @State private var chinese = ""
    @State private var category = "其他"
    @State private var amount = ""
    @State private var quantity = "1"
    @State private var inForeign = false
    @State private var touched = false

    private var foreignValue: Double { Double(amount.replacingOccurrences(of: ",", with: ".")) ?? 0 }
    private var price: Int {
        if !touched && exists { return item.price }
        if inForeign, let fx { return Money.minor(foreignValue * fx.rate) }
        return Money.parse(amount)
    }

    private func text(_ minor: Int, foreign: Bool) -> String {
        if minor == 0 { return "" }
        if foreign, let fx {
            // 原外币金额还对得上就直接用。
            if let o = item.origPrice, Money.minor(o * fx.rate) == minor { return Money.plain(o) }
            return Money.plain((Money.major(minor) / fx.rate * 100).rounded() / 100)
        }
        return Money.input(minor)
    }

    var body: some View {
        let theme = store.theme
        EditorSheet(title: exists ? "修改商品" : "添加商品",
                    disabled: name.trimmingCharacters(in: .whitespaces).isEmpty && chinese.trimmingCharacters(in: .whitespaces).isEmpty,
                    delete: exists ? { done(nil) } : nil,
                    confirm: save) {
            Labeled("小票上的名字（日文）") {
                TextField("例如 卵 10個入", text: $name).fieldBox(theme)
                    .onChange(of: name) { old, new in
                        guard let t = Translator.translate(new) else { return }
                        if chinese.isEmpty || chinese == Translator.translate(old)?.zh { chinese = t.zh }
                        category = t.category
                    }
            }
            Labeled("中文") { TextField("例如 鸡蛋 10个装", text: $chinese).fieldBox(theme) }
            if let fx {
                PillPicker(options: [Money.name(fx.code), Money.name(Money.home)],
                           selection: Binding(get: { inForeign ? 0 : 1 }, set: { next in
                               let current = price
                               inForeign = next == 0
                               amount = text(current, foreign: inForeign)
                           }))
            }
            HStack(alignment: .top, spacing: 12) {
                Labeled("金额（\(Money.name(inForeign ? fx?.code ?? Money.home : Money.home))）") {
                    TextField("0", text: Binding(get: { amount }, set: { amount = $0; touched = true }))
                        .keyboardType(.decimalPad).fieldBox(theme)
                }
                Labeled("数量") { TextField("1", text: $quantity).keyboardType(.numberPad).fieldBox(theme) }
                    .frame(width: 100)
            }
            if inForeign, let fx { Text("≈ \(Money.format(price))（汇率 \(fx.rate)）").font(.caption) }
            Labeled("分类") { Chips(options: allCategories, selected: { $0 == category }) { category = $0 } }
        }
        .onAppear {
            name = item.originalName
            chinese = item.translatedName.trimmingCharacters(in: CharacterSet(charactersIn: "?？"))
            category = item.category
            quantity = String(item.quantity)
            inForeign = fx != nil
            amount = text(item.price, foreign: fx != nil)
        }
    }

    private func save() {
        let n = name.isEmpty ? chinese : name
        var next = item
        next.originalName = n
        next.translatedName = chinese.isEmpty ? n : chinese
        next.category = category
        next.price = price
        next.quantity = max(1, Int(quantity) ?? 1)
        next.confidence = 1
        if touched { next.origPrice = inForeign ? foreignValue : nil }
        done(next)
    }
}

private struct InfoEditor: View {
    @Environment(Store.self) private var store
    @Binding var receipt: ReceiptData
    // 先改草稿，点确定才写回，取消不生效。
    @State private var next = ReceiptData()
    @State private var total = ""

    var body: some View {
        let theme = store.theme
        EditorSheet(title: "小票信息", confirm: {
            next.printedTotal = Money.parse(total)
            receipt = next
        }) {
            Labeled("店铺") { TextField("例如 業務スーパー", text: $next.store).fieldBox(theme) }
            DatePicker("结账时间", selection: $next.date)
            Labeled("支付方式") {
                Chips(options: paymentMethods + (paymentMethods.contains(receipt.paymentMethod) ? [] : [receipt.paymentMethod]),
                      selected: { $0 == next.paymentMethod }) { next.paymentMethod = $0 }
            }
            Labeled("小票上印的合计（不填就不核对）") {
                TextField("0", text: $total).keyboardType(.decimalPad).fieldBox(theme)
            }
        }
        .onAppear {
            next = receipt
            total = receipt.printedTotal > 0 ? Money.input(receipt.printedTotal) : ""
        }
    }
}

private struct CurrencyEditor: View {
    @Environment(Store.self) private var store
    var code: String
    var rate: Double
    var date: Date
    var save: (String, Double) -> Void
    @State private var picked = ""
    @State private var text = ""

    private var value: Double { picked == Money.home ? 1 : Double(text.replacingOccurrences(of: ",", with: ".")) ?? 0 }

    var body: some View {
        EditorSheet(title: "小票的币种", disabled: value <= 0, confirm: { save(picked, value) }) {
            Chips(options: Money.all.map(\.name), selected: { $0 == Money.name(picked) }) { name in
                picked = Money.all.first { $0.name == name }?.code ?? picked
            }
            if picked != Money.home {
                Labeled("1 外币 = 多少\(Money.name(Money.home))（默认消费当天，可以改）") {
                    TextField("汇率", text: $text).keyboardType(.decimalPad).fieldBox(store.theme)
                }
            }
        }
        .onAppear {
            picked = code
            text = String(rate)
        }
        .task(id: picked) {
            guard !picked.isEmpty else { return }
            if picked == code {
                text = String(rate)
                return
            }
            text = ""
            let found = await Rates.fetch(from: picked, to: Money.home, date: date)
            if !Task.isCancelled, let found { text = String(found) }
        }
    }
}

private struct DuplicateSheet: View {
    @Environment(\.dismiss) private var dismiss
    var incoming: ReceiptData
    var candidates: [ReceiptData]
    var merge: (String, String) -> Void
    var keepBoth: () -> Void
    @State private var target = ""
    @State private var name = ""

    var body: some View {
        NavigationStack {
            Form {
                Text("结账时间（精确到秒）和金额都和已有的小票一样，可能是同一张小票拍了两次。")
                Picker("已有记录", selection: $target) {
                    ForEach(candidates) { Text("\($0.store) · \($0.count) 件 · \(Money.format($0.total))").tag($0.id) }
                }
                .pickerStyle(.inline)
                LabeledContent("新小票", value: "\(incoming.store) · \(incoming.count) 件 · \(Money.format(incoming.total))")
                Section("合并后用哪个店名") { TextField("店名", text: $name) }
                Button("合并（替换旧记录）") {
                    dismiss()
                    merge(target, name)
                }
                Button("保留两张") {
                    dismiss()
                    keepBoth()
                }
            }
            .navigationTitle("发现可能重复的小票")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } } }
            .onAppear {
                target = candidates.first?.id ?? ""
                name = incoming.store.isEmpty ? candidates.first?.store ?? "" : incoming.store
            }
        }
    }
}
