import Foundation

/// 界面语言：跟随系统，或手动选。
enum AppLanguage: String, CaseIterable, Identifiable {
    case system, zh, en, ja
    var id: String { rawValue }

    /// 选项上显示的名字，每种语言用它自己的写法，所以不翻译。
    var label: String {
        switch self {
        case .system: ""
        case .zh: "中文"
        case .en: "English"
        case .ja: "日本語"
        }
    }

    /// 实际生效的语言（跟随系统时看系统的第一个语言，不支持的退回英文）。
    var resolved: AppLanguage {
        guard self == .system else { return self }
        let code = Locale.preferredLanguages.first.flatMap { Locale(identifier: $0).language.languageCode?.identifier }
        switch code {
        case "zh": return .zh
        case "ja": return .ja
        default: return .en
        }
    }

    var locale: Locale {
        switch resolved {
        case .zh: Locale(identifier: "zh_CN")
        case .ja: Locale(identifier: "ja_JP")
        default: Locale(identifier: "en_US")
        }
    }

    /// 语音识别用的语言。
    var speechLocale: Locale {
        switch resolved {
        case .zh: Locale(identifier: "zh-CN")
        case .ja: Locale(identifier: "ja-JP")
        default: Locale(identifier: "en-US")
        }
    }

    /// 告诉模型用哪种语言回答。
    var modelName: String {
        switch resolved {
        case .zh: "简体中文"
        case .ja: "日本語"
        default: "English"
        }
    }

    fileprivate var folder: String {
        switch resolved {
        case .zh: "zh-Hans"
        case .ja: "ja"
        default: "en"
        }
    }
}

/// 代码里（不是 SwiftUI 文字）用到的字符串，也要跟着 App 里选的语言走。
enum Lang {
    static var current: AppLanguage = AppLanguage(rawValue: UserDefaults.standard.string(forKey: "language") ?? "") ?? .system

}

/// 内置分类名在界面上按语言显示；数据里仍存中文，自己加的分类原样显示。
func catName(_ name: String) -> String {
    guard builtinCategories.contains(name) || ["零食饮料", "固定支出", "支出", "收入", "个人账本", "工资", "结余"].contains(name) else { return name }
    var resource = LocalizedStringResource(String.LocalizationValue(name))
    resource.locale = Lang.current.locale
    return String(localized: resource)
}

/// 翻译一句话。key 就是中文原文，没有翻译时原样显示。参数写字面量就会被收进字符串目录。
func T(_ key: LocalizedStringResource) -> String {
    var resource = key
    resource.locale = Lang.current.locale
    return String(localized: resource)
}
