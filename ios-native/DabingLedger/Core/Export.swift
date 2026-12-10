import Foundation

extension Store {
    /// 导出 CSV：每件商品一行，收入一笔一行，用 Excel / Numbers 能直接打开。
    func exportCSV() throws -> URL {
        func cell(_ text: String) -> String {
            text.contains(where: { ",\"\n".contains($0) }) ? "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : text
        }
        let header = [T("日期"), T("类型"), T("店铺"), T("分类"), T("名称"), T("数量"), "\(T("金额"))(\(Money.name(currency)))",
                      T("支付方式"), T("备注"), T("账本")]
        var lines = [header.map(cell).joined(separator: ",")]
        for r in allReceipts.sorted(by: { $0.date < $1.date }) {
            let book = ledgers.first { $0.id == r.ledger }?.name ?? catName("个人账本")
            for i in r.items {
                lines.append([Fmt.day(r.date), catName("支出"), r.store, catName(i.category), i.translatedName.isEmpty ? i.originalName : i.translatedName,
                              String(i.quantity), Money.input(i.price), r.paymentMethod, "", book].map(cell).joined(separator: ","))
            }
            // 税单独一行，这样表格里每张小票加起来和合计一致。
            if r.tax != 0 {
                lines.append([Fmt.day(r.date), catName("支出"), r.store, catName("税"), T("消费税"), "1", Money.input(r.tax), r.paymentMethod, "", book].map(cell).joined(separator: ","))
            }
        }
        for n in incomes.sorted(by: { $0.date < $1.date }) {
            lines.append([Fmt.day(n.date), catName("收入"), "", catName(n.category), "", "1", Money.input(n.amount), "", n.note, catName("个人账本")].map(cell).joined(separator: ","))
        }
        let url = URL.temporaryDirectory.appending(path: "记账_\(Fmt.day(Date())).csv")
        // 开头的 BOM 让 Excel 正确显示中文。
        try Data(("\u{FEFF}" + lines.joined(separator: "\n") + "\n").utf8).write(to: url)
        return url
    }

    /// 每天第一次打开时自动备份一份到「文件」App 里的「大饼记账」文件夹，只留最近 7 份。
    func autoBackup() {
        let key = "lastAutoBackup"
        // 备份内容变丰富后（加了账户、固定收支、预算），当天已经备份过的也再备一次。
        let today = Fmt.day(Date()) + "_2"
        guard UserDefaults.standard.string(forKey: key) != today, !receipts.isEmpty || !incomes.isEmpty else { return }
        let folder = URL.documentsDirectory.appending(path: "自动备份")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let made = try exportBackup(includeImages: false)
            let target = folder.appending(path: "auto_\(today).json")
            try? FileManager.default.removeItem(at: target)
            try FileManager.default.moveItem(at: made, to: target)
            let old = (try FileManager.default.contentsOfDirectory(atPath: folder.path)).sorted().dropLast(7)
            for name in old { try? FileManager.default.removeItem(at: folder.appending(path: name)) }
            UserDefaults.standard.set(today, forKey: key)
        } catch {}
    }
}
