// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ZFPlayer",
    platforms: [.iOS(.v15)],
    products: [.library(name: "ZFPlayer", targets: ["ZFPlayer", "ZFAVPlayer", "ZFControlView"])],
    targets: [
        .target(name: "ZFPlayer", path: "ZFPlayer/Classes/Core", publicHeadersPath: "."),
        .target(name: "ZFAVPlayer", dependencies: ["ZFPlayer"], path: "ZFPlayer/Classes/AVPlayer", publicHeadersPath: "."),
        .target(
            name: "ZFControlView",
            dependencies: ["ZFPlayer"],
            path: "ZFPlayer/Classes/ControlView",
            resources: [.copy("ZFPlayer.bundle")],
            publicHeadersPath: "."
        )
    ]
)
