import Charts
import SwiftUI

private struct Saved: Identifiable {
    var id: String
    var isIncome: Bool
    var title: String
    var amount: Int
}

private struct Message: Identifiable {
    let id = UUID()
    var question: String
    var answer: Answer?
    var note: String?
    var records: [Saved] = []
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: 0, y: rect.midY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}

/// 跟大饼对话：记账和查账。
struct AssistantView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var messages: [Message] = []
    @State private var input = ""
    @State private var thinking = false
    @State private var undone: Set<String> = []
    @State private var speech = SpeechInput()
    @State private var handsFree = false
    @Environment(Inbox.self) private var inbox

    var body: some View {
        let theme = store.theme
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    bubble(T("喵～我是大饼，跟我说一声就能记账，比如「午饭花了 800」。也可以问我花了多少、预算还剩多少。")
                           + (LLM.configured ? "" : "\n" + T("（还没配置模型 API Key，现在只能离线查账）")))
                    ForEach(messages) { m in
                        HStack(alignment: .top, spacing: 8) {
                            Spacer(minLength: 48)
                            Text(m.question)
                                .padding(12)
                                .foregroundStyle(theme.background)
                                .background(theme.accent, in: UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 18, bottomTrailingRadius: 18, topTrailingRadius: 6))
                            BatongAvatar()
                        }
                        ForEach(m.records) { r in
                            record(r)
                            YarnRoll()
                        }
                        if let note = m.note { Text(note).font(.caption).foregroundStyle(theme.warning) }
                        if let answer = m.answer {
                            bubble(answer.text)
                            if !answer.bars.isEmpty { chart(answer) }
                        }
                    }
                    if thinking { ProgressView() }
                    Color.clear.frame(height: 1).id("end")
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: messages.count) { withAnimation { proxy.scrollTo("end") } }
            .onChange(of: thinking) { withAnimation { proxy.scrollTo("end") } }
        }
        .safeAreaInset(edge: .bottom) { inputBar }
        .onChange(of: inbox.say, initial: true) {
            guard let text = inbox.say else { return }
            inbox.say = nil
            send(text)
        }
        .onChange(of: inbox.voice, initial: true) {
            guard inbox.voice else { return }
            inbox.voice = false
            handsFree = true
            Task { await speech.start() }
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("跟大饼对话")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("关闭") { dismiss() } }
            ToolbarItem(placement: .topBarTrailing) { CatAvatar(size: 32) }
        }
        .foregroundStyle(theme.text)
    }

    private var inputBar: some View {
        let theme = store.theme
        let asked = Set(messages.map(\.question))
        return VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(Assistant.suggestions.filter { !asked.contains($0) }.prefix(3), id: \.self) { s in
                        Button(s) { send(s) }
                            .buttonStyle(.plain)
                            .font(.system(size: 13))
                            .padding(.horizontal, 14)
                            .frame(minHeight: 40)
                            .background(theme.card, in: .capsule)
                            .overlay(Capsule().stroke(theme.divider))
                    }
                }
            }
            if !speech.heard.isEmpty { Text(speech.heard).font(.subheadline) }
            if let error = speech.error { Text(error).font(.caption).foregroundStyle(theme.warning) }
            HStack {
                TextField("跟大饼说…", text: $input)
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.send)
                    .onSubmit { send(input) }
                Button("发送", systemImage: "arrow.up.circle.fill") { send(input) }
                    .labelStyle(.iconOnly).font(.title)
                    .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty || thinking)
            }
            Group {
                if handsFree {
                    // 从小组件进来：已经在听了，说完点一下发送。
                    Button {
                        Task {
                            let text = await speech.stop()
                            handsFree = false
                            send(text)
                        }
                    } label: {
                        Text("说完点这里发送").font(.headline)
                            .foregroundStyle(theme.background)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .background(theme.accent, in: .capsule)
                    }
                } else {
                    Text(speech.listening ? "松开发送" : "按住说话")
                        .font(.headline)
                        .foregroundStyle(speech.listening ? theme.background : theme.accent)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(speech.listening ? theme.accent : theme.card, in: .capsule)
                        .overlay(Capsule().stroke(theme.accent))
                        .onLongPressGesture(minimumDuration: 60, maximumDistance: 80) {
                        } onPressingChanged: { pressing in
                            Task {
                                if pressing { await speech.start() } else { send(await speech.stop()) }
                            }
                        }
                }
            }
            .allowsHitTesting(!thinking)
        }
        .padding(12)
        .background(theme.background)
    }

    private func bubble(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            CatAvatar(size: 40)
            Text((try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text))
                .padding(12)
                .background(store.theme.card, in: UnevenRoundedRectangle(topLeadingRadius: 6, bottomLeadingRadius: 18, bottomTrailingRadius: 18, topTrailingRadius: 18))
            Spacer(minLength: 24)
        }
    }

    private func chart(_ answer: Answer) -> some View {
        Card {
            Text(answer.chartTitle ?? "").font(.caption)
            Chart(answer.bars) { bar in
                BarMark(x: .value("金额", Money.major(bar.value)), y: .value("项目", bar.label))
            }
            .frame(height: CGFloat(answer.bars.count) * 32 + 30)
        }
    }

    /// 记账卡片：猫耳、爪印章、小票撕口。
    private func record(_ r: Saved) -> some View {
        let theme = store.theme
        let gone = undone.contains(r.id)
        let receipt = r.isIncome ? nil : store.receipts.first { $0.id == r.id }
        let income = r.isIncome ? store.incomes.first { $0.id == r.id } : nil
        let category = receipt?.items.first?.category ?? income?.category ?? "其他"
        let date = receipt?.date ?? income?.date
        return HStack(alignment: .top, spacing: 8) {
            CatAvatar(size: 40)
            VStack(alignment: .leading, spacing: 8) {
                Card {
                    HStack {
                        Text("\(date.map { Fmt.monthDay($0) + " · " } ?? "")\(r.isIncome ? "收入" : "支出")")
                            .font(.caption).foregroundStyle(theme.secondary)
                        Spacer()
                        Label { Text(gone ? "已撤销" : "记好啦") } icon: { Paw(size: 13, color: theme.warning) }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(theme.warning)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .overlay(Capsule().stroke(theme.warning, lineWidth: 1.5))
                            .rotationEffect(.degrees(-8))
                    }
                    Line()
                        .stroke(theme.divider, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                        .frame(height: 2)
                    HStack(spacing: 10) {
                        Image(systemName: Self.icon(category))
                            .foregroundStyle(theme.accent)
                            .frame(width: 38, height: 38)
                            .background(theme.accent.opacity(0.12), in: .circle)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.title).font(.system(size: 15, weight: .bold)).lineLimit(1).strikethrough(gone)
                            Text(verbatim: catName(category)).font(.caption).foregroundStyle(theme.secondary)
                        }
                        Spacer()
                        Amount(value: r.amount, size: 18)
                    }
                }
                .overlay(alignment: .top) { CatEars().scaleEffect(0.7, anchor: .bottom).offset(y: -28) }
                .padding(.top, 20)
                if !gone {
                    HStack {
                        if let receipt, receipt.items.count == 1 {
                            Menu {
                                ForEach(allCategories, id: \.self) { c in Button(c) { recategorize(receipt, c) } }
                            } label: { pill("改分类") }
                        }
                        Button {
                            if r.isIncome { store.deleteIncome(r.id) } else { store.deleteReceipt(r.id) }
                            undone.insert(r.id)
                        } label: { pill("撤销") }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func pill(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.system(size: 13))
            .foregroundStyle(store.theme.text)
            .padding(.horizontal, 14)
            .frame(minHeight: 34)
            .background(store.theme.card, in: .capsule)
            .overlay(Capsule().stroke(store.theme.divider))
    }

    private func recategorize(_ receipt: ReceiptData, _ category: String) {
        var next = receipt
        next.items[0].category = category
        store.save(next, confirmed: next.isConfirmed)
    }

    private static func icon(_ category: String) -> String {
        switch category {
        case "日用品": "basket"
        case "交通": "tram.fill"
        case "服装": "tshirt"
        case "外食": "fork.knife"
        case "饮料": "cup.and.saucer"
        case "零食": "birthday.cake"
        case "食品": "carrot"
        default: "yensign.circle"
        }
    }

    private func send(_ text: String) {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !thinking else { return }
        input = ""
        // 告诉模型哪些已经记过，免得重复记。
        let history = messages.compactMap { m in
            m.answer.map { a in
                (m.question, a.text + m.records.map { "（已记账：\($0.title) \(Money.format($0.amount))）" }.joined())
            }
        }
        messages.append(Message(question: question))
        let index = messages.count - 1
        thinking = true
        let assistant = Assistant(receipts: store.receipts, budget: store.monthlyBudget) { record in
            switch record {
            case .expense(let draft):
                let r = store.save(draft, confirmed: true)
                messages[index].records.append(Saved(id: r.id, isIncome: false, title: r.items.map(\.originalName).joined(separator: "、"), amount: r.total))
            case .income(let income):
                store.save(income)
                messages[index].records.append(Saved(id: income.id, isIncome: true, title: income.note.isEmpty ? income.category : income.note, amount: income.amount))
            case .recurring(var rule):
                // 同名的更新，不重复添加。
                if let old = store.recurring.first(where: { $0.name == rule.name }) {
                    rule.id = old.id
                    rule.start = old.start
                    rule.posted = old.posted
                }
                store.save(rule)
            }
        }
        Task {
            if !LLM.configured {
                messages[index].answer = assistant.offline(question)
            } else {
                do {
                    messages[index].answer = try await assistant.ask(question, history: history)
                } catch {
                    // 已经记下账了就不要换成离线回答。
                    if messages[index].records.isEmpty {
                        messages[index].note = T("\(error.localizedDescription)（下面是离线回答，离线时不能记账）")
                        messages[index].answer = assistant.offline(question)
                    } else {
                        messages[index].note = error.localizedDescription
                        messages[index].answer = Answer(text: T("记好了，在下面。"))
                    }
                }
            }
            thinking = false
        }
    }
}
