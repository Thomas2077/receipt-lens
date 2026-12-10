import SwiftUI

/// 狸花猫「大饼」。路径照搬旧版 Cat.tsx 的 SVG 坐标。

/// 只支持旧版用到的绝对指令：M L H V C Q Z。
func svg(_ d: String) -> Path {
    var path = Path()
    let scanner = Scanner(string: d)
    scanner.charactersToBeSkipped = CharacterSet(charactersIn: " ,\n")
    var command: Character = "M"
    func number() -> CGFloat { CGFloat(scanner.scanDouble() ?? 0) }
    func point() -> CGPoint {
        let x = number()
        return CGPoint(x: x, y: number())
    }
    while !scanner.isAtEnd {
        if let c = "MLHVCQZ".first(where: { scanner.scanString(String($0)) != nil }) { command = c }
        switch command {
        case "M": path.move(to: point()); command = "L"
        case "L": path.addLine(to: point())
        case "H": path.addLine(to: CGPoint(x: number(), y: path.currentPoint?.y ?? 0))
        case "V": path.addLine(to: CGPoint(x: path.currentPoint?.x ?? 0, y: number()))
        case "C":
            let a = point(), b = point()
            path.addCurve(to: point(), control1: a, control2: b)
        case "Q":
            let a = point()
            path.addQuadCurve(to: point(), control: a)
        default: path.closeSubpath()
        }
    }
    return path
}

func oval(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat? = nil) -> Path {
    let h = ry ?? rx
    return Path(ellipseIn: CGRect(x: cx - rx, y: cy - h, width: rx * 2, height: h * 2))
}

extension GraphicsContext {
    func draw(_ path: Path, fill: Color? = nil, stroke: Color? = nil, width: CGFloat = 1) {
        if let fill { self.fill(path, with: .color(fill)) }
        if let stroke { self.stroke(path, with: .color(stroke), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)) }
    }
}

/// 猫爪印（24×24 画布）。
struct PawShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = oval(12, 16, 5.2, 4.4)
        for (x, y) in [(5.8, 10.0), (9.8, 6.0), (14.2, 6.0), (18.2, 10.0)] { p.addPath(oval(x, y, 2.3)) }
        return p.applying(CGAffineTransform(scaleX: rect.width / 24, y: rect.height / 24))
    }
}

struct Paw: View {
    var size: CGFloat = 18
    var color: Color
    var body: some View { PawShape().fill(color).frame(width: size, height: size) }
}

/// 首页大卡片上方的猫耳朵，叠在卡片上沿。
struct CatEars: View {
    @Environment(Store.self) private var store
    var body: some View {
        let theme = store.theme
        Canvas { g, _ in
            for d in ["M8 30 L22 2 L44 30 Z", "M76 30 L98 2 L112 30 Z"] {
                g.draw(svg(d), fill: theme.card, stroke: theme.dark ? theme.accent : theme.divider, width: 2)
            }
            let inner = Color(hex: theme.dark ? 0xFF3DA8 : 0xF3C9BC)
            g.draw(svg("M17 28 L23 12 L34 28 Z"), fill: inner)
            g.draw(svg("M86 28 L97 12 L103 28 Z"), fill: inner)
            g.fill(Path(CGRect(x: 6.5, y: 27, width: 39, height: 3)), with: .color(theme.card))
            g.fill(Path(CGRect(x: 74.5, y: 27, width: 39, height: 3)), with: .color(theme.card))
        }
        .frame(width: 120, height: 30)
        .allowsHitTesting(false)
    }
}

/// 「扫小票」按钮的图案：相机取景框四个角，中间一只猫爪。
struct ScanMark: View {
    var color: Color
    var body: some View {
        ZStack {
            Path { p in
                let a: CGFloat = 1.5, b: CGFloat = 9, c: CGFloat = 26.5, w: CGFloat = 28
                p.move(to: CGPoint(x: a, y: b)); p.addLine(to: CGPoint(x: a, y: a)); p.addLine(to: CGPoint(x: b, y: a))
                p.move(to: CGPoint(x: w - b, y: a)); p.addLine(to: CGPoint(x: c, y: a)); p.addLine(to: CGPoint(x: c, y: b))
                p.move(to: CGPoint(x: c, y: w - b)); p.addLine(to: CGPoint(x: c, y: c)); p.addLine(to: CGPoint(x: w - b, y: c))
                p.move(to: CGPoint(x: b, y: c)); p.addLine(to: CGPoint(x: a, y: c)); p.addLine(to: CGPoint(x: a, y: w - b))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
            Paw(size: 15, color: color)
        }
        .frame(width: 28, height: 28)
    }
}

/// 卡片上沿探出半个猫头：进页面时探出来，过一会儿缩回去只剩耳朵，点耳朵再探出来。
struct PeekHead: View {
    @Environment(Store.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var out = false
    @State private var hideTask: Task<Void, Never>?

    var body: some View {
        let cyber = store.cyber
        // 画的就是头像里的那颗头（200×200 坐标里 x 30–170、y 20–128 这一块）。
        ZStack(alignment: .top) {
            Canvas { context, _ in
                var g = context
                g.translateBy(x: 16, y: 0)
                g.scaleBy(x: 0.7, y: 0.7)
                g.translateBy(x: -30, y: -20)
                if cyber { CatAvatar.cyberHead(g) } else { CatAvatar.normalHead(g) }
            }
            .frame(width: 130, height: 76)
            .offset(y: out ? 0 : 48)

            // 两只爪子搭在卡片边上不动，猫像趴在窗口上把头伸出来。
            Canvas { g, _ in
                let fur = cyber ? Color(hex: 0x231B3F) : Color(hex: 0xC8A77B)
                let edge = cyber ? Color(hex: 0x22E6F2) : Color(hex: 0x3B2F25)
                let toe = cyber ? Color(hex: 0xFF3DA8) : Color(hex: 0x3B2F25)
                for x in [20.0, 110.0] {
                    g.draw(oval(x, 76, 13, 10), fill: fur, stroke: edge, width: 2)
                    g.draw(svg("M\(x - 4) 70 L\(x - 4) 76 M\(x + 4) 70 L\(x + 4) 76"), stroke: toe, width: 1.6)
                }
            }
            .frame(width: 130, height: 76)
            .opacity(out ? 1 : 0)
        }
        .frame(width: 130, height: 76, alignment: .top)
        .clipped()
        .contentShape(.rect)
        .onTapGesture { show() }
        .accessibilityHidden(true)
        .onAppear {
            // 进页面先探出来，停一会儿再缩回去。
            Task {
                try? await Task.sleep(for: .milliseconds(300))
                show()
            }
        }
        .onDisappear { hideTask?.cancel() }
    }

    private func show() {
        hideTask?.cancel()
        withAnimation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.6)) { out = true }
        hideTask = Task {
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.4)) { out = false }
        }
    }
}

/// 从底栏上沿探出头的猫。
struct PeekCat: View {
    @Environment(Store.self) private var store
    var tap: () -> Void = {}
    @State private var hop = false
    var body: some View {
        let cyber = store.cyber
        let edge = cyber ? Color(hex: 0x22E6F2) : Color(hex: 0xEADFCF)
        Canvas { g, _ in
            let body = Color(hex: cyber ? 0x231B3F : 0xC8A77B)
            // 身子往下多画一截：蹦起来的时候露出来，头和底栏之间不会是空的。
            g.draw(svg("M6 46 L6 34 C6 14 20 6 45 6 C70 6 84 14 84 34 L84 46 Z"), fill: body)
            g.draw(svg("M6 46 L6 34 C6 14 20 6 45 6 C70 6 84 14 84 34 L84 46"), stroke: edge, width: 2)
            g.draw(svg("M12 22 L16 0 L32 10 Z"), fill: body, stroke: edge, width: 2)
            g.draw(svg("M78 22 L74 0 L58 10 Z"), fill: body, stroke: edge, width: 2)
            g.draw(svg("M36 10 L40 17 L45 12 L50 17 L54 10"), stroke: Color(hex: cyber ? 0xFF3DA8 : 0x3B2F25), width: 2.5)
            for x in [32.0, 58.0] {
                g.draw(oval(x, 25, 5, 5.5), fill: Color(hex: cyber ? 0xC6FF3D : 0xD3DE5E))
                g.draw(oval(x, 26, 1.8, 4), fill: Color(hex: 0x1A1614))
            }
        }
        .frame(width: 90, height: 46)
        .offset(y: hop ? 0 : 12)
        .frame(width: 90, height: 46, alignment: .top)
        .clipped()
        .contentShape(.rect)
        .onTapGesture {
            // 先往上蹦一下，再打开对话框。
            withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) { hop = true }
            Task {
                try? await Task.sleep(for: .milliseconds(250))
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { hop = false }
                tap()
            }
        }
        .accessibilityElement()
        .accessibilityLabel("跟大饼聊")
        .accessibilityAddTraits(.isButton)
    }
}

/// 大饼拿着东西的图标：写字、拿麦克风、拿扫描枪。头和头像是同一份。
struct CatProp: View {
    enum Kind { case write, mic, scan }
    var kind: Kind
    var size: CGFloat = 96
    var cyber = false

    var body: some View {
        Canvas { context, canvas in
            var g = context
            g.scaleBy(x: canvas.width / 200, y: canvas.height / 200)
            var head = g
            head.translateBy(x: 28, y: -2)
            head.scaleBy(x: 0.72, y: 0.72)
            if cyber { CatAvatar.cyberHead(head) } else { CatAvatar.normalHead(head) }
            let line = Color(hex: 0x3B2F25), fur = Color(hex: 0xC8A77B)
            func paw(_ x: CGFloat, _ y: CGFloat) { g.draw(oval(x, y, 15, 12), fill: fur, stroke: line, width: 4) }
            switch kind {
            case .write:
                g.draw(Path(roundedRect: CGRect(x: 44, y: 124, width: 90, height: 66), cornerRadius: 6), fill: Color(hex: 0xFFF8E8), stroke: line, width: 4)
                g.draw(svg("M58 142 H120 M58 156 H120 M58 170 H100"), stroke: Color(hex: 0xB9A98C), width: 3)
                g.draw(svg("M150 118 L170 138 L132 176 L120 178 L122 166 Z"), fill: Color(hex: 0xF5D142), stroke: line, width: 4)
                g.draw(svg("M120 178 L122 166 L132 176 Z"), fill: Color(hex: 0xE7B3A3), stroke: line, width: 3)
                paw(128, 172)
            case .mic:
                g.draw(svg("M100 168 V190"), stroke: line, width: 10)
                g.draw(oval(100, 146, 20, 24), fill: Color(hex: 0x9AA0AA), stroke: line, width: 4)
                g.draw(svg("M84 140 H116 M84 150 H116"), stroke: line.opacity(0.5), width: 3)
                paw(76, 166)
                paw(124, 166)
            case .scan:
                g.draw(Path(roundedRect: CGRect(x: 52, y: 130, width: 80, height: 32), cornerRadius: 8), fill: Color(hex: 0x555B66), stroke: line, width: 4)
                g.draw(Path(roundedRect: CGRect(x: 124, y: 136, width: 22, height: 20), cornerRadius: 4), fill: Color(hex: 0x9AA0AA), stroke: line, width: 4)
                g.draw(svg("M146 146 H196"), stroke: Color(hex: 0xFF3B3B), width: 5)
                g.draw(svg("M170 134 V158"), stroke: Color(hex: 0xFF3B3B).opacity(0.5), width: 3)
                g.draw(Path(roundedRect: CGRect(x: 64, y: 160, width: 22, height: 34), cornerRadius: 6), fill: Color(hex: 0x555B66), stroke: line, width: 4)
                paw(75, 170)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// App 头像：普通是咖啡色底狸花猫；赛博戴护目镜、穿夹克。
struct CatAvatar: View {
    @Environment(Store.self) private var store
    var size: CGFloat = 44
    /// 设置页预览另一种风格时用。
    var variant: Bool?
    var body: some View {
        let cyber = variant ?? store.cyber
        Canvas { context, canvas in
            var g = context
            g.scaleBy(x: canvas.width / 200, y: canvas.height / 200)
            if cyber { Self.cyberCat(g) } else { Self.normalCat(g) }
        }
        .frame(width: size, height: size)
        .clipShape(.circle)
        .accessibilityHidden(true)
    }

    private static func normalCat(_ g: GraphicsContext) {
        let line = Color(hex: 0x3B2F25), fur = Color(hex: 0xB08D63), pink = Color(hex: 0xE7B3A3)
        g.draw(Path(CGRect(x: 0, y: 0, width: 200, height: 200)), fill: Color(hex: 0x6B4226))
        g.draw(oval(100, 108, 86), fill: Color(hex: 0x8A5A34))
        normalHead(g)
        g.draw(svg("M52 154 Q100 184 148 154"), stroke: Color(hex: 0xC0392B), width: 9)
        g.draw(svg("M100 169 C108 166 113 172 110 177 C115 181 110 189 104 186 C101 190 95 190 93 186 C87 188 84 181 89 177 C86 171 93 166 100 169 Z"),
               fill: Color(hex: 0xE8607E), stroke: Color(hex: 0xF2C14E), width: 2.5)
    }

    /// 头（耳朵、脸、眼睛、胡须），探头的猫也用这一份，和头像一模一样。
    static func normalHead(_ g: GraphicsContext) {
        let line = Color(hex: 0x3B2F25), fur = Color(hex: 0xB08D63), pink = Color(hex: 0xE7B3A3)
        g.draw(svg("M44 82 L58 24 L96 56 Z"), fill: fur, stroke: line, width: 4)
        g.draw(svg("M156 82 L142 24 L104 56 Z"), fill: fur, stroke: line, width: 4)
        g.draw(svg("M56 64 L62 38 L80 54 Z"), fill: pink)
        g.draw(svg("M144 64 L138 38 L120 54 Z"), fill: pink)
        g.draw(oval(100, 110, 70, 58), fill: Color(hex: 0xC8A77B), stroke: line, width: 4)
        g.draw(svg("M80 62 L88 80 L100 68 L112 80 L120 62"), stroke: line, width: 5)
        g.draw(svg("M91 55 L93 64 M109 55 L107 64"), stroke: line, width: 4)
        g.draw(svg("M32 104 L52 108 M31 118 L50 119 M168 104 L148 108 M169 118 L150 119"), stroke: line, width: 4)
        g.draw(oval(100, 134, 32, 22), fill: Color(hex: 0xF3E4C8))
        for x in [73.0, 127.0] {
            g.draw(oval(x, 106, 15, 16), fill: Color(hex: 0xD3DE5E), stroke: Color(hex: 0x2A221C), width: 3.5)
            g.draw(oval(x, 107, 6, 10), fill: Color(hex: 0x1E1915))
            g.draw(oval(x + 5, 100, 3.5), fill: .white)
        }
        g.draw(svg("M93 124 Q100 120 107 124 L100 132 Z"), fill: Color(hex: 0xD88A7A), stroke: line, width: 2.5)
        g.draw(svg("M100 132 Q99 141 90 140 M100 132 Q101 141 110 140"), stroke: line, width: 3)
        g.draw(svg("M66 132 L36 128 M66 138 L38 142 M134 132 L164 128 M134 138 L162 142"), stroke: line.opacity(0.45), width: 2)
    }

    private static func cyberCat(_ g: GraphicsContext) {
        let cyan = Color(hex: 0x22E6F2), magenta = Color(hex: 0xFF3DA8), lime = Color(hex: 0xC6FF3D)
        let night = Color(hex: 0x0B0A1F), fur = Color(hex: 0x231B3F)
        g.draw(Path(CGRect(x: 0, y: 0, width: 200, height: 200)), fill: night)
        g.draw(svg("M0 40 H200 M0 80 H200 M0 120 H200 M0 160 H200 M40 0 V200 M80 0 V200 M120 0 V200 M160 0 V200"), stroke: Color(hex: 0x1D1A44))
        g.stroke(oval(100, 108, 84), with: .color(magenta.opacity(0.7)), style: StrokeStyle(lineWidth: 1.5, dash: [4, 6]))
        for (x, y, s, color) in [(10.0, 8.0, 27.6, magenta), (8, 160, 28.8, cyan), (164, 158, 28.8, lime)] {
            g.draw(PawShape().path(in: CGRect(x: 0, y: 0, width: s, height: s)).offsetBy(dx: x, dy: y), fill: color)
        }
        g.draw(svg("M156 40 L170 16"), stroke: cyan, width: 3)
        g.draw(oval(171, 14, 5), fill: lime)
        cyberHead(g)
        g.draw(svg("M8 202 L26 170 Q100 198 174 170 L192 202 Z"), fill: Color(hex: 0x1A1530), stroke: cyan, width: 3)
        g.draw(svg("M22 178 L42 168 L46 202 L14 202 Z M178 178 L158 168 L154 202 L186 202 Z"), fill: magenta.opacity(0.9))
        g.draw(svg("M30 166 L56 150 L100 178 L144 150 L170 166 L100 198 Z"), fill: Color(hex: 0x2A2048), stroke: cyan, width: 3)
        g.draw(svg("M100 180 V200"), stroke: cyan, width: 3)
        g.draw(Path(roundedRect: CGRect(x: 118, y: 184, width: 20, height: 9), cornerRadius: 2), fill: night, stroke: lime, width: 1.8)
        g.draw(svg("M121 188.5 H135"), stroke: lime, width: 2)
    }

    static func cyberHead(_ g: GraphicsContext) {
        let cyan = Color(hex: 0x22E6F2), magenta = Color(hex: 0xFF3DA8), lime = Color(hex: 0xC6FF3D)
        let night = Color(hex: 0x0B0A1F), fur = Color(hex: 0x231B3F)
        g.draw(svg("M44 82 L58 24 L96 56 Z"), fill: fur, stroke: cyan, width: 4)
        g.draw(svg("M156 82 L142 24 L104 56 Z"), fill: fur, stroke: cyan, width: 4)
        g.draw(svg("M56 64 L62 38 L80 54 Z"), fill: magenta.opacity(0.85))
        g.draw(svg("M144 64 L138 38 L120 54 Z"), fill: magenta.opacity(0.85))
        g.draw(oval(100, 110, 70, 58), fill: fur, stroke: cyan, width: 4)
        g.draw(svg("M80 62 L88 80 L100 68 L112 80 L120 62"), stroke: magenta, width: 5)
        g.draw(svg("M32 104 L52 108 M31 118 L50 119 M168 104 L148 108 M169 118 L150 119"), stroke: magenta, width: 4)
        g.draw(svg("M44 132 H54 L60 138"), stroke: cyan, width: 2)
        g.draw(oval(61, 139, 2.5), fill: cyan)
        g.draw(oval(100, 134, 32, 22), fill: Color(hex: 0x2E2552))
        for x in [73.0, 127.0] {
            g.draw(oval(x, 106, 15, 16), fill: lime)
            g.draw(oval(x, 107, 4, 11), fill: night)
            g.draw(oval(x + 5, 100, 3), fill: .white)
        }
        g.draw(svg("M44 92 Q44 82 56 82 H144 Q156 82 156 92 V112 Q156 126 140 126 H114 Q100 118 86 126 H60 Q44 126 44 112 Z"),
               fill: cyan.opacity(0.26), stroke: cyan, width: 3.5)
        g.draw(svg("M52 90 L66 90 M130 90 H148"), stroke: Color(hex: 0xF2F0FF).opacity(0.8), width: 2.5)
        g.draw(svg("M132 116 H150 M138 110 H150 M50 116 L58 116"), stroke: lime, width: 1.8)
        g.draw(svg("M44 100 H30 M156 100 H170"), stroke: cyan, width: 3)
        g.draw(svg("M93 124 Q100 120 107 124 L100 132 Z"), fill: magenta)
        g.draw(svg("M100 132 Q99 141 90 140 M100 132 Q101 141 110 140"), stroke: cyan, width: 3)
        g.draw(svg("M66 132 L36 128 M66 138 L38 142 M134 132 L164 128 M134 138 L162 142"), stroke: cyan.opacity(0.8), width: 2)
    }
}

/// 进度条：从零长出来；赛博风格渐变发光；预算条末端带猫爪。
struct PawBar: View {
    @Environment(Store.self) private var store
    var fraction: Double
    var color: Color
    var height: CGFloat = 8
    var gradient = false
    var paw = false
    @State private var shown = false

    var body: some View {
        let theme = store.theme
        let f = shown ? min(1, max(0, fraction)) : 0
        let glowing = theme.dark && gradient
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(theme.track)
                Capsule()
                    .fill(glowing ? AnyShapeStyle(LinearGradient(colors: [theme.accent, Color(hex: 0xFF3DA8)], startPoint: .leading, endPoint: .trailing))
                                  : AnyShapeStyle(color))
                    .frame(width: geo.size.width * f)
                    .shadow(color: theme.dark ? color.opacity(0.7) : .clear, radius: 4)
            }
            .overlay(alignment: .leading) {
                // 放在 overlay 里，猫爪不会把进度条撑高。
                if paw { Paw(size: 24, color: theme.accent).offset(x: geo.size.width * f - 12) }
            }
        }
        .frame(height: height)
        .onAppear { withAnimation(.easeOut(duration: 0.8)) { shown = true } }
    }
}

/// 底栏的猫咪图标（普通外观）：首页猫脸、统计毛线球、价格小鱼、明细猫爪账本。
/// 按 32×32 画，颜色跟着 foregroundStyle，选中时里面填一层淡色。
struct CatTabIcon: View {
    let title: String
    var selected = false

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 32, y: size.height / 32)
            var body = Path(), lines = Path(), dots = Path()
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
            func poly(_ path: inout Path, _ points: [(CGFloat, CGFloat)]) { path.addLines(points.map { p($0.0, $0.1) }) }
            func dot(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) {
                dots.addEllipse(in: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
            }
            func curve(_ from: (CGFloat, CGFloat), _ c1: (CGFloat, CGFloat), _ c2: (CGFloat, CGFloat), _ to: (CGFloat, CGFloat)) {
                lines.move(to: p(from.0, from.1))
                lines.addCurve(to: p(to.0, to.1), control1: p(c1.0, c1.1), control2: p(c2.0, c2.1))
            }
            switch title {
            case "首页":
                poly(&body, [(5, 28), (5, 5), (13, 11), (19, 11), (27, 5), (27, 28)])
                body.closeSubpath()
                dot(12, 18, 1.4, 1.4)
                dot(20, 18, 1.4, 1.4)
                lines.move(to: p(13.5, 22))
                lines.addQuadCurve(to: p(16, 22), control: p(14.7, 23.8))
                lines.addQuadCurve(to: p(18.5, 22), control: p(17.3, 23.8))
            case "统计":
                body.addEllipse(in: CGRect(x: 4, y: 4, width: 22, height: 22))
                curve((6, 9), (13, 10), (20, 16), (22, 24))
                curve((5, 17), (11, 17), (16, 21), (18, 26))
                curve((10, 5), (17, 6), (24, 12), (26, 18))
                curve((23, 23), (25, 27), (27, 29), (30, 26))
            case "价格":
                body.move(to: p(4, 16))
                body.addQuadCurve(to: p(23, 16), control: p(13.5, 4))
                body.addQuadCurve(to: p(4, 16), control: p(13.5, 28))
                poly(&lines, [(23, 16), (29, 10), (29, 22), (23, 16)])
                dot(10, 14, 1.5, 1.5)
                lines.move(to: p(15, 12))
                lines.addQuadCurve(to: p(15, 20), control: p(18, 16))
            default:
                body.addRoundedRect(in: CGRect(x: 6, y: 4, width: 20, height: 24), cornerSize: CGSize(width: 3, height: 3))
                poly(&lines, [(11, 4), (11, 28)])
                dot(18.5, 19, 3.8, 3.2)
                for toe in [(14.2, 15.0), (16.9, 12.5), (20.1, 12.5), (22.8, 15.0)] { dot(toe.0, toe.1, 1.6, 1.6) }
            }
            if selected {
                var faded = context
                faded.opacity = 0.18
                faded.fill(body, with: .foreground)
            }
            let style = StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
            context.stroke(body, with: .foreground, style: style)
            context.stroke(lines, with: .foreground, style: style)
            context.fill(dots, with: .foreground)
        }
        .frame(width: 26, height: 26)
        .accessibilityHidden(true)
    }
}
