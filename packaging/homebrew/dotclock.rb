# Template for the Homebrew cask. scripts/release.sh fills in the @…@ values and drops
# these comment lines; scripts/publish.sh copies the result into the tap.
cask "dotclock" do
  version "@VERSION@"
  sha256 "@SHA256@"

  url "https://github.com/@REPO@/releases/download/v#{version}/Dotclock-#{version}.zip"
  name "Dotclock"
  desc "World clock with daylight, weather and a meeting planner"
  homepage "https://github.com/@REPO@"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :sonoma

  app "Dotclock.app"
  binary "#{appdir}/Dotclock.app/Contents/MacOS/dotclock-engine", target: "dotclock"

  uninstall quit: "app.dotclock"

  zap trash: [
    "~/.config/dotclock",
    "~/Library/Application Support/app.dotclock",
    "~/Library/Containers/app.dotclock.widget",
    "~/Library/Preferences/app.dotclock.plist",
    "~/Library/Saved Application State/app.dotclock.savedState",
  ]
end
