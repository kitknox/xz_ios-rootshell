#!/bin/bash
set -euo pipefail

version="${1:-}"
if [[ ! "$version" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "usage: $0 vMAJOR.MINOR.PATCH" >&2
    exit 1
fi

script_dir="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
repo_root="$(dirname "$script_dir")"
ios_system_repo="${IOS_SYSTEM_SOURCE_DIR:-$(dirname "$repo_root")/ios_system}"
xz_repo="${XZ_SOURCE_DIR:-$(dirname "$repo_root")/xz}"
expected_xz_revision="cdae0df31e4c2dfb1e885941cd1998e5a2b6e39d"
temp_root=""

cleanup() {
    if [[ -n "$temp_root" ]]; then
        git -C "$ios_system_repo" worktree remove --force "$temp_root/ios_system" >/dev/null 2>&1 || true
        git -C "$xz_repo" worktree remove --force "$temp_root/xz" >/dev/null 2>&1 || true
        rm -rf "$temp_root"
    fi
}
trap cleanup EXIT

cd "$repo_root"

git diff --quiet && git diff --cached --quiet || {
    echo "error: release requires a clean xz_ios worktree" >&2
    exit 1
}
[[ -z "$(git status --porcelain --untracked-files=normal)" ]] || {
    echo "error: release requires a clean xz_ios worktree" >&2
    exit 1
}
git rev-parse --verify "refs/tags/$version" >/dev/null 2>&1 && {
    echo "error: tag already exists: $version" >&2
    exit 1
}
[[ "$(git remote get-url origin)" == "git@github.com:kitknox/xz_ios-rootshell.git" ]] || {
    echo "error: origin must be git@github.com:kitknox/xz_ios-rootshell.git" >&2
    exit 1
}

for command in gh swift xcodebuild cmake nm xcrun; do
    command -v "$command" >/dev/null || {
        echo "error: required command not found: $command" >&2
        exit 1
    }
done
gh auth status >/dev/null

for repo in "$ios_system_repo" "$xz_repo"; do
    [[ -d "$repo/.git" ]] || {
        echo "error: required checkout not found: $repo" >&2
        exit 1
    }
done

ios_system_revision="$(git -C "$ios_system_repo" rev-parse 'v0.1.4^{commit}')"
xz_revision="$(git -C "$xz_repo" rev-parse 'v5.7.1alpha^{commit}')"
[[ "$xz_revision" == "$expected_xz_revision" ]] || {
    echo "error: v5.7.1alpha resolved to unexpected revision: $xz_revision" >&2
    exit 1
}

temp_root="$(mktemp -d "${TMPDIR:-/tmp}/xz-rootshell-release.XXXXXX")"
git -C "$ios_system_repo" worktree add --detach "$temp_root/ios_system" "$ios_system_revision"
git -C "$xz_repo" worktree add --detach "$temp_root/xz" "$xz_revision"

echo "Building ios_system at $ios_system_revision"
(
    cd "$temp_root/ios_system"
    swift run --package-path xcfs build ios_system
)

echo "Building xz at $xz_revision"
IOS_SYSTEM_SOURCE_DIR="$temp_root/ios_system" \
XZ_SOURCE_DIR="$temp_root/xz" \
swift run --package-path xcfs build

xcframework="$repo_root/.build/xz_ios.xcframework"
asset="$repo_root/.build/xz_ios.xcframework.zip"
release_notes="$repo_root/.build/release.md"
expected_slices=(
    ios-arm64
    ios-arm64-simulator
    ios-arm64_x86_64-maccatalyst
    xros-arm64
    xros-arm64-simulator
)

for slice in "${expected_slices[@]}"; do
    [[ -d "$xcframework/$slice" ]] || {
        echo "error: missing required XCFramework slice: $slice" >&2
        exit 1
    }
done
[[ "$(find "$xcframework" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')" == "5" ]] || {
    echo "error: unexpected XCFramework slice count" >&2
    exit 1
}

device_binary="$xcframework/ios-arm64/xz_ios.framework/xz_ios"
nm -gU "$device_binary" | grep ' _xz_main$' >/dev/null || {
    echo "error: xz_main is not exported" >&2
    exit 1
}
xcrun otool -L "$device_binary" | grep '@rpath/ios_system.framework/ios_system' >/dev/null || {
    echo "error: ios_system runtime dependency is missing" >&2
    exit 1
}

checksum="$(swift package compute-checksum "$asset")"
VERSION="$version" CHECKSUM="$checksum" perl -0pi -e '
    s{/releases/download/v[^/]+/xz_ios\.xcframework\.zip}{/releases/download/$ENV{VERSION}/xz_ios.xcframework.zip};
    s{checksum: "[a-f0-9]+"}{checksum: "$ENV{CHECKSUM}"};
' Package.swift

swift package dump-package >/dev/null
git diff --check
git add Package.swift
if ! git diff --cached --quiet; then
    git commit -m "Prepare $version binary release"
fi

git tag -a "$version" -m "xz_ios-rootshell $version"
git push origin main
git push origin "$version"
gh release create "$version" "$asset#xz_ios.xcframework.zip" \
    --repo kitknox/xz_ios-rootshell \
    --title "xz_ios-rootshell $version" \
    --notes-file "$release_notes" \
    --verify-tag

echo "Published $version with SwiftPM checksum $checksum"
