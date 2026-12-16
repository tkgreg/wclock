<h1 align="center">
  <img src="docs/demos/dotclock.png" width="88" height="88" alt=""><br>
  Dotclock
</h1>

<p align="center">
  <strong>A keyboard-first world clock for Mac. Completely free.</strong><br>
  Check the time, weather, and daylight in your favorite cities.<br>
  Find a time to call that works across time zones.
</p>

<p align="center">
  <strong><a href="https://github.com/tkgreg/wclock/releases/download/v1.0.0/Dotclock-1.0.0.zip">Download Dotclock 1.0.0 for Mac</a></strong> ·
  <a href="https://github.com/tkgreg/wclock/releases/latest">Latest release</a><br>
  macOS 14 or later · Apple silicon and Intel · No ads, accounts, or subscriptions
</p>

Install with [Homebrew](https://brew.sh) to get the app, all three widgets, and the `dotclock` terminal command in one step.

```sh
brew install --cask tkgreg/tap/dotclock
```

Using the ZIP? Unzip it, drag **Dotclock.app** into **Applications**, and open it.
Dotclock is signed with Developer ID and notarized by Apple.

## Run your clocks from the keyboard

Press <kbd>A</kbd> and type a city name to search over 34,000 cities offline.
Put your most important city first with <kbd>R</kbd>, the arrow keys, and
<kbd>Return</kbd>. Each card shows local time, weather, and the sun’s path from sunrise to sunset.

![Use the arrow keys and R to move London to the top, then S to hide seconds and T to switch to AM/PM.](docs/demos/keyboard.gif)

## Find a better time to call

A 4 PM London call in December starts at **1 AM the next day in Tokyo**.
Move it to 1 PM in London and it’s 8 AM in New York, 8 PM in Phnom Penh, and 10 PM in Tokyo.

Press <kbd>M</kbd>, choose a city, and enter a local time. The green column lines up
that moment in every city. Press <kbd>M</kbd> again to try another time or
<kbd>Esc</kbd> to return to live clocks.

![The meeting planner compares 16:00 and 13:00 in London across four cities, showing Tokyo’s date change and a countdown.](docs/demos/meeting.gif)

## Keep your cities on the desktop

Open Dotclock once, right-click the Mac desktop, choose **Edit Widgets**, and search for **Dotclock**.
Small shows your first city, Medium shows up to three, and Large shows up to six.
The **−1 day** and **+1 day** labels tell you when a city is on a different date from the first one.

![Time-lapse of all three widget sizes as Los Angeles reaches midnight and its previous-day label disappears.](docs/demos/widgets.gif)

## Prefer the terminal?

Run `dotclock` after installing with Homebrew. The full-screen dashboard uses
your saved cities and clock format. The green line marks daylight and the diamond
marks the current time. Press <kbd>m</kbd> to plan a meeting right in the terminal.

## Shortcuts and setup

<details>
<summary>
  <strong>Keyboard shortcuts</strong>
</summary>

| Action | Mac app | Terminal |
| --- | --- | --- |
| Select a city | Arrow keys | ↑ / ↓ or k / j |
| Jump to the first or last city | — | Home / End |
| Add a city | A | a |
| Edit a city | E | e or Enter |
| Remove a city | D, then Return | d or Delete, then y |
| Reorder cities | R, arrows, Return | r, ↑ / ↓, Enter |
| Switch between grid and list | G | g |
| Switch between 12- and 24-hour time | T | t |
| Show or hide seconds | S | — |
| Switch between pixel art and weather emoji | — | w |
| Plan or revise a meeting | M | m |
| Cancel, undo a reorder, or leave the meeting view | Esc | Esc |
| Quit from the dashboard | Q | q or Esc |

On the Mac, you can also drag a city card onto another card to move it there.
The app picks up changes saved in the terminal while the window is open.

</details>

<details>
<summary>
  <strong>Adding cities and planning meetings</strong>
</summary>

Dotclock starts with Phnom Penh, London, New York, and Tokyo. When adding a city,
use ↑ or ↓ to choose a search result. Press Return to save in the Mac app.
In the terminal, press Enter to fill in the details, then Enter again to save.

For manual entry, press Ctrl+N in the Mac app’s Add dialog or Tab after typing
a name in the terminal. Enter an IANA time zone such as `Asia/Tokyo` and coordinates
in decimal degrees. Use negative values for south and west. Move between fields
with Tab and Shift+Tab. In the terminal, Ctrl+U clears a field.

For a meeting, choose a saved city or search for another one. The date defaults to
today in that city. Enter a time such as `14:30` or `2:30 PM`, or use Tab to change
the date. If daylight saving time repeats an hour, choose the earlier or later
occurrence. If the hour is skipped, Dotclock asks for another time.

Use ↑ and ↓ to scroll the timeline. The countdown shows how long until the meeting
or how long ago it started. Meeting times last only for the current session.

</details>

<details>
<summary>
  <strong>Offline use, weather, and settings</strong>
</summary>

Clocks, daylight calculations, city search, and meeting planning work offline.
For weather, Dotclock sends the coordinates of your saved cities to
[Open-Meteo](https://open-meteo.com/). The app and terminal refresh readings
about every 15 minutes and flag stale readings when a refresh fails.
The terminal uses `curl`. macOS controls when widgets refresh.

Sunrise and sunset assume an unobstructed horizon. A dash means that event
doesn’t occur on the local date.

The app and command save settings in `~/.config/dotclock/config.toml` or
`$XDG_CONFIG_HOME/dotclock/config.toml` when the config directory is absolute.
Set `DOTCLOCK_CONFIG` to an absolute file path to use a different file.
On first launch, Dotclock can import settings from `~/.config/worldclock/config.toml`.

The app shares city order and clock format with its sandboxed widget through
`~/Library/Application Support/app.dotclock/widget-settings.json`.
For the separate App Store build configuration, see [App Store notes](docs/app-store/RELEASING.md).

</details>

<details>
<summary>
  <strong>Updating or uninstalling with Homebrew</strong>
</summary>

Run `brew upgrade --cask dotclock` to update the app, widgets, and command together.
Check the version and build number with `dotclock --version`.

Run `brew uninstall --cask dotclock` to remove Dotclock.
Use `brew uninstall --zap --cask dotclock` to remove its settings too.

</details>

<details>
<summary>
  <strong>Building from source and versioning</strong>
</summary>

Build the terminal dashboard with Rust and Cargo.

```sh
cargo build --release --locked
./target/release/dotclock
```

For the Mac app and widgets, install Xcode as well and run `./desktop/build.sh`.
It produces `target/desktop/Dotclock.app`. Local builds need no Apple developer
account and run only on the Mac that built them.

`desktop/Config/Version.xcconfig` holds the shared version and build number.
The Rust build checks that `Cargo.toml` matches. Use the version script to keep them in sync.

```sh
scripts/version.sh              # print the current version and build
scripts/version.sh build        # increment the build number
scripts/version.sh patch        # 1.0.0 → 1.0.1 and increment the build
scripts/version.sh minor        # 1.0.0 → 1.1.0
scripts/version.sh set 2.0.0
```

Each Homebrew release needs a new version. Record changes in the
[changelog](CHANGELOG.md) and follow the [release guide](docs/RELEASING.md).
Update the versioned download link above when publishing a new ZIP.

</details>

## Credits

Weather data by [Open-Meteo](https://open-meteo.com/). The offline city catalog
is adapted from [GeoNames](https://www.geonames.org/)
[cities15000](https://download.geonames.org/export/dump/cities15000.zip)
under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
It keeps city names, ASCII spellings, region codes, time zones, and coordinates,
ordered by population.
