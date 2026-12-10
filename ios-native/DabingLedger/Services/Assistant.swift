import Foundation

struct ChartBar: Identifiable {
    var label: String
    var value: Int
    var id: String { label }
}

struct Answer {
    var text: String
    var chartTitle: String?
    var bars: [ChartBar] = []
}

enum ChatRecord {
    case expense(ReceiptData)
    case income(IncomeData)
    case recurring(RecurringRule)
}

/// 大饼：模型决定调用哪个工具，工具在手机上算，模型只拿到结果。
@MainActor struct Assistant {
    let receipts: [ReceiptData]
    let budget: Int
    var record: (ChatRecord) -> Void

    static var suggestions: [String] { [T("这个月零食花了多少？"), T("哪家超市最常去？"), T("外食怎么省一点？"), T("这个月还能花多少？")] }

    private var tools: [JSON] {
        func tool(_ name: String, _ description: String, _ properties: JSON, required: [String] = []) -> JSON {
            ["name": name, "description": description, "input_schema": object(properties, required: required)]
        }
        let offset = field("integer", "0 = 本月，-1 = 上个月")
        let date = field("string", "日期 YYYY-MM-DD；用户没说就不填")
        let item = object([
            "name": field("string", "花销的名称，用\(Lang.current.modelName)"), "category": field("string", values: allCategories),
            "amount": field("number", "这一项的总金额（元）"), "quantity": field("integer"),
        ], required: ["name", "category", "amount"])
        return [
            tool("get_month_overview", "查某个月总支出、预算、各大类金额", ["month_offset": offset]),
            tool("search_items", "按关键词（中文名、日文名、分类标签、大类）搜商品。不给 month_offset 查全部记录",
                 ["keyword": field("string"), "month_offset": offset], required: ["keyword"]),
            tool("compare_stores", "各店铺去的次数和花费。不给 month_offset 统计全部", ["month_offset": offset]),
            tool("query_price", "查某样商品的单价变化和各店价格", ["keyword": field("string")], required: ["keyword"]),
            tool("list_receipts", "列出金额最大的小票。不给 month_offset 查全部",
                 ["month_offset": offset, "keyword": field("string", "店名或商品")]),
            tool("add_expense", "记一笔支出。只在用户明确说花了钱并给出金额时用",
                 ["store": field("string"), "date": date, "currency": field("string", "用户明确说了别的币种才填"),
                  "items": ["type": "array", "items": item] as JSON], required: ["items"]),
            tool("add_income", "记一笔收入。只在用户明确说收到钱并给出金额时用",
                 ["amount": field("number"), "category": field("string", values: incomeCategories), "date": date, "note": field("string")],
                 required: ["amount", "category"]),
            tool("add_recurring", "设一条每月自动记账的固定支出（房租、话费、订阅）。只在用户明确说每月固定要花某笔钱并给出金额时用；同名的会更新",
                 ["name": field("string", "例如 房租"), "amount": field("number", "每月金额（元）"),
                  "day": field("integer", "每月几号，1 到 28"), "category": field("string", values: allCategories),
                  "payment_method": field("string", values: allPaymentMethods)],
                 required: ["name", "amount", "day"]),
        ]
    }

    private var system: String {
        let months = Set(receipts.map { Fmt.yearMonth($0.date) }).sorted().joined(separator: "、")
        return """
        你是「大饼记账」App 里的小猫「大饼」，用聊天帮用户记账、查账，语气亲切。
        用户说花了钱或收到钱时直接调用 add_expense / add_income，再用一句话说记了什么。语音输入可能有错别字；金额不清楚就先问。只记这一条消息里说的账。用户说每月固定要花的钱（房租、话费等）就调用 add_recurring，几号或金额没说就先问，设好后一句话说明每月几号自动记多少。
        记账货币是\(Money.name(Money.home))（\(Money.home)），工具返回的金额都是这个货币（单位：元）。今天是 \(Fmt.day(Date()))。
        一共 \(receipts.count) 张小票，有记录的月份：\(months)。
        涉及金额、次数、价格的内容都先查工具，不要估算。用\(Lang.current.modelName)回答 1 到 3 句，金额写成 \(Money.homeInfo.symbol)3,420 并用 **…** 加粗，不要标题、列表、表格。和记账无关的问题简单说明你只能记账查账。
        """
    }

    private func amount(_ minor: Int) -> Double { Money.major(minor) }

    private func list(_ input: JSON) -> [ReceiptData] {
        guard let offset = (input["month_offset"] as? NSNumber)?.intValue else { return receipts }
        return Stats.receipts(receipts, in: Date().addingMonths(offset))
    }

    private func run(_ name: String, _ input: JSON, _ answer: inout Answer) async -> Any {
        let keyword = input["keyword"] as? String ?? ""
        switch name {
        case "get_month_overview":
            let month = Date().addingMonths((input["month_offset"] as? NSNumber)?.intValue ?? 0)
            let total = Stats.total(receipts, in: month)
            let groups = Stats.groupTotals(Stats.receipts(receipts, in: month)).sorted { $0.value > $1.value }
            answer.chartTitle = T("\(Fmt.month(month)) · 各分类")
            answer.bars = groups.map { ChartBar(label: $0.key, value: $0.value) }
            return ["total": amount(total), "budget": amount(budget), "remaining": amount(budget - total),
                    "by_group": Dictionary(uniqueKeysWithValues: groups.map { ($0.key, amount($0.value)) })] as JSON
        case "search_items":
            let hits = list(input).flatMap { r in r.items.filter { $0.matches(keyword) }.map { (r, $0) } }
            let byMonth = Dictionary(grouping: hits, by: { $0.0.date.startOfMonth })
                .map { ($0.key, $0.value.reduce(0) { $0 + $1.1.price }) }.sorted { $0.0 > $1.0 }
            answer.chartTitle = T("\(keyword) · 按月份")
            answer.bars = byMonth.prefix(6).map { ChartBar(label: Fmt.yearMonth($0.0), value: $0.1) }
            return ["found": hits.count, "total": amount(hits.reduce(0) { $0 + $1.1.price }),
                    "items": hits.prefix(20).map { r, i in
                        ["date": Fmt.day(r.date), "store": r.store, "name": i.originalName, "chinese": i.translatedName, "amount": amount(i.price)] as JSON
                    }] as JSON
        case "compare_stores":
            let visits = Array(Stats.storeVisits(list(input)).prefix(6))
            answer.chartTitle = T("各店铺花费")
            answer.bars = visits.map { ChartBar(label: $0.store, value: $0.total) }
            return visits.map { ["store": $0.store, "visits": $0.visits, "total": amount($0.total)] as JSON }
        case "query_price":
            let k = normalized(keyword)
            guard let p = Stats.products(receipts).first(where: { normalized($0.name + $0.chineseName + $0.category).contains(k) }) else {
                return ["found": false]
            }
            let shown = Stats.display(p)
            let stores = Stats.cheapest(shown.history)
            answer.chartTitle = T("\(p.name) · 各店价格")
            answer.bars = stores.map { ChartBar(label: $0.store, value: $0.price) }
            return ["name": p.name, "chinese": p.chineseName, "times": shown.history.count,
                    "latest": shown.history.last.map { amount($0.price) } ?? 0,
                    "change": Stats.priceChange(shown.history, anchor: shown.anchor) ?? 0,
                    "by_store": stores.map { ["store": $0.store, "price": amount($0.price)] as JSON }] as JSON
        case "list_receipts":
            return list(input)
                .filter { r in keyword.isEmpty || normalized(r.store).contains(normalized(keyword)) || r.items.contains { $0.matches(keyword) } }
                .sorted { $0.total > $1.total }.prefix(10)
                .map { ["store": $0.store, "date": Fmt.day($0.date), "total": amount($0.total)] as JSON }
        case "add_expense":
            let items = input["items"] as? [JSON] ?? []
            guard !items.isEmpty, items.allSatisfy({ (($0["amount"] as? NSNumber)?.doubleValue ?? 0) > 0 }) else {
                return "没有记：金额不清楚。"
            }
            let date = day(input["date"])
            let code = (input["currency"] as? String)?.uppercased() ?? Money.home
            guard let rate = await Rates.fetch(from: code, to: Money.home, date: date) else { return "没有记：拿不到汇率。" }
            var d = ReceiptData()
            d.store = input["store"] as? String ?? "随手记"
            d.date = date
            if code != Money.home { d.fx = Fx(code: code, rate: rate) }
            d.items = items.map { i in
                let value = (i["amount"] as? NSNumber)?.doubleValue ?? 0
                let name = i["name"] as? String ?? "花销"
                return ReceiptItem(originalName: name, translatedName: name, category: i["category"] as? String ?? "其他",
                                   price: Money.minor(value * rate), quantity: max(1, (i["quantity"] as? NSNumber)?.intValue ?? 1),
                                   origPrice: code != Money.home ? value : nil)
            }
            record(.expense(d))
            return "已经记好了。"
        case "add_income":
            let value = (input["amount"] as? NSNumber)?.doubleValue ?? 0
            guard value > 0 else { return "没有记：金额不清楚。" }
            record(.income(IncomeData(amount: Money.minor(value), date: day(input["date"]),
                                      category: input["category"] as? String ?? "其他", note: input["note"] as? String ?? "")))
            return "已经记好了。"
        case "add_recurring":
            let value = (input["amount"] as? NSNumber)?.doubleValue ?? 0
            let name = (input["name"] as? String ?? "").trimmingCharacters(in: .whitespaces)
            guard value > 0, !name.isEmpty else { return "没有设：名称或金额不清楚。" }
            var rule = RecurringRule()
            rule.name = name
            rule.amount = Money.minor(value)
            rule.day = min(28, max(1, (input["day"] as? NSNumber)?.intValue ?? 1))
            rule.category = input["category"] as? String ?? (allCategories.contains(name) ? name : "房租")
            rule.paymentMethod = input["payment_method"] as? String ?? "现金"
            record(.recurring(rule))
            return "已经设好，每月 \(rule.day) 号自动记。"
        default:
            return "没有这个工具"
        }
    }

    private func day(_ value: Any?) -> Date {
        guard let d = (value as? String).flatMap(Fmt.parse), !Calendar.current.isDateInToday(d) else { return Date() }
        return d
    }

    func ask(_ question: String, history: [(String, String)]) async throws -> Answer {
        var messages: [JSON] = history.suffix(4).flatMap {
            [["role": "user", "content": $0.0], ["role": "assistant", "content": $0.1]] as [JSON]
        }
        messages.append(["role": "user", "content": question])
        var answer = Answer(text: "")
        for _ in 0..<6 {
            let response = try await LLM.send([
                "max_tokens": 8000, "output_config": ["effort": "low"],
                "system": system, "tools": tools, "messages": messages,
            ])
            let blocks = response["content"] as? [JSON] ?? []
            if response["stop_reason"] as? String == "refusal" { throw AppError("这个问题我回答不了，换个问法试试吧。") }
            if response["stop_reason"] as? String != "tool_use" {
                answer.text = blocks.compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }
                    .joined().trimmingCharacters(in: .whitespacesAndNewlines)
                if answer.text.isEmpty { break }
                return answer
            }
            var results: [JSON] = []
            for block in blocks where block["type"] as? String == "tool_use" {
                let output = await run(block["name"] as? String ?? "", block["input"] as? JSON ?? [:], &answer)
                let text = (output as? String)
                    ?? (try? JSONSerialization.data(withJSONObject: output)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
                results.append(["type": "tool_result", "tool_use_id": block["id"] as? String ?? "", "content": text])
            }
            messages.append(["role": "assistant", "content": blocks])
            messages.append(["role": "user", "content": results])
        }
        throw AppError("没有拿到回答，再问一次试试。")
    }

    // MARK: - 离线回答（只能查账）

    func offline(_ question: String) -> Answer {
        let q = question.filter { !$0.isWhitespace }
        let lastMonth = q.contains("上个月") || q.contains("上月")
        let month = Date().addingMonths(lastMonth ? -1 : 0)
        let name = Fmt.month(month)
        func bold(_ v: Int) -> String { "**\(Money.format(v))**" }

        if ["预算", "还能花", "剩多少", "还剩"].contains(where: q.contains) {
            let spent = Stats.total(receipts, in: Date())
            let days = Calendar.current.range(of: .day, in: .month, for: Date())!.count - Date().dayNumber + 1
            let left = budget - spent
            return Answer(text: left >= 0
                ? "这个月预算 \(bold(budget))，已经花了 \(bold(spent))，还能花 \(bold(left))。离月底还有 \(days) 天，平均每天 \(bold(left / days))。"
                : "这个月已经花了 \(bold(spent))，超出预算 \(bold(-left))。")
        }
        if ["哪家", "超市", "店", "常去"].contains(where: q.contains) && !q.contains("便宜") && !q.contains("价格") {
            guard let top = Stats.storeVisits(Stats.receipts(receipts, in: month)).first else { return Answer(text: "\(name)还没有小票记录。") }
            return Answer(text: "\(name)去得最多的是 \(top.store)，一共 \(top.visits) 次，花了 \(bold(top.total))。")
        }
        let aliases = ["电车": "交通", "车费": "交通", "衣服": "服装", "外卖": "外食", "餐厅": "外食", "吃饭": "外食", "买菜": "食品", "食材": "食品", "日用": "日用品", "肉": "食品", "鸡蛋": "食品"]
        let target = (allGroups + allCategories).first(where: q.contains) ?? aliases.first { q.contains($0.key) }?.value
        if let target {
            let total = Stats.receipts(receipts, in: month).flatMap(\.items)
                .filter { $0.category == target || groupOf($0.category) == target }.reduce(0) { $0 + $1.price }
            return Answer(text: "\(name)\(target)一共花了 \(bold(total))。")
        }
        if ["花了", "多少", "支出", "总共", "一共"].contains(where: q.contains) {
            let list = Stats.receipts(receipts, in: month)
            return Answer(text: "\(name)一共花了 \(bold(Stats.total(receipts, in: month)))，\(list.count) 张小票。")
        }
        return Answer(text: "我可以帮你查支出、预算和店铺。比如问我「这个月外食花了多少？」「这个月还能花多少？」")
    }
}
