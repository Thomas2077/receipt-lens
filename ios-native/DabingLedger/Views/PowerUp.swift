import SwiftUI

/// 盖在赛博猫脸上的表情：先把原来的嘴或左眼盖住，再画笑嘴或闭上的眼。坐标和 CatAvatar 一样，按 200×200 画。
private struct CatFace: View {
    enum Part { case smile, wink }
    var part: Part
    var size: CGFloat

    var body: some View {
        Canvas { context, canvas in
            var g = context
            g.scaleBy(x: canvas.width / 200, y: canvas.height / 200)
            switch part {
            case .smile:
                g.fill(Path(ellipseIn: CGRect(x: 84, y: 133, width: 32, height: 16)), with: .color(Color(hex: 0x2E2552)))
                var mouth = Path()
                mouth.move(to: CGPoint(x: 83, y: 134))
                mouth.addQuadCurve(to: CGPoint(x: 117, y: 134), control: CGPoint(x: 100, y: 154))
                g.stroke(mouth, with: .color(Color(hex: 0x22E6F2)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
            case .wink:
                g.fill(Path(ellipseIn: CGRect(x: 56, y: 88, width: 34, height: 36)), with: .color(Color(hex: 0x23506E)))
                var eye = Path()
                eye.move(to: CGPoint(x: 60, y: 109))
                eye.addQuadCurve(to: CGPoint(x: 86, y: 109), control: CGPoint(x: 73, y: 93))
                g.stroke(eye, with: .color(Color(hex: 0xC6FF3D)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            }
        }
        .frame(width: size, height: size)
    }
}

/// 保存 Key 之后的小动画：普通的大饼被「AI 加成」，变成戴护目镜的赛博猫。大约两秒，自己关掉。
struct PowerUpView: View {
    var done: () -> Void
    @State private var charging = false
    @State private var powered = false
    @State private var flash = false
    @State private var label = false
    @State private var smile = false
    @State private var wink = false
    @State private var shown = false
    @State private var spin = 0.0

    private let neon = Color(hex: 0x22E6F2), pink = Color(hex: 0xFF3DA8), lime = Color(hex: 0xC6FF3D)

    var body: some View {
        ZStack {
            Color.black.opacity(shown ? 0.55 : 0).ignoresSafeArea()
            VStack(spacing: 22) {
                ZStack {
                    // 蓄力：光环一圈圈扩出去
                    ForEach(0..<3, id: \.self) { i in
                        Circle()
                            .stroke(i == 1 ? pink : neon, lineWidth: 3)
                            .frame(width: 150, height: 150)
                            .scaleEffect(charging ? 2.1 : 0.7)
                            .opacity(charging ? 0 : (shown ? 0.9 : 0))
                            .animation(.easeOut(duration: 0.7).delay(Double(i) * 0.18), value: charging)
                    }
                    // 绕着转的小星星
                    ForEach(0..<6, id: \.self) { i in
                        Image(systemName: "sparkle")
                            .font(.system(size: i % 2 == 0 ? 16 : 11, weight: .bold))
                            .foregroundStyle(i % 2 == 0 ? lime : neon)
                            .offset(y: -96)
                            .rotationEffect(.degrees(Double(i) * 60 + spin))
                            .opacity(charging ? 1 : 0)
                            .scaleEffect(powered ? 1.6 : 1)
                    }
                    ZStack {
                        CatAvatar(size: 140, variant: false).opacity(powered ? 0 : 1)
                        CatAvatar(size: 140, variant: true).opacity(powered ? 1 : 0)
                        // 变身之后：先微笑，再对着你眨一下左眼
                        CatFace(part: .smile, size: 140).opacity(smile ? 1 : 0)
                        CatFace(part: .wink, size: 140).opacity(wink ? 1 : 0)
                    }
                    .clipShape(.circle)
                    .overlay(Circle().stroke(powered ? neon : .white.opacity(0.6), lineWidth: 4))
                    .shadow(color: powered ? neon : .clear, radius: powered ? 22 : 0)
                    .scaleEffect(powered ? 1 : (charging ? 1.04 : 0.8))
                    .rotationEffect(.degrees(charging && !powered ? 2.5 : 0))
                    .overlay(Circle().fill(.white).opacity(flash ? 0.9 : 0))
                }
                .frame(width: 240, height: 240)
                VStack(spacing: 6) {
                    Text("AI 加成").font(.system(size: 26, weight: .black)).foregroundStyle(neon)
                        .shadow(color: neon.opacity(0.8), radius: 8)
                    Text("大饼学会看小票了").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                }
                .opacity(label ? 1 : 0)
                .scaleEffect(label ? 1 : 0.6)
            }
            .scaleEffect(shown ? 1 : 0.85)
            .opacity(shown ? 1 : 0)
        }
        .task {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.easeOut(duration: 0.25)) { shown = true }
            withAnimation(.linear(duration: 1.6)) { spin = 180 }
            try? await Task.sleep(for: .milliseconds(250))
            withAnimation(.easeInOut(duration: 0.12).repeatCount(5, autoreverses: true)) { charging = true }
            try? await Task.sleep(for: .milliseconds(650))
            // 变身：闪一下，换成赛博猫
            withAnimation(.easeOut(duration: 0.1)) { flash = true }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            try? await Task.sleep(for: .milliseconds(100))
            withAnimation(.spring(response: 0.4, dampingFraction: 0.55)) { powered = true }
            withAnimation(.easeOut(duration: 0.35)) { flash = false }
            try? await Task.sleep(for: .milliseconds(250))
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { label = true }
            // 微笑 → 眨左眼 → 睁开
            try? await Task.sleep(for: .milliseconds(100))
            withAnimation(.easeOut(duration: 0.2)) { smile = true }
            try? await Task.sleep(for: .milliseconds(250))
            withAnimation(.easeOut(duration: 0.06)) { wink = true }
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            try? await Task.sleep(for: .milliseconds(280))
            withAnimation(.easeOut(duration: 0.08)) { wink = false }
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(.easeIn(duration: 0.25)) { shown = false }
            try? await Task.sleep(for: .milliseconds(250))
            done()
        }
    }
}
