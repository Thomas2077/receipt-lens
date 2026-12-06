import AppIntents
import Foundation
import Observation

/// 快捷指令传进来的截图。
@Observable @MainActor final class Inbox {
    static let shared = Inbox()
    var shot: Data?
    /// Siri / 快捷指令听写好的一句话，打开聊天后直接发给大饼。
    var say: String?
    /// 小组件点「说一句」：打开聊天后马上开始听。
    var voice = false
}

/// 「跟大饼说」：对 Siri 说一句话（或接在动作按钮 / 背面双击上），打开 App 后直接发给大饼。
struct AskDabingIntent: AppIntent {
    static let title: LocalizedStringResource = "跟大饼说"
    static let description = IntentDescription("说一句话，比如「午饭花了 38」，大饼会替你记账。")
    static let openAppWhenRun = true

    @Parameter(title: "说什么", requestValueDialog: "要跟大饼说什么？")
    var text: String

    static var parameterSummary: some ParameterSummary {
        Summary("跟大饼说 \(\.$text)")
    }

    @MainActor func perform() async throws -> some IntentResult {
        Inbox.shared.say = text
        return .result()
    }
}

/// 「识别截图记账」：打开 App，识别后直接弹出确认页。
struct RecognizeScreenshotIntent: AppIntent {
    static let title: LocalizedStringResource = "识别截图记账"
    static let description = IntentDescription("识别一张账单或订单截图，打开确认页。")
    static let openAppWhenRun = true

    // 接在「截屏」后面时自动把截图填进来。
    @Parameter(title: "图片", supportedTypeIdentifiers: ["public.image"], inputConnectionBehavior: .connectToPreviousIntentResult)
    var image: IntentFile

    static var parameterSummary: some ParameterSummary {
        Summary("识别 \(\.$image) 记账")
    }

    @MainActor func perform() async throws -> some IntentResult {
        Inbox.shared.shot = image.data
        return .result()
    }
}

struct ReceiptShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AskDabingIntent(),
            phrases: ["跟\(.applicationName)说", "对\(.applicationName)说"],
            shortTitle: "跟大饼说",
            systemImageName: "mic.fill"
        )
        AppShortcut(
            intent: RecognizeScreenshotIntent(),
            phrases: ["用\(.applicationName)记账", "\(.applicationName)记账"],
            shortTitle: "识别截图记账",
            systemImageName: "doc.text.viewfinder"
        )
    }
}
