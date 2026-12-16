# Changelog

User-facing changes to Dotclock: the desktop app, its widgets, and the `dotclock`
command. Versions follow `desktop/Config/Version.xcconfig`. `scripts/publish.sh`
uses the notes for each version as the GitHub release notes.

## [Unreleased]

## [1.0.0] — 2026-12-16

First release.

### Added

- Install with Homebrew: `brew install --cask tkgreg/tap/dotclock` installs the
  app, its widgets, and the `dotclock` command. Releases are notarized by Apple.
- macOS app with city cards showing local time, date, solar phase, daylight
  duration, sunrise and sunset, a sun path, and current weather.
- Meeting planner that lines up one local time across all saved cities and
  handles daylight saving gaps and repeats.
- Small, medium, and large desktop widgets.
- Terminal dashboard, `dotclock`, with the same cities and meeting planner.
- `dotclock --version` shows the version and build number.
- The About window credits Open-Meteo, GeoNames, and the open-source software Dotclock uses.
- The app window and the terminal dashboard credit Open-Meteo for weather data.

### Changed

- WorldClock is now Dotclock. The command is `dotclock`, and settings are kept in
  `~/.config/dotclock/config.toml`. Settings from `~/.config/worldclock/config.toml`
  are copied over the first time the command runs.
