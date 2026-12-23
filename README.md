# PlayAnything

一个用 **SwiftUI + VLCKit** 写的 macOS 播放器：系统自带的 QuickTime 只认 MP4/MOV，放不了 AVI（Xvid / DivX / MJPEG 等编码），这个播放器都能直接播放，无需转码。

## 特性

- 支持 AVI、MP4、MOV、M4V、MKV、WebM、FLV、WMV、MPG、TS、RMVB 等常见格式
- 拖放文件到窗口即可播放，或 `⌘O` 选择文件
- 单击画面播放/暂停，双击全屏
- 进度条拖动跳转、0.5×–2× 倍速、音量调节（记忆上次音量）
- 播放结束 / 出错 / 停止有状态提示
- 可被 Finder「打开方式」调用（配置 `Support/Info.plist` 后）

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
3. 用本仓库 `Sources/PlayAnything/` 下的 5 个 `.swift` 文件替换 Xcode 模板生成的 `PlayAnythingApp.swift` 和 `ContentView.swift`，其余 3 个文件加入工程（勾选 Target Membership）。
4. （可选）在 Signing & Capabilities 中删除 **App Sandbox**，Team 选 "Sign to Run Locally"。
5. 运行。

### 方式二：命令行

```bash
cd PlayAnything
swift run
```

如果出现 `dyld: Library not loaded ... VLCKit` 找不到动态库，请改用方式一。

### 让 Finder「打开方式」支持本应用（可选）

把 `Support/Info.plist` 设置为 target 的 Info.plist，并将 Build Settings 的 `GENERATE_INFOPLIST_FILE` 改为 `NO`。不设置也不影响拖放与 `⌘O`。

## 快捷键

| 快捷键 | 功能 |
|---|---|
| `⌘O` | 打开文件 |
| `空格` | 播放 / 暂停 |
| `←` / `→` | 后退 / 快进 5 秒 |
| `⌘.` | 停止 |
| `⌃⌘F` | 切换全屏 |

## 目录结构

```
PlayAnything/
├── Package.swift                     # SwiftPM 描述（依赖 vlckit-spm）
├── Sources/PlayAnything/
│   ├── PlayAnythingApp.swift         # App 入口与菜单快捷键
│   ├── AppDelegate.swift             # 激活策略、Finder 打开文件
│   ├── PlayerEngine.swift            # 播放引擎（封装 VLCMediaPlayer）
│   ├── VideoSurface.swift            # VLC 渲染目标 NSView + SwiftUI 桥接
│   └── ContentView.swift             # 主界面与控制栏
└── Support/
    └── Info.plist                    # 视频文档类型关联（可选）
```

## 说明

- Swift 6 语言模式下若出现并发相关编译错误，把 Target 的 **Swift Language Version** 改为 **Swift 5** 即可。
- 本项目只包含播放器代码，VLCKit 通过 SwiftPM 在构建时拉取；VLCKit / libvlc 遵循 LGPL-2.1（或更高版本），分发二进制时请遵守其许可要求。
- 如果只是想看 AVI，装 VLC 或 IINA 也可以；这个项目的意义在于可二次开发成自己的播放器或集成进其它应用。
