#!/bin/sh
# Builds Dotclock for this Mac without an Apple developer account:
#   target/release/dotclock          the terminal command
#   target/desktop/Dotclock.app      the desktop app with its widget
# Only this Mac will open the app, because it is signed locally. For release builds that
# open anywhere, use scripts/release.sh.
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
cargo build --release --locked
xcodebuild -project desktop/Dotclock.xcodeproj -scheme Dotclock -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath target/xcode \
    -xcconfig desktop/Config/Local.xcconfig ARCHS="$(uname -m)" -quiet build

app="$root/target/desktop/Dotclock.app"
rm -rf "$app"
mkdir -p "$(dirname "$app")"
ditto target/xcode/Build/Products/Release/Dotclock.app "$app"
printf '%s\n' "$app"
