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
            checksum: "5dca5bfc5c38fed0829a1c3a580567b888d1fd21fc06f2145423f3177452230b"
        ),
    ]
)
