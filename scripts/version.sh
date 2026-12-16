#!/bin/sh
# Shows or changes Dotclock's version. The numbers live in desktop/Config/Version.xcconfig,
# and the version is mirrored in Cargo.toml.
#
#   scripts/version.sh                     print the version and build number
#   scripts/version.sh build               increase the build number
#   scripts/version.sh patch|minor|major   increase the version and the build number
#   scripts/version.sh set 2.0.0           set the version and increase the build number
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
file="$root/desktop/Config/Version.xcconfig"
setting() { sed -n "s/^$1 *= *//p" "$file"; }
version=$(setting MARKETING_VERSION)
build=$(setting CURRENT_PROJECT_VERSION)

usage() {
    sed -n '5,8s/^# //p' "$0" >&2
    exit 2
}

case "${1:-}" in
    "")
        [ $# -le 1 ] || usage
        printf '%s (%s)\n' "$version" "$build"
        exit 0
        ;;
    build) [ $# -eq 1 ] || usage; new_version=$version ;;
    patch | minor | major)
        [ $# -eq 1 ] || usage
        old_ifs=$IFS
        IFS=.
        set -- $version "$1"
        IFS=$old_ifs
        case "$4" in
            major) new_version="$(($1 + 1)).0.0" ;;
            minor) new_version="$1.$(($2 + 1)).0" ;;
            patch) new_version="$1.$2.$(($3 + 1))" ;;
        esac
        ;;
    set)
        [ $# -eq 2 ] || usage
        if ! printf '%s\n' "$2" | grep -Eq '^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'; then
            echo "error: use a version like 1.2.0" >&2
            exit 2
        fi
        new_version=$2
        ;;
    *) usage ;;
esac

new_build=$((build + 1))
sed -i '' -e "s/^MARKETING_VERSION = .*/MARKETING_VERSION = $new_version/" \
    -e "s/^CURRENT_PROJECT_VERSION = .*/CURRENT_PROJECT_VERSION = $new_build/" "$file"
manifest="$root/Cargo.toml"
awk -v version="$new_version" '
    !done && /^version = "/ { print "version = \"" version "\""; done = 1; next }
    { print }
' "$manifest" > "$manifest.tmp"
mv "$manifest.tmp" "$manifest"
cargo update --manifest-path "$manifest" --workspace --offline --quiet

printf 'Dotclock %s (%s)\n' "$new_version" "$new_build"
if [ "$new_version" != "$version" ]; then
    printf 'Add release notes for %s to CHANGELOG.md.\n' "$new_version"
fi
