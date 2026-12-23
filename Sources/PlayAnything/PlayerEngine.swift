import AppKit
import Combine
import Foundation
import VLCKitSPM

/// 播放引擎：封装 VLCKit 的 VLCMediaPlayer，向 SwiftUI 暴露播放状态。
///
/// 系统自带的 QuickTime / AVPlayer 只认 MP4、MOV 这类容器；
/// 而 VLCKit 内置 libvlc，AVI（Xvid / DivX / MJPEG…）、MP4、MOV、MKV、FLV、WMV、WebM 等
/// 都能直接解码播放，不需要转码。
final class PlayerEngine: NSObject, ObservableObject, @unchecked Sendable {

    // MARK: - 对外状态

    @Published private(set) var currentURL: URL?
    @Published private(set) var isPlaying = false
    @Published private(set) var isBuffering = false
    @Published private(set) var currentTime: Double = 0   // 秒
    @Published private(set) var duration: Double = 0      // 秒
    @Published private(set) var position: Double = 0      // 0...1
    @Published private(set) var statusText: String?

    /// 音量：0...1
    @Published var volume: Double = 0.8 {
        didSet {
            applyVolume()
            UserDefaults.standard.set(volume, forKey: Self.volumeKey)
        }
    }

    /// 倍速：0.25...4.0
    @Published var rate: Double = 1.0 {
        didSet {
            player.rate = Float(rate)
        }
    }

    // MARK: - 内部

    private let player = VLCMediaPlayer()

    private static let volumeKey = "PlayAnything.volume"
    private weak var drawableView: NSView?
    private var drawableBound = false

    override init() {
        super.init()

        player.delegate = self

        let saved = UserDefaults.standard.object(forKey: Self.volumeKey) as? Double ?? 0.8
        // 注意：初始化阶段给属性赋值不会触发 didSet，所以这里手动同步一次
        volume = min(max(saved, 0), 1)
        applyVolume()
    }

    deinit {
        player.delegate = nil
        player.stop()
    }

    // MARK: - 画面绑定

    /// 把 VLC 的渲染目标绑定到指定的 NSView 上
    func attach(_ view: NSView, force: Bool = false) {
        if !force && drawableBound && drawableView === view { return }
        drawableView = view
        player.drawable = view
        drawableBound = true
    }

    func detach(_ view: NSView) {
        guard drawableView === view else { return }
        player.drawable = nil
        drawableView = nil
        drawableBound = false
    }

    // MARK: - 播放控制

    func open(_ url: URL) {
        guard url.isFileURL, FileManager.default.fileExists(atPath: url.path) else {
            statusText = "文件不存在或无法访问"
            return
        }

        currentURL = url
        currentTime = 0
        duration = 0
        position = 0
        statusText = nil
        isBuffering = true

        player.stop()
        player.media = VLCMedia(url: url)
        player.rate = Float(rate)
        applyVolume()
        player.play()
    }

    func togglePlayPause() {
        guard currentURL != nil else { return }
        if player.isPlaying {
            player.pause()
        } else {
            // 暂停后继续、播放结束后重播，都直接 play()
            player.play()
        }
    }

    func stop() {
        guard currentURL != nil else { return }
        player.stop()
        isPlaying = false
        isBuffering = false
        currentTime = 0
        position = 0
        statusText = "已停止"
    }

    /// 跳转到 0...1 的相对位置
    func seek(to fraction: Double) {
        guard currentURL != nil, duration > 0 else { return }
        let clamped = min(max(fraction, 0), 1)
        player.position = Float(clamped)
        position = clamped
        currentTime = clamped * duration
    }

    /// 相对当前位置前后跳转（秒）
    func skip(by seconds: Double) {
        guard duration > 0 else { return }
        let target = min(max(currentTime + seconds, 0), max(duration - 0.2, 0))
        seek(to: target / duration)
    }

    private func applyVolume() {
        player.audio?.volume = Int32((volume * 100).rounded())
    }
}

// MARK: - VLCMediaPlayerDelegate

extension PlayerEngine: VLCMediaPlayerDelegate {

    func mediaPlayerStateChanged(_ aNotification: Notification) {
        let state = player.state
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }

            self.isPlaying = (state == .playing)
            self.isBuffering = (state == .opening || state == .buffering)

            switch state {
            case .playing:
                self.statusText = nil
                // 音频输出建立之后再同步一次音量和倍速，保证打开新文件后设置仍然生效
                self.applyVolume()
                if abs(self.player.rate - Float(self.rate)) > 0.001 {
                    self.player.rate = Float(self.rate)
                }
            case .ended:
                self.statusText = "播放结束"
            case .error:
                self.statusText = "无法播放：文件可能已损坏，或编码不受支持"
            default:
                break
            }
        }
    }

    func mediaPlayerTimeChanged(_ aNotification: Notification) {
        let time = Double(player.time?.intValue ?? 0) / 1000.0
        let length = Double(player.media?.length?.intValue ?? 0) / 1000.0
        let pos = Double(player.position)

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.currentTime = max(0, time)
            if length > 0 {
                self.duration = length
            }
            self.position = min(max(pos, 0), 1)
        }
    }
}
