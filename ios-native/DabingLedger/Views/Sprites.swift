import SwiftUI

/// 分类用的多色像素小图标（原创，16×16 内居中）。每个字符是一种颜色，点号是透明。
struct Sprite {
    var palette: [Character: UInt]
    var rows: [String]
}

enum Sprites {
    private static let line: UInt = 0x4A2F27

    static func of(_ category: String) -> Sprite {
        let name = CustomCategories.icons[category] ?? category
        return all[name] ?? all[alias[name] ?? "其他"] ?? all["其他"]!
    }
    /// 可以给自己的分类挑的图标。
    static var names: [String] { all.keys.sorted() }

    /// 大类名和少见分类借用的图标。
    private static let alias = ["食品": "蔬菜", "零食饮料": "零食", "固定支出": "房租"]

    private static let all: [String: Sprite] = [
        "现金": Sprite(palette: ["o": line, "G": 0x6FBF4A, "g": 0x4F9A35, "y": 0xF2C14E], rows: [
            "oooooooooooooo", "oGGGGGGGGGGGGo", "oGgGGGyyGGGgGo", "oGGGGyGGyGGGGo", "oGGGGyGGyGGGGo",
            "oGgGGGyyGGGgGo", "oGGGGGGGGGGGGo", "oooooooooooooo"]),
        "信用卡": Sprite(palette: ["o": line, "B": 0x5C6BC0, "k": 0x2E3470, "w": 0xF2C14E], rows: [
            "oooooooooooooo", "oBBBBBBBBBBBBo", "oBBBBBBBBBBBBo", "okkkkkkkkkkkko", "okkkkkkkkkkkko",
            "oBBBBBBBBBBBBo", "oBBwwBBBBBBBBo", "oBBBBBBBBBBBBo", "oooooooooooooo"]),
        "PayPay": Sprite(palette: ["o": line, "r": 0xFF3B5C, "w": 0xFFFFFF], rows: [
            "..oooooooo..", ".orrrrrrrro.", "orrwwwwwrrro", "orrwrrrrwrro", "orrwrrrrwrro",
            "orrwwwwwrrro", "orrwrrrrrrro", "orrwrrrrrrro", ".orrrrrrrro.", "..oooooooo.."]),
        "支付宝": Sprite(palette: ["o": line, "b": 0x2F86F6, "w": 0xFFFFFF], rows: [
            "..oooooooo..", ".obbbbbbbbo.", "obbwwwwwwbbo", "obbbbwwbbbbo", "obwwwwwwwwbo",
            "obbbbwwbbbbo", "obbwwwwwwbbo", "obbbwbbwbbbo", ".obbbbbbbbo.", "..oooooooo.."]),
        "微信": Sprite(palette: ["o": line, "G": 0x3DBE5E, "w": 0xFFFFFF, "k": line], rows: [
            "..oooooooo..", ".oGGGGGGGGo.", "oGGwwwwwwGGo", "oGwwwwwwwwGo", "oGwkwwwwkwGo",
            "oGwwwwwwwwGo", "oGGwwwwwwGGo", "oGGGwwGGGGGo", ".oGGGwGGGGo.", "..oooooooo.."]),
        "交通卡": Sprite(palette: ["o": line, "T": 0x00A08A, "w": 0xFFFFFF], rows: [
            "oooooooooooooo", "oTTTTTTTTTTTTo", "oTTwwTTTTTTTTo", "oTwTTwTTTTTTTo", "oTwTwTwTTTTTTo",
            "oTwTTwTTTTTTTo", "oTTwwTTTTTTTTo", "oTTTTTTTTTTTTo", "oooooooooooooo"]),
        "电子钱包": Sprite(palette: ["o": line, "O": 0xF29E4C, "y": 0xFFE08A], rows: [
            "oooooooooooooo", "oOOOOOOOOOOOOo", "oOOOOOOOOOOOOo", "oOOOOOOOoooooo", "oOOOOOOoyyyyyo",
            "oOOOOOOoyyyyyo", "oOOOOOOooooooo", "oOOOOOOOOOOOOo", "oooooooooooooo"]),
        "肉类": Sprite(palette: ["o": line, "r": 0xD9534F, "R": 0xF08A7E, "w": 0xF6D2C4], rows: [
            "....oooooo....", "..oorrrrrroo..", ".orrRRrrrrrro.", "orrRrrrrrrrrro", "orrrrwwwwrrrro", "orrrrwrrrrrrro",
            "orrrrrrrrrrrro", ".orrrrrrrrrro.", "..orrrrrrrro..", "...oorrrrroo..", ".....oooooo..."]),
        "蛋": Sprite(palette: ["o": line, "E": 0xF4DCA8, "e": 0xFFF6DC, "d": 0xD6A965], rows: [
            "....oooo....", "...oEEEEo...", "..oeEEEEEo..", "..oeEEEEEEo.", ".oeEEEEEEEEo", ".oEEEEEEEEEo",
            ".oEEEEEEEdEo", ".oEEEEEEddEo", "..oEEEEEddo.", "...oEEddEo..", "....oooooo.."]),
        "蔬菜": Sprite(palette: ["o": line, "G": 0x6FBF4A, "g": 0x4F9A35, "l": 0xB8E08A], rows: [
            "....oooooo....", "..ooGGggGGoo..", ".oGGgGGGGgGGo.", "oGGgGGllGGgGGo", "oGgGGlGGlGGgGo", "oGGGlGGGGlGGGo",
            "oGgGGlGGlGGgGo", ".oGGgGllGgGGo.", "..oGGGGGGGGo..", "...ooGGGGoo...", ".....oooo....."]),
        "豆制品": Sprite(palette: ["o": line, "W": 0xFFF6DC, "y": 0xF0E0B8], rows: [
            "..oooooooooo..", ".oWWWWWWWWWWo.", "oWWWWWWWWWWWWo", "oooooooooooooo", "oyyyyyyyyyyyyo",
            "oyyyyyyyyyyyyo", "oyyyyyyyyyyyyo", "oooooooooooooo"]),
        "海鲜": Sprite(palette: ["o": line, "B": 0x6FB1E6, "b": 0x3F86C4, "w": 0xFFFFFF, "k": line], rows: [
            "..........oo..", "...oooo..oBBo.", ".ooBBBBooBBBo.", "oBBBBBBBBBBBBo", "oBBwkBBBBBBBBo", "obbbbbbbbbbbBo",
            ".oobbbbooBBBo.", "...oooo..oBBo.", "..........oo.."]),
        "乳制品": Sprite(palette: ["o": line, "W": 0xFFFFFF, "B": 0x7BB8EA, "R": 0xE8705F, "g": 0xDCDCDC], rows: [
            "....oooooo....", "...oRRRRRRo...", "..oWWWWWWWWo..", ".oWWWWWWWWWWo.", ".oWWBBBBBBWWo.", ".oWWBWWWWBWWo.",
            ".oWWBBBBBBWWo.", ".ogWWWWWWWWgo.", ".ogWWWWWWWWgo.", ".ogWWWWWWWWgo.", ".oooooooooooo."]),
        "主食": Sprite(palette: ["o": line, "w": 0xFFFFFF, "W": 0xECE4D4, "B": 0xC9553D, "r": 0xF2C0A8], rows: [
            "...oooooooo...", "..owwWwwwWwo..", ".owwwwwwwwwwo.", "oooooooooooooo", "oBBBBBBBBBBBBo",
            ".oBBBBrBBBBBo.", "..oBBBBBBBBo..", "...oooooooo..."]),
        "调味料": Sprite(palette: ["o": line, "S": 0xDCDCDC, "k": 0x8A8A8A, "W": 0xFFFFFF, "B": 0x6FB1E6], rows: [
            "....oooooo....", "...oSSSSSSo...", "...oSkSkSSo...", "....oSSSSo....", "...oooooooo...", "..oWWWWWWWWo..",
            "..oWWBBBBWWo..", "..oWWBWWBWWo..", "..oWWBBBBWWo..", "..oWWWWWWWWo..", "..oooooooooo.."]),
        "零食": Sprite(palette: ["o": line, "C": 0xE8B15D, "c": 0x5B3A29], rows: [
            "....oooooo....", "..ooCCCCCCoo..", ".oCCCCcCCCCCo.", "oCCcCCCCCcCCCo", "oCCCCCCcCCCCCo", "oCcCCCCCCCCcCo",
            "oCCCCcCCCCCCCo", ".oCCCCCCCcCCo.", "..ooCCCCCCoo..", "....oooooo...."]),
        "饮料": Sprite(palette: ["o": line, "W": 0xFFFFFF, "R": 0xE8705F, "w": 0xF6B3A8], rows: [
            ".........oo...", "........oRo...", "..oooooooRoo..", "..oWWWWWWWWo..", "...oRRRRRRo...", "...oRwRRRRo...",
            "...oRRRRRRo...", "...oRRRRRRo...", "....oRRRRo....", "....oooooo...."]),
        "日用品": Sprite(palette: ["o": line, "P": 0x8F7BE0, "W": 0xFFFFFF, "B": 0x6FB1E6, "b": 0x5F6FD0], rows: [
            "....oooo......", "....obbo......", "...oobboo.....", "..oPPPPPPo....", "..oPWWWWPo....", "..oPWBBWPo....",
            "..oPWWWWPo....", "..oPPPPPPo....", "..oPPPPPPo....", "..oooooooo...."]),
        "交通": Sprite(palette: ["o": line, "T": 0x5FA8D3, "w": 0xD9F0FA, "R": 0xE8705F, "k": 0x333333], rows: [
            "..oooooooooo..", ".oTTTTTTTTTTo.", ".oTwwTwwTwwTo.", ".oTwwTwwTwwTo.", ".oTTTTTTTTTTo.", ".oRRRRRRRRRRo.",
            ".oTTTTTTTTTTo.", ".oTkoTTTTokTo.", "..oooooooooo..", "..oo......oo.."]),
        "服装": Sprite(palette: ["o": line, "S": 0xE8705F], rows: [
            "...oo....oo...", "..oSSooooSSo..", ".oSSSSSSSSSSo.", "oSSSSSSSSSSSSo", "oSSoSSSSSSoSSo", ".ooSSSSSSSSoo.",
            "...oSSSSSSo...", "...oSSSSSSo...", "...oSSSSSSo...", "...oooooooo..."]),
        "外食": Sprite(palette: ["o": line, "y": 0xF5D36B, "Y": 0xE0A93A, "E": 0xFBF0D4, "e": 0xF6B3A8, "R": 0xC9553D], rows: [
            "...oyyyyyyo...", "..oyYyyYyyYo..", ".oyyyyyyyyyyo.", "oEEEEEEEEEEEEo", "oEeEEEEEEeEEEo", ".oRRRRRRRRRRo.",
            "..oRRRRRRRRo..", "...oooooooo..."]),
        "房租": Sprite(palette: ["o": line, "R": 0xD9534F, "W": 0xFBF0D4, "d": 0x8A5A34, "b": 0x7BB8EA], rows: [
            "......oo......", ".....oRRo.....", "....oRRRRo....", "...oRRRRRRo...", "..oRRRRRRRRo..", ".oRRRRRRRRRRo.",
            "oooooooooooooo", ".oWWWWWWWWWWo.", ".oWbbWWddWWWo.", ".oWbbWWddWWWo.", ".oWWWWWddWWWo.", ".oooooooooooo."]),
        "水电": Sprite(palette: ["o": line, "Y": 0xF5D36B], rows: [
            "......oooo....", ".....oYYYYo...", "....oYYYYo....", "...oYYYYo.....", "..oYYYYYYYYo..", "...ooooYYYo...",
            "......oYYo....", ".....oYYo.....", "....oYYo......", ".....oo......."]),
        "燃气": Sprite(palette: ["o": line, "R": 0xF08A3C, "Y": 0xF5D36B, "W": 0xFFF6DC], rows: [
            "......oo......", ".....oRRo.....", "....oRRRRo.oo.", "...oRRYYRoRRo.", "..oRRYYYYRRRo.", "..oRYYYYYYRRo.",
            "..oRYYWWYYRRo.", "..oRYWWWWYRRo.", "...oRYWWYRRo..", "....oRRRRRo...", ".....oooooo..."]),
        "话费": Sprite(palette: ["o": line, "P": 0x5F6FD0, "s": 0x9FD6F0, "L": 0xFFFFFF], rows: [
            "....oooooo....", "...oPPPPPPo...", "...oPssssPo...", "...oPssssPo...", "...oPsLLsPo...", "...oPssssPo...",
            "...oPssssPo...", "...oPPPPPPo...", "...oPPooPPo...", "...oPPPPPPo...", "....oooooo...."]),
        "税": Sprite(palette: ["o": line, "W": 0xFFFAF0, "k": 0x8A7A6A], rows: [
            "..oooooooooo..", ".oWWWWWWWWWWo.", ".oWkkkkWWWWWo.", ".oWWWWWWWWWWo.", ".oWkkkkkkkWWo.", ".oWWWWWWWWWWo.",
            ".oWkkkWWWWWWo.", ".oWWWWWWWWWWo.", ".oWoWoWoWoWWo.", "..o.o.o.o.o..."]),
        "其他": Sprite(palette: ["o": line, "B": 0xC89A62, "b": 0xA97D48], rows: [
            "...oooooooo...", "..oBBBBBBBBo..", ".oBBBBBBBBBBo.", "oooooooooooooo", "oBBBBooBBBBBBo", "oBbBBBBBBBbBBo",
            "oBBBBBBBBBBBBo", "oooooooooooooo"]),
    ]
}

/// 把一个分类的像素图标画出来；自己加的分类用箱子。
struct SpriteIcon: View {
    var category: String
    var size: CGFloat = 20

    var body: some View {
        let sprite = Sprites.of(category)
        Canvas { context, canvas in
            let columns = sprite.rows.map(\.count).max() ?? 1
            let unit = canvas.width / 16
            let x0 = CGFloat((16 - columns) / 2) * unit
            let y0 = CGFloat((16 - sprite.rows.count) / 2) * unit
            for (y, row) in sprite.rows.enumerated() {
                for (x, c) in row.enumerated() {
                    guard let hex = sprite.palette[c] else { continue }
                    // 略放大一点点，避免相邻格子之间露缝。
                    let cell = CGRect(x: x0 + CGFloat(x) * unit, y: y0 + CGFloat(y) * unit, width: unit + 0.3, height: unit + 0.3)
                    context.fill(Path(cell), with: .color(Color(hex: hex)))
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
