import Foundation
import WidgetKit

extension Store {
    static let appGroup = "group.com.receiptlens.app.cc34ce.native"

    /// 把今天的笔数和金额写给小组件看，并让小组件刷新。
    func publishToday() {
        guard let shared = UserDefaults(suiteName: Self.appGroup) else { return }
        // 只统计个人账本。
        let included = Set(ledgers.filter(\.includedInPersonal).map(\.id))
        let today = allReceipts.filter { ($0.ledger == nil || included.contains($0.ledger!)) && Calendar.current.isDateInToday($0.date) }
        shared.set(today.count, forKey: "todayCount")
        shared.set(Money.format(today.reduce(0) { $0 + $1.total }), forKey: "todayAmount")
        shared.set(Fmt.day(Date()), forKey: "todayDay")
        WidgetCenter.shared.reloadAllTimelines()
    }
}
