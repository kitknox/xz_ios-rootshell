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
            url: "https://github.com/kitknox/xz_ios-rootshell/releases/download/v0.1.2/xz_ios.xcframework.zip",
            checksum: "d96fac339d3c5accce131e9e47831465974345e279d7c0afc629d582945406b8"
        ),
    ]
)
