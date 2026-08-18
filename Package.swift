// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "xz_ios-rootshell",
    platforms: [
        .iOS(.v14),
        .macCatalyst(.v14),
        .visionOS(.v1),
    ],
    products: [
        .library(name: "xz_ios", targets: ["xz_ios"]),
    ],
    targets: [
        .binaryTarget(
            name: "xz_ios",
            url: "https://github.com/kitknox/xz_ios-rootshell/releases/download/v0.1.0/xz_ios.xcframework.zip",
            checksum: "40f364225ee0b249941a9ccee9ad4eb8c5bfc99728e88d6aa372fbe585e5f492"
        ),
    ]
)
