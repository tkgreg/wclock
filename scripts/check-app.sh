#!/bin/sh
# Checks a Dotclock build before you publish it.
#
#   scripts/check-app.sh Dotclock-1.0.0.zip              a notarized Developer ID build (.zip or .app)
#   scripts/check-app.sh --unnotarized Dotclock.app      the same, before Apple notarizes it
#   scripts/check-app.sh --app-store Dotclock.pkg        a Mac App Store package (or .app)
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
usage() { sed -n '4,6s/^# //p' "$0" >&2; exit 2; }
kind=developer-id
notarized=yes
while [ $# -gt 1 ]; do
    case "$1" in
        --app-store) kind=app-store ;;
        --unnotarized) notarized=no ;;
        *) usage ;;
    esac
    shift
done
[ $# -eq 1 ] || usage
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failures=0
fail() { printf 'FAIL  %s\n' "$1"; failures=$((failures + 1)); }
pass() { printf 'ok    %s\n' "$1"; }
warn() { printf 'warn  %s\n' "$1"; }

package=no
case "$1" in
    *.pkg)
        kind=app-store
        package=yes
        signer=$(pkgutil --check-signature "$1" | sed -n 's/^ *1\. //p')
        case "$signer" in
            "3rd Party Mac Developer Installer"* | "Mac Installer Distribution"*) pass "package signed by $signer" ;;
            *) fail "package should be signed with a Mac Installer Distribution certificate, not '${signer:-nothing}'" ;;
        esac
        pkgutil --expand-full "$1" "$work/package" >/dev/null
        app=$(find "$work/package" -maxdepth 4 -type d -name Dotclock.app | head -n 1)
        [ -n "$app" ] || { echo "error: no Dotclock.app inside $1" >&2; exit 1; }
        ;;
    *.zip)
        ditto -x -k "$1" "$work/zip"
        app="$work/zip/Dotclock.app"
        [ -d "$app" ] || { echo "error: $1 should contain Dotclock.app at the top level" >&2; exit 1; }
        ;;
    *.app) app=${1%/} ;;
    *) echo "error: pass a .app, .zip, or .pkg" >&2; exit 2 ;;
esac

widget="$app/Contents/PlugIns/DotclockWidget.appex"
engine="$app/Contents/MacOS/dotclock-engine"
info() { /usr/libexec/PlistBuddy -c "Print :$2" "$1/Contents/Info.plist" 2>/dev/null || true; }
entitlement() { /usr/libexec/PlistBuddy -c "Print :$2" "$work/$1.plist" 2>/dev/null || true; }
for part in app widget engine; do
    eval "path=\$$part"
    [ -e "$path" ] || { fail "$part is missing at $path"; continue; }
    codesign -d --entitlements - --xml "$path" > "$work/$part.plist" 2>/dev/null || true
    [ -s "$work/$part.plist" ] || echo '<plist version="1.0"><dict/></plist>' > "$work/$part.plist"
done

# Versions
setting() { sed -n "s/^$1 *= *//p" "$root/desktop/Config/Version.xcconfig"; }
expected="$(setting MARKETING_VERSION) ($(setting CURRENT_PROJECT_VERSION))"
for part in app widget; do
    eval "path=\$$part"
    actual="$(info "$path" CFBundleShortVersionString) ($(info "$path" CFBundleVersion))"
    if [ "$actual" = "$expected" ]; then pass "$part version $actual"
    else fail "$part version is $actual; Version.xcconfig says $expected"; fi
done

# Bundle contents
[ -n "$(info "$app" LSApplicationCategoryType)" ] && pass "app category set" || fail "LSApplicationCategoryType is missing"
for file in Dotclock.icns Credits.rtf PrivacyInfo.xcprivacy; do
    [ -f "$app/Contents/Resources/$file" ] && pass "$file included" || fail "$file is missing from Resources"
done
codesign --verify --deep --strict "$app" 2>"$work/verify" && pass "signatures valid" || fail "signature check: $(cat "$work/verify")"
for part in "$app/Contents/MacOS/Dotclock" "$engine" "$widget/Contents/MacOS/DotclockWidget"; do
    archs=$(lipo -archs "$part" 2>/dev/null || true)
    case "$archs" in
        *arm64*x86_64* | *x86_64*arm64*) pass "${part##*/} is universal" ;;
        *) warn "${part##*/} only runs on $archs" ;;
    esac
done
# Local and development signing allow debugging; release signing must not.
no_debugging() {
    for part in "$@"; do
        [ -z "$(entitlement "$part" com.apple.security.get-task-allow)" ] || fail "$part allows debugging (get-task-allow)"
    done
}

if [ "$kind" = developer-id ]; then
    no_debugging app widget engine
    # The app and the command share ~/.config/dotclock, so neither may be sandboxed.
    for part in app engine; do
        [ "$(entitlement "$part" com.apple.security.app-sandbox)" = true ] \
            && fail "$part is sandboxed; this looks like an App Store build" || pass "$part isn't sandboxed"
    done
    [ "$(entitlement widget com.apple.security.app-sandbox)" = true ] && pass "widget sandboxed" || fail "widget isn't sandboxed"
    [ "$(entitlement widget com.apple.security.network.client)" = true ] && pass "widget may fetch weather" \
        || fail "widget lacks com.apple.security.network.client"
    file=$(info "$app" DotclockWidgetSettingsFile)
    readable=$(entitlement widget com.apple.security.temporary-exception.files.home-relative-path.read-only:0)
    if [ -n "$file" ] && [ "$(info "$widget" DotclockWidgetSettingsFile)" = "$file" ] && [ "$readable" = "/$file" ]; then
        pass "widget may read ~/$file"
    else
        fail "app and widget must name the same settings file, and the widget must be allowed to read it"
    fi
    version_line=$("$engine" --version 2>&1 || true)
    [ "$version_line" = "dotclock $expected" ] && pass "command prints '$version_line'" \
        || fail "dotclock --version printed '$version_line'"

    team=$(codesign -dv "$app" 2>&1 | sed -n 's/^TeamIdentifier=//p')
    for part in app widget engine; do
        eval "path=\$$part"
        codesign -dvv "$path" > "$work/$part.signature" 2>&1 || true
        authority=$(sed -n 's/^Authority=//p' "$work/$part.signature" | head -n 1)
        case "$authority" in
            "Developer ID Application"*) pass "$part signed by $authority" ;;
            *) fail "$part should be signed with a Developer ID Application certificate, not '${authority:-nothing}'" ;;
        esac
        [ "$(sed -n 's/^TeamIdentifier=//p' "$work/$part.signature")" = "$team" ] || fail "$part is signed by another team"
        grep -q '^CodeDirectory.*(runtime)' "$work/$part.signature" && pass "$part uses the hardened runtime" \
            || fail "$part needs the hardened runtime for notarization"
        grep -q '^Timestamp=' "$work/$part.signature" && pass "$part has a secure timestamp" \
            || fail "$part has no secure timestamp; notarization needs one"
    done
    if [ "$notarized" = yes ]; then
        xcrun stapler validate "$app" >/dev/null 2>&1 && pass "notarization ticket stapled" \
            || fail "no notarization ticket stapled to the app"
        assessment=$(spctl --assess --type execute -vv "$app" 2>&1 || true)
        case "$assessment" in
            *"source=Notarized Developer ID"*) pass "Gatekeeper accepts the app as notarized" ;;
            *) fail "Gatekeeper: $(printf '%s' "$assessment" | tr '\n' ' ')" ;;
        esac
    fi
else
    [ "$(info "$app" ITSAppUsesNonExemptEncryption)" = false ] && pass "export compliance declared" \
        || warn "ITSAppUsesNonExemptEncryption isn't false; App Store Connect will ask about encryption"
    for part in app widget engine; do
        [ "$(entitlement "$part" com.apple.security.app-sandbox)" = true ] && pass "$part sandboxed" || fail "$part isn't sandboxed"
    done
    [ "$(entitlement engine com.apple.security.inherit)" = true ] && pass "engine inherits the app sandbox" \
        || fail "engine needs com.apple.security.inherit"
    keys=$(/usr/libexec/PlistBuddy -c Print "$work/engine.plist" | grep -c ' = ' || true)
    [ "$keys" -eq 2 ] && pass "engine has only the two helper entitlements" \
        || fail "engine must have exactly app-sandbox and inherit; it has $keys entitlements"
    app_group=$(entitlement app com.apple.security.application-groups:0)
    widget_group=$(entitlement widget com.apple.security.application-groups:0)
    [ -n "$app_group" ] && [ "$app_group" = "$widget_group" ] && pass "app and widget share App Group $app_group" \
        || fail "app and widget need the same App Group (app: '${app_group}', widget: '${widget_group}')"
    [ "$(info "$app" DotclockAppGroup)" = "$app_group" ] && pass "Info.plist names the same App Group" \
        || fail "Info.plist DotclockAppGroup doesn't match the entitlement"
    if grep -q temporary-exception "$work/app.plist" "$work/widget.plist"; then
        fail "temporary-exception entitlements are present; App Review usually rejects them"
    fi
    if [ "$package" = yes ]; then
        team=$(codesign -dv "$app" 2>&1 | sed -n 's/^TeamIdentifier=//p')
        case "$app_group" in "$team".*) pass "App Group starts with team ID $team" ;; *) fail "App Group must start with team ID $team" ;; esac
        authority=$(codesign -dvv "$app" 2>&1 | sed -n 's/^Authority=//p' | head -n 1)
        case "$authority" in
            "Apple Distribution"* | "3rd Party Mac Developer Application"*) pass "app signed by $authority" ;;
            *) fail "app should be signed for distribution, not '$authority'" ;;
        esac
        for part in app widget; do
            eval "path=\$$part"
            [ -f "$path/Contents/embedded.provisionprofile" ] && pass "$part has a provisioning profile" \
                || fail "$part has no embedded provisioning profile"
        done
        no_debugging app widget
    fi
fi

if [ "$failures" -gt 0 ]; then
    printf '\n%s check(s) failed.\n' "$failures"
    exit 1
fi
printf '\nAll checks passed.\n'
