#!/bin/sh
# Builds the Dotclock release for GitHub and Homebrew: signs it with your Developer ID
# certificate, has Apple notarize it, and writes the zip and the Homebrew cask that
# scripts/publish.sh uploads.
#
#   scripts/release.sh                 write target/release-builds/<version>-<build>/
#   scripts/release.sh --unnotarized   a signed test build in target/release-builds/unnotarized/,
#                                      without notarization and with uncommitted changes allowed
#
# Needs DEVELOPMENT_TEAM in desktop/Config/Signing.local.xcconfig, a Developer ID Application
# certificate in your keychain, and notarization credentials saved once with
#   xcrun notarytool store-credentials dotclock
# To use credentials saved under another name, add DOTCLOCK_NOTARY_PROFILE = <name> to
# Signing.local.xcconfig or set DOTCLOCK_NOTARY_PROFILE in the environment.
set -eu

notarize=yes
case "${1:-}" in
    "") ;;
    --unnotarized) notarize=no ;;
    *) sed -n '6,8s/^# //p' "$0" >&2; exit 2 ;;
esac

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
error() { printf 'error: %s\n' "$1" >&2; exit 1; }
local_setting() { sed -n "s/^$1 *= *//p" desktop/Config/Signing.local.xcconfig 2>/dev/null || true; }
team=$(local_setting DEVELOPMENT_TEAM)
[ -n "$team" ] || error "put 'DEVELOPMENT_TEAM = <your team ID>' in desktop/Config/Signing.local.xcconfig"
setting() { sed -n "s/^$1 *= *//p" desktop/Config/Version.xcconfig; }
version=$(setting MARKETING_VERSION)
build=$(setting CURRENT_PROJECT_VERSION)
# The GitHub repository whose releases host the zip, as owner/name.
repo=${DOTCLOCK_GITHUB_REPO:-$(git remote get-url origin | sed -E 's#^(https://github\.com/|git@github\.com:)##; s#\.git$##')}
case "$repo" in
    */*) ;;
    *) error "set DOTCLOCK_GITHUB_REPO to the GitHub repository (owner/name) that hosts releases" ;;
esac
profile=${DOTCLOCK_NOTARY_PROFILE:-$(local_setting DOTCLOCK_NOTARY_PROFILE)}
profile=${profile:-dotclock}

if [ "$notarize" = yes ]; then
    [ -z "$(git status --porcelain)" ] || error "commit your changes first, so every release matches a commit."
    out="target/release-builds/$version-$build"
    [ ! -e "$out" ] || error "$out already exists. Run scripts/version.sh build for a new build number."
    xcrun notarytool history --keychain-profile "$profile" >/dev/null 2>&1 \
        || error "no notarization credentials named '$profile'. Save them with: xcrun notarytool store-credentials $profile"
else
    out="target/release-builds/unnotarized"
    rm -rf "$out"
fi
mkdir -p "$out"

cargo test --locked
xcodebuild -project desktop/Dotclock.xcodeproj -scheme Dotclock -configuration Release \
    -destination 'generic/platform=macOS' -archivePath "$out/Dotclock.xcarchive" \
    -xcconfig desktop/Config/DeveloperID.xcconfig archive
/usr/libexec/PlistBuddy -c "Add :method string developer-id" -c "Add :teamID string $team" \
    -c "Add :signingStyle string manual" -c "Add :signingCertificate string Developer ID Application" \
    "$out/ExportOptions.plist" >/dev/null
xcodebuild -exportArchive -archivePath "$out/Dotclock.xcarchive" -exportPath "$out/export" \
    -exportOptionsPlist "$out/ExportOptions.plist"
app="$out/export/Dotclock.app"
zip="$out/Dotclock-$version.zip"

if [ "$notarize" = yes ]; then
    ditto -c -k --keepParent "$app" "$out/upload.zip"
    echo "Sending Dotclock to Apple for notarization. This usually takes a few minutes."
    xcrun notarytool submit "$out/upload.zip" --keychain-profile "$profile" --wait \
        --output-format json > "$out/notarization.json" || true
    rm -f "$out/upload.zip"
    status=$(plutil -extract status raw -o - "$out/notarization.json" 2>/dev/null || true)
    if [ "$status" != Accepted ]; then
        id=$(plutil -extract id raw -o - "$out/notarization.json" 2>/dev/null || true)
        if [ -n "$id" ]; then
            xcrun notarytool log "$id" --keychain-profile "$profile" "$out/notarization-log.json" >/dev/null 2>&1 || true
        fi
        error "Apple's notarization status is '${status:-unknown}'. Details: $out/notarization.json and notarization-log.json"
    fi
    xcrun stapler staple "$app"
    ditto -c -k --keepParent "$app" "$zip"
    scripts/check-app.sh "$zip"
    git rev-parse HEAD > "$out/commit"
else
    ditto -c -k --keepParent "$app" "$zip"
    scripts/check-app.sh --unnotarized "$zip"
fi

sha=$(shasum -a 256 "$zip" | cut -d ' ' -f 1)
sed -e '/^#/d' -e "s|@VERSION@|$version|g" -e "s|@SHA256@|$sha|g" -e "s|@REPO@|$repo|g" \
    packaging/homebrew/dotclock.rb > "$out/dotclock.rb"

printf '\nDotclock %s (%s):\n' "$version" "$build"
printf '  %s\n  %s  Homebrew cask, sha256 %s\n' "$zip" "$out/dotclock.rb" "$sha"
if [ "$notarize" = yes ]; then
    printf 'Publish it on GitHub and in the Homebrew tap with scripts/publish.sh\n'
else
    printf "This test build isn't notarized, so other Macs will refuse to open it.\n"
fi
