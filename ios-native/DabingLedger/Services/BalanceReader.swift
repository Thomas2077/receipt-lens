import UIKit

/// 从账户页面的截图里读出余额：本机 OCR 出文字，再让模型挑出那个数。没配模型时只能按「余额」字样找。
enum BalanceReader {
    /// 返回截图上的数字（不带最小单位换算），币种由调用方决定。
    static func read(_ image: UIImage, account: String) async throws -> Double {
        let text = try await OCR.read(image, languages: OCR.languages(for: Money.home))
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw AppError("截图里没读到文字。") }
        if LLM.configured { return try await viaModel(text, account: account) }
        guard let value = nearKeyword(text) else { throw AppError("没找到余额。可以在设置里配置模型，识别会准很多。") }
        return value
    }

    private static func viaModel(_ text: String, account: String) async throws -> Double {
        let properties: JSON = [
            "found": field("boolean", "有没有找到余额"),
            "balance": field("number", "当前余额，只写数字；欠款（信用卡已用额度）写成负数；找不到写 0"),
        ]
        let instructions = """
        上面是「\(account)」账户或钱包页面的截图经手机 OCR 出来的文字（会有错字）。找出当前余额，调用 record_balance。
        - 余额、可用余额、残高、Balance 才算；积分、额度、收益、红包、本月支出都不是余额。
        - 金额里的逗号和货币符号去掉，只给数字。看不清不要瞎编，found 写 false。
        """
        let r = try await LLM.extract(
            tool: ["name": "record_balance", "description": "记录账户余额", "strict": true, "input_schema": object(properties)],
            content: [["type": "text", "text": "截图文字：\n\(text)"], ["type": "text", "text": instructions]], maxTokens: 500)
        guard r["found"] as? Bool == true, let value = (r["balance"] as? NSNumber)?.doubleValue else {
            throw AppError("截图里没找到余额。")
        }
        return value
    }

    /// 「余额」「残高」「Balance」后面第一个数。
    private static func nearKeyword(_ text: String) -> Double? {
        let pattern = #"(?:余额|残高|[Bb]alance)[^0-9\-]{0,12}(-?[0-9][0-9,]*(?:\.[0-9]+)?)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return Double(text[range].replacingOccurrences(of: ",", with: ""))
    }
}
