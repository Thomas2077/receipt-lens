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

/// 跟大饼对话：记账和查账。
struct AssistantView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var messages: [Message] = []
    @State private var input = ""
    @State private var thinking = false
    @State private var undone: Set<String> = []
    @State private var speech = SpeechInput()

    var body: some View {
        let theme = store.theme
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    bubble("喵～我是大饼，跟我说一声就能记账，比如「午饭花了 800」。也可以问我花了多少、预算还剩多少。"
                           + (Claude.configured ? "" : "\n（还没配置 Claude API Key，现在只能离线查账）"))
                    ForEach(messages) { m in
                        Text(m.question)
                            .padding(12)
                            .foregroundStyle(theme.background)
                            .background(theme.accent, in: UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 18, bottomTrailingRadius: 6, topTrailingRadius: 18))
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        if let note = m.note { Text(note).font(.caption).foregroundStyle(theme.warning) }
                        if let answer = m.answer {
                            bubble(answer.text)
                            if !answer.bars.isEmpty { chart(answer) }
                        }
                        ForEach(m.records) { record($0) }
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
                .allowsHitTesting(!thinking)
        }
        .padding(12)
        .background(theme.background)
    }

    private func bubble(_ text: String) -> some View {
        Text((try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text))
            .padding(12)
            .background(store.theme.card, in: UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 6, bottomTrailingRadius: 18, topTrailingRadius: 18))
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

    private func record(_ r: Saved) -> some View {
        Card {
            HStack {
                VStack(alignment: .leading) {
                    Text(undone.contains(r.id) ? "已撤销" : r.isIncome ? "记了一笔收入" : "记了一笔支出").font(.caption)
                    Text(r.title).lineLimit(1).strikethrough(undone.contains(r.id))
                }
                Spacer()
                Amount(value: r.amount)
                if !undone.contains(r.id) {
                    Button("撤销") {
                        if r.isIncome { store.deleteIncome(r.id) } else { store.deleteReceipt(r.id) }
                        undone.insert(r.id)
                    }
                }
            }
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
            }
        }
        Task {
            if !Claude.configured {
                messages[index].answer = assistant.offline(question)
            } else {
                do {
                    messages[index].answer = try await assistant.ask(question, history: history)
                } catch {
                    // 已经记下账了就不要换成离线回答。
                    if messages[index].records.isEmpty {
                        messages[index].note = "\(error.localizedDescription)（下面是离线回答，离线时不能记账）"
                        messages[index].answer = assistant.offline(question)
                    } else {
                        messages[index].note = error.localizedDescription
                        messages[index].answer = Answer(text: "记好了，在下面。")
                    }
                }
            }
            thinking = false
        }
    }
}
