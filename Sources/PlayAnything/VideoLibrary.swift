import Foundation

/// 视频文件的识别、文件夹递归扫描与排序
enum VideoLibrary {

    /// 支持的文件扩展名（小写）
    static let supportedExtensions: [String] = [
        "avi", "divx", "mp4", "m4v", "mov", "mkv", "webm", "flv", "wmv", "asf",
        "mpg", "mpeg", "m2ts", "ts", "mts", "rmvb", "rm", "3gp", "ogv", "vob"
    ]

    /// 是否是支持播放的视频文件（顺带过滤 macOS 的 `._xxx` 资源文件）
    static func isVideo(_ url: URL) -> Bool {
        let name = url.lastPathComponent
        guard !name.hasPrefix(".") else { return false }
        return supportedExtensions.contains(url.pathExtension.lowercased())
    }

    /// 把「文件 / 文件夹」混合列表展开成视频文件列表。
    /// 文件夹会递归扫描所有子文件夹，结果按路径做自然排序（1, 2, 10 而不是 1, 10, 2）。
    static func expand(_ urls: [URL]) -> [URL] {
        var result: [URL] = []
        for url in urls {
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else {
                continue
            }
            if isDirectory.boolValue {
                result.append(contentsOf: videos(in: url))
            } else if isVideo(url) {
                result.append(url)
            }
        }
        return result
    }

    /// 递归扫描文件夹内的视频文件，按路径自然排序
    static func videos(in folder: URL) -> [URL] {
        guard let enumerator = FileManager.default.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            return []
        }

        var urls: [URL] = []
        for case let url as URL in enumerator where isVideo(url) {
            urls.append(url)
        }
        return urls.sorted {
            $0.path.localizedStandardCompare($1.path) == .orderedAscending
        }
    }
}
