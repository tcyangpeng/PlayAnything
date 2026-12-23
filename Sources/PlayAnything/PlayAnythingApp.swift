import SwiftUI

@main
struct PlayAnythingApp: App {

    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var engine = PlayerEngine()

    var body: some Scene {
        // 单窗口体验：外部打开文件事件统一交给 AppDelegate 处理，禁止系统为其新建窗口
        WindowGroup {
            ContentView(engine: engine)
        }
        .handlesExternalEvents(matching: [])
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("打开文件…") {
                    OpenPanel.pickFiles(engine: engine)
                }
                .keyboardShortcut("o", modifiers: .command)

                Button("打开文件夹…") {
                    OpenPanel.pickFolders(engine: engine)
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Divider()

                Button("停止播放") {
                    engine.stop()
                }
                .keyboardShortcut(".", modifiers: .command)
                .disabled(engine.currentURL == nil)

                Button("清空播放列表") {
                    engine.clearPlaylist()
                }
                .disabled(engine.playlist.isEmpty)
            }

            CommandMenu("播放") {
                Button("播放 / 暂停") {
                    engine.togglePlayPause()
                }
                .keyboardShortcut(.space, modifiers: [])
                .disabled(engine.currentURL == nil)

                Button("上一首") {
                    engine.playPrevious()
                }
                .keyboardShortcut(.leftArrow, modifiers: .command)
                .disabled(engine.currentURL == nil)

                Button("下一首") {
                    engine.playNext()
                }
                .keyboardShortcut(.rightArrow, modifiers: .command)
                .disabled(engine.currentURL == nil)

                Divider()

                Button("快进 5 秒") {
                    engine.skip(by: 5)
                }
                .keyboardShortcut(.rightArrow, modifiers: [])
                .disabled(engine.currentURL == nil)

                Button("后退 5 秒") {
                    engine.skip(by: -5)
                }
                .keyboardShortcut(.leftArrow, modifiers: [])
                .disabled(engine.currentURL == nil)

                Divider()

                Button("切换全屏") {
                    toggleFullScreen()
                }
                .keyboardShortcut("f", modifiers: [.command, .control])
            }
        }
    }
}
