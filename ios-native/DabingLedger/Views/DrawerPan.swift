import SwiftUI
import UIKit

/// 整个窗口上的一个横向拖动手势，给 X 那样的侧边抽屉用。
/// 用 UIKit 的原因：开始拖之后要把下面的滚动和按钮点击取消掉，SwiftUI 的手势做不到。
/// - `canBegin`：手指刚开始横着动时，问一句现在能不能算抽屉的手势（传入横向速度）。
struct DrawerPan: UIViewRepresentable {
    var canBegin: (CGFloat) -> Bool
    var changed: (CGFloat) -> Void
    var ended: (_ translation: CGFloat, _ velocity: CGFloat) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> Anchor {
        let view = Anchor()
        view.isUserInteractionEnabled = false
        view.coordinator = context.coordinator
        return view
    }

    func updateUIView(_ view: Anchor, context: Context) {
        let c = context.coordinator
        c.canBegin = canBegin
        c.changed = changed
        c.ended = ended
    }

    static func dismantleUIView(_ view: Anchor, coordinator: Coordinator) {
        view.detach()
    }

    /// 放进窗口后，把手势装到窗口上；离开时拆掉。
    final class Anchor: UIView {
        var coordinator: Coordinator?
        private weak var host: UIView?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            detach()
            guard let window, let coordinator else { return }
            let pan = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.handle(_:)))
            pan.delegate = coordinator
            pan.cancelsTouchesInView = true
            window.addGestureRecognizer(pan)
            coordinator.pan = pan
            host = window
        }

        func detach() {
            if let pan = coordinator?.pan { host?.removeGestureRecognizer(pan) }
            coordinator?.pan = nil
            host = nil
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var canBegin: (CGFloat) -> Bool = { _ in false }
        var changed: (CGFloat) -> Void = { _ in }
        var ended: (CGFloat, CGFloat) -> Void = { _, _ in }
        weak var pan: UIPanGestureRecognizer?

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            let v = pan.velocity(in: pan.view)
            // 偏横向就算，不用求手指画得多平。
            return abs(v.x) > abs(v.y) && canBegin(v.x)
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { false }

        @objc func handle(_ pan: UIPanGestureRecognizer) {
            let t = pan.translation(in: pan.view).x
            switch pan.state {
            case .changed: changed(t)
            case .ended: ended(t, pan.velocity(in: pan.view).x)
            case .cancelled, .failed: ended(t, 0)
            default: break
            }
        }
    }
}
