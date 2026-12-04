import AppIntents
import Foundation

/// 快捷指令动作「识别截图记账」：把图片放进 Documents/shots，App 打开后识别并弹出确认页。
/// 这个文件由 plugins/withShotIntent.js 复制进 iOS 工程。
struct RecognizeScreenshotIntent: AppIntent {
  static var title: LocalizedStringResource = "识别截图记账"
  static var description = IntentDescription("识别一张账单或订单截图，打开确认页。")
  static var openAppWhenRun: Bool = true

  @Parameter(title: "图片", supportedTypeIdentifiers: ["public.image"])
  var image: IntentFile

  static var parameterSummary: some ParameterSummary {
    Summary("识别 \(\.$image) 记账")
  }

  func perform() async throws -> some IntentResult {
    let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    let folder = documents.appendingPathComponent("shots", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let name = "\(Int(Date().timeIntervalSince1970 * 1000)).png"
    try image.data.write(to: folder.appendingPathComponent(name), options: .atomic)
    return .result()
  }
}

struct ReceiptShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    // Siri 短语必须带 App 名。
    AppShortcut(
      intent: RecognizeScreenshotIntent(),
      phrases: ["用\(.applicationName)记账", "\(.applicationName)记账"],
      shortTitle: "识别截图记账",
      systemImageName: "doc.text.viewfinder"
    )
  }
}
