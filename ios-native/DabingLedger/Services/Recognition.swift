import UIKit
import Vision

/// 本机 OCR：高度差不多的文字块拼成一行。图片不离开手机。
enum OCR {
    static func languages(for currency: String) -> [String] {
        let first: [String]
        switch currency {
        case "JPY": first = ["ja-JP"]
        case "CNY": first = ["zh-Hans"]
        case "HKD": first = ["zh-Hant"]
        case "KRW": first = ["ko-KR"]
        case "EUR": first = ["de-DE", "fr-FR", "it-IT", "es-ES"]
        default: first = ["en-US"]
        }
        var seen = Set<String>()
        return (first + ["zh-Hans", "ja-JP", "en-US"]).filter { seen.insert($0).inserted }
    }

    static func read(_ image: UIImage, languages: [String]) async throws -> String {
        guard let cg = image.cgImage else { throw AppError("图片读取失败") }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        return try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.recognitionLanguages = languages
            request.automaticallyDetectsLanguage = true
            try VNImageRequestHandler(cgImage: cg, orientation: orientation).perform([request])
            let blocks = (request.results ?? []).sorted { $0.boundingBox.midY > $1.boundingBox.midY }
            var rows: [[VNRecognizedTextObservation]] = []
            for block in blocks {
                if let first = rows.last?.first, abs(first.boundingBox.midY - block.boundingBox.midY) < first.boundingBox.height * 0.5 {
                    rows[rows.count - 1].append(block)
                } else {
                    rows.append([block])
                }
            }
            return rows.map { row in
                row.sorted { $0.boundingBox.minX < $1.boundingBox.minX }
                    .compactMap { $0.topCandidates(1).first?.string }
                    .joined(separator: "  ")
            }.joined(separator: "\n")
        }.value
    }
}

private extension CGImagePropertyOrientation {
    init(_ o: UIImage.Orientation) {
        switch o {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}

enum Recognition {
    private static func number(_ v: Any?) -> Double { (v as? NSNumber)?.doubleValue ?? 0 }
    private static func string(_ v: Any?) -> String { (v as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }

    private static var itemFields: JSON {
        [
            "original_name": field("string", "商品名，原样照抄"),
            "chinese_name": field("string", "简体中文商品名，保留规格"),
            "english_name": field("string", "English product name, keep size or quantity"),
            "category": field("string", values: allCategories),
            "price": field("number", "这一行的金额（用原币种，可以有小数），已减去折扣，写正数"),
            "quantity": field("integer", "数量，没写就是 1"),
            "confidence": field("number", "读得准不准的把握，0 到 1"),
        ]
    }

    private static var commonFields: JSON {
        [
            "store": field("string", "店名或商家名；订单列表写平台名；读不出来写空字符串"),
            "payment_method": field("string", values: allPaymentMethods),
            "currency": field("string", "币种，ISO 4217 代码"),
            "tax_amount": field("number", "印的税额；没有写 0"),
            "prices_include_tax": field("boolean", "商品价格是否已经含税"),
        ]
    }

    private static func item(_ raw: JSON, price: Int) -> ReceiptItem {
        let confidence = min(1, max(0, number(raw["confidence"])))
        let zh = string(raw["chinese_name"])
        let en = string(raw["english_name"])
        let category = string(raw["category"])
        return ReceiptItem(
            originalName: string(raw["original_name"]),
            translatedName: confidence < uncertainThreshold ? "\(zh)？" : zh,
            englishName: en.isEmpty ? nil : (confidence < uncertainThreshold ? "\(en)?" : en),
            category: allCategories.contains(category) ? category : "其他",
            price: price,
            quantity: max(1, Int(number(raw["quantity"]).rounded())),
            confidence: confidence)
    }

    /// 换算成记账货币，税额单独记，生成草稿。
    private static func draft(_ r: JSON, lines: [JSON], total: Double, date: Date, rate: Double, code: String) -> ReceiptData {
        let foreign = code != Money.home
        let items = lines.map { line in
            var i = item(line, price: Money.minor(number(line["price"]) * rate))
            if foreign { i.origPrice = number(line["price"]) }
            return i
        }
        var d = ReceiptData()
        d.store = string(r["store"])
        d.date = date
        d.paymentMethod = string(r["payment_method"]).isEmpty ? "现金" : string(r["payment_method"])
        d.printedTotal = max(0, Money.minor(total * rate))
        let tax = Tax.amount(items, printedTotal: d.printedTotal, tax: Money.minor(number(r["tax_amount"]) * rate),
                             included: r["prices_include_tax"] as? Bool ?? true)
        // 商品保持小票上的原价，税单独记。
        d.tax = tax
        if foreign {
            d.fx = Fx(code: code, rate: rate)
            d.origTotal = total > 0 ? total : nil
        }
        d.items = items
        return d
    }

    private static func code(_ r: JSON) -> String {
        let c = string(r["currency"]).uppercased()
        return c.isEmpty ? Money.home : c
    }

    private static func rate(_ code: String, _ date: Date) async throws -> Double {
        guard let rate = await Rates.fetch(from: code, to: Money.home, date: date) else {
            throw AppError("拿不到 \(code) 的汇率，检查网络后再试一次。")
        }
        return rate
    }

    // MARK: - 支付账单分类

    /// 金额和时间用本机解析的结果，这里只发商家名让模型分类。失败时保留本机的分类。
    static func categorize(_ entries: [BillParser.Entry]) async -> [BillParser.Entry] {
        let expenses = entries.indices.filter { !entries[$0].isIncome }
        guard !expenses.isEmpty else { return entries }
        let line: JSON = [
            "index": field("integer", "清单里的编号"),
            "category": field("string", values: allCategories),
        ]
        let list = expenses.map { "\($0). \(entries[$0].name)" }.joined(separator: "\n")
        let instructions = """
        上面是支付账单里的商家或商品名（手机 OCR 得到，可能有错字或被截断）。给每一条选一个最合适的分类，调用 record_categories 记录。
        - 餐厅、咖啡店、外卖算 外食；看不出来写 其他。
        """
        guard let r = try? await LLM.extract(
            tool: ["name": "record_categories", "description": "记录每笔账单的分类", "strict": true,
                   "input_schema": object(["items": ["type": "array", "items": object(line)] as JSON])],
            content: [["type": "text", "text": list], ["type": "text", "text": instructions]],
            maxTokens: 4000)
        else { return entries }
        var result = entries
        for item in r["items"] as? [JSON] ?? [] {
            let i = (item["index"] as? NSNumber)?.intValue ?? -1
            let category = string(item["category"])
            if expenses.contains(i) && allCategories.contains(category) { result[i].category = category }
        }
        return result
    }

    // MARK: - 小票照片

    static func receipt(_ jpeg: Data) async throws -> ReceiptData {
        var properties = commonFields
        properties["is_receipt"] = field("boolean", "照片里是不是一张购物小票")
        properties["datetime"] = field("string", "结账时间 YYYY-MM-DD HH:mm:ss（有秒一定写上）；读不出来写空字符串")
        properties["printed_total"] = field("number", "印的合计（含税，原币种）；读不出来写 0")
        properties["items"] = ["type": "array", "items": object(itemFields)] as JSON
        let instructions = """
        这是一张超市或商店的小票照片（多半是日本的）。读出内容，调用 record_receipt 记录。
        - 币种以货币符号和店铺所在地为准。
        - 每件商品一行。折扣行不单独列出，从上面那件商品里减掉。
        - 小計、合計、消費税、お預り、お釣り、ポイント 这些行不是商品。
        - 价格按小票印的写，不要自己加税；税额写在 tax_amount，并用 prices_include_tax 说明。
        - 商品行带「外」「外8」或合计比小计多出税额时是税前价格，prices_include_tax 写 false；「内消費税」只是说明合计里含多少税，不代表单价含税。
        - 看不清不要瞎编，confidence 写低一些。
        - 不是小票时 is_receipt 写 false，items 写空数组。
        """
        let r = try await LLM.extract(
            tool: ["name": "record_receipt", "description": "记录小票内容", "strict": true, "input_schema": object(properties)],
            content: [
                ["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": jpeg.base64EncodedString()]],
                ["type": "text", "text": instructions],
            ],
            maxTokens: 8000)
        guard r["is_receipt"] as? Bool == true else { throw AppError("照片里好像不是小票，换一张试试。") }
        let date = Fmt.parse(string(r["datetime"])) ?? Date()
        let currency = code(r)
        let lines = (r["items"] as? [JSON] ?? []).filter { !Tax.isTaxLine(string($0["original_name"])) && string($0["category"]) != "税" }
        return draft(r, lines: lines, total: number(r["printed_total"]), date: date, rate: try await rate(currency, date), code: currency)
    }

    // MARK: - 截图（只发 OCR 文字）

    static func screenshots(_ texts: [String], cnyRate: Double) async throws -> ReceiptData {
        var line = itemFields
        line["image_index"] = field("integer", "这一行来自第几张截图，从 1 开始")
        line["order_id"] = field("string", "订单号；看不到写空字符串")
        line["order_date"] = field("string", "下单或支付日期 YYYY-MM-DD；看不到写空字符串")
        var properties = commonFields
        properties["is_record"] = field("boolean", "是不是消费记录")
        properties["total"] = field("number", "单张小票或账单印的合计；多个订单或看不到写 0")
        properties["items"] = ["type": "array", "items": object(line)] as JSON
        let instructions = """
        上面是按顺序给出的消费截图经手机 OCR 出来的文字（会有错字和顺序错乱）。读出花了什么钱，调用 record_screenshot 记录。
        - 支付账单详情页只有一笔金额时记一件商品。支付方式按截图来源写：微信写 微信，支付宝写 支付宝，PayPay 写 PayPay，淘宝、天猫、闲鱼等电商订单写 支付宝（它们默认用支付宝付款）。
        - 每张截图单独照抄；相邻截图重叠时同一商品两次都要记录，不要自己去重。
        - 不要记推荐、广告、状态栏时间、按钮文字、已取消或已退款的订单、合计和优惠行。
        - 收款、收入、转入现在不支持，不要当成支出。
        - 看不清不要瞎编。不是消费记录时 is_record 写 false，items 写空数组。
        """
        let content: [JSON] = texts.enumerated().map { ["type": "text", "text": "第 \($0.offset + 1) 张截图的文字：\n\($0.element)"] }
            + [["type": "text", "text": instructions]]
        let r = try await LLM.extract(
            tool: ["name": "record_screenshot", "description": "记录消费截图内容", "strict": true, "input_schema": object(properties)],
            content: content, maxTokens: 16000)
        let lines = (r["items"] as? [JSON] ?? []).sorted { number($0["image_index"]) < number($1["image_index"]) }
        guard r["is_record"] as? Bool == true, !lines.isEmpty else { throw AppError("截图里没找到消费记录。") }
        let overlaps = Overlap.find(lines.map {
            ShotLine(image: Int(number($0["image_index"])), name: string($0["original_name"]), price: number($0["price"]),
                     quantity: Int(number($0["quantity"])), orderId: string($0["order_id"]), orderDate: string($0["order_date"]))
        })
        let latest = lines.map { string($0["order_date"]) }.filter { !$0.isEmpty }.max()
        let date = latest.flatMap(Fmt.parse) ?? Date()
        let currency = code(r)
        let used = currency != Money.home && currency == "CNY" && cnyRate > 0 ? cnyRate : try await rate(currency, date)
        var result = draft(r, lines: lines, total: number(r["total"]), date: date, rate: used, code: currency)
        for i in result.items.indices where overlaps[i] { result.items[i].maybeDuplicate = true }
        return result
    }
}
