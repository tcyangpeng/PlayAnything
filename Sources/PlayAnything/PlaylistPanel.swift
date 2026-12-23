import SwiftUI

/// 右侧播放列表栏：显示导入的视频，点击切歌、右键移除
struct PlaylistPanel: View {

    @ObservedObject var engine: PlayerEngine

    private struct Row: Identifiable {
        let id: Int
        let url: URL
    }

    private var rows: [Row] {
        engine.playlist.enumerated().map { Row(id: $0.offset, url: $0.element) }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().overlay(Color.white.opacity(0.08))
            importBar
            Divider().overlay(Color.white.opacity(0.08))

            if engine.playlist.isEmpty {
                emptyHint
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(rows) { item in
                            row(index: item.id, url: item.url)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 8)
                }
            }
        }
        .background(Color(white: 0.06))
    }

    // MARK: 顶部标题栏

    private var header: some View {
        HStack(spacing: 10) {
            Text("播放列表")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)

            Text("\(engine.playlist.count)")
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.72))
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(Color.white.opacity(0.12), in: Capsule())

            Spacer(minLength: 0)

            Button {
                engine.clearPlaylist()
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 15, weight: .medium))
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white.opacity(0.95))
            .disabled(engine.playlist.isEmpty)
            .help("清空播放列表")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    // MARK: 醒目的文字按钮：打开文件 / 打开文件夹

    private var importBar: some View {
        HStack(spacing: 12) {
            Button {
                OpenPanel.pickFiles(engine: engine)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "doc.badge.plus")
                    Text("打开文件")
                }
                .font(.system(size: 15, weight: .medium))
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 6)
                .padding(.vertical, 7)
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)
            .help("选择一个或多个视频文件（⌘O）")

            Button {
                OpenPanel.pickFolders(engine: engine)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "folder.badge.plus")
                    Text("打开文件夹")
                }
                .font(.system(size: 15, weight: .medium))
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 6)
                .padding(.vertical, 7)
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)
            .help("选择一个或多个文件夹，递归导入其中的视频（⇧⌘O）")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
    }

    // MARK: 列表行

    private func row(index: Int, url: URL) -> some View {
        let isCurrent = (engine.currentIndex == index)

        return Button {
            engine.play(at: index)
        } label: {
            HStack(spacing: 10) {
                Group {
                    if isCurrent {
                        Image(systemName: engine.isPlaying ? "speaker.wave.2.fill" : "speaker.fill")
                            .foregroundStyle(Color.accentColor)
                    } else {
                        Text("\(index + 1)")
                            .foregroundStyle(Color.white.opacity(0.72))
                    }
                }
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .frame(width: 28, alignment: .center)

                VStack(alignment: .leading, spacing: 3) {
                    Text(url.lastPathComponent)
                        .font(.system(size: 15, weight: isCurrent ? .semibold : .regular))
                        .foregroundStyle(Color.white.opacity(isCurrent ? 1.0 : 0.95))
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Text(url.deletingLastPathComponent().lastPathComponent)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color.white.opacity(0.72))
                        .lineLimit(1)
                        .truncationMode(.head)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isCurrent ? Color.white.opacity(0.14) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(url.path)
        .contextMenu {
            Button("播放") {
                engine.play(at: index)
            }
            Button("从列表移除") {
                engine.removeFromPlaylist(at: index)
            }
        }
    }

    // MARK: 空状态

    private var emptyHint: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: "music.note.list")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(.white.opacity(0.55))

            Text("列表为空")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))

            Text("点击上方「打开文件 / 打开文件夹」按钮，\n也可以把文件或文件夹拖进窗口，按顺序自动连播")
                .font(.system(size: 13))
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .foregroundStyle(.white.opacity(0.68))
                .padding(.horizontal, 18)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
