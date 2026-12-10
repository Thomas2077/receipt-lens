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
    @State private var duplicates: Found?
    @State private var pendingConfirmed = true

    /// 弹窗用 `sheet(item:)` 带着数据打开；分开存开关的话第一次弹出会拿到空列表。
    private struct Found: Identifiable {
        let id = UUID()
        var candidates: [ReceiptData]
    }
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

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // 点照片放大看，点右边的文字改小票信息。
                HStack(spacing: 14) {
                    thumbnail
                    Button { editingInfo = true } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Text(receipt.store.isEmpty ? T("点这里填写店铺") : receipt.store)
                                    .font(.system(size: 19, weight: .bold)).lineLimit(1)
                                    .foregroundStyle(receipt.store.isEmpty ? theme.secondary : theme.text)
                                Image(systemName: "pencil").font(.system(size: 14)).foregroundStyle(theme.secondary)
                            }
                            Text("\(Fmt.full(receipt.date)) · \(receipt.paymentMethod)").font(.system(size: 13)).foregroundStyle(theme.secondary)
                            // 有多个账本时，明确写出这张小票会记进哪一本。
                            if !store.ledgers.isEmpty {
                                Label("记入：\(store.ledgers.first { $0.id == receipt.ledger }?.name ?? "个人账本")", systemImage: "book.closed")
                                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.accent)
                            }
                            if !items.isEmpty && receipt.printedTotal > 0 {
                                Tag(text: receipt.totalMatches ? "✓ 合计与小票一致"
                                    : "小票合计 \(Money.format(receipt.printedTotal))，相差 \(Money.format(abs(receipt.printedTotal - receipt.total)))",
                                    good: receipt.totalMatches)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
                if !receipt.date.sameMonth(Date()) {
                    notice("这是 \(Fmt.yearMonth(receipt.date)) 的小票，会记在那个月，不算进本月支出。日期不对的话点上面修改。")
                }
                if !overlaps.isEmpty {
                    HStack {
                        notice("有 \(overlaps.count) 件可能是截图重叠造成的重复，向左划删除")
                        Spacer()
                        link("全部删除") { remove(Set(overlaps.map(\.id))) }
                    }
                }
                HStack {
                    Text("小票币种：\(Money.name(receipt.fx?.code ?? store.currency))\(foreign.map { "（汇率 \($0.rate)）" } ?? "")")
                        .font(.system(size: 13)).foregroundStyle(theme.secondary)
                    Spacer()
                    link("修改") { editingCurrency = true }
                }

                // 商品放在一张卡片里，行与行之间有分隔线。
                VStack(spacing: 0) {
                    if items.isEmpty {
                        VStack(spacing: 6) {
                            Text("还没有商品").font(.system(size: 15, weight: .semibold))
                            Text("点下面的「添加商品」，一件一件记下来").font(.system(size: 13)).foregroundStyle(theme.secondary)
                        }
                        .padding(.vertical, 20)
                    }
                    ForEach(shown) { item in
                        SwipeToDelete(delete: { remove([item.id]) }) {
                            ItemLine(item: item)
                                .padding(.horizontal, 16)
                                .frame(minHeight: 60)
                                .background(item.isUncertain ? theme.warning.opacity(0.1) : .clear)
                                .contentShape(.rect)
                                .onTapGesture { editingItem = item }
                                .accessibilityAddTraits(.isButton)
                        }
                        Divider().overlay(theme.divider)
                    }
                    if hidden > 0 {
                        let rest = items.filter { item in !shown.contains { $0.id == item.id } }
                        Button { expanded = true } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("…其他 \(hidden) 件").font(.system(size: 15))
                                    Text("展开查看全部").font(.system(size: 12)).foregroundStyle(theme.secondary)
                                }
                                Spacer()
                                Amount(value: rest.reduce(0) { $0 + $1.price })
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: 60)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        Divider().overlay(theme.divider)
                    }
                    Button { editingItem = ReceiptItem(originalName: "", translatedName: "", price: 0) } label: {
                        Label("添加商品", systemImage: "plus")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(theme.accent)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    Divider().overlay(theme.divider)
                    // 税不是商品，单独一行；点一下去「小票信息」里改。
                    Button { editingInfo = true } label: {
                        HStack {
                            Text("消费税").font(.system(size: 15))
                            Spacer()
                            if receipt.tax != 0 { Amount(value: receipt.tax, size: 15) }
                            else { Text("没有 · 点此填写").font(.system(size: 13)).foregroundStyle(theme.secondary) }
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 48)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    Divider().overlay(theme.divider)
                    HStack {
                        Text("合计（\(receipt.count) 件）").font(.system(size: 16, weight: .bold))
                        Spacer()
                        Amount(value: receipt.total, size: 16)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 60)
                }
                .padding(.vertical, 4)
                .background(theme.card)
                .clipShape(.rect(cornerRadius: 20))
                .overlay(RoundedRectangle(cornerRadius: 20).stroke(theme.divider))

                if let removed {
                    HStack {
                        Text("已删除 \(removed.count - items.count) 件").font(.system(size: 13)).foregroundStyle(theme.secondary)
                        Spacer()
                        link("撤销") {
                            draft.receipt.items = removed
                            self.removed = nil
                        }
                    }
                }
                if receipt.uncertainCount > 0 { notice("有 \(receipt.uncertainCount) 项识别不确定，点一下就能修改") }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle(draft.isEdit ? T("修改小票") : T("确认识别结果"))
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
        .sheet(item: $duplicates) { found in
            DuplicateSheet(incoming: receipt, candidates: found.candidates) { target, name in
                finish(mergeInto: target, storeName: name)
            } keepBoth: {
                finish(notDuplicateOf: found.candidates.map(\.id))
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
            .frame(width: 84, height: 110)
            .background(store.theme.card)
            .clipShape(.rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(store.theme.divider))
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

    private func notice(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.caption).foregroundStyle(store.theme.warning)
    }

    private func link(_ title: LocalizedStringKey, _ action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(store.theme.accent)
            .frame(minHeight: 32)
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
                duplicates = Found(candidates: found)
                return
            }
        }
        finish()
    }

    private func finish(mergeInto: String? = nil, storeName: String? = nil, notDuplicateOf: [String] = []) {
        var r = receipt
        if let data = draft.newImage { r.imageUri = Images.save(data) }
        let saved = store.save(r, confirmed: pendingConfirmed && r.uncertainCount == 0, mergeInto: mergeInto,
                               store: storeName, notDuplicateOf: notDuplicateOf, keepLedger: true)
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
    @State private var english = ""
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
            Labeled("English") { TextField("e.g. Eggs, pack of 10", text: $english).fieldBox(theme) }
            if let fx {
                PillPicker(options: [LocalizedStringKey(Money.name(fx.code)), LocalizedStringKey(Money.name(Money.home))],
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
            Labeled("分类") { CategoryChips(selected: category) { category = $0 } }
        }
        .onAppear {
            name = item.originalName
            chinese = item.translatedName.trimmingCharacters(in: CharacterSet(charactersIn: "?？"))
            english = (item.englishName ?? "").trimmingCharacters(in: CharacterSet(charactersIn: "?？"))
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
        next.englishName = english.isEmpty ? nil : english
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
    @State private var taxText = ""

    var body: some View {
        let theme = store.theme
        EditorSheet(title: "小票信息", confirm: {
            next.printedTotal = Money.parse(total)
            next.tax = max(0, Money.parse(taxText))
            receipt = next
        }) {
            Labeled("店铺") { TextField("例如 業務スーパー", text: $next.store).fieldBox(theme) }
            DatePicker("结账时间", selection: $next.date)
            Labeled("支付方式") {
                Chips(options: paymentMethods + (paymentMethods.contains(receipt.paymentMethod) ? [] : [receipt.paymentMethod]),
                      selected: { $0 == next.paymentMethod }) { next.paymentMethod = $0 }
            }
            if !store.ledgers.isEmpty {
                Labeled("记入哪个账本") {
                    Chips(options: ["个人账本"] + store.ledgers.map(\.name),
                          selected: { $0 == (store.ledgers.first { $0.id == next.ledger }?.name ?? "个人账本") }) { picked in
                        next.ledger = store.ledgers.first { $0.name == picked }?.id
                    }
                }
            }
            Labeled("消费税（商品价格是税前时填，没有就不填）") {
                TextField("0", text: $taxText).keyboardType(.decimalPad).fieldBox(theme)
            }
            Labeled("小票上印的合计（不填就不核对）") {
                TextField("0", text: $total).keyboardType(.decimalPad).fieldBox(theme)
            }
        }
        .onAppear {
            next = receipt
            taxText = receipt.tax > 0 ? Money.input(receipt.tax) : ""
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

/// Git 分支合并图标（和旧版一样的 git-merge）。
private struct GitMergeIcon: Shape {
    func path(in rect: CGRect) -> Path {
        let u = rect.width / 24
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * u, y: rect.minY + y * u) }
        return Path { path in
            path.addEllipse(in: CGRect(origin: p(3, 3), size: CGSize(width: 6 * u, height: 6 * u)))
            path.addEllipse(in: CGRect(origin: p(15, 15), size: CGSize(width: 6 * u, height: 6 * u)))
            path.move(to: p(6, 21))
            path.addLine(to: p(6, 9))
            path.addCurve(to: p(15, 18), control1: p(6, 14), control2: p(10, 18))
        }
    }
}

private struct DuplicateSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var incoming: ReceiptData
    var candidates: [ReceiptData]
    var merge: (String, String) -> Void
    var keepBoth: () -> Void
    @State private var targetID = ""
    @State private var name = ""

    private var storeOptions: [String] {
        var seen = Set<String>()
        return ([incoming.store] + candidates.map(\.store)).filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    var body: some View {
        let theme = store.theme
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("发现可能重复的小票").font(.system(size: 17, weight: .bold))
                Text("结账时间（精确到秒）和金额都和已有的小票一样，可能是同一张小票拍了两次。店名不一样可能只是识别错了。")
                    .font(.system(size: 14)).foregroundStyle(theme.secondary)

                if let target = candidates.first(where: { $0.id == targetID }) ?? candidates.first {
                    if candidates.count > 1 {
                        Labeled("同一秒有 \(candidates.count) 张已有小票，选要合并的那张：") {
                            ForEach(candidates) { c in option(c, active: c.id == target.id) }
                        }
                    }
                    HStack(alignment: .top, spacing: 10) {
                        summary("已有记录", target)
                        summary("新小票", incoming, highlight: true)
                    }
                    Labeled("合并后用哪个店名") {
                        Chips(options: storeOptions.map(chipTitle), selected: { $0 == chipTitle(name) }) { title in
                            name = storeOptions.first { chipTitle($0) == title } ?? name
                        }
                        TextField("店名", text: $name).fieldBox(theme)
                    }
                    Button {
                        dismiss()
                        merge(target.id, name)
                    } label: {
                        HStack(spacing: 8) {
                            GitMergeIcon()
                                .stroke(style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                                .frame(width: 18, height: 18)
                            Text("合并（替换旧记录）")
                        }
                    }
                    .buttonStyle(BigButtonStyle(theme: theme, filled: true))
                }
                Button("保留两张") {
                    dismiss()
                    keepBoth()
                }
                .buttonStyle(BigButtonStyle(theme: theme))
                Button("取消（这张先不保存）") { dismiss() }
                    .font(.system(size: 14, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 32)
            }
            .padding(20)
        }
        .keyboardDone()
        .foregroundStyle(theme.text)
        .background(theme.background.ignoresSafeArea())
        .presentationDragIndicator(.visible)
        .onAppear {
            targetID = candidates.first?.id ?? ""
            name = incoming.store.isEmpty ? candidates.first?.store ?? "" : incoming.store
        }
    }

    private func chipTitle(_ storeName: String) -> String {
        storeName == incoming.store ? T("新：\(storeName)") : T("旧：\(storeName)")
    }

    private func option(_ c: ReceiptData, active: Bool) -> some View {
        let theme = store.theme
        return Button { targetID = c.id } label: {
            HStack(spacing: 10) {
                Image(systemName: active ? "checkmark.circle" : "circle")
                    .foregroundStyle(active ? theme.accent : theme.secondary)
                Text("\(c.store) · \(c.count) 件").lineLimit(1)
                Spacer()
                Text(Money.format(c.total))
            }
            .font(.system(size: 14))
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(theme.card, in: .rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(active ? theme.accent : theme.divider, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func summary(_ title: LocalizedStringKey, _ r: ReceiptData, highlight: Bool = false) -> some View {
        let theme = store.theme
        return VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 12)).foregroundStyle(theme.secondary)
            Text(r.store.isEmpty ? T("（没有店名）") : r.store).font(.system(size: 15, weight: .bold)).lineLimit(2)
            Text(Fmt.fullSec(r.date)).font(.system(size: 12)).foregroundStyle(theme.secondary)
            Text(Money.format(r.total)).font(theme.number(17))
            Text("\(r.count) 件商品").font(.system(size: 12)).foregroundStyle(theme.secondary)
            if r.mergeBackup != nil { Tag(text: "已合并", good: true) }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.card, in: .rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(highlight ? theme.accent : theme.divider, lineWidth: 1.5))
    }
}
