# xz for rootshell

This repository packages rootshell's existing xz integration as a public Swift
binary package. The xz command and liblzma use the same upstream release.
Options in XZ_DEFAULTS and XZ_OPT are scoped to the active ios_system session.

- Upstream base: [`tukaani-project/xz@v5.8.5`](https://github.com/tukaani-project/xz/releases/tag/v5.8.5) (`4ff438ec456af147cd881dc2e168c7d555ef5b51`)
- Binary product and module: `xz_ios`
- C entry point: `xz_main`
- Platforms: iOS 14+, iOS Simulator, Mac Catalyst 14+, visionOS 1+, and visionOS Simulator

The integration makes xz's mutable process state thread-local, redirects its
standard streams through ios_system, resets state between invocations, converts
process exits to recoverable control flow, and supports cooperative session
cancellation. The framework dynamically links `ios_system.framework`; consumers
must also link and embed a compatible ios_system product.

## Swift Package Manager

Add this repository with an exact dependency on `0.1.2`, then link the `xz_ios`
product. The package downloads the public `xz_ios.xcframework.zip` release
asset.

```swift
.package(
    url: "https://github.com/kitknox/xz_ios-rootshell.git",
    exact: "0.1.2"
)
```

## Apple framework development

Check out the official xz source and rootshell's ios_system fork beside this
repository at the pinned versions, build ios_system, and then build xz:

```bash
git -C ../xz checkout v5.8.5
git -C ../ios_system checkout v0.1.5
cd ../ios_system
swift run --package-path xcfs build ios_system
cd ../xz_ios
swift run --package-path xcfs build
```

`XZ_SOURCE_DIR` and `IOS_SYSTEM_SOURCE_DIR` can point at other checkouts of the
same pinned revisions. Generated frameworks, archives, and release notes remain
under the ignored `.build` directory.

Release maintainers publish a clean, audited build with:

```bash
./scripts/release-rootshell.sh vMAJOR.MINOR.PATCH
```

The release script uses detached worktrees at the pinned xz and ios_system
revisions, so it does not alter existing sibling checkouts.

## Licensing and issues

XZ Utils remains licensed and maintained by the upstream project; the source
files retain their upstream license notices. See the upstream
[licensing files](https://github.com/tukaani-project/xz/tree/v5.8.5) and
report reproducible upstream xz problems there. Report rootshell integration
problems in the [rootshell issue tracker](https://github.com/kitknox/rootshell-app/issues).
