import SwiftUI

/// 对话里「我」的头像：布偶猫八筒。
struct BatongAvatar: View {
    var size: CGFloat = 40
    var body: some View {
        Canvas { context, canvas in
            var g = context
            g.scaleBy(x: canvas.width / 40, y: canvas.height / 40)
            g.draw(Path(CGRect(x: 0, y: 0, width: 40, height: 40)), fill: Color(hex: 0x8E6BC4))
            g.draw(svg("M7 19 L8 5 L18 13 Z"), fill: Color(hex: 0x6B5648))
            g.draw(svg("M33 19 L32 5 L22 13 Z"), fill: Color(hex: 0x6B5648))
            g.draw(oval(20, 24, 14, 13), fill: Color(hex: 0xF4EEE6))
            g.draw(svg("M8 20 Q12 10 20 15 Q28 10 32 20 Q27 26 23 23 L20 17 L17 23 Q12 26 8 20 Z"), fill: Color(hex: 0x8A7466))
            for x in [14.5, 25.5] {
                g.draw(oval(x, 22, 2.8), fill: Color(hex: 0x6FA8E0))
                g.draw(oval(x, 22, 1.3), fill: Color(hex: 0x14202E))
            }
            g.draw(svg("M18.5 27 L21.5 27 L20 29 Z"), fill: Color(hex: 0xC97E86))
        }
        .frame(width: size, height: size)
        .clipShape(.circle)
        .accessibilityLabel("八筒")
    }
}

/// 记完账后从左滚到右的毛线球，身后拖一根线。
struct YarnRoll: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rolled = false
    private let color = Color(hex: 0xE08A5A)

    var body: some View {
        GeometryReader { space in
            let end = max(0, space.size.width - 30)
            ZStack(alignment: .leading) {
                Capsule().fill(color)
                    .frame(width: rolled ? end + 8 : 0, height: 2)
                    .offset(y: 12)
                Canvas { g, _ in
                    g.draw(oval(15, 15, 13), fill: color)
                    for d in ["M4 9 C12 10 20 16 24 24", "M3 16 C9 17 14 21 18 27", "M9 4 C17 6 25 12 27 19", "M24 6 C15 10 9 17 7 25"] {
                        g.draw(svg(d), stroke: Color(hex: 0xFBE3D2), width: 1.6)
                    }
                }
                .frame(width: 30, height: 30)
                .rotationEffect(.degrees(rolled ? 1080 : 0))
                .offset(x: rolled ? end : 0)
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 32)
        .accessibilityHidden(true)
        .onAppear {
            if reduceMotion { rolled = true } else { withAnimation(.easeInOut(duration: 2.4)) { rolled = true } }
        }
    }
}
