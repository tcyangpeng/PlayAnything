// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PlayAnything",
    platforms: [
        .macOS(.v12)
    ],
    dependencies: [
        // VLCKit 的 SwiftPM 封装，内部打包了 macOS / iOS 版 VLCKit（libvlc）二进制框架
        .package(url: "https://github.com/fugary/vlckit-spm/", from: "3.7.3")
    ],
    targets: [
        .executableTarget(
            name: "PlayAnything",
            dependencies: [
                .product(name: "VLCKitSPM", package: "vlckit-spm")
            ],
            path: "Sources/PlayAnything"
        )
    ]
)
