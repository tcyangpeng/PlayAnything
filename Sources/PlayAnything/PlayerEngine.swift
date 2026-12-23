import AppKit
import Combine
import Foundation
import VLCKitSPM

/// 播放引擎：封装 VLCKit 的 VLCMediaPlayer，向 SwiftUI 暴露播放状态。
///
/// 支持播放列表：导入多个文件或文件夹（递归扫描）后按顺序依次播放，
/// 一首播完（或解码失败）会自动切到下一首。
final class PlayerEngine: NSObject, ObservableObject, @unchecked Sendable {

    // MARK: - 对外状态

    /// 播放列表（按播放顺序）
    @Published private(set) var playlist: [URL] = []
    /// 当前播放项在列表中的下标
    @Published private(set) var currentIndex: Int?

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

    var currentURL: URL? {
        guard let index = currentIndex, playlist.indices.contains(index) else { return nil }
        return playlist[index]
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

    // MARK: - 列表管理

    /// 用单个文件替换整个播放列表并开始播放（Finder「打开方式」等场景）
    func open(_ url: URL) {
        guard url.isFileURL, FileManager.default.fileExists(atPath: url.path) else {
            statusText = "文件不存在或无法访问"
            return
        }
        playlist = [url]
        startPlayback(at: 0)
    }

    /// 导入若干文件 / 文件夹（文件夹递归扫描），追加到列表末尾；
    /// 列表原本为空时会自动开始播放第一首。扫描在后台线程进行，不卡界面。
    func importURLs(_ urls: [URL]) {
        guard !urls.isEmpty else { return }

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let videos = VideoLibrary.expand(urls)
            DispatchQueue.main.async {
                self?.appendImported(videos)
            }
        }
    }

    private func appendImported(_ videos: [URL]) {
        guard !videos.isEmpty else {
            flashStatus("没有找到可播放的视频文件")
            return
        }

        // 去重：已经在列表里的文件不重复添加
        var seen = Set(playlist.map { $0.standardizedFileURL.path })
        var added: [URL] = []
        for url in videos {
            let key = url.standardizedFileURL.path
            if seen.insert(key).inserted {
                added.append(url)
            }
        }

        guard !added.isEmpty else {
            flashStatus("所选文件已在播放列表中")
            return
        }

        playlist.append(contentsOf: added)

        // 原本没有在播放任何东西，就从第一首开始
        if currentIndex == nil {
            startPlayback(at: 0)
        }
    }

    // MARK: - 播放控制

    /// 播放列表中的某一项；点在当前项上等于继续播放 / 重播
    func play(at index: Int) {
        guard playlist.indices.contains(index) else { return }
        if index == currentIndex {
            if !player.isPlaying { player.play() }
            return
        }
        startPlayback(at: index)
    }

    func togglePlayPause() {
        guard currentIndex != nil else { return }
        if player.isPlaying {
            player.pause()
        } else {
            // 暂停后继续、播放结束后重播，都直接 play()
            player.play()
        }
    }

    func stop() {
        guard currentIndex != nil else { return }
        player.stop()
        isPlaying = false
        isBuffering = false
        currentTime = 0
        position = 0
        statusText = "已停止"
    }

    func playNext() {
        guard let index = currentIndex else { return }
        guard playlist.indices.contains(index + 1) else {
            flashStatus("已经是最后一首")
            return
        }
        startPlayback(at: index + 1)
    }

    func playPrevious() {
        guard let index = currentIndex else { return }
        // 播放超过 3 秒时，「上一首」先重播当前这首（常见播放器习惯）
        if currentTime > 3 || index == 0 {
            startPlayback(at: index)
            return
        }
        startPlayback(at: index - 1)
    }

    /// 跳转到 0...1 的相对位置
    func seek(to fraction: Double) {
        guard currentIndex != nil, duration > 0 else { return }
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

    // MARK: - 列表编辑

    /// 从列表移除指定项；若移除的是正在播放的项，会自动切到下一首（没有下一首则切到上一首）
    func removeFromPlaylist(at index: Int) {
        guard playlist.indices.contains(index) else { return }

        let removedCurrent = (index == currentIndex)
        playlist.remove(at: index)

        if playlist.isEmpty {
            resetToEmpty()
            return
        }

        guard let current = currentIndex else { return }
        if removedCurrent {
            startPlayback(at: min(current, playlist.count - 1))
        } else if index < current {
            currentIndex = current - 1
        }
    }

    func clearPlaylist() {
        resetToEmpty()
    }

    private func resetToEmpty() {
        player.stop()
        playlist = []
        currentIndex = nil
        isPlaying = false
        isBuffering = false
        currentTime = 0
        duration = 0
        position = 0
        statusText = nil
    }

    // MARK: - 内部实现

    private func startPlayback(at index: Int) {
        guard playlist.indices.contains(index) else { return }

        currentIndex = index
        currentTime = 0
        duration = 0
        position = 0
        statusText = nil
        isBuffering = true

        player.stop()
        player.media = VLCMedia(url: playlist[index])
        player.rate = Float(rate)
        applyVolume()
        player.play()
    }

    /// 显示一条短暂的状态提示，2.5 秒后自动消失
    private func flashStatus(_ text: String) {
        statusText = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            guard let self, self.statusText == text else { return }
            self.statusText = nil
        }
    }

    private func applyVolume() {
        player.audio?.volume = Int32((volume * 100).rounded())
    }
}

// MARK: - VLCMediaPlayerDelegate

extension PlayerEngine: VLCMediaPlayerDelegate {

    func mediaPlayerStateChanged(_ aNotification: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            // 回到主线程后再读取最新状态，避免过期的通知导致重复切歌
            self.handleState(self.player.state)
        }
    }

    func mediaPlayerTimeChanged(_ aNotification: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.syncProgress()
        }
    }

    private func handleState(_ state: VLCMediaPlayerState) {
        isPlaying = (state == .playing)
        isBuffering = (state == .opening || state == .buffering)

        switch state {
        case .playing:
            statusText = nil
            // 音频输出建立之后再同步一次音量和倍速，保证打开新文件后设置仍然生效
            applyVolume()
            if abs(player.rate - Float(rate)) > 0.001 {
                player.rate = Float(rate)
            }

        case .ended:
            // 一首播完 → 自动连播下一首
            if let index = currentIndex, playlist.indices.contains(index + 1) {
                startPlayback(at: index + 1)
            } else {
                statusText = "播放结束"
            }

        case .error:
            // 解码失败 → 自动跳过，尝试下一首
            if let index = currentIndex, playlist.indices.contains(index + 1) {
                startPlayback(at: index + 1)
            } else {
                statusText = "无法播放：文件可能已损坏，或编码不受支持"
            }

        default:
            break
        }
    }

    private func syncProgress() {
        let time = Double(player.time?.intValue ?? 0) / 1000.0
        let length = Double(player.media?.length?.intValue ?? 0) / 1000.0

        currentTime = max(0, time)
        if length > 0 {
            duration = length
        }
        position = min(max(Double(player.position), 0), 1)
    }
}
