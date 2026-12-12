#!/usr/bin/env python3
"""Verify version, bundle identifier, and dictionary bytes in a built iOS app."""

from __future__ import annotations

import argparse
import hashlib
import plistlib
from pathlib import Path


EXPECTED_VERSION = "1.5"
EXPECTED_BUILD = "19"
EXPECTED_BUNDLE_ID = "CorlasnbIe.Word-Star"
EXPECTED_DICTIONARY_SHA256 = "e4e42698ed56f3a2c601fa487d26c07c8aa6958774d02878f400bf72dd545dc5"


def verify_app(app: Path, expected_dictionary_sha256: str = EXPECTED_DICTIONARY_SHA256) -> dict[str, str]:
    info_path = app / "Info.plist"
    dictionary_path = app / "dictionary.json"
    if not info_path.is_file():
        raise ValueError(f"Missing app metadata: {info_path}")
    if not dictionary_path.is_file():
        raise ValueError(f"Missing bundled dictionary: {dictionary_path}")

    with info_path.open("rb") as stream:
        info = plistlib.load(stream)

    executable_name = info.get("CFBundleExecutable")
    if not isinstance(executable_name, str) or not executable_name.strip():
        raise ValueError("Missing CFBundleExecutable in app metadata")
    executable_path = app / executable_name
    if not executable_path.is_file():
        raise ValueError(f"Missing app executable: {executable_path}")

    values = {
        "version": str(info.get("CFBundleShortVersionString", "")),
        "build": str(info.get("CFBundleVersion", "")),
        "bundle_id": str(info.get("CFBundleIdentifier", "")),
        "executable": executable_name,
        "dictionary_sha256": hashlib.sha256(dictionary_path.read_bytes()).hexdigest(),
    }
    expected = {
        "version": EXPECTED_VERSION,
        "build": EXPECTED_BUILD,
        "bundle_id": EXPECTED_BUNDLE_ID,
        "dictionary_sha256": expected_dictionary_sha256,
    }
    mismatches = [f"{key}: expected {expected[key]!r}, got {values[key]!r}" for key in expected if values[key] != expected[key]]
    if mismatches:
        raise ValueError("Release app verification failed:\n" + "\n".join(mismatches))
    return values


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path, help="Built .app directory")
    args = parser.parse_args()
    try:
        values = verify_app(args.app)
    except (OSError, ValueError, plistlib.InvalidFileException) as error:
        parser.exit(1, f"{error}\n")
    print(f"version={values['version']} ({values['build']})")
    print(f"bundle_id={values['bundle_id']}")
    print(f"executable={values['executable']}")
    print(f"dictionary_sha256={values['dictionary_sha256']}")
    print(f"app={args.app}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
