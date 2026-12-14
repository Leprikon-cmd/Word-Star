#!/usr/bin/env python3
"""Prepare the local, ignored Release dictionary from a pinned built resource."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import subprocess
import tempfile
from pathlib import Path
from typing import Any


EXPECTED_INPUT_SHA256 = "15d1d1abcec5e5f807617e5ba1b97bb69c0ccf0528d16346bbfc61f7ddf1725a"
EXPECTED_INPUT_COUNT = 130_207
EXPECTED_RELEASE_COUNT = 111_312
SUPPORTED_AUTHORS = {"С. И. Ожегов", "А. П. Евгеньева", "В. И. Даль"}


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def filter_entries(entries: list[dict[str, Any]]) -> list[dict[str, Any]]:
    """Keep signed dictionary records, excluding every legacy-list author row."""
    result = []
    for item in entries:
        author = item.get("author")
        definition = item.get("definition")
        if not isinstance(author, str) or not isinstance(definition, str):
            raise ValueError("Every dictionary record must have string author and definition fields")
        authors = {part.strip() for part in author.split(",")}
        if "нет" in authors:
            continue
        if not authors or not authors.issubset(SUPPORTED_AUTHORS):
            raise ValueError(f"Unsupported author in retained record: {author!r}")
        if not definition.strip():
            raise ValueError(f"Signed record has an empty definition: {item.get('word')!r}")
        result.append(item)
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, required=True, help="Pinned dictionary.json from the verified app bundle")
    parser.add_argument("--output", type=Path, required=True, help="Local ignored Word Star/dictionary.json output")
    args = parser.parse_args()

    raw = args.input.read_bytes()
    input_hash = sha256(raw)
    if input_hash != EXPECTED_INPUT_SHA256:
        raise SystemExit(f"Input SHA-256 mismatch: expected {EXPECTED_INPUT_SHA256}, got {input_hash}")
    entries = json.loads(raw)
    if not isinstance(entries, list) or len(entries) != EXPECTED_INPUT_COUNT:
        raise SystemExit(f"Expected {EXPECTED_INPUT_COUNT} records, got {len(entries) if isinstance(entries, list) else 'non-list'}")

    release_entries = filter_entries(entries)
    if len(release_entries) != EXPECTED_RELEASE_COUNT:
        raise SystemExit(f"Expected {EXPECTED_RELEASE_COUNT} signed records, got {len(release_entries)}")
    if any("нет" in {part.strip() for part in item["author"].split(",")} for item in release_entries):
        raise SystemExit("Release output still contains legacy-list author records")

    args.output.parent.mkdir(parents=True, exist_ok=True)
    try:
        ignored = subprocess.run(
            ["git", "check-ignore", "-q", str(args.output)], check=False,
            cwd=Path(__file__).resolve().parents[1],
        ).returncode == 0
    except FileNotFoundError:
        ignored = False
    if not ignored:
        raise SystemExit("Refusing to write dictionary into a path not ignored by Git")

    encoded = (json.dumps(release_entries, ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8")
    fd, temp_name = tempfile.mkstemp(prefix=".dictionary.", suffix=".tmp", dir=args.output.parent)
    try:
        with os.fdopen(fd, "wb") as stream:
            stream.write(encoded)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temp_name, args.output)
    except BaseException:
        Path(temp_name).unlink(missing_ok=True)
        raise

    print(f"source_sha256={input_hash}")
    print(f"source_records={len(entries)}")
    print(f"release_records={len(release_entries)}")
    print(f"removed_records={len(entries) - len(release_entries)}")
    print(f"release_sha256={sha256(encoded)}")
    print(f"output={args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
