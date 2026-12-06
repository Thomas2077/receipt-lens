import Foundation

/// 账户：现金、信用卡、PayPay、支付宝、微信等。存的是「设置余额那一刻」的数，之后的支出按支付方式自动扣。
struct Account: Codable, Identifiable, Hashable {
    var name: String
    /// 账户自己的货币的最小单位（微信、支付宝是人民币），信用卡欠款写成负数。
    var balance: Int
    var since: Date
    /// 账户本身的货币，空表示和记账货币一样。
    var currency: String?
    /// 额外换算成哪个货币显示，空表示记账货币。
    var display: String?
    var id: String { name }

    /// 新建账户时的默认货币：支付宝、微信是人民币，PayPay 是日元，其余跟记账货币。
    static func defaultCurrency(_ name: String) -> String? {
        switch name {
        case "支付宝", "微信": "CNY"
        case "PayPay": "JPY"
        default: nil
        }
    }
}

extension Store {
    static func loadAccounts() -> [Account] {
        guard let data = UserDefaults.standard.data(forKey: "accounts") else { return [] }
        return (try? JSONDecoder().decode([Account].self, from: data)) ?? []
    }

    static func saveAccounts(_ accounts: [Account]) {
        UserDefaults.standard.set(try? JSONEncoder().encode(accounts), forKey: "accounts")
    }

    func nativeCode(_ account: Account) -> String { account.currency ?? currency }
    func displayCode(_ account: Account) -> String { account.display ?? currency }

    // MARK: 汇率

    /// 把 from 换成 to 的汇率；还没拿到就返回 nil。
    func rate(_ from: String, _ to: String) -> Double? {
        if from == to { return 1 }
        if let r = fxRates["\(from)>\(to)"] { return r }
        if let r = fxRates["\(to)>\(from)"], r > 0 { return 1 / r }
        return nil
    }

    /// 取某一对货币今天的汇率，成功返回 true。
    func fetchRate(_ from: String, _ to: String) async -> Bool {
        guard from != to else { return true }
        guard let r = await Rates.fetch(from: from, to: to) else { return false }
        fxRates["\(from)>\(to)"] = r
        return true
    }

    /// 取今天的汇率。账户里用到的货币对都拉一遍，失败就沿用上次的。
    func refreshRates() async {
        var pairs = Set<String>()
        for a in accounts {
            let native = nativeCode(a)
            for other in [displayCode(a), currency] where other != native { pairs.insert("\(native)>\(other)") }
        }
        // 各币种对同时查，结果一次写回。
        let fetched = await withTaskGroup(of: (String, Double?).self) { group in
            for pair in pairs {
                let parts = pair.split(separator: ">").map(String.init)
                group.addTask { (pair, await Rates.fetch(from: parts[0], to: parts[1])) }
            }
            var out: [String: Double] = [:]
            for await (pair, rate) in group { if let rate { out[pair] = rate } }
            return out
        }
        if !fetched.isEmpty { fxRates.merge(fetched) { $1 } }
    }

    // MARK: 余额

    /// 现在的余额（账户自己的货币）：设置时的数，减去之后用这个支付方式花掉的，加上收进来的。
    func currentBalance(_ account: Account) -> Int {
        let native = nativeCode(account)
        var spent = 0.0
        // 账户是共用的钱包，所有账本的支出都要扣。
        for r in allReceipts where r.paymentMethod == account.name && r.date > account.since {
            if let fx = r.fx, fx.code == native, let original = r.origTotal {
                spent += original
            } else if let rate = rate(currency, native) {
                spent += Money.major(r.total) * rate
            }
        }
        var earned = 0.0
        for i in incomes where i.account == account.name && i.date > account.since {
            if let orig = i.orig, orig.code == native { earned += orig.amount }
            else if let rate = rate(currency, native) { earned += Money.major(i.amount) * rate }
        }
        return account.balance - Money.minor(spent, native) + Money.minor(earned, native)
    }

    /// 换成显示货币的余额；汇率还没拿到时为 nil。
    func displayBalance(_ account: Account) -> (value: Int, code: String)? {
        let native = nativeCode(account), shown = displayCode(account)
        guard native != shown, let r = rate(native, shown) else { return nil }
        return (Money.minor(Money.major(currentBalance(account), native) * r, shown), shown)
    }

    /// 合计，用记账货币。某个账户的汇率还没拿到就先不算它。
    var netWorth: Int {
        accounts.reduce(0) { sum, a in
            let native = nativeCode(a)
            guard let r = rate(native, currency) else { return sum }
            return sum + Money.minor(Money.major(currentBalance(a), native) * r)
        }
    }

    /// 把某个账户的余额改成这个数（从现在开始算）。
    func setBalance(_ name: String, to value: Int, currency code: String, display: String?) {
        let next = Account(name: name, balance: value, since: Date(),
                           currency: code == currency ? nil : code,
                           display: display == currency ? nil : display)
        if let i = accounts.firstIndex(where: { $0.name == name }) { accounts[i] = next } else { accounts.append(next) }
    }

    func removeAccount(_ name: String) {
        accounts.removeAll { $0.name == name }
    }
}
