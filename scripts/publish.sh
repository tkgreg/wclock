#!/bin/sh
# Publishes the notarized build that scripts/release.sh made for the current version:
# tags the commit it was built from, creates a GitHub release with the zip, and puts the
# cask in your Homebrew tap. Safe to run again if a step failed.
#
#   scripts/publish.sh
#
# Needs the GitHub CLI (gh) signed in with push access to this repository and to the tap,
# <owner>/homebrew-tap by default. Set DOTCLOCK_TAP to use another tap repository.
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
error() { printf 'error: %s\n' "$1" >&2; exit 1; }
[ $# -eq 0 ] || { sed -n '6s/^# //p' "$0" >&2; exit 2; }
setting() { sed -n "s/^$1 *= *//p" desktop/Config/Version.xcconfig; }
version=$(setting MARKETING_VERSION)
build=$(setting CURRENT_PROJECT_VERSION)
out="target/release-builds/$version-$build"
zip="$out/Dotclock-$version.zip"
for file in "$zip" "$out/dotclock.rb" "$out/commit"; do
    [ -f "$file" ] || error "$file is missing. Run scripts/release.sh first."
done
commit=$(cat "$out/commit")
repo=${DOTCLOCK_GITHUB_REPO:-$(git remote get-url origin | sed -E 's#^(https://github\.com/|git@github\.com:)##; s#\.git$##')}
grep -q "github.com/$repo/releases/" "$out/dotclock.rb" || error "the cask in $out doesn't download from $repo"
tap=${DOTCLOCK_TAP:-${repo%%/*}/homebrew-tap}
case "$tap" in
    */homebrew-*) ;;
    *) error "the tap repository's name must start with homebrew-, like owner/homebrew-tap" ;;
esac
gh auth status >/dev/null 2>&1 || error "sign in to GitHub first: gh auth login"
gh repo view "$tap" >/dev/null 2>&1 \
    || error "the tap $tap doesn't exist. Create it with: gh repo create $tap --public --add-readme"
tag="v$version"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# 1. Tag the commit the build came from.
if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
    [ "$(git rev-parse "$tag^{commit}")" = "$commit" ] \
        || error "tag $tag already points at another commit. Run scripts/version.sh patch for a new version."
else
    git tag -a "$tag" "$commit" -m "Dotclock $version ($build)"
fi
git push origin "refs/tags/$tag"

# 2. GitHub release with the zip. The notes come from CHANGELOG.md.
awk -v heading="## [$version]" '
    index($0, heading) == 1 { found = 1; next }
    found && /^## \[/ { exit }
    found { print }
' CHANGELOG.md > "$work/notes.md"
[ -s "$work/notes.md" ] || printf 'Dotclock %s\n' "$version" > "$work/notes.md"
if gh release view "$tag" --repo "$repo" >/dev/null 2>&1; then
    gh release upload "$tag" "$zip" --repo "$repo" --clobber
else
    gh release create "$tag" "$zip" --repo "$repo" --verify-tag \
        --title "Dotclock $version" --notes-file "$work/notes.md"
fi

# 3. The cask in the tap.
gh repo clone "$tap" "$work/tap" -- --quiet --depth 1
mkdir -p "$work/tap/Casks"
cp "$out/dotclock.rb" "$work/tap/Casks/dotclock.rb"
git -C "$work/tap" add Casks/dotclock.rb
if git -C "$work/tap" diff --cached --quiet; then
    echo "The tap already has this version of the cask."
else
    git -C "$work/tap" commit --quiet -m "dotclock $version"
    git -C "$work/tap" push --quiet origin HEAD
fi

owner=${tap%%/*}
name=${tap#*/homebrew-}
printf '\nPublished Dotclock %s. Install or update it with:\n' "$version"
printf '  brew install --cask %s/%s/dotclock\n  brew upgrade --cask dotclock\n' "$owner" "$name"
