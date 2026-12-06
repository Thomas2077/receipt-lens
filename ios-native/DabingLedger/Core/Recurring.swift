import Foundation

/// 固定支出：每月固定某一天自动记一笔（房租、水电、话费、订阅）。
struct RecurringRule: Codable, Identifiable, Hashable {
    var id = newID()
    var name = ""
    /// 记账货币的最小单位
    var amount = 0
    /// 每月几号，最多 28，这样每个月都有这一天。
    var day = 1
    var category = "房租"
    var paymentMethod = "现金"
    /// 固定收入（每月工资）。空表示固定支出，旧数据没有这一项。收入时 paymentMethod 是收进的账户。
    var income: Bool?
    var isIncome: Bool { income == true }
    /// 从哪个月开始，写成 2026-12。
    var start = ""
    /// 已经记过的月份，写成 2026-12。删掉自动记的那一笔，也不会再补记。
    var posted: [String] = []
}

extension Store {
    private static let recurringKey = "recurringRules"

    static func loadRecurring() -> [RecurringRule] {
        guard let data = UserDefaults.standard.data(forKey: recurringKey) else { return [] }
        return (try? JSONDecoder().decode([RecurringRule].self, from: data)) ?? []
    }

    static func saveRecurring(_ rules: [RecurringRule]) {
        UserDefaults.standard.set(try? JSONEncoder().encode(rules), forKey: recurringKey)
    }

    func save(_ rule: RecurringRule) {
        var rule = rule
        if rule.start.isEmpty { rule.start = String(Fmt.day(Date()).prefix(7)) }
        if let i = recurring.firstIndex(where: { $0.id == rule.id }) { recurring[i] = rule } else { recurring.append(rule) }
        postRecurring()
    }

    func deleteRecurring(_ id: String) {
        recurring.removeAll { $0.id == id }
    }

    /// 把到期还没记的固定支出补记上。打开 App 和回到前台时调用；几个月没打开也会按各月的日期补齐。
    func postRecurring(now: Date = Date()) {
        let calendar = Calendar(identifier: .gregorian)
        for index in recurring.indices {
            var rule = recurring[index]
            guard rule.amount > 0, !rule.name.isEmpty else { continue }
            var month = Fmt.parse(rule.start + "-01")?.startOfMonth ?? now.startOfMonth
            var changed = false
            while month <= now {
                let key = String(Fmt.day(month).prefix(7))
                var parts = calendar.dateComponents([.year, .month], from: month)
                parts.day = min(28, max(1, rule.day))
                parts.hour = 12
                if let due = calendar.date(from: parts), calendar.startOfDay(for: due) <= now, !rule.posted.contains(key) {
                    if rule.isIncome {
                        save(IncomeData(amount: rule.amount, date: due, category: rule.category, note: rule.name, account: rule.paymentMethod))
                    } else {
                        var receipt = ReceiptData()
                        receipt.store = rule.name
                        receipt.date = due
                        receipt.paymentMethod = rule.paymentMethod
                        receipt.items = [ReceiptItem(originalName: rule.name, translatedName: rule.name, category: rule.category, price: rule.amount)]
                        save(receipt, confirmed: true, trackPrices: false, personal: true)
                    }
                    rule.posted.append(key)
                    changed = true
                }
                month = month.addingMonths(1)
            }
            if changed { recurring[index] = rule }
        }
    }
}
