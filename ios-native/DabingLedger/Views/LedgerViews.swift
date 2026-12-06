import SwiftUI

/// 新建 / 修改账本：名称、总预算，改的时候还能删除（默认的个人账本不在这里，删不掉）。
struct LedgerEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var ledger: Ledger
    @State private var budget = ""
    @State private var askDelete = false

    private var exists: Bool { store.ledgers.contains { $0.id == ledger.id } }

    var body: some View {
        let theme = store.theme
        let count = store.allReceipts.filter { $0.ledger == ledger.id }.count
        EditorSheet(title: exists ? "修改账本" : "新建账本",
                    disabled: ledger.name.trimmingCharacters(in: .whitespaces).isEmpty,
                    confirm: {
                        var next = ledger
                        next.name = ledger.name.trimmingCharacters(in: .whitespaces)
                        next.budget = Money.parse(budget)
                        // 新建的账本直接切过去。
                        store.save(next, select: !exists)
                    }) {
            Labeled("名称") { TextField("例如 东京旅行", text: $ledger.name).fieldBox(theme) }
            Labeled("总预算（\(Money.name(store.currency))，可以不填）") {
                TextField("例如 6000", text: $budget).keyboardType(.decimalPad).fieldBox(theme)
            }
            Text("账本是单独的一本账：里面的小票、总支出、预算都和个人账本分开。扫小票、聊天记账会记进你正在看的账本。账户余额是共用的。")
                .font(.caption).foregroundStyle(theme.secondary)
            if exists {
                Button("删除这个账本", systemImage: "trash", role: .destructive) { askDelete = true }
                    .buttonStyle(BigButtonStyle(theme: theme))
            }
        }
        .onAppear { budget = ledger.budget > 0 ? Money.input(ledger.budget) : "" }
        .confirmationDialog("删除「\(ledger.name)」？", isPresented: $askDelete, titleVisibility: .visible) {
            Button("删除账本和里面的 \(count) 张小票", role: .destructive) {
                store.deleteLedger(ledger.id)
                dismiss()
            }
        } message: { Text("删除后不能恢复。") }
    }
}

/// 设置页的「账本」：列出账本，点一个修改或删除，也可以新建。
struct LedgerSection: View {
    @Environment(Store.self) private var store
    @State private var editing: Ledger?

    var body: some View {
        let theme = store.theme
        Labeled("账本（旅行、出游等单独记的账）") {
            VStack(spacing: 8) {
                HStack {
                    Text("个人账本").font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Text("默认，不能删除").font(.caption).foregroundStyle(theme.secondary)
                }
                .padding(.horizontal, 4)
                ForEach(store.ledgers) { ledger in
                    Button { editing = ledger } label: {
                        Card {
                            HStack {
                                Text(ledger.name).font(.system(size: 15, weight: .semibold))
                                Spacer()
                                if ledger.budget > 0 { Text("预算 \(Money.format(ledger.budget))").font(.caption).foregroundStyle(theme.secondary) }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                Button("新建账本", systemImage: "plus") { editing = Ledger() }
                    .buttonStyle(BigButtonStyle(theme: theme))
            }
        }
        .sheet(item: $editing) { LedgerEditor(ledger: $0) }
    }
}
