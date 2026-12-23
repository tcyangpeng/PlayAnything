import SwiftUI

@main
struct PlayAnythingApp: App {

    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var engine = PlayerEngine()

    var body: some Scene {
        WindowGroup {
            ContentView(engine: engine)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("打开文件…") {
                    OpenPanel.pick(engine: engine)
                }
                .keyboardShortcut("o", modifiers: .command)

                Divider()

                Button("停止播放") {
                    engine.stop()
                }
                .keyboardShortcut(".", modifiers: .command)
                .disabled(engine.currentURL == nil)
            }

            CommandMenu("播放") {
                Button("播放 / 暂停") {
                    engine.togglePlayPause()
                }
                .keyboardShortcut(.space, modifiers: [])
                .disabled(engine.currentURL == nil)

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
