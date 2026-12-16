# App Store listing (draft)

Character limits are App Store Connect's. Items in [brackets] still need a decision.

## Name and categories

- **Name** (30): Dotclock
- **Subtitle** (30): Time zones, daylight, meetings
- **Primary category:** Productivity (matches `LSApplicationCategoryType`)
- **Secondary category:** Utilities
- **Price:** [free or paid; see the weather licence item in RELEASING.md]
- **Age rating:** answer "None" to every content question, which gives 4+.

## Promotional text (170)

See the time, daylight, and weather in every city you care about, and find a
meeting time that works for everyone.

## Description (4000)

Dotclock shows what time it is around the world and whether the sun is up.

Each city card shows the local time and date, the current solar phase, how long
the day is, and today's sunrise and sunset. A sun path tracks the day from
sunrise to sunset, and current weather comes from Open-Meteo.

Planning a call? Pick a city, enter a time, and Dotclock lines that moment up
across every saved city, with daylight, twilight, and night marked on each
timeline. It handles daylight saving changes, including times that are skipped
or happen twice, and counts down to the meeting.

FEATURES
• Local time, date, and solar phase for each city
• Daylight duration, sunrise, sunset, and a sun path
• Current temperature and conditions
• Meeting planner that works across time zones and daylight saving changes
• Search 30,000+ cities offline, or enter any place by coordinates
• Small, medium, and large desktop widgets
• Grid or list layout, 12- or 24-hour time
• Keyboard shortcuts for everything
[• A matching terminal dashboard, `dotclock` — only if the command ships with the app]

Clocks, daylight, city search, and the meeting planner work offline.

## Keywords (100, comma-separated)

world clock,time zones,meeting planner,daylight,sunrise,sunset,widget,utc,timezone converter

## URLs

- **Support URL:** [required, e.g. a page on the product site or the GitHub issues page]
- **Marketing URL:** [optional]
- **Privacy policy URL:** [required; publish privacy-policy.md]

## App Privacy

Dotclock has no accounts, analytics, ads, or tracking, and the developer
receives no data. Weather requests send the saved cities' coordinates to
Open-Meteo. Apple doesn't count data as collected when it's used only to answer
a request in real time. However, Open-Meteo's terms say its server logs, which
include IP addresses and request URLs with coordinates, are kept for up to 90
days. [Decide:] either answer **Data Not Collected**, on the grounds that saved
cities aren't the user's own location, or, to be cautious, declare **Coarse
Location** for App Functionality, not linked to the user and not used for
tracking. The privacy policy describes these requests either way.

## Notes for App Review

Dotclock needs no account. To try it:

1. Open Dotclock. It starts with four sample cities.
2. Press A and type a city name to add one, or press M to plan a meeting.
3. To see the widget, right-click the desktop, choose Edit Widgets, and search
   for Dotclock.

Weather comes from the Open-Meteo API (https://open-meteo.com). The app bundles a
helper, `dotclock-engine`, that performs time zone, daylight, and city search
calculations. It runs inside the app's sandbox.

## Screenshots

Use 2880 × 1800 captures of the app window in its dark theme:

1. The grid of city cards with weather and sun paths
2. The meeting planner with a time lined up across cities
3. The Add City search
4. The desktop with small, medium, and large widgets
[5. The terminal dashboard, if the command ships with the app]
