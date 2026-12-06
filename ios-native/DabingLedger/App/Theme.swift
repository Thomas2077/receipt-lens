import SwiftUI

extension Color {
    init(hex: UInt) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// 两套风格：奶油咖啡（普通）和霓虹（赛博）。
struct Theme {
    var dark: Bool
    var background, card, text, secondary, divider, warning, accent, income: Color
    var groups: [String: Color]
    func color(_ group: String) -> Color { groups[group] ?? accent }
    var track: Color { Color(hex: dark ? 0x2A2650 : 0xF1E6D6) }

    /// 金额字体：普通 Nunito，赛博 Orbitron（偏宽，缩小一点）。
    func number(_ size: CGFloat) -> Font {
        .custom(dark ? "Orbitron-ExtraBold" : "Nunito-ExtraBold", size: dark ? size * 0.86 : size)
    }

    /// 赛博风格的文字：缝合像素字体（OFL 授权，许可文件在 Fonts 文件夹）。12px 的整数倍最清晰。
    static func pixel(_ size: CGFloat) -> Font { .custom("Fusion-Pixel-12px-Prop-zh-Hans-Regular", size: size) }

    static func registerFonts() {
        for url in Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [] {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    static let normal = Theme(
        dark: false, background: Color(hex: 0xFBF6EE), card: .white, text: Color(hex: 0x2A2420), secondary: Color(hex: 0x6B5E52),
        divider: Color(hex: 0xEADFCF), warning: Color(hex: 0xB8322A), accent: Color(hex: 0xA65E22), income: Color(hex: 0x4E7A1E),
        groups: ["食材": Color(hex: 0xA65E22), "零食饮料": Color(hex: 0xD9A441), "日用品": Color(hex: 0x5E7A1E), "交通": Color(hex: 0x3E6E8E), "固定支出": Color(hex: 0x7A5C9E),
                 "服装": Color(hex: 0xB8322A), "外食": Color(hex: 0xE08A5A), "其他": Color(hex: 0xA8998A)])

    static let cyber = Theme(
        dark: true, background: Color(hex: 0x0A0A16), card: Color(hex: 0x15132A), text: Color(hex: 0xF2F0FF), secondary: Color(hex: 0xA9A6C8),
        divider: Color(hex: 0x2E2A55), warning: Color(hex: 0xFF5C8A), accent: Color(hex: 0x22E6F2), income: Color(hex: 0xC6FF3D),
        groups: ["食材": Color(hex: 0xC6FF3D), "零食饮料": Color(hex: 0xFFE066), "日用品": Color(hex: 0x22E6F2), "交通": Color(hex: 0x9D7BFF), "固定支出": Color(hex: 0xFFB347),
                 "服装": Color(hex: 0xFF5C8A), "外食": Color(hex: 0xFF3DA8), "其他": Color(hex: 0xFF9F3D)])
}
