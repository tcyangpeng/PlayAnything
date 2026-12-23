import AppKit
import SwiftUI

/// 真正承载 VLC 画面的 NSView：纯黑底，不拦截鼠标事件（点击交给 SwiftUI 的手势处理）
final class VideoDrawableView: NSView {

    var onWindowChange: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isOpaque: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    /// 返回 nil 让点击穿透到 SwiftUI 层，这样「单击暂停 / 双击全屏」才能生效
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        onWindowChange?()
    }
}

/// 把 VLC 的渲染目标嵌入 SwiftUI
struct VideoSurface: NSViewRepresentable {

    @ObservedObject var engine: PlayerEngine

    final class Coordinator {
        let engine: PlayerEngine
        init(engine: PlayerEngine) { self.engine = engine }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(engine: engine)
    }

    func makeNSView(context: Context) -> VideoDrawableView {
        let view = VideoDrawableView(frame: .zero)

        view.onWindowChange = { [weak engine, weak view] in
            // 视图挂到窗口之后再强制绑定一次，避免首次播放时画面不铺满
            guard let engine, let view, view.window != nil else { return }
            engine.attach(view, force: true)
        }

        engine.attach(view)
        return view
    }

    func updateNSView(_ nsView: VideoDrawableView, context: Context) {
        // 视图被重建 / 复用时，确保 drawable 指向当前视图（attach 内部有去重，不会重复设置）
        if nsView.window != nil {
            engine.attach(nsView)
        }
    }

    static func dismantleNSView(_ nsView: VideoDrawableView, coordinator: Coordinator) {
        coordinator.engine.detach(nsView)
    }
}
