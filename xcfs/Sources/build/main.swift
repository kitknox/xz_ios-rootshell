// xz_ios XCFramework Build Tool
// Usage from xz_ios root: swift run --package-path xcfs build

import FMake
import Foundation

OutputLevel.default = .error

// MARK: - Helper Functions

func runAndCapture(_ cmd: String) throws -> String {
    let process = Process()
    let pipe = Pipe()

    process.executableURL = URL(fileURLWithPath: "/bin/sh")
    process.arguments = ["-c", cmd]
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    process.environment = ["PATH": ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin"]

    try process.run()
    process.waitUntilExit()

    guard process.terminationStatus == 0 else {
        throw NSError(domain: "build", code: Int(process.terminationStatus),
                      userInfo: [NSLocalizedDescriptionKey: "Command failed: \(cmd)"])
    }

    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
}

// MARK: - Platform Configuration

struct PlatformConfig {
    let name: String
    let sdk: String
    let architectures: [String]
    let minVersionFlag: String
    let cmakeSystemName: String
    let cmakeDeploymentTarget: String
    let supportedPlatformKey: String
    let isCatalyst: Bool
    let iosSystemSlice: String
}

let platforms: [PlatformConfig] = [
    PlatformConfig(
        name: "iPhoneOS",
        sdk: "iphoneos",
        architectures: ["arm64"],
        minVersionFlag: "-miphoneos-version-min=14.0",
        cmakeSystemName: "iOS",
        cmakeDeploymentTarget: "14.0",
        supportedPlatformKey: "iPhoneOS",
        isCatalyst: false,
        iosSystemSlice: "ios-arm64"
    ),
    PlatformConfig(
        name: "iPhoneSimulator",
        sdk: "iphonesimulator",
        architectures: ["arm64"],
        minVersionFlag: "-mios-simulator-version-min=14.0",
        cmakeSystemName: "iOS",
        cmakeDeploymentTarget: "14.0",
        supportedPlatformKey: "iPhoneSimulator",
        isCatalyst: false,
        iosSystemSlice: "ios-arm64-simulator"
    ),
    PlatformConfig(
        name: "Catalyst",
        sdk: "macosx",
        architectures: ["arm64", "x86_64"],
        minVersionFlag: "-target {arch}-apple-ios14.0-macabi",
        cmakeSystemName: "iOS",
        cmakeDeploymentTarget: "14.0",
        supportedPlatformKey: "MacOSX",
        isCatalyst: true,
        iosSystemSlice: "ios-arm64_x86_64-maccatalyst"
    ),
    PlatformConfig(
        name: "xros",
        sdk: "xros",
        architectures: ["arm64"],
        minVersionFlag: "-target arm64-apple-xros1.0",
        cmakeSystemName: "visionOS",
        cmakeDeploymentTarget: "1.0",
        supportedPlatformKey: "XROS",
        isCatalyst: false,
        iosSystemSlice: "xros-arm64"
    ),
    PlatformConfig(
        name: "xrsimulator",
        sdk: "xrsimulator",
        architectures: ["arm64"],
        minVersionFlag: "-target arm64-apple-xros1.0-simulator",
        cmakeSystemName: "visionOS",
        cmakeDeploymentTarget: "1.0",
        supportedPlatformKey: "XRSimulator",
        isCatalyst: false,
        iosSystemSlice: "xros-arm64-simulator"
    ),
]

// MARK: - SDK & Path Functions

func sdkPath(for sdk: String) throws -> String {
    return try runAndCapture("xcrun --sdk \(sdk) --show-sdk-path")
}

func isSDKAvailable(_ sdk: String) -> Bool {
    do {
        _ = try sdkPath(for: sdk)
        return true
    } catch {
        return false
    }
}

func minVersionFlag(for platform: PlatformConfig, arch: String) -> String {
    if platform.minVersionFlag.contains("{arch}") {
        return platform.minVersionFlag.replacingOccurrences(of: "{arch}", with: arch)
    }
    return platform.minVersionFlag
}

func findIosSystemFramework(for platform: PlatformConfig) -> String? {
    let sourceRoot = FileManager.default.currentDirectoryPath
    let iosSystemRoot = ProcessInfo.processInfo.environment["IOS_SYSTEM_SOURCE_DIR"]
        ?? URL(fileURLWithPath: sourceRoot)
            .deletingLastPathComponent()
            .appendingPathComponent("ios_system")
            .path

    let xcframeworkPath = "\(iosSystemRoot)/.build/ios_system/ios_system.xcframework"
    let slicePath = "\(xcframeworkPath)/\(platform.iosSystemSlice)"
    if FileManager.default.fileExists(atPath: "\(slicePath)/ios_system.framework") {
        return slicePath
    }

    return nil
}

// MARK: - xz Source Configuration

/// Path to the upstream xz source checkout (for liblzma headers and CMake build)
let xzSourcePath: String = {
    let sourceRoot = FileManager.default.currentDirectoryPath
    return ProcessInfo.processInfo.environment["XZ_SOURCE_DIR"]
        ?? URL(fileURLWithPath: sourceRoot)
            .deletingLastPathComponent()
            .appendingPathComponent("xz")
            .path
}()

/// Path to our patched xz tool sources
let patchedXzSourcePath: String = {
    let sourceRoot = FileManager.default.currentDirectoryPath
    return "\(sourceRoot)/src/xz"
}()

/// xz tool source files (patched copies)
let xzToolSources = [
    "main.c", "args.c", "coder.c", "file_io.c", "hardware.c",
    "list.c", "message.c", "mytime.c", "options.c", "sandbox.c",
    "signals.c", "suffix.c", "util.c"
]

/// tuklib common sources (patched copies in src/xz/)
/// Note: tuklib_cpucores and tuklib_physmem are already in liblzma.a
let tuklibSources = [
    "tuklib_progname.c", "tuklib_exit.c", "tuklib_open_stdxxx.c",
    "tuklib_mbstr_fw.c", "tuklib_mbstr_width.c", "tuklib_mbstr_nonprint.c",
    "tuklib_mbstr_wrap.c"
]

// MARK: - Step 1: Build liblzma via CMake

func buildLiblzma(platform: PlatformConfig, arch: String,
                  sdk: String, outputDir: String) throws {
    let cmakeBuildDir = "\(outputDir)/lzma_cmake"
    try sh("rm -rf \(cmakeBuildDir)")
    try sh("mkdir -p \(cmakeBuildDir)")

    let versionFlag = minVersionFlag(for: platform, arch: arch)

    var cmakeCFlags = "-DTARGET_OS_IPHONE=1"
    var extraCMakeFlags = ""

    if platform.isCatalyst {
        cmakeCFlags += " -target \(arch)-apple-ios14.0-macabi"
        cmakeCFlags += " -iframework \(sdk)/System/iOSSupport/System/Library/Frameworks"
        extraCMakeFlags += " -DCMAKE_C_COMPILER_TARGET=\(arch)-apple-ios14.0-macabi"
    } else {
        cmakeCFlags += " \(versionFlag)"
    }

    if platform.sdk == "iphonesimulator" {
        extraCMakeFlags += " -DCMAKE_OSX_SYSROOT=iphonesimulator"
    } else if platform.sdk == "xrsimulator" {
        extraCMakeFlags += " -DCMAKE_OSX_SYSROOT=xrsimulator"
    }

    print("  Configuring liblzma via CMake for \(platform.name) \(arch)...")
    let cmakeCmd = """
        cmake -B \(cmakeBuildDir) \
          -S \(xzSourcePath) \
          -DCMAKE_SYSTEM_NAME=\(platform.cmakeSystemName) \
          -DCMAKE_OSX_ARCHITECTURES=\(arch) \
          -DCMAKE_OSX_DEPLOYMENT_TARGET=\(platform.cmakeDeploymentTarget) \
          -DCMAKE_OSX_SYSROOT=\(sdk) \
          -DBUILD_SHARED_LIBS=OFF \
          -DXZ_TOOL=OFF \
          -DXZ_NLS=OFF \
          -DENABLE_THREADS=posix \
          -DCMAKE_C_FLAGS="\(cmakeCFlags)" \
          \(extraCMakeFlags) \
          -G "Unix Makefiles"
        """
    try sh(cmakeCmd)

    print("  Building liblzma...")
    try sh("cmake --build \(cmakeBuildDir) -j8")
}

// MARK: - Step 2: Compile patched xz tool sources

func compileXzToolSources(platform: PlatformConfig, arch: String,
                          sdk: String, cmakeBuildDir: String,
                          outputDir: String) throws {
    let objDir = "\(outputDir)/xz_obj"
    try sh("mkdir -p \(objDir)")

    let versionFlag = minVersionFlag(for: platform, arch: arch)

    // Include paths:
    // - patchedXzSourcePath FIRST: our config.h, patched headers (ios_error.h, xz_ios_setup.h, private.h)
    // - xz/src/common: tuklib headers (sysdefs.h, mythread.h, etc.)
    // - xz/src/liblzma/api: lzma.h public API
    let includePaths = [
        patchedXzSourcePath,              // our config.h + patched sources (must be first)
        "\(xzSourcePath)/src/common",
        "\(xzSourcePath)/src/liblzma/api",
    ]

    let includeFlags = includePaths.map { "-I \($0)" }.joined(separator: " ")

    var cFlags = "-arch \(arch) \(versionFlag) -isysroot \(sdk) -O2"
    cFlags += " \(includeFlags)"
    cFlags += " -DHAVE_CONFIG_H -DTARGET_OS_IPHONE=1"
    cFlags += " -DPACKAGE=\\\"xz\\\" -DLOCALEDIR=\\\"\\\""
    cFlags += " -DPACKAGE_NAME=\\\"XZ_Utils\\\" -DPACKAGE_BUGREPORT=\\\"xz@tukaani.org\\\""
    cFlags += " -DPACKAGE_URL=\\\"https://xz.tukaani.org/xz-utils/\\\""

    if platform.isCatalyst {
        cFlags += " -target \(arch)-apple-ios14.0-macabi"
        cFlags += " -iframework \(sdk)/System/iOSSupport/System/Library/Frameworks"
    }

    print("  Compiling xz tool sources for \(arch)...")
    for source in xzToolSources {
        let sourcePath = "\(patchedXzSourcePath)/\(source)"
        let objName = source.replacingOccurrences(of: ".c", with: ".o")
        try sh("xcrun --sdk \(platform.sdk) clang -c \(cFlags) \(sourcePath) -o \(objDir)/\(objName) -w")
    }
}

// MARK: - Step 3: Compile tuklib common sources

func compileTuklibSources(platform: PlatformConfig, arch: String,
                          sdk: String, cmakeBuildDir: String,
                          outputDir: String) throws {
    let objDir = "\(outputDir)/tuklib_obj"
    try sh("mkdir -p \(objDir)")

    let versionFlag = minVersionFlag(for: platform, arch: arch)

    let includePaths = [
        patchedXzSourcePath,              // our config.h (must be first)
        "\(xzSourcePath)/src/common",
        "\(xzSourcePath)/src/liblzma/api",
    ]

    let includeFlags = includePaths.map { "-I \($0)" }.joined(separator: " ")

    var cFlags = "-arch \(arch) \(versionFlag) -isysroot \(sdk) -O2"
    cFlags += " \(includeFlags)"
    cFlags += " -DHAVE_CONFIG_H -DTARGET_OS_IPHONE=1"

    if platform.isCatalyst {
        cFlags += " -target \(arch)-apple-ios14.0-macabi"
        cFlags += " -iframework \(sdk)/System/iOSSupport/System/Library/Frameworks"
    }

    print("  Compiling tuklib sources for \(arch)...")
    for source in tuklibSources {
        let sourcePath = "\(patchedXzSourcePath)/\(source)"
        let objName = source.replacingOccurrences(of: ".c", with: ".o")
        try sh("xcrun --sdk \(platform.sdk) clang -c \(cFlags) \(sourcePath) -o \(objDir)/\(objName) -w")
    }
}

// MARK: - Step 4: Link shared dylib

func linkFramework(platform: PlatformConfig, arch: String,
                   sdk: String, iosSystemPath: String,
                   outputDir: String) throws {
    let versionFlag = minVersionFlag(for: platform, arch: arch)
    let frameworkName = "xz_ios"

    let liblzmaA = "\(outputDir)/lzma_cmake/liblzma.a"
    let xzObjDir = "\(outputDir)/xz_obj"
    let tuklibObjDir = "\(outputDir)/tuklib_obj"

    // Collect all .o files
    let xzObjs = try runAndCapture("ls \(xzObjDir)/*.o 2>/dev/null || true")
    let tuklibObjs = try runAndCapture("ls \(tuklibObjDir)/*.o 2>/dev/null || true")
    let allObjs = (xzObjs + "\n" + tuklibObjs)
        .split(separator: "\n").map(String.init).filter { !$0.isEmpty }

    let dylibPath = "\(outputDir)/\(frameworkName)"
    var linkCmd = "xcrun --sdk \(platform.sdk) clang -shared -arch \(arch) \(versionFlag)"
    linkCmd += " -isysroot \(sdk)"

    if platform.isCatalyst {
        linkCmd += " -target \(arch)-apple-ios14.0-macabi"
        linkCmd += " -iframework \(sdk)/System/iOSSupport/System/Library/Frameworks"
    }

    linkCmd += " -install_name @rpath/\(frameworkName).framework/\(frameworkName)"
    linkCmd += " -F\(iosSystemPath) -framework ios_system"
    linkCmd += " -lz"

    // Add all object files
    for obj in allObjs {
        linkCmd += " \(obj)"
    }

    // Force-load liblzma static lib
    linkCmd += " -force_load \(liblzmaA)"

    linkCmd += " -Wl,-dead_strip"
    linkCmd += " -o \(dylibPath)"

    print("  Linking \(frameworkName) dylib for \(arch)...")
    try sh(linkCmd)
}

// MARK: - Framework Bundle Creation

func createFrameworkBundle(
    name: String,
    binaryPath: String,
    platform: PlatformConfig,
    outputDir: String
) throws {
    let frameworkPath = "\(outputDir)/\(name).framework"

    try sh("rm -rf \(frameworkPath)")
    try sh("mkdir -p \(frameworkPath)")

    let infoPlist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" \
        "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>CFBundleDevelopmentRegion</key>
            <string>en</string>
            <key>CFBundleExecutable</key>
            <string>\(name)</string>
            <key>CFBundleIdentifier</key>
            <string>com.xz.xz-ios</string>
            <key>CFBundleInfoDictionaryVersion</key>
            <string>6.0</string>
            <key>CFBundleName</key>
            <string>\(name)</string>
            <key>CFBundlePackageType</key>
            <string>FMWK</string>
            <key>CFBundleShortVersionString</key>
            <string>5.7.1</string>
            <key>CFBundleSupportedPlatforms</key>
            <array>
                <string>\(platform.supportedPlatformKey)</string>
            </array>
            <key>CFBundleVersion</key>
            <string>1</string>
            <key>MinimumOSVersion</key>
            <string>14.0</string>
        </dict>
        </plist>
        """

    if platform.isCatalyst {
        // Deep bundle structure for Catalyst
        let versionsDir = "\(frameworkPath)/Versions"
        let versionADir = "\(versionsDir)/A"
        let resourcesDir = "\(versionADir)/Resources"

        try sh("mkdir -p \(resourcesDir)")
        try sh("cp \(binaryPath) \(versionADir)/\(name)")
        try write(content: infoPlist, atPath: "\(resourcesDir)/Info.plist")

        try sh("ln -sf A \(versionsDir)/Current")
        try sh("ln -sf Versions/Current/\(name) \(frameworkPath)/\(name)")
        try sh("ln -sf Versions/Current/Resources \(frameworkPath)/Resources")

        try sh("install_name_tool -id @rpath/\(name).framework/Versions/A/\(name) \(versionADir)/\(name)")
    } else {
        // Shallow bundle structure for iOS/xrOS
        try sh("cp \(binaryPath) \(frameworkPath)/\(name)")
        try write(content: infoPlist, atPath: "\(frameworkPath)/Info.plist")
        try sh("install_name_tool -id @rpath/\(name).framework/\(name) \(frameworkPath)/\(name)")
    }
}

func createFatBinary(binaries: [(arch: String, path: String)], output: String) throws {
    let inputs = binaries.map { $0.path }.joined(separator: " ")
    try sh("lipo -create \(inputs) -output \(output)")
}

func createXCFramework(name: String, frameworkPaths: [String], outputDir: String) throws {
    var args = [String]()
    for path in frameworkPaths {
        args.append("-framework")
        args.append(path)
        let dsymPath = "\(path).dSYM"
        if FileManager.default.fileExists(atPath: dsymPath) {
            args.append("-debug-symbols")
            args.append(dsymPath)
        }
    }
    args.append("-output")
    args.append("\(outputDir)/\(name).xcframework")

    try sh("rm -rf \(outputDir)/\(name).xcframework")
    try sh("xcodebuild -create-xcframework \(args.joined(separator: " "))")
}

// MARK: - Main Build Process

print("xz_ios XCFramework Build")
print("========================")
print("")

let sourceRoot = FileManager.default.currentDirectoryPath
let buildDir = "\(sourceRoot)/.build"
let frameworkName = "xz_ios"

try sh("mkdir -p \(buildDir)")

var frameworkPaths = [String]()

for platform in platforms {
    guard isSDKAvailable(platform.sdk) else {
        print("Skipping \(platform.name): SDK '\(platform.sdk)' not available")
        continue
    }

    guard let iosSystemPath = findIosSystemFramework(for: platform) else {
        print("Skipping \(platform.name): ios_system framework not found")
        print("  Please build ios_system first: cd ../ios_system && swift run --package-path xcfs build ios_system")
        continue
    }

    print("Building for \(platform.name)...")
    print("  SDK: \(platform.sdk)")
    print("  Architectures: \(platform.architectures.joined(separator: ", "))")
    print("  ios_system: \(iosSystemPath)")

    let sdk = try sdkPath(for: platform.sdk)
    let platformBuildDir = "\(buildDir)/\(platform.name)"
    try sh("mkdir -p \(platformBuildDir)")

    var archBinaries: [(arch: String, path: String)] = []

    for arch in platform.architectures {
        let archDir = "\(platformBuildDir)/\(arch)"
        try sh("mkdir -p \(archDir)")

        // 1. Build liblzma static lib via CMake
        try buildLiblzma(platform: platform, arch: arch,
                         sdk: sdk, outputDir: archDir)
        let cmakeBuildDir = "\(archDir)/lzma_cmake"

        // 2. Compile patched xz tool sources
        try compileXzToolSources(platform: platform, arch: arch,
                                 sdk: sdk, cmakeBuildDir: cmakeBuildDir,
                                 outputDir: archDir)

        // 3. Compile tuklib common sources
        try compileTuklibSources(platform: platform, arch: arch,
                                 sdk: sdk, cmakeBuildDir: cmakeBuildDir,
                                 outputDir: archDir)

        // 4. Link into shared dylib
        try linkFramework(platform: platform, arch: arch,
                          sdk: sdk, iosSystemPath: iosSystemPath,
                          outputDir: archDir)

        archBinaries.append((arch: arch, path: "\(archDir)/\(frameworkName)"))
    }

    // Create fat binary if needed (Catalyst has multiple architectures)
    let finalBinaryPath: String
    if archBinaries.count > 1 {
        print("  Creating fat binary...")
        finalBinaryPath = "\(platformBuildDir)/\(frameworkName)"
        try createFatBinary(binaries: archBinaries, output: finalBinaryPath)
    } else {
        finalBinaryPath = archBinaries[0].path
    }

    // Create framework bundle
    print("  Creating framework bundle...")
    try createFrameworkBundle(name: frameworkName, binaryPath: finalBinaryPath,
                              platform: platform, outputDir: platformBuildDir)

    // Generate dSYM
    print("  Generating dSYM...")
    let binaryInFramework = platform.isCatalyst
        ? "\(platformBuildDir)/\(frameworkName).framework/Versions/A/\(frameworkName)"
        : "\(platformBuildDir)/\(frameworkName).framework/\(frameworkName)"
    try sh("dsymutil \(binaryInFramework) -o \(platformBuildDir)/\(frameworkName).framework.dSYM")

    frameworkPaths.append("\(platformBuildDir)/\(frameworkName).framework")

    print("  Done!")
    print("")
}

guard !frameworkPaths.isEmpty else {
    print("ERROR: No platforms were built successfully")
    exit(1)
}

// Create XCFramework
print("Creating XCFramework...")
try createXCFramework(name: frameworkName, frameworkPaths: frameworkPaths, outputDir: buildDir)

// Generate checksums
print("Generating checksums...")
var checksums: [[String?]] = []

try cd(buildDir) {
    let zip = "\(frameworkName).xcframework.zip"
    try sh("rm -f \(zip)")
    try sh("zip --symlinks -r \(zip) \(frameworkName).xcframework")
    let checksum = try sha(path: zip)
    checksums.append([zip, checksum])
    print("  \(zip): \(checksum)")
}

let releaseNotes = """
    # xz_ios XCFramework Release

    ## Checksums

    \(checksums.markdown(headers: "File", "SHA 256"))

    ## Platforms

    - iOS (arm64)
    - iOS Simulator (arm64)
    - Mac Catalyst (arm64, x86_64)
    - visionOS (arm64)
    - visionOS Simulator (arm64)

    ## Build Info

    - xz version: 5.7.1alpha
    - liblzma built from upstream xz source via CMake
    - xz tool sources patched for __thread + ios_system integration

    """

try write(content: releaseNotes, atPath: "\(buildDir)/release.md")

print("")
print("Build complete!")
print("Output: \(buildDir)/")
print("  - \(frameworkName).xcframework")
print("  - \(frameworkName).xcframework.zip")
print("  - release.md")
