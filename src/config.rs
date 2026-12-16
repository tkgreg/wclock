use chrono_tz::Tz;
use serde::{Deserialize, Serialize};
use std::{
    error::Error,
    fs, io,
    io::Write,
    path::{Path, PathBuf},
};

#[derive(Clone, Serialize, Deserialize)]
pub struct Location {
    pub name: String,
    pub zone: Tz,
    pub latitude: f64,
    pub longitude: f64,
}

impl Location {
    pub fn validate(&self) -> Result<(), &'static str> {
        if self.name.trim().is_empty() || self.name.chars().any(char::is_control) {
            return Err("Enter a location name.");
        }
        if !(-90.0..=90.0).contains(&self.latitude) {
            return Err("Latitude must be between −90 and 90.");
        }
        if !(-180.0..=180.0).contains(&self.longitude) {
            return Err("Longitude must be between −180 and 180.");
        }
        Ok(())
    }
}

#[derive(Clone, Copy, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Layout {
    #[default]
    Grid,
    List,
}

#[derive(Clone, Copy, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ClockFormat {
    #[default]
    TwentyFourHour,
    AmPm,
}

impl ClockFormat {
    pub fn with_seconds(self) -> &'static str {
        match self {
            Self::TwentyFourHour => "%H:%M:%S",
            Self::AmPm => "%-I:%M:%S %p",
        }
    }

    pub fn minutes(self) -> &'static str {
        match self {
            Self::TwentyFourHour => "%H:%M",
            Self::AmPm => "%-I:%M %p",
        }
    }
}

#[derive(Clone, Copy, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum WeatherIcons {
    #[default]
    Pixel,
    Emoji,
}

#[derive(Clone, Serialize, Deserialize)]
pub struct Config {
    #[serde(default)]
    pub layout: Layout,
    #[serde(default)]
    pub clock_format: ClockFormat,
    #[serde(default)]
    pub weather_icons: WeatherIcons,
    pub locations: Vec<Location>,
}

impl Config {
    /// Where settings live, in order of precedence:
    ///
    /// 1. `DOTCLOCK_CONFIG`, when it holds an absolute path to the config file.
    /// 2. The App Group container on macOS, when the build sets `DOTCLOCK_APP_GROUP`. Release
    ///    builds share this file with the desktop app and its widget.
    /// 3. `$XDG_CONFIG_HOME/dotclock/config.toml`, or `~/.config/dotclock/config.toml`.
    pub fn path() -> io::Result<PathBuf> {
        if let Some(path) = std::env::var_os("DOTCLOCK_CONFIG")
            .map(PathBuf::from)
            .filter(|path| path.is_absolute())
        {
            return Ok(path);
        }
        if let Some(container) = group_container() {
            return Ok(container.join("config.toml"));
        }
        Ok(config_home()?.join("dotclock").join("config.toml"))
    }

    /// Loads settings, copying them from an earlier location the first time.
    pub fn load(path: &Path) -> Result<Self, Box<dyn Error>> {
        let legacy = config_home()
            .map(|home| {
                vec![
                    home.join("dotclock").join("config.toml"),
                    home.join("worldclock").join("config.toml"),
                ]
            })
            .unwrap_or_default();
        Self::load_from(path, &legacy)
    }

    fn load_from(path: &Path, legacy: &[PathBuf]) -> Result<Self, Box<dyn Error>> {
        match fs::read_to_string(path) {
            Ok(contents) => Self::parse(&contents),
            Err(error) if error.kind() == io::ErrorKind::NotFound => {
                for old in legacy.iter().filter(|old| old.as_path() != path) {
                    // A sandboxed process can't read the old location; that's not an error.
                    let Ok(contents) = fs::read_to_string(old) else {
                        continue;
                    };
                    let config = Self::parse(&contents)
                        .map_err(|error| format!("{}: {error}", old.display()))?;
                    config.save(path)?;
                    return Ok(config);
                }
                Ok(Self::default())
            }
            Err(error) => Err(error.into()),
        }
    }

    fn parse(contents: &str) -> Result<Self, Box<dyn Error>> {
        let config: Self = toml::from_str(contents)?;
        for location in &config.locations {
            location
                .validate()
                .map_err(|error| format!("{}: {error}", location.name))?;
        }
        Ok(config)
    }

    pub fn save(&self, path: &Path) -> Result<(), Box<dyn Error>> {
        let directory = path.parent().unwrap();
        fs::create_dir_all(directory)?;
        let mut file = tempfile::NamedTempFile::new_in(directory)?;
        file.write_all(toml::to_string_pretty(self)?.as_bytes())?;
        file.as_file().sync_all()?;
        file.persist(path)?;
        Ok(())
    }
}

impl Default for Config {
    fn default() -> Self {
        use chrono_tz::{America, Asia, Europe};
        Self {
            layout: Layout::default(),
            clock_format: ClockFormat::default(),
            weather_icons: WeatherIcons::default(),
            locations: [
                ("Phnom Penh", Asia::Phnom_Penh, 11.5564, 104.9282),
                ("London", Europe::London, 51.5072, -0.1276),
                ("New York", America::New_York, 40.7128, -74.006),
                ("Tokyo", Asia::Tokyo, 35.6762, 139.6503),
            ]
            .into_iter()
            .map(|(name, zone, latitude, longitude)| Location {
                name: name.into(),
                zone,
                latitude,
                longitude,
            })
            .collect(),
        }
    }
}

fn config_home() -> io::Result<PathBuf> {
    std::env::var_os("XDG_CONFIG_HOME")
        .filter(|path| !path.is_empty())
        .map(PathBuf::from)
        .filter(|path| path.is_absolute())
        .or_else(|| std::env::var_os("HOME").map(|home| PathBuf::from(home).join(".config")))
        .ok_or_else(|| io::Error::other("Set HOME or XDG_CONFIG_HOME"))
}

#[cfg(target_os = "macos")]
fn group_container() -> Option<PathBuf> {
    let group = option_env!("DOTCLOCK_APP_GROUP").filter(|group| !group.is_empty())?;
    Some(account_home()?.join("Library/Group Containers").join(group))
}

#[cfg(not(target_os = "macos"))]
fn group_container() -> Option<PathBuf> {
    None
}

/// The account's real home folder. Inside the app sandbox `HOME` points at the app's container.
#[cfg(target_os = "macos")]
fn account_home() -> Option<PathBuf> {
    use std::{ffi::CStr, ffi::OsStr, os::unix::ffi::OsStrExt};

    let mut buffer = vec![0 as libc::c_char; 16 * 1024];
    // SAFETY: passwd is plain data, and getpwuid_r only writes into `entry` and `buffer`.
    let mut entry: libc::passwd = unsafe { std::mem::zeroed() };
    let mut result = std::ptr::null_mut();
    let status = unsafe {
        libc::getpwuid_r(
            libc::getuid(),
            &mut entry,
            buffer.as_mut_ptr(),
            buffer.len(),
            &mut result,
        )
    };
    if status != 0 || result.is_null() || entry.pw_dir.is_null() {
        return None;
    }
    // SAFETY: on success pw_dir points to a NUL-terminated string inside `buffer`.
    let directory = unsafe { CStr::from_ptr(entry.pw_dir) };
    Some(PathBuf::from(OsStr::from_bytes(directory.to_bytes())))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn copies_settings_from_a_legacy_location_once() {
        let directory = tempfile::tempdir().unwrap();
        let path = directory.path().join("new").join("config.toml");
        let legacy = directory.path().join("old.toml");
        let mut config = Config::default();
        config.locations.truncate(1);
        config.save(&legacy).unwrap();

        let loaded = Config::load_from(&path, std::slice::from_ref(&legacy)).unwrap();
        assert_eq!(loaded.locations.len(), 1);
        assert!(
            path.exists(),
            "settings should be copied to the new location"
        );

        fs::write(&legacy, "this is not toml").unwrap();
        let again = Config::load_from(&path, &[legacy]).unwrap();
        assert_eq!(
            again.locations.len(),
            1,
            "the new location wins once it exists"
        );
    }

    #[test]
    fn missing_settings_fall_back_to_defaults() {
        let directory = tempfile::tempdir().unwrap();
        let path = directory.path().join("config.toml");
        let missing = directory.path().join("missing.toml");
        let loaded = Config::load_from(&path, &[missing]).unwrap();
        assert_eq!(loaded.locations.len(), Config::default().locations.len());
        assert!(!path.exists());
    }
}
