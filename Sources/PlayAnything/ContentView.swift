import AppKit
import Combine
import SwiftUI
import UniformTypeIdentifiers

// MARK: - 拖放收集器（一次拖入多个文件/文件夹时用）

private final class URLCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var urls: [URL] = []

    func append(_ url: URL) {
        lock.lock()
        urls.append(url)
        lock.unlock()
    }

    func snapshot() -> [URL] {
        lock.lock()
        defer { lock.unlock() }
        return urls
    }
}

// MARK: - 主界面

struct ContentView: View {

    @ObservedObject var engine: PlayerEngine
    @State private var isDropTargeted = false

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                playerArea
                ControlBar(engine: engine)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 1)

            PlaylistPanel(engine: engine)
                .frame(width: 280)
        }
        .background(Color.black)
        .preferredColorScheme(.dark)
        .frame(minWidth: 1040, minHeight: 580)
        .navigationTitle(windowTitle)
        .onAppear(perform: consumePendingOpenRequest)
        .onReceive(NotificationCenter.default.publisher(for: .playAnythingOpenFile)) { note in
            if let url = note.object as? URL {
                engine.open(url)
            }
        }
        .onDrop(of: [UTType.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDrop(providers)
        }
        .toolbar {
            ToolbarItemGroup(placement: .automatic) {
                Button {
                    OpenPanel.pickFiles(engine: engine)
                } label: {
                    Label("打开文件", systemImage: "doc.badge.plus")
                }
                .labelStyle(.titleAndIcon)
                .help("选择一个或多个视频文件（⌘O）")

                Button {
                    OpenPanel.pickFolders(engine: engine)
                } label: {
                    Label("打开文件夹", systemImage: "folder.badge.plus")
                }
                .labelStyle(.titleAndIcon)
                .help("选择一个或多个文件夹，递归导入其中的视频（⇧⌘O）")

                Button {
                    engine.clearPlaylist()
                } label: {
                    Label("清空列表", systemImage: "trash")
                }
                .labelStyle(.titleAndIcon)
                .disabled(engine.playlist.isEmpty)
                .help("清空播放列表")
            }
        }
    }

    private var windowTitle: String {
        guard let url = engine.currentURL else { return "PlayAnything" }
        if engine.playlist.count > 1, let index = engine.currentIndex {
            return "PlayAnything — \(index + 1)/\(engine.playlist.count) · \(url.lastPathComponent)"
        }
        return "PlayAnything — \(url.lastPathComponent)"
    }

    // MARK: 播放区域

    private var playerArea: some View {
        ZStack {
            Color.black

            VideoSurface(engine: engine)

            if engine.currentURL == nil {
                emptyState
            }

            if engine.isBuffering {
                ProgressView()
                    .progressViewStyle(.circular)
                    .controlSize(.large)
                    .tint(.white)
            } else if let status = engine.statusText {
                Text(status)
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(Color.black.opacity(0.6), in: Capsule())
                    .overlay(
                        Capsule().strokeBorder(Color.white.opacity(0.15), lineWidth: 1)
                    )
            }

            if isDropTargeted {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 3, dash: [10, 6]))
                    .padding(14)

                Text("松开鼠标导入播放")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(Color.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 10))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            toggleFullScreen()
        }
        .onTapGesture {
            engine.togglePlayPause()
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "film.stack")
                .font(.system(size: 54, weight: .light))
                .foregroundStyle(.white.opacity(0.7))

            Text("把视频文件或文件夹拖到这里")
                .font(.title3.weight(.medium))
                .foregroundStyle(.white.opacity(0.92))

            Text("AVI · MP4 · MOV · MKV · FLV · WMV · WebM 等格式都支持，可一次打开多个文件夹依次播放")
                .font(.callout)
                .foregroundStyle(.white.opacity(0.55))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 30)

            HStack(spacing: 10) {
                Button {
                    OpenPanel.pickFiles(engine: engine)
                } label: {
                    Label("打开文件…", systemImage: "doc.badge.plus")
                        .padding(.horizontal, 4)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    OpenPanel.pickFolders(engine: engine)
                } label: {
                    Label("打开文件夹…", systemImage: "folder.badge.plus")
                        .padding(.horizontal, 4)
                }
                .buttonStyle(.bordered)
            }
            .controlSize(.large)
            .padding(.top, 8)

            Text("也可以点击窗口顶部工具栏的「打开文件 / 打开文件夹」按钮")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.4))
                .padding(.top, 2)
        }
        .padding(30)
    }

    // MARK: 交互

    private func consumePendingOpenRequest() {
        if let url = OpenRequestStore.shared.pendingURL {
            OpenRequestStore.shared.pendingURL = nil
            engine.open(url)
        }
    }

    /// 支持一次拖入多个文件 / 文件夹
    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        let valid = providers.filter {
            $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier)
        }
        guard !valid.isEmpty else { return false }

        let engine = self.engine
        let collector = URLCollector()
        let group = DispatchGroup()

        for provider in valid {
            group.enter()
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                defer { group.leave() }
                var url: URL?
                if let data = item as? Data {
                    url = URL(dataRepresentation: data, relativeTo: nil)
                } else if let value = item as? URL {
                    url = value
                } else if let string = item as? String {
                    url = URL(string: string)
                }
                if let url {
                    collector.append(url)
                }
            }
        }

        group.notify(queue: .main) {
            engine.importURLs(collector.snapshot())
        }
        return true
    }
}

// MARK: - 底部控制栏

struct ControlBar: View {

    @ObservedObject var engine: PlayerEngine

    @State private var isScrubbing = false
    @State private var scrubPosition: Double = 0

    private struct RateOption: Identifiable {
        let id: Double
        let label: String
    }

    private static let rates: [RateOption] = [
        RateOption(id: 0.5, label: "0.5×"),
        RateOption(id: 0.75, label: "0.75×"),
        RateOption(id: 1.0, label: "1×"),
        RateOption(id: 1.25, label: "1.25×"),
        RateOption(id: 1.5, label: "1.5×"),
        RateOption(id: 2.0, label: "2×")
    ]

    private var displayedPosition: Double {
        isScrubbing ? scrubPosition : engine.position
    }

    private var displayedTime: Double {
        isScrubbing ? scrubPosition * engine.duration : engine.currentTime
    }

    private var positionBinding: Binding<Double> {
        Binding(
            get: { displayedPosition },
            set: { newValue in
                scrubPosition = newValue
                isScrubbing = true
            }
        )
    }

    private var currentRateLabel: String {
        Self.rates.first(where: { abs($0.id - engine.rate) < 0.001 })?.label ?? "1×"
    }

    private var volumeIcon: String {
        if engine.volume <= 0.001 { return "speaker.slash.fill" }
        if engine.volume < 0.5 { return "speaker.wave.1.fill" }
        return "speaker.wave.2.fill"
    }

    var body: some View {
        HStack(spacing: 12) {
            // 上一首
            Button {
                engine.playPrevious()
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.system(size: 13))
                    .frame(width: 22, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(engine.currentURL == nil)
            .help("上一首（⌘←）")

            // 播放 / 暂停
            Button {
                engine.togglePlayPause()
            } label: {
                Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(engine.currentURL == nil)
            .help(engine.isPlaying ? "暂停（空格）" : "播放（空格）")

            // 下一首
            Button {
                engine.playNext()
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: 13))
                    .frame(width: 22, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(engine.currentURL == nil)
            .help("下一首（⌘→）")

            // 停止
            Button {
                engine.stop()
            } label: {
                Image(systemName: "stop.fill")
                    .font(.system(size: 13))
                    .frame(width: 22, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(engine.currentURL == nil)
            .help("停止（⌘.）")

            // 当前时间
            Text(formatTime(displayedTime))
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.85))
                .frame(width: 56, alignment: .trailing)

            // 进度条
            Slider(value: positionBinding, in: 0...1) { editing in
                if editing {
                    scrubPosition = engine.position
                    isScrubbing = true
                } else {
                    isScrubbing = false
                    engine.seek(to: scrubPosition)
                }
            }
            .controlSize(.small)
            .tint(.white)
            .disabled(engine.duration <= 0)

            // 总时长
            Text(formatTime(engine.duration))
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.6))
                .frame(width: 56, alignment: .leading)

            // 倍速
            Menu {
                ForEach(Self.rates) { option in
                    Button {
                        engine.rate = option.id
                    } label: {
                        if abs(engine.rate - option.id) < 0.001 {
                            Label(option.label, systemImage: "checkmark")
                        } else {
                            Text(option.label)
                        }
                    }
                }
            } label: {
                Text(currentRateLabel)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .frame(width: 42)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("播放速度")

            // 音量
            HStack(spacing: 5) {
                Image(systemName: volumeIcon)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.8))
                    .frame(width: 16)

                Slider(value: $engine.volume, in: 0...1)
                    .controlSize(.small)
                    .tint(.white)
                    .frame(width: 78)
            }
            .help("音量")

            // 全屏
            Button {
                toggleFullScreen()
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("全屏（⌃⌘F）")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .background(Color(white: 0.08))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 1)
        }
    }
}

// MARK: - 工具函数与文件选择

func formatTime(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds > 0 else { return "00:00" }
    let total = Int(seconds.rounded())
    let hours = total / 3600
    let minutes = (total % 3600) / 60
    let secs = total % 60
    if hours > 0 {
        return String(format: "%d:%02d:%02d", hours, minutes, secs)
    }
    return String(format: "%02d:%02d", minutes, secs)
}

@MainActor
func toggleFullScreen() {
    guard let window = NSApp.keyWindow ?? NSApp.mainWindow ?? NSApp.windows.first else { return }
    window.toggleFullScreen(nil)
}

enum OpenPanel {

    /// 导入多个视频文件（追加到播放列表）
    @MainActor
    static func pickFiles(engine: PlayerEngine) {
        let panel = NSOpenPanel()
        panel.title = "选择视频文件"
        panel.message = "可一次选择多个视频（AVI、MP4、MOV、MKV 等）"
        panel.prompt = "导入"
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsOtherFileTypes = true

        var types: [UTType] = [.movie, .video]
        for ext in VideoLibrary.supportedExtensions {
            if let type = UTType(filenameExtension: ext), !types.contains(type) {
                types.append(type)
            }
        }
        panel.allowedContentTypes = types

        if panel.runModal() == .OK, !panel.urls.isEmpty {
            engine.importURLs(panel.urls)
        }
    }

    /// 导入一个或多个文件夹（递归扫描其中的视频，追加到播放列表）
    @MainActor
    static func pickFolders(engine: PlayerEngine) {
        let panel = NSOpenPanel()
        panel.title = "导入文件夹"
        panel.message = "选择包含视频的文件夹，会递归扫描子文件夹并按顺序加入播放列表"
        panel.prompt = "导入"
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = false
        panel.allowedContentTypes = [.folder]

        if panel.runModal() == .OK, !panel.urls.isEmpty {
            engine.importURLs(panel.urls)
        }
    }
}
