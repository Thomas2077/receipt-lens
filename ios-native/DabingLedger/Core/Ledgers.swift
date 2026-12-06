import Foundation

/// 账本：旅行、出游这类单独记的一本账。默认的个人账本不在这里，它就是原来的全部功能。
struct Ledger: Codable, Identifiable, Hashable {
    var id = newID()
    var name = ""
    /// 这个账本的总预算（记账货币的最小单位），0 表示不设。
    var budget = 0
    /// 打开后，这个账本的支出也算进个人账本（首页、统计、明细里都能看到）。默认关，两本账互相隔离。
    var inPersonal: Bool?
    var includedInPersonal: Bool { inPersonal == true }
}

extension Store {
    static func loadLedgers() -> [Ledger] {
        guard let data = UserDefaults.standard.data(forKey: "ledgers") else { return [] }
        return (try? JSONDecoder().decode([Ledger].self, from: data)) ?? []
    }

    static func saveLedgers(_ ledgers: [Ledger]) {
        UserDefaults.standard.set(try? JSONEncoder().encode(ledgers), forKey: "ledgers")
    }

    /// 正在看的账本；个人账本是 nil。
    var activeLedger: Ledger? { ledgers.first { $0.id == currentLedger } }

    func save(_ ledger: Ledger, select: Bool = false) {
        if let i = ledgers.firstIndex(where: { $0.id == ledger.id }) { ledgers[i] = ledger } else { ledgers.append(ledger) }
        if select { currentLedger = ledger.id }
    }

    /// 删除账本，连里面的小票一起删。个人账本删不掉。
    func deleteLedger(_ id: String) {
        deleteReceipts(inLedger: id)
        ledgers.removeAll { $0.id == id }
        if currentLedger == id { currentLedger = nil }
    }
}
