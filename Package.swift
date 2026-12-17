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
            url: "https://github.com/kitknox/xz_ios-rootshell/releases/download/v0.1.1/xz_ios.xcframework.zip",
            checksum: "ee1f8c313792a66fbe128091438f1701ab78dae355039c84d72e0a17efa1d389"
        ),
    ]
)
