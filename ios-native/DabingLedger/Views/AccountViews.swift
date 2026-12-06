import SwiftUI

/// 首页的「账户」：各支付方式的余额和合计，点一个改余额。
struct AccountsCard: View {
    @Environment(Store.self) private var store
    @State private var editing: String?
    /// 默认收起、金额隐藏。
    @State private var expanded = false
    @State private var shown = false

    private func money(_ value: Int, size: CGFloat) -> some View {
        let theme = store.theme
        return Group {
            if shown { Amount(value: value, size: size, color: value < 0 ? theme.warning : theme.text) }
            else { Text("＊＊＊＊").font(.system(size: size, weight: .bold)).foregroundStyle(theme.secondary) }
        }
    }

    var body: some View {
        let theme = store.theme
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button {
                    withAnimation(.easeInOut(duration: 0.22)) { expanded.toggle() }
                } label: {
                    HStack(spacing: 6) {
                        Text("账户").font(.system(size: 14, weight: .semibold))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(theme.secondary)
                            .rotationEffect(.degrees(expanded ? 180 : 0))
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(expanded ? "收起账户" : "展开账户")
                Spacer()
                if !store.accounts.isEmpty {
                    Text("合计").font(.caption).foregroundStyle(theme.secondary)
                    money(store.netWorth, size: 14)
                    Button { shown.toggle() } label: {
                        Image(systemName: shown ? "eye" : "eye.slash").font(.system(size: 15)).foregroundStyle(theme.secondary)
                            .frame(width: 32, height: 32).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(shown ? "隐藏金额" : "显示金额")
                }
            }
            if expanded { rows(theme) }
        }
        .sheet(item: $editing) { AccountEditor(name: $0) }
    }

    @ViewBuilder private func rows(_ theme: Theme) -> some View {
        Group {
            VStack(spacing: 12) {
                // 已经设过余额的账户，换了语言也继续显示。
                ForEach(paymentMethods + store.accounts.map(\.name).filter { !paymentMethods.contains($0) }, id: \.self) { name in
                    let account = store.accounts.first { $0.name == name }
                    Button { editing = name } label: {
                        HStack(spacing: 10) {
                            PayIcon(name: name)
                            Text(name).font(.system(size: 14))
                            Spacer()
                            if let account {
                                money(store.currentBalance(account), size: 14)
                            } else {
                                Image(systemName: "pencil").font(.system(size: 14)).foregroundStyle(theme.secondary)
                                    .accessibilityLabel("设置余额")
                            }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 4)
            Text("设好余额后，用这个支付方式记的支出会自动扣掉，选了这个账户的收入会自动加上。信用卡可以填负数表示欠款。")
                .font(.caption).foregroundStyle(theme.secondary)
        }
        // 只淡入淡出，不要位移，收起时才不会和下面的内容叠出重影。
        .transition(.opacity)
    }
}

/// 支付方式的像素小图标：和分类图标同一套画法，支付宝、微信、PayPay 用各自的代表色。
struct PayIcon: View {
    let name: String
    var size: CGFloat = 26

    var body: some View {
        SpriteIcon(category: name, size: size)
    }
}

extension String: @retroactive Identifiable { public var id: String { self } }

struct AccountEditor: View {
    @Environment(Store.self) private var store
    let name: String
    @State private var text = ""

    private var value: Int? {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return nil }
        let amount = Money.parse(t)
        if amount == 0 && !t.contains(where: { $0.isNumber }) { return nil }
        return t.hasPrefix("-") || t.hasPrefix("－") ? -amount : amount
    }

    var body: some View {
        let theme = store.theme
        let exists = store.accounts.contains { $0.name == name }
        EditorSheet(title: "\(name)的余额", disabled: value == nil,
                    delete: exists ? { store.removeAccount(name) } : nil,
                    confirm: { if let value { store.setBalance(name, to: value) } }) {
            Labeled("现在的余额（\(Money.name(store.currency))）") {
                TextField("0", text: $text).keyboardType(.numbersAndPunctuation).fieldBox(theme)
            }
            Text("从现在开始，用「\(name)」记的支出会自动扣。比现在更早的小票不会算进去。")
                .font(.caption).foregroundStyle(theme.secondary)
        }
        .onAppear {
            if let a = store.accounts.first(where: { $0.name == name }) {
                let v = store.currentBalance(a)
                text = (v < 0 ? "-" : "") + Money.input(abs(v))
            }
        }
    }
}
