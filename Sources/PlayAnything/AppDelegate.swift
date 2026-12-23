import AppKit

extension Notification.Name {
    static let playAnythingOpenFile = Notification.Name("PlayAnything.openFile")
}

/// 记录启动时通过 Finder「打开方式」传入、但界面还没准备好的文件地址
final class OpenRequestStore: @unchecked Sendable {
    static let shared = OpenRequestStore()
    var pendingURL: URL?
    private init() {}
}

final class AppDelegate: NSObject, NSApplicationDelegate {

    func applicationDidFinishLaunching(_ notification: Notification) {
        // 以 `swift run` 方式启动（没有 .app 包）时，也能正常显示窗口和菜单栏
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Finder 里双击 / 右键「打开方式」把文件交给本应用时触发
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first else { return }
        OpenRequestStore.shared.pendingURL = url
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .playAnythingOpenFile, object: url)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
