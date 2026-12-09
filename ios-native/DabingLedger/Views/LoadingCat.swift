import SwiftUI

/// 识别小票时的动画，照搬旧版 LoadingCat.tsx：大饼两只前爪轮流扑逗猫棒；
/// done 时抓住逗猫棒，开心地跳三下。画布 300×340。
struct LoadingCat: View {
    @Environment(Store.self) private var store
    var done = false
    @State private var start = Date()
    @State private var doneAt: Date?

    var body: some View {
        let theme = store.theme
        let cyber = store.cyber
        VStack(spacing: 16) {
            TimelineView(.animation) { timeline in
                let ms = timeline.date.timeIntervalSince(start) * 1000
                let doneMs = doneAt.map { timeline.date.timeIntervalSince($0) * 1000 } ?? 0
                VStack(spacing: 16) {
                    if cyber {
                        Text(done ? "TARGET LOCKED" : "SCANNING")
                            .font(.custom("Orbitron-ExtraBold", size: 14)).kerning(2).foregroundStyle(theme.accent)
                    }
                    Canvas { context, size in
                        var g = context
                        g.scaleBy(x: size.width / 300, y: size.height / 340)
                        let m = Motion(ms: ms, doneMs: doneMs, done: done)
                        if cyber { cyberScene(g, m, done) } else { normalScene(g, m, done) }
                    }
                    .frame(width: 300, height: 340)
                    .accessibilityLabel("大饼在扑逗猫棒")
                    Text(done ? (cyber ? "RECEIPT OK" : T("抓到啦！识别成功"))
                              : T("正在识别小票") + String(repeating: ".", count: 1 + Int(ms / 400) % 3))
                        .font(.system(size: 20, weight: .black))
                        .foregroundStyle(done ? (cyber ? theme.income : theme.accent) : theme.text)
                }
            }
            Text(done ? "马上进入确认页" : cyber ? "大饼开着护目镜扫描中，大约 10 秒" : "大饼帮你一件件看，大约 10 秒")
                .font(.system(size: 14)).foregroundStyle(theme.secondary)
        }
        .onChange(of: done, initial: true) { doneAt = done ? Date() : nil }
    }
}

private func easeInOut(_ t: Double) -> Double { t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2 }

private func keyframes(_ t: Double, _ frames: [(Double, Double)]) -> Double {
    for i in 1..<frames.count where t <= frames[i].0 {
        let (p0, v0) = frames[i - 1], (p1, v1) = frames[i]
        return v0 + (v1 - v0) * easeInOut(max(0, (t - p0) / (p1 - p0)))
    }
    return frames[frames.count - 1].1
}

private func pingPong(_ ms: Double, _ period: Double) -> Double {
    let x = ms.truncatingRemainder(dividingBy: period * 2) / period
    return easeInOut(x <= 1 ? x : 2 - x)
}

private struct Motion {
    var wandX = 0.0, wandY = 0.0, wandRotation = 0.0
    var toy = 0.0, feather = 0.0, sway = 0.0, armL = 0.0, armR = 0.0
    var eyesX = 0.0, eyesY = -3.0, tail = 0.0, hop = 0.0, spark = 1.0
    var beam = 0.0, ringA = 0.0, ringB = 0.0, pulse = 1.0, pad = 0.0

    init(ms: Double, doneMs: Double, done: Bool) {
        let c = ms.truncatingRemainder(dividingBy: 2800) / 2800
        let look = pingPong(ms, 1400)
        if done {
            // 逗猫棒停在头顶，羽毛夹在两只爪子中间。
            wandX = -25; wandY = -10; armL = 22; armR = -22; eyesY = -2
            if doneMs < 1650 { hop = keyframes(doneMs.truncatingRemainder(dividingBy: 550) / 550, [(0, 0), (0.45, -22), (1, 0)]) }
        } else {
            wandX = keyframes(c, [(0, -95), (0.07, -76), (0.5, 50), (0.57, 36), (1, -95)])
            wandY = keyframes(c, [(0, 10), (0.07, -10), (0.5, 2), (0.57, -12), (1, 10)])
            wandRotation = keyframes(c, [(0, 0), (0.07, -7), (0.5, 0), (0.57, 6), (1, 0)])
            armL = keyframes(c, [(0, -6), (0.05, -12), (0.22, 14), (0.5, 6), (0.78, 14), (1, -6)])
            armR = keyframes(c, [(0, -6), (0.28, -14), (0.5, 6), (0.55, 12), (0.72, -14), (1, -6)])
            toy = -16 + 32 * pingPong(ms, 700)
            feather = ms.truncatingRemainder(dividingBy: 900) / 900 * 360
            sway = -5 + 10 * look
            eyesX = -4 + 8 * look
        }
        tail = -12 + 26 * pingPong(done ? doneMs : ms, 800)
        spark = 0.4 + 0.75 * pingPong(doneMs, 800)
        beam = -(ms / 400 * 8).truncatingRemainder(dividingBy: 8)
        ringA = ms.truncatingRemainder(dividingBy: 1200) / 1200 * 360
        ringB = -ms.truncatingRemainder(dividingBy: 1800) / 1800 * 360
        pulse = 0.85 + 0.25 * pingPong(ms, 600)
        pad = -(ms / 2000 * 40).truncatingRemainder(dividingBy: 40)
    }
}

private extension GraphicsContext {
    /// 对应 SVG 的 rotate(角度 cx cy)。
    func rotated(_ degrees: Double, _ x: Double, _ y: Double) -> GraphicsContext {
        var g = self
        g.translateBy(x: x, y: y)
        g.rotate(by: .degrees(degrees))
        g.translateBy(x: -x, y: -y)
        return g
    }
    func moved(_ x: Double, _ y: Double, scale: Double = 1) -> GraphicsContext {
        var g = self
        g.translateBy(x: x, y: y)
        g.scaleBy(x: scale, y: scale)
        return g
    }
    func line(_ d: String, _ color: Color, _ width: CGFloat) { draw(svg(d), stroke: color, width: width) }
    func dashed(_ path: Path, _ color: Color, _ width: CGFloat, _ dash: CGFloat, _ phase: CGFloat) {
        stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, dash: [dash, dash], dashPhase: phase))
    }
}

private func sparkles(_ g: GraphicsContext, _ scale: Double, _ colors: [Color]) {
    for (i, (x, y, size)) in [(48.0, 166.0, 16.0), (254, 131, 11), (262, 211, 7)].enumerated() {
        let r = size * scale, s = r * 0.33
        var p = Path()
        p.addLines([(0, -r), (s, -s), (r, 0), (s, s), (0, r), (-s, s), (-r, 0), (-s, -s)].map { CGPoint(x: x + $0.0, y: y + $0.1) })
        p.closeSubpath()
        g.draw(p, fill: colors[i])
    }
}

/// 两种风格共用的脸部线条。
private let whiskerStripes = "M32 104 L52 108 M31 118 L50 119 M168 104 L148 108 M169 118 L150 119"
private let tailPath = "M194 302 Q244 314 240 266 Q238 244 252 236"

private func normalScene(_ g: GraphicsContext, _ m: Motion, _ done: Bool) {
    let ink = Color(hex: 0x3B2F25), fur = Color(hex: 0xC8A77B), pad = Color(hex: 0xF3B6C4)
    let cream = Color(hex: 0xF3E4C8), wood = Color(hex: 0x6B4226)
    g.draw(oval(150, 326, 80, 9), fill: Color(hex: 0xEADFCF))

    let wand = g.moved(m.wandX, m.wandY).rotated(m.wandRotation, 330, -50)
    wand.line("M330 -50 L175 60", wood, 5)
    wand.line("M300 -29 L290 -22 M286 -19 L276 -12", Color(hex: 0xE8607E), 7)
    wand.draw(oval(175, 60, 3.5), fill: wood)
    let toy = wand.rotated(m.toy, 175, 60)
    toy.line("M175 60 Q178 76 175 90", ink, 1.6)
    toy.draw(oval(175, 91, 4), fill: Color(hex: 0xF2C14E), stroke: ink, width: 1.5)
    let feather = toy.rotated(m.feather, 175, 94)
    feather.draw(svg("M175 94 C161 96 151 108 153 122 C165 118 173 108 175 94 Z"), fill: Color(hex: 0x9BE15D), stroke: Color(hex: 0x5E9A2A), width: 1.5)
    feather.draw(svg("M175 94 C189 96 199 108 197 122 C185 118 177 108 175 94 Z"), fill: Color(hex: 0xE4F25C), stroke: Color(hex: 0x9AAA22), width: 1.5)
    feather.draw(svg("M175 94 C171 108 173 122 181 132 C185 118 183 104 175 94 Z"), fill: Color(hex: 0xB8EB4A), stroke: Color(hex: 0x6E9E22), width: 1.5)

    let body = g.moved(0, m.hop).rotated(m.sway, 150, 322)
    let tail = body.rotated(m.tail, 194, 302)
    tail.line(tailPath, ink, 18)
    tail.line(tailPath, fur, 11)
    tail.line("M226 304 L230 296 M240 288 L247 284 M240 264 L248 262", ink, 3)
    for x in [120.0, 180.0] { body.draw(oval(x, 294, 21, 26), fill: fur, stroke: ink, width: 4) }
    body.draw(oval(150, 258, 52, 62), fill: fur, stroke: ink, width: 4)
    body.draw(oval(150, 270, 30, 44), fill: cream)
    body.line("M102 240 Q110 246 118 244 M100 260 Q108 266 116 264 M104 280 Q110 284 118 282 M198 240 Q190 246 182 244 M200 260 Q192 266 184 264 M196 280 Q190 284 182 282", ink, 3.5)
    for x in [128.0, 172.0] { body.draw(oval(x, 318, 18, 9), fill: fur, stroke: ink, width: 3.5) }
    body.line("M122 314 V320 M130 314 V320 M166 314 V320 M174 314 V320", ink, 2)

    let head = body.moved(70, 90, scale: 0.8)
    for d in ["M44 82 L58 24 L96 56 Z", "M156 82 L142 24 L104 56 Z"] { head.draw(svg(d), fill: Color(hex: 0xB08D63), stroke: ink, width: 4) }
    for d in ["M56 64 L62 38 L80 54 Z", "M144 64 L138 38 L120 54 Z"] { head.draw(svg(d), fill: Color(hex: 0xE7B3A3)) }
    head.draw(oval(100, 110, 70, 58), fill: fur, stroke: ink, width: 4)
    head.line("M80 62 L88 80 L100 68 L112 80 L120 62", ink, 5)
    head.line("M91 55 L93 64 M109 55 L107 64", ink, 4)
    head.line(whiskerStripes, ink, 4)
    head.draw(oval(100, 134, 32, 22), fill: cream)
    for x in [73.0, 127.0] { head.draw(oval(x, 104, 16, 17), fill: Color(hex: 0xD3DE5E), stroke: Color(hex: 0x2A221C), width: 3.5) }
    let eyes = head.moved(m.eyesX, m.eyesY)
    for x in [73.0, 127.0] {
        eyes.draw(oval(x, 105, 8, 11), fill: Color(hex: 0x1E1915))
        eyes.draw(oval(x + 4, 99, 3.5), fill: .white)
    }
    head.draw(svg("M93 124 Q100 120 107 124 L100 132 Z"), fill: Color(hex: 0xD88A7A), stroke: ink, width: 2.5)
    head.line("M100 132 Q99 141 90 140 M100 132 Q101 141 110 140", ink, 3)
    head.line("M66 132 L36 128 M66 138 L38 142 M134 132 L164 128 M134 138 L162 142", ink.opacity(0.45), 2)
    head.line("M52 154 Q100 184 148 154", Color(hex: 0xC0392B), 9)
    head.draw(svg("M100 169 C108 166 113 172 110 177 C115 181 110 189 104 186 C101 190 95 190 93 186 C87 188 84 181 89 177 C86 171 93 166 100 169 Z"),
              fill: Color(hex: 0xE8607E), stroke: Color(hex: 0xF2C14E), width: 2.5)

    // 两条前臂左右对称。
    for (angle, pivot, arm, stripes, x) in [
        (m.armL, 112.0, "M112 222 Q84 190 80 140", "M88 196 L96 192 M83 176 L91 174 M81 158 L89 158", 80.0),
        (m.armR, 188.0, "M188 222 Q216 190 220 140", "M212 196 L204 192 M217 176 L209 174 M219 158 L211 158", 220.0),
    ] {
        let a = body.rotated(angle, pivot, 222)
        a.line(arm, ink, 22)
        a.line(arm, fur, 15)
        a.line(stripes, ink, 2.5)
        a.draw(oval(x, 134, 12, 11), fill: fur, stroke: ink, width: 3.5)
        a.draw(oval(x, 137, 5, 4), fill: pad)
        for (dx, y) in [(-7.0, 130.0), (0, 127), (7, 130)] { a.draw(oval(x + dx, y, 2.4), fill: pad) }
    }

    if done {
        sparkles(g, m.spark, [Color(hex: 0xF2C14E), Color(hex: 0xE8607E), Color(hex: 0xA65E22)])
        g.draw(svg("M232 66 C232 60 240 58 242 64 C244 58 252 60 252 66 C252 74 242 78 242 82 C242 78 232 74 232 66 Z"), fill: Color(hex: 0xE8607E))
    }
}

private func cyberScene(_ g: GraphicsContext, _ m: Motion, _ done: Bool) {
    let line = Color(hex: 0x12102A), fur = Color(hex: 0x6B5E8C), jacket = Color(hex: 0x1A1530), panel = Color(hex: 0x2A2048)
    let cyan = Color(hex: 0x22E6F2), magenta = Color(hex: 0xFF3DA8), lime = Color(hex: 0xC6FF3D), pad = Color(hex: 0xFF8FC8)
    let stripe = Color(hex: 0x2A2445), night = Color(hex: 0x0A0A16)
    g.draw(oval(150, 324, 92, 12), stroke: cyan.opacity(0.55), width: 2)
    g.dashed(oval(150, 324, 72, 8), magenta, 2, 10, m.pad)

    let wand = g.moved(m.wandX, m.wandY).rotated(m.wandRotation, 330, -50)
    wand.line("M330 -50 L175 60", Color(hex: 0x8C88C8), 6)
    wand.line("M276 -12 L268 -6 M244 11 L236 17 M212 34 L204 40", cyan.opacity(0.9), 9)
    wand.draw(oval(175, 60, 8), fill: lime.opacity(0.3))
    wand.draw(oval(175, 60, 5), fill: lime)
    let toy = wand.rotated(m.toy, 175, 60)
    toy.dashed(svg("M175 64 V92"), cyan, 2, 4, m.beam)
    toy.draw(oval(175, 108, 22 * m.pulse), fill: cyan.opacity(0.12))
    toy.draw(oval(175, 108, 13 * m.pulse), fill: cyan.opacity(0.25), stroke: cyan, width: 2.5)
    toy.draw(oval(175, 108, 5), fill: Color(hex: 0xF2F0FF))
    toy.rotated(m.ringA, 175, 108).draw(oval(175, 108, 22, 7), stroke: magenta, width: 2)
    toy.rotated(m.ringB, 175, 108).draw(oval(175, 108, 8, 21), stroke: lime, width: 1.6)

    let body = g.moved(0, m.hop).rotated(m.sway, 150, 322)
    let tail = body.rotated(m.tail, 194, 302)
    tail.line(tailPath, line, 18)
    tail.line(tailPath, fur, 11)
    tail.line("M226 304 L230 296 M240 288 L247 284 M240 264 L248 262", stripe, 3)
    tail.draw(oval(252, 236, 5), fill: cyan)
    for x in [120.0, 180.0] { body.draw(oval(x, 294, 21, 26), fill: panel, stroke: line, width: 4) }
    body.line("M104 300 Q120 306 136 300 M164 300 Q180 306 196 300", magenta, 2)
    for x in [128.0, 172.0] { body.draw(oval(x, 318, 19, 9), fill: jacket, stroke: cyan, width: 2.5) }
    body.line("M112 322 H144 M156 322 H188", magenta, 2.5)
    body.draw(svg("M98 230 Q96 204 122 198 L150 214 L178 198 Q204 204 202 230 L204 290 Q150 312 96 290 Z"), fill: jacket, stroke: line, width: 4)
    body.draw(svg("M98 236 L118 232 L120 292 Q106 290 97 286 Z M202 236 L182 232 L180 292 Q194 290 203 286 Z"), fill: magenta.opacity(0.9))
    body.line("M150 214 L150 300", cyan, 3)
    body.line("M146 222 H154 M146 234 H154 M146 246 H154 M146 258 H154 M146 270 H154 M146 282 H154", cyan, 1.5)
    body.draw(Path(roundedRect: CGRect(x: 160, y: 236, width: 22, height: 12), cornerRadius: 3), fill: night, stroke: lime, width: 1.8)
    body.line("M164 242 H178", lime.opacity(min(1, 0.4 + 0.6 * m.pulse)), 2)
    body.line("M120 230 L122 290 M180 230 L178 290", cyan.opacity(0.7), 1.5)
    body.line("M104 292 Q150 312 196 292", lime, 3)
    body.draw(svg("M112 200 L150 222 L188 200 L196 214 L150 238 L104 214 Z"), fill: panel, stroke: cyan, width: 2.5)

    let head = body.moved(70, 90, scale: 0.8)
    for d in ["M44 82 L58 24 L96 56 Z", "M156 82 L142 24 L104 56 Z"] { head.draw(svg(d), fill: Color(hex: 0x5A4E7A), stroke: line, width: 4) }
    for d in ["M56 64 L62 38 L80 54 Z", "M144 64 L138 38 L120 54 Z"] { head.draw(svg(d), fill: magenta) }
    head.draw(oval(150, 58, 4), fill: lime)
    head.line("M146 46 L152 50", cyan, 3)
    head.draw(oval(100, 110, 70, 58), fill: fur, stroke: line, width: 4)
    head.line("M80 62 L88 80 L100 68 L112 80 L120 62", stripe, 5)
    head.line("M91 55 L93 64 M109 55 L107 64", stripe, 4)
    head.line(whiskerStripes, stripe, 4)
    head.draw(oval(100, 134, 32, 22), fill: Color(hex: 0x9C92BE))
    for x in [73.0, 127.0] { head.draw(oval(x, 104, 16, 17), fill: lime) }
    let eyes = head.moved(m.eyesX, m.eyesY)
    for x in [73.0, 127.0] {
        eyes.draw(oval(x, 105, 5, 11), fill: night)
        eyes.draw(oval(x + 4, 99, 3), fill: .white)
    }
    head.draw(svg("M44 92 Q44 82 56 82 H144 Q156 82 156 92 V112 Q156 126 140 126 H114 Q100 118 86 126 H60 Q44 126 44 112 Z"),
              fill: cyan.opacity(0.26), stroke: cyan, width: 3.5)
    head.line("M52 90 L66 90 M130 90 H148", Color(hex: 0xF2F0FF).opacity(0.8), 2.5)
    head.line("M132 116 H150 M138 110 H150 M50 116 L58 116", lime.opacity(min(1, 0.4 + 0.6 * m.pulse)), 1.8)
    head.line("M44 100 H30 M156 100 H170", cyan, 3)
    head.draw(svg("M93 128 Q100 124 107 128 L100 135 Z"), fill: magenta)
    head.line("M100 135 Q99 143 90 142 M100 135 Q101 143 110 142", line, 3)
    head.line("M66 134 L36 130 M66 140 L38 144 M134 134 L164 130 M134 140 L162 144", cyan.opacity(0.7), 2)

    for (angle, pivot, arm, sleeve, cuff, trim, x) in [
        (m.armL, 112.0, "M112 222 Q84 190 80 140", "M112 222 Q86 192 81 156", "M78 158 L91 154", "M96 196 L104 190", 80.0),
        (m.armR, 188.0, "M188 222 Q216 190 220 140", "M188 222 Q214 192 219 156", "M222 158 L209 154", "M204 196 L196 190", 220.0),
    ] {
        let a = body.rotated(angle, pivot, 222)
        a.line(arm, line, 24)
        a.line(sleeve, panel, 17)
        a.line(cuff, cyan, 4)
        a.line(trim, magenta, 3)
        a.draw(oval(x, 134, 12, 11), fill: fur, stroke: line, width: 3.5)
        a.draw(oval(x, 137, 5, 4), fill: pad)
        for (dx, y) in [(-7.0, 130.0), (0, 127), (7, 130)] { a.draw(oval(x + dx, y, 2.4), fill: pad) }
    }

    if done { sparkles(g, m.spark, [lime, magenta, cyan]) }
}
