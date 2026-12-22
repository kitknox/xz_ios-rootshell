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
            url: "https://github.com/kitknox/xz_ios-rootshell/releases/download/v0.1.3/xz_ios.xcframework.zip",
            checksum: "f3dfe93351f182c5a24df469b006c1ffcdd9813551e26e6a731fbdddb8253528"
        ),
    ]
)
