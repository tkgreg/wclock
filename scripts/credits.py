#!/usr/bin/env python3
"""Write Credits.rtf for the macOS About window.

It credits the weather and city data and includes the licence of every Rust crate
compiled into Dotclock, as their licences require for binary distribution.

Usage: scripts/credits.py OUTPUT.rtf [TARGET_TRIPLE ...]
Run it after `cargo build`, which downloads the crate sources it reads.
"""
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LICENSE_FILE = re.compile(r"^(licen[cs]e|copying|copyright|notice)([-._].*)?$", re.IGNORECASE)


def metadata(triple):
    command = ["cargo", "metadata", "--format-version", "1", "--locked",
               "--manifest-path", str(ROOT / "Cargo.toml")]
    if triple:
        command += ["--filter-platform", triple]
    result = subprocess.run(command, check=True, capture_output=True, text=True)
    return json.loads(result.stdout)


def shipped_packages(triples):
    """Every package the root depends on for these targets, excluding dev-dependencies."""
    found = {}
    for triple in triples or [None]:
        data = metadata(triple)
        nodes = {node["id"]: node for node in data["resolve"]["nodes"]}
        packages = {package["id"]: package for package in data["packages"]}
        stack = [data["resolve"]["root"]]
        while stack:
            for dependency in nodes[stack.pop()]["deps"]:
                shipped = any(kind["kind"] != "dev" for kind in dependency["dep_kinds"])
                if shipped and dependency["pkg"] not in found:
                    found[dependency["pkg"]] = packages[dependency["pkg"]]
                    stack.append(dependency["pkg"])
    return sorted(found.values(), key=lambda package: (package["name"], package["version"]))


def license_files(package):
    directory = Path(package["manifest_path"]).parent
    if not directory.is_dir():
        sys.exit(f"error: {directory} is missing. Run cargo build first.")
    files = sorted(path for path in directory.iterdir()
                   if path.is_file() and LICENSE_FILE.match(path.name))
    expression = package.get("license") or ""
    # For "MIT OR Apache-2.0" crates, ship under MIT and include just that text.
    if "MIT" in expression and ("OR" in expression or "/" in expression):
        mit = [path for path in files if "MIT" in path.name.upper()]
        if mit:
            files = mit
    return files


def escape(text):
    output = []
    for character in text:
        code = ord(character)
        if character in "\\{}":
            output.append("\\" + character)
        elif character == "\n":
            output.append("\\line\n")
        elif character == "\t":
            output.append("\\tab ")
        elif code < 128:
            output.append(character)
        elif code < 0x10000:
            output.append("\\u%d?" % (code if code < 32768 else code - 65536))
        else:
            code -= 0x10000
            for unit in (0xD800 + (code >> 10), 0xDC00 + (code & 0x3FF)):
                output.append("\\u%d?" % (unit - 65536))
    return "".join(output)


def link(url, label):
    return '{\\field{\\*\\fldinst{HYPERLINK "%s"}}{\\fldrslt %s}}' % (url, escape(label))


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    output, triples = Path(sys.argv[1]), sys.argv[2:]
    cc_by = link("https://creativecommons.org/licenses/by/4.0/", "CC BY 4.0")
    parts = [
        "{\\rtf1\\ansi\\ansicpg1252\\deff0{\\fonttbl{\\f0\\fswiss Helvetica;}{\\f1\\fmodern Menlo;}}\n",
        "\\f0\\fs22\\pard\\qc\n",
        "Weather data by %s, licensed under %s.\\par\n"
        % (link("https://open-meteo.com/", "Open-Meteo.com"), cc_by),
        "City data adapted from %s cities15000, licensed under %s. "
        "Dotclock keeps each city's name, region, time zone, and coordinates.\\par\n"
        % (link("https://www.geonames.org/", "GeoNames"), cc_by),
        "Time zone rules from the %s (public domain).\\par\\par\n"
        % link("https://www.iana.org/time-zones", "IANA Time Zone Database"),
        "\\b Open-source software\\b0\\par\n\\pard\\ql\\fs20\n",
    ]
    seen = {}
    for package in shipped_packages(triples):
        name = "%s %s" % (package["name"], package["version"])
        parts.append("\\par\\b %s\\b0  \\endash  %s\\par\n"
                     % (escape(name), escape(package.get("license") or "see repository")))
        files = license_files(package)
        if not files:
            source = package.get("repository") or "https://crates.io/crates/" + package["name"]
            parts.append("Licence text: %s\\par\n" % link(source, source))
        for path in files:
            text = path.read_text(encoding="utf-8", errors="replace").strip()
            digest = hashlib.sha256(" ".join(text.split()).encode()).hexdigest()
            if digest in seen:
                parts.append("Same %s text as %s.\\par\n" % (escape(path.name), escape(seen[digest])))
                continue
            seen[digest] = name
            parts.append("{\\f1\\fs16 %s}\\par\n" % escape(text))
    parts.append("}\n")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text("".join(parts), encoding="ascii")


if __name__ == "__main__":
    main()
