import LocalAuthentication
import PhotosUI
import SwiftUI

/// Face ID 或手机密码验证。手机没设密码时直接放行。
@MainActor func verifyOwner(_ reason: LocalizedStringResource = "查看账户余额") async -> Bool {
    let context = LAContext()
    var error: NSError?
    guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return true }
    return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: T(reason))) ?? false
}

/// 首页的「余额」：各支付方式的余额和合计，点一个改余额。
struct AccountsCard: View {
    @Environment(Store.self) private var store
    @State private var editing: String?
    /// 默认收起、金额隐藏。
    @State private var expanded = false
    @State private var shown = false
    @Environment(\.scenePhase) private var scenePhase

    private func money(_ value: Int, size: CGFloat, code: String? = nil) -> some View {
        let theme = store.theme
        return Group {
            if shown { Amount(value: value, size: size, color: value < 0 ? theme.warning : theme.text, code: code) }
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
                        Text("余额").font(.system(size: 14, weight: .semibold))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(theme.secondary)
                            .rotationEffect(.degrees(expanded ? 180 : 0))
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(expanded ? "收起余额" : "展开余额")
                Spacer()
                if !store.accounts.isEmpty {
                    Text("合计").font(.caption).foregroundStyle(theme.secondary)
                    money(store.netWorth, size: 14)
                    Button {
                        if shown { shown = false } else { Task { shown = await verifyOwner() } }
                    } label: {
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
        .task(id: store.accounts) { await store.refreshRates() }
        // 离开 App 就重新隐藏，下次看要再验证。
        .onChange(of: scenePhase) { if scenePhase != .active { shown = false } }
    }

    @ViewBuilder private func rows(_ theme: Theme) -> some View {
        Group {
            VStack(spacing: 12) {
                // 已经设过余额的账户，换了语言也继续显示。
                ForEach(paymentMethods + store.accounts.map(\.name).filter { !paymentMethods.contains($0) }, id: \.self) { name in
                    let account = store.accounts.first { $0.name == name }
                    Button {
                        // 编辑窗口里会露出余额，没验证过就先验证。
                        Task {
                            var allowed = shown
                            if !allowed { allowed = await verifyOwner() }
                            if allowed { shown = true; editing = name }
                        }
                    } label: {
                        HStack(spacing: 10) {
                            PayIcon(name: name)
                            Text(name).font(.system(size: 14))
                            Spacer()
                            if let account {
                                VStack(alignment: .trailing, spacing: 1) {
                                    money(store.currentBalance(account), size: 14, code: store.nativeCode(account))
                                    // 账户货币和显示货币不同时，下面再按今天的汇率换算一行。
                                    if let d = store.displayBalance(account) {
                                        HStack(spacing: 2) {
                                            Text("≈").font(.system(size: 11)).foregroundStyle(theme.secondary)
                                            money(d.value, size: 11, code: d.code)
                                        }
                                    }
                                }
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
    @State private var picked: PhotosPickerItem?
    @State private var reading = false
    @State private var readError: String?
    /// 账户自己的货币，和换算后显示的货币。
    @State private var native = ""
    @State private var shownCode = ""
    @State private var rateFailed = false
    @State private var retry = 0

    private var value: Int? {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, t.contains(where: { $0.isNumber }), !native.isEmpty else { return nil }
        let amount = Money.minor(Double(t.filter { $0.isNumber || $0 == "." }) ?? 0, native)
        return t.hasPrefix("-") || t.hasPrefix("－") ? -amount : amount
    }

    var body: some View {
        let theme = store.theme
        let exists = store.accounts.contains { $0.name == name }
        EditorSheet(title: "\(name)的余额", disabled: value == nil,
                    delete: exists ? { store.removeAccount(name) } : nil,
                    confirm: { if let value { store.setBalance(name, to: value, currency: native, display: shownCode) } }) {
            Labeled("账户的货币") {
                Chips(options: Money.all.map(\.name), selected: { $0 == Money.name(native) }) { picked in
                    if let code = Money.all.first(where: { $0.name == picked })?.code { native = code }
                }
            }
            Labeled("现在的余额（\(Money.name(native))）") {
                TextField("0", text: $text).keyboardType(.numbersAndPunctuation).fieldBox(theme)
            }
            Labeled("换算成哪个货币显示（默认是设置里的记账货币）") {
                Chips(options: Money.all.map(\.name), selected: { $0 == Money.name(shownCode) }) { picked in
                    if let code = Money.all.first(where: { $0.name == picked })?.code { shownCode = code }
                }
            }
            if native != shownCode {
                Labeled("今日汇率") {
                    Card {
                        if let rate = store.rate(native, shownCode) {
                            HStack {
                                Text("1 \(Money.name(native))").font(.system(size: 14))
                                Spacer()
                                Text("= \(rate < 1 ? String(format: "%.4f", rate) : String(format: "%.2f", rate)) \(Money.name(shownCode))")
                                    .font(.system(size: 14, weight: .semibold))
                            }
                            if let amount = value {
                                Divider().overlay(theme.divider)
                                HStack {
                                    Text("这笔余额约合").font(.system(size: 14))
                                    Spacer()
                                    Text(Money.format(Money.minor(Money.major(amount, native) * rate, shownCode), code: shownCode))
                                        .font(.system(size: 16, weight: .bold))
                                }
                            }
                        } else if rateFailed {
                            HStack {
                                Text("没拿到汇率，检查一下网络").font(.system(size: 14)).foregroundStyle(theme.warning)
                                Spacer()
                                Button("重试") { retry += 1 }.font(.system(size: 14, weight: .semibold))
                            }
                        } else {
                            HStack(spacing: 8) {
                                ProgressView()
                                Text("正在获取汇率…").font(.system(size: 14)).foregroundStyle(theme.secondary)
                            }
                        }
                    }
                }
            }
            PhotosPicker(selection: $picked, matching: .images) {
                Label(reading ? "正在读取…" : "从截图读取余额", systemImage: "camera.viewfinder")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(BigButtonStyle(theme: theme))
            .disabled(reading)
            if let readError { Text(readError).font(.caption).foregroundStyle(theme.warning) }
            Text("从现在开始，用「\(name)」记的支出会自动扣。比现在更早的小票不会算进去。")
                .font(.caption).foregroundStyle(theme.secondary)
        }
        .onChange(of: picked) {
            guard let item = picked else { return }
            reading = true
            readError = nil
            Task {
                defer { reading = false; picked = nil }
                do {
                    guard let data = try await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                        throw AppError("图片读取失败")
                    }
                    let number = try await BalanceReader.read(image, account: name)
                    text = Money.plain(number)
                } catch {
                    readError = error.localizedDescription
                }
            }
        }
        .onAppear {
            if let a = store.accounts.first(where: { $0.name == name }) {
                native = store.nativeCode(a)
                shownCode = store.displayCode(a)
                let v = store.currentBalance(a)
                text = (v < 0 ? "-" : "") + Money.plain(Money.major(abs(v), native))
            } else {
                native = Account.defaultCurrency(name) ?? store.currency
                shownCode = store.currency
            }
        }
        // 选的货币一变就重新取这一对的汇率（新账户还没保存，不会被统一刷新带上）。
        .task(id: "\(native)>\(shownCode)#\(retry)") {
            guard !native.isEmpty, !shownCode.isEmpty, native != shownCode else { return }
            rateFailed = false
            if await !store.fetchRate(native, shownCode), store.rate(native, shownCode) == nil { rateFailed = true }
        }
    }
}
