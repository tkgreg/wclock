# Releasing Dotclock to the Mac App Store

Dotclock's main release is the Homebrew build described in
[../RELEASING.md](../RELEASING.md). This guide covers the optional App Store build.

## How the App Store build is put together

| Part | Where | Sandbox and entitlements |
| --- | --- | --- |
| App | `Dotclock.app` | App Sandbox, outgoing network (weather), App Group |
| Engine (Rust) | `Contents/MacOS/dotclock-engine` | App Sandbox, inherits the app's sandbox |
| Widget | `Contents/PlugIns/DotclockWidget.appex` | App Sandbox, outgoing network (weather), App Group |

- The Xcode project is `desktop/Dotclock.xcodeproj`. Its app target runs Cargo
  for every architecture Xcode builds, so App Store builds run natively on Apple
  silicon and Intel.
- Settings live in the App Group folder,
  `~/Library/Group Containers/<team ID>.app.dotclock/config.toml`. The engine
  learns the App Group name at build time from `DOTCLOCK_APP_GROUP`.
- `desktop/Config/AppStore.xcconfig` turns on the sandbox and the App Group, and
  `scripts/release-app-store.sh` passes it to Xcode. Without it, builds use the
  unsandboxed Homebrew layout.
- The About window shows `Credits.rtf`, which `scripts/credits.py` writes during
  the build. It includes the licence of every Rust crate in the app.

## One-time setup

1. In Xcode, open **Settings → Accounts** and sign in with an Apple ID on the
   company team.
2. Make sure `desktop/Config/Signing.local.xcconfig` exists with
   `DEVELOPMENT_TEAM = <team ID>`. Git ignores this file.
3. Confirm the bundle ID in `desktop/Config/Base.xcconfig` (`DOTCLOCK_BUNDLE_ID`,
   currently `app.dotclock`). It can't change after the app record exists.
4. Run `scripts/release-app-store.sh` once. Xcode registers the bundle IDs and App Group
   and creates the Mac App Store certificates and provisioning profiles.
5. In [App Store Connect](https://appstoreconnect.apple.com), choose **Apps → +
   → New App**: platform macOS, name **Dotclock**, the `app.dotclock` bundle ID,
   and an SKU such as `dotclock-mac`. This reserves the name.
6. Accept the agreements. A paid app also needs the Paid Apps agreement, tax, and
   banking details.
7. Fill in the listing from [listing.md](listing.md). Publish the privacy policy
   from [privacy-policy.md](privacy-policy.md) and add its URL.

## Each release

1. Bump the version: `scripts/version.sh patch` (or `minor` or `major`). To
   upload another build of the same version, use `scripts/version.sh build`.
2. Add release notes to `CHANGELOG.md`.
3. Commit. `scripts/release-app-store.sh` refuses to build with uncommitted
   changes, so every uploaded build matches a commit.
4. Run `scripts/release-app-store.sh --upload`. It runs the Rust tests, archives,
   exports a signed package, checks it with `scripts/check-app.sh --app-store`, and
   uploads it. Without `--upload` it stops after the check, and you can upload
   `target/app-store-builds/<version>-<build>/export/Dotclock.pkg` with Transporter.
5. Tag the commit as the script suggests (`build-<number>`).
6. Install the build from TestFlight and run through the test list below.
7. Submit for review with the "What's New" text from `CHANGELOG.md`. When Apple
   approves it, tag the commit `v<version>`.

## Test list for each TestFlight build

- The app opens and shows the saved cities, solar data, and weather.
- Adding, editing, reordering, and removing cities saves, and the changes
  survive a restart.
- The widget appears under **Edit Widgets** in all three sizes, shows the first
  cities in order, and updates after you change cities in the app.
- About Dotclock shows the version, build number, and credits.
- The Open-Meteo link under the shortcuts opens the website.
- The meeting planner works across a daylight saving change.

## Open items before the first submission

- **The command-line tool.** The App Store can't put `dotclock` on your PATH, so
  people who want the command should use the Homebrew build. The two builds share
  the bundle ID and app name but keep settings in different places, so a Mac should
  have only one of them.
- **Weather licence and attribution.** See the notes in
  [../RELEASING.md](../RELEASING.md). WeatherKit is another option for a paid App
  Store app.
- **Screenshots** at 2880 × 1800 (or 1280 × 800, 1440 × 900, 2560 × 1600).
- **First signed run.** These builds were checked with local signing only. On
  the first TestFlight build, confirm that the engine and widget can read the
  App Group folder.
