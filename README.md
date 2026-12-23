# PlayAnything

一个用 **SwiftUI + VLCKit** 写的 macOS 播放器：系统自带的 QuickTime 只认 MP4/MOV，放不了 AVI（Xvid / DivX / MJPEG 等编码），这个播放器都能直接播放，无需转码。

## 特性

- 支持 AVI、MP4、MOV、M4V、MKV、WebM、FLV、WMV、MPG、TS、RMVB 等常见格式
- **播放列表**：一次导入多个文件、多个文件夹（递归扫描子文件夹），按文件名自然排序后**依次自动连播**
- **不用记快捷键**：窗口顶部工具栏、右侧列表上方、空状态页都有带文字的「打开文件」「打开文件夹」按钮，鼠标点一下即可
- 拖放即可导入：可以一次把多个文件 / 文件夹拖进窗口
- 快捷键（可选）：`⌘O` 打开文件、`⇧⌘O` 打开文件夹，均可多选
- 单击画面播放/暂停，双击全屏
- 进度条拖动跳转、0.5×–2× 倍速、音量调节（记忆上次音量）
- 上一首 / 下一首，列表行右键可移除
- 播放结束 / 出错 / 停止有状态提示；某个文件解码失败会自动跳到下一首
- 可被 Finder「打开方式」调用（配置 `Support/Info.plist` 后）

## 播放列表怎么用

| 操作 | 方式（任选其一，不用记快捷键） |
|---|---|
| 打开视频文件 | 点击窗口顶部工具栏的「打开文件」、右侧列表上方的「打开文件」、或空状态页的「打开文件…」按钮；也可以把文件拖进窗口，或按 `⌘O` |
| 打开文件夹（可多选） | 点击窗口顶部工具栏的「打开文件夹」、右侧列表上方的「打开文件夹」、或空状态页的「打开文件夹…」按钮；也可以把文件夹拖进窗口，或按 `⇧⌘O` |
| 播放某一项 | 点击右侧列表中的条目 |
| 移除某项 | 在列表条目上右键 →「从列表移除」 |
| 清空列表 | 工具栏「清空列表」按钮，或列表顶部 🗑 按钮，或菜单「清空播放列表」 |
| 播放 / 暂停 | 点击画面，或控制栏的 ▶ / ⏸ 按钮，或空格键 |
| 上一首 / 下一首 | 控制栏的 ⏮ / ⏭ 按钮，或 `⌘←` / `⌘→` |
| 切全屏 | 双击画面，或控制栏右下角全屏按钮，或 `⌃⌘F` |

说明：已追加过的文件不会重复加入；列表为空时导入会自动开始播放第一首，非空时追加到末尾。文件夹内的视频按完整路径做自然排序（`1.mp4, 2.mp4, 10.mp4`），子文件夹内容排在其父文件夹之后。文件夹会递归扫描所有子文件夹，隐藏文件（以 `.` 开头）会被跳过。

## 播放内核

```
SwiftUI 界面
  └─ VLCKit 3.7.3（VLCMediaPlayer）
       └─ libvlc 3.0.x
            ├─ demux：libvlc 自带的 avi / mp4 / mkv / flv … 解封装模块
            ├─ decode：FFmpeg libavcodec（mpeg4、mjpeg、wmv3、h264、hevc…），H.264/HEVC 优先 VideoToolbox 硬解
            ├─ vout：libvlc macOS 视频输出（OpenGL），渲染到 NSView（player.drawable = view）
            └─ aout：CoreAudio（auhal）
```

## 环境要求

- macOS 12.0+
- Xcode 15 及以上
- 首次构建需联网下载 VLCKit 二进制框架（约 100+ MB）

## 构建运行

### 方式一：Xcode App 工程（推荐）

1. Xcode → File → New → Project → **macOS → App**
   - Product Name：`PlayAnything`
   - Interface：`SwiftUI`，Language：`Swift`，Deployment Target ≥ macOS 12
2. File → Add Package Dependencies… 输入 `https://github.com/fugary/vlckit-spm`，版本规则选 **Up to Next Major**，填 `3.7.3`，把产品 **VLCKitSPM** 加到 App target。
3. 用本仓库 `Sources/PlayAnything/` 下的 `.swift` 文件替换 Xcode 模板生成的 `PlayAnythingApp.swift` 和 `ContentView.swift`，其余文件全部加入工程（勾选 Target Membership），共 7 个源文件。
4. （可选）在 Signing & Capabilities 中删除 **App Sandbox**，Team 选 "Sign to Run Locally"。
5. 运行。

### 方式二：命令行

```bash
cd PlayAnything
swift run
```

如果出现 `dyld: Library not loaded ... VLCKit` 找不到动态库，请改用方式一。

### 让 Finder「打开方式」支持本应用（可选）

把 `Support/Info.plist` 设置为 target 的 Info.plist，并将 Build Settings 的 `GENERATE_INFOPLIST_FILE` 改为 `NO`。不设置也不影响拖放与导入。

## 快捷键

| 快捷键 | 功能 |
|---|---|
| `⌘O` | 导入文件 |
| `⇧⌘O` | 导入文件夹 |
| `空格` | 播放 / 暂停 |
| `⌘→` / `⌘←` | 下一首 / 上一首 |
| `→` / `←` | 快进 / 后退 5 秒 |
| `⌘.` | 停止 |
| `⌃⌘F` | 切换全屏 |

## 目录结构

```
PlayAnything/
├── Package.swift                     # SwiftPM 描述（依赖 vlckit-spm）
├── Sources/PlayAnything/
│   ├── PlayAnythingApp.swift         # App 入口与菜单快捷键
│   ├── AppDelegate.swift             # 激活策略、Finder 打开文件
│   ├── PlayerEngine.swift            # 播放引擎（播放列表 + VLCMediaPlayer 封装 + 自动连播）
│   ├── VideoLibrary.swift            # 视频扩展名识别、文件夹递归扫描、自然排序
│   ├── VideoSurface.swift            # VLC 渲染目标 NSView + SwiftUI 桥接
│   ├── PlaylistPanel.swift           # 右侧播放列表栏
│   └── ContentView.swift             # 主界面、控制栏、文件/文件夹选择、拖放
└── Support/
    └── Info.plist                    # 视频文档类型关联（可选）
```

## 说明

- Swift 6 语言模式下若出现并发相关编译错误，把 Target 的 **Swift Language Version** 改为 **Swift 5** 即可。
- 本项目只包含播放器代码，VLCKit 通过 SwiftPM 在构建时拉取；VLCKit / libvlc 遵循 LGPL-2.1（或更高版本），分发二进制时请遵守其许可要求。
- 如果只是想看 AVI，装 VLC 或 IINA 也可以；这个项目的意义在于可二次开发成自己的播放器或集成进其它应用。
