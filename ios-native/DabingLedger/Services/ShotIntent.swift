import AppIntents
import Foundation
import Observation

/// 快捷指令传进来的截图。
@Observable @MainActor final class Inbox {
    static let shared = Inbox()
    var shot: Data?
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
            intent: RecognizeScreenshotIntent(),
            phrases: ["用\(.applicationName)记账", "\(.applicationName)记账"],
            shortTitle: "识别截图记账",
            systemImageName: "doc.text.viewfinder"
        )
    }
}
