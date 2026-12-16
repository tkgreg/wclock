use std::{env, fs};

const VERSION_FILE: &str = "desktop/Config/Version.xcconfig";

fn main() {
    println!("cargo:rerun-if-changed={VERSION_FILE}");
    println!("cargo:rerun-if-env-changed=DOTCLOCK_APP_GROUP");

    let contents = fs::read_to_string(VERSION_FILE)
        .unwrap_or_else(|error| panic!("Could not read {VERSION_FILE}: {error}"));
    let setting = |key: &str| {
        contents
            .lines()
            .filter_map(|line| line.split_once('='))
            .find(|(name, _)| name.trim() == key)
            .map(|(_, value)| value.trim().to_owned())
            .unwrap_or_else(|| panic!("{VERSION_FILE} does not set {key}"))
    };

    let marketing = setting("MARKETING_VERSION");
    let package = env::var("CARGO_PKG_VERSION").unwrap();
    assert_eq!(
        marketing, package,
        "{VERSION_FILE} has MARKETING_VERSION {marketing} but Cargo.toml has {package}. \
         Use scripts/version.sh to change the version."
    );
    let build = setting("CURRENT_PROJECT_VERSION");
    assert!(
        !build.is_empty() && build.bytes().all(|byte| byte.is_ascii_digit()),
        "CURRENT_PROJECT_VERSION must be a positive integer, not {build:?}"
    );
    println!("cargo:rustc-env=DOTCLOCK_BUILD={build}");
}
