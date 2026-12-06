import Foundation

/// 账户：现金、信用卡、PayPay 等。存的是「设置余额那一刻」的数，之后的支出按支付方式自动扣。
struct Account: Codable, Identifiable, Hashable {
    var name: String
    /// 记账货币的最小单位，信用卡欠款写成负数。
    var balance: Int
    var since: Date
    var id: String { name }
}

extension Store {
    static func loadAccounts() -> [Account] {
        guard let data = UserDefaults.standard.data(forKey: "accounts") else { return [] }
        let decoder = JSONDecoder()
        return (try? decoder.decode([Account].self, from: data)) ?? []
    }

    static func saveAccounts(_ accounts: [Account]) {
        UserDefaults.standard.set(try? JSONEncoder().encode(accounts), forKey: "accounts")
    }

    /// 现在的余额：设置时的数，减去之后用这个支付方式花掉的。
    func currentBalance(_ account: Account) -> Int {
        let spent = receipts.filter { $0.paymentMethod == account.name && $0.date > account.since }.reduce(0) { $0 + $1.total }
        let earned = incomes.filter { $0.account == account.name && $0.date > account.since }.reduce(0) { $0 + $1.amount }
        return account.balance - spent + earned
    }

    var netWorth: Int { accounts.reduce(0) { $0 + currentBalance($1) } }

    /// 把某个账户的余额改成这个数（从现在开始算）。
    func setBalance(_ name: String, to value: Int) {
        let next = Account(name: name, balance: value, since: Date())
        if let i = accounts.firstIndex(where: { $0.name == name }) { accounts[i] = next } else { accounts.append(next) }
    }

    func removeAccount(_ name: String) {
        accounts.removeAll { $0.name == name }
    }
}
