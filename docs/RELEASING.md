# Releasing Dotclock

Dotclock is released as a notarized Developer ID build. A GitHub release hosts the
zip, and a Homebrew tap installs it:

```sh
brew install --cask tkgreg/tap/dotclock
```

That command puts `Dotclock.app`, with its widgets, in `/Applications` and links the
`dotclock` command into Homebrew's `bin` folder. `brew upgrade --cask dotclock`
updates both. An App Store build is also possible; see
[app-store/RELEASING.md](app-store/RELEASING.md).

## How the release build is put together

| Part | Where | Sandbox |
| --- | --- | --- |
| App | `Dotclock.app` | None. Reads and writes `~/.config/dotclock/config.toml`, like the command |
| Command and engine (Rust) | `Contents/MacOS/dotclock-engine`, linked by Homebrew as `dotclock` | None. The app runs it with `--desktop-bridge` |
| Widget | `Contents/PlugIns/DotclockWidget.appex` | App Sandbox (macOS requires it for widgets), outgoing network for weather, and read-only access to one file |

- The app writes the widget's settings to
  `~/Library/Application Support/app.dotclock/widget-settings.json`. That file is
  the only one the widget can read.
- Every part is signed with your Developer ID Application certificate, uses the
  hardened runtime, and has a secure timestamp. Apple notarizes the app, and the
  ticket is stapled to it, so Gatekeeper opens it without a warning, even offline.
- `desktop/Config/Base.xcconfig` holds the settings every build shares.
  `DeveloperID.xcconfig` adds release signing, `Local.xcconfig` signs locally for
  `desktop/build.sh`, and `AppStore.xcconfig` switches to the sandboxed App Store
  layout.
- The cask template is [packaging/homebrew/dotclock.rb](../packaging/homebrew/dotclock.rb).
  `scripts/release.sh` fills in the version, checksum, and download URL.

## One-time setup

1. Check that your keychain has a Developer ID Application certificate:
   `security find-identity -v -p codesigning | grep "Developer ID Application"`.
   If it doesn't, the account holder can create one in Xcode under **Settings →
   Accounts → Manage Certificates**.
2. Make sure `desktop/Config/Signing.local.xcconfig` contains
   `DEVELOPMENT_TEAM = <team ID>`. Git ignores this file.
3. Save notarization credentials in your keychain under the name `dotclock`:

   ```sh
   xcrun notarytool store-credentials dotclock --apple-id <Apple ID> --team-id <team ID>
   ```

   It asks for an app-specific password. Create one at
   [account.apple.com](https://account.apple.com) under **Sign-In and Security →
   App-Specific Passwords**. An App Store Connect API key also works; run
   `xcrun notarytool store-credentials --help` for the options.

   Credentials you already saved for another app on the same team work too. Add
   `DOTCLOCK_NOTARY_PROFILE = <name>` to `Signing.local.xcconfig` to use them.
4. Install the GitHub CLI and sign in: `brew install gh`, then `gh auth login`.
5. Create the tap repository. Homebrew finds `tkgreg/homebrew-tap` under the name
   `tkgreg/tap`.

   ```sh
   gh repo create tkgreg/homebrew-tap --public --add-readme --description "Homebrew tap for Dotclock"
   ```

## Each release

1. Bump the version with `scripts/version.sh patch` (or `minor` or `major`).
   Homebrew and the GitHub tag go by the version, so every release needs a new one.
2. In `CHANGELOG.md`, move the notes under **Unreleased** into a section for the
   new version and add the date. `scripts/publish.sh` uses that section as the
   GitHub release notes.
3. Commit. `scripts/release.sh` won't build with uncommitted changes, so every
   release matches a commit.
4. Run `scripts/release.sh`. It runs the Rust tests and archives a universal
   build signed with Developer ID. Then it sends the app to Apple for notarization,
   which usually takes a few minutes. Finally it staples the ticket, zips the app,
   checks the zip with `scripts/check-app.sh`, and writes the cask. Everything goes
   to `target/release-builds/<version>-<build>/`. If Apple rejects the build,
   `notarization-log.json` in that folder says why.
5. Try the zip on another Mac or user account. Open the app, add a widget, and run
   `Dotclock.app/Contents/MacOS/dotclock-engine --version`.
6. Run `scripts/publish.sh`. It tags the commit `v<version>`, pushes the tag,
   creates the GitHub release with the zip, and commits the cask to the tap.
7. Run `brew update`, then `brew upgrade --cask dotclock` (or `brew install --cask
   tkgreg/tap/dotclock` on a new Mac), and check `dotclock --version`.

To test signing without notarizing, run `scripts/release.sh --unnotarized`. It
allows uncommitted changes and writes `target/release-builds/unnotarized/`. Other
Macs refuse to open that build.

## Test list for each release

- After `brew install`, the app opens without a security warning.
- `dotclock` runs in Terminal and shows the same cities as the app. A change in
  one shows up in the other.
- Adding, editing, reordering, and removing cities saves, and the changes
  survive a restart.
- The widget appears under **Edit Widgets** in all three sizes after you open the
  app once. It shows the first cities in order and updates after you change cities
  in the app.
- About Dotclock shows the version, build number, and credits.
- The meeting planner works across a daylight saving change.
- `brew uninstall --cask dotclock` removes the app and the command.
  `brew uninstall --zap --cask dotclock` also removes settings.

## Notes

- **Weather licence.** Open-Meteo's free API is for non-commercial use. That
  covers a free app with no ads or purchases. Selling Dotclock or adding ads or
  subscriptions needs their commercial plan.
- **Weather credit.** Open-Meteo's CC BY 4.0 licence asks for a credit wherever
  its data appears. The app window, the About window, and the terminal dashboard's
  header have one. The widget doesn't.
- **Repository name.** Releases are hosted on `github.com/tkgreg/wclock`. If you
  rename the repository, GitHub redirects old download links, and the next release
  uses the new name.
- **Shorter install command.** With your own tap, people run
  `brew install --cask tkgreg/tap/dotclock`. The official Homebrew cask list, which
  allows plain `brew install --cask dotclock`, only accepts apps that are already
  fairly well known.
