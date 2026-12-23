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
                    LazyVStack(spacing: 2) {
                        ForEach(rows) { item in
                            row(index: item.id, url: item.url)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 6)
                }
            }
        }
        .background(Color(white: 0.06))
    }

    // MARK: 顶部标题栏

    private var header: some View {
        HStack(spacing: 8) {
            Text("播放列表")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))

            Text("\(engine.playlist.count)")
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.45))
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(Color.white.opacity(0.08), in: Capsule())

            Spacer(minLength: 0)

            Button {
                engine.clearPlaylist()
            } label: {
                Image(systemName: "trash")
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white.opacity(0.8))
            .disabled(engine.playlist.isEmpty)
            .help("清空播放列表")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    // MARK: 醒目的文字按钮：打开文件 / 打开文件夹

    private var importBar: some View {
        HStack(spacing: 6) {
            Button {
                OpenPanel.pickFiles(engine: engine)
            } label: {
                Label("打开文件", systemImage: "doc.badge.plus")
                    .font(.system(size: 11.5, weight: .medium))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("选择一个或多个视频文件（⌘O）")

            Button {
                OpenPanel.pickFolders(engine: engine)
            } label: {
                Label("打开文件夹", systemImage: "folder.badge.plus")
                    .font(.system(size: 11.5, weight: .medium))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("选择一个或多个文件夹，递归导入其中的视频（⇧⌘O）")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    // MARK: 列表行

    private func row(index: Int, url: URL) -> some View {
        let isCurrent = (engine.currentIndex == index)

        return Button {
            engine.play(at: index)
        } label: {
            HStack(spacing: 8) {
                Group {
                    if isCurrent {
                        Image(systemName: engine.isPlaying ? "speaker.wave.2.fill" : "speaker.fill")
                            .foregroundStyle(Color.accentColor)
                    } else {
                        Text("\(index + 1)")
                            .foregroundStyle(Color.white.opacity(0.45))
                    }
                }
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .frame(width: 22, alignment: .center)

                VStack(alignment: .leading, spacing: 2) {
                    Text(url.lastPathComponent)
                        .font(.system(size: 12.5, weight: isCurrent ? .semibold : .regular))
                        .foregroundStyle(Color.white.opacity(isCurrent ? 1.0 : 0.85))
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Text(url.deletingLastPathComponent().lastPathComponent)
                        .font(.system(size: 10.5))
                        .foregroundStyle(Color.white.opacity(0.4))
                        .lineLimit(1)
                        .truncationMode(.head)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isCurrent ? Color.white.opacity(0.10) : Color.clear)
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
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(.white.opacity(0.3))

            Text("列表为空")
                .font(.callout)
                .foregroundStyle(.white.opacity(0.55))

            Text("点击上方「打开文件 / 打开文件夹」按钮，\n也可以把文件或文件夹拖进窗口，按顺序自动连播")
                .font(.caption)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .foregroundStyle(.white.opacity(0.4))
                .padding(.horizontal, 14)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
