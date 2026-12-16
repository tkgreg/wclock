#!/bin/sh
# Archives Dotclock and exports a signed package for the Mac App Store. For the Homebrew
# release, use scripts/release.sh.
#
#   scripts/release-app-store.sh            write target/app-store-builds/<version>-<build>/Dotclock.pkg
#   scripts/release-app-store.sh --upload   also upload that build to App Store Connect
#
# Needs DEVELOPMENT_TEAM in desktop/Config/Signing.local.xcconfig and your Apple account
# signed in to Xcode (Settings > Accounts). Xcode creates any missing certificates,
# identifiers, and provisioning profiles for your team.
set -eu

upload=no
case "${1:-}" in
    "") ;;
    --upload) upload=yes ;;
    *) sed -n '5,6s/^# //p' "$0" >&2; exit 2 ;;
esac

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
if [ -n "$(git status --porcelain)" ]; then
    echo "error: commit your changes first, so every uploaded build matches a commit." >&2
    exit 1
fi
team=$(sed -n 's/^DEVELOPMENT_TEAM *= *//p' desktop/Config/Signing.local.xcconfig 2>/dev/null || true)
if [ -z "$team" ]; then
    echo "error: put 'DEVELOPMENT_TEAM = <your team ID>' in desktop/Config/Signing.local.xcconfig" >&2
    exit 1
fi
setting() { sed -n "s/^$1 *= *//p" desktop/Config/Version.xcconfig; }
version=$(setting MARKETING_VERSION)
build=$(setting CURRENT_PROJECT_VERSION)
out="target/app-store-builds/$version-$build"
if [ -e "$out" ]; then
    echo "error: $out already exists. Run scripts/version.sh build for a new build number." >&2
    exit 1
fi

cargo test --locked
xcodebuild -project desktop/Dotclock.xcodeproj -scheme Dotclock -configuration Release \
    -destination 'generic/platform=macOS' -archivePath "$out/Dotclock.xcarchive" \
    -xcconfig desktop/Config/AppStore.xcconfig -allowProvisioningUpdates archive

export_build() {
    options="$out/ExportOptions-$1.plist"
    /usr/libexec/PlistBuddy -c "Add :method string app-store-connect" \
        -c "Add :destination string $1" -c "Add :teamID string $team" \
        -c "Add :signingStyle string automatic" -c "Add :uploadSymbols bool true" \
        -c "Add :manageAppVersionAndBuildNumber bool false" "$options" >/dev/null
    xcodebuild -exportArchive -archivePath "$out/Dotclock.xcarchive" -exportPath "$out/$1" \
        -exportOptionsPlist "$options" -allowProvisioningUpdates
}
export_build export
scripts/check-app.sh --app-store "$out/export/Dotclock.pkg"
if [ "$upload" = yes ]; then
    export_build upload
    printf '\nUploaded Dotclock %s (%s). It appears in App Store Connect after processing.\n' "$version" "$build"
else
    printf '\nPackage: %s/export/Dotclock.pkg\n' "$out"
    printf 'Upload it with Transporter, or run scripts/release-app-store.sh --upload next time.\n'
fi
printf 'Tag the commit: git tag -a build-%s -m "Dotclock %s (%s)"\n' "$build" "$version" "$build"
