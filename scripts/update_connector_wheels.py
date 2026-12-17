"""Write the latest stable snowflake-connector-python version and per-platform wheel hashes to a JSON file."""

import base64
import json
import re
import sys
import urllib.request
from pathlib import Path
from typing import Any

BASE_URL = "https://pypi.org/pypi/snowflake-connector-python"
# Matching python/abi tags skip free-threaded (cp314t) and abi3 wheels.
WHEEL = re.compile(r"snowflake_connector_python-[^-]+-(cp\d+)-(cp\d+)-(.+)\.whl")
SYSTEM_ORDER = ["x86_64-linux", "aarch64-linux", "x86_64-darwin", "aarch64-darwin"]


def fetch_json(url: str) -> dict[str, Any]:
    with urllib.request.urlopen(url) as response:
        return json.load(response)


def version_key(version: str) -> tuple[int, ...]:
    return tuple(int(part) for part in version.split("."))


def sri_sha256(hex_digest: str) -> str:
    return "sha256-" + base64.b64encode(bytes.fromhex(hex_digest)).decode()


def nix_system(platform: str) -> str | None:
    arch = (
        "x86_64"
        if platform.endswith("x86_64")
        else "aarch64"
        if platform.endswith(("aarch64", "arm64"))
        else None
    )
    os_name = (
        "linux"
        if platform.startswith("manylinux")
        else "darwin"
        if platform.startswith("macosx")
        else None
    )
    return f"{arch}-{os_name}" if arch and os_name else None


def collect_platforms(version: str) -> dict[str, dict[str, tuple[str, str]]]:
    platforms: dict[str, dict[str, tuple[str, str]]] = {}
    for url in fetch_json(f"{BASE_URL}/{version}/json")["urls"]:
        match = WHEEL.fullmatch(url["filename"])
        if not match or match.group(1) != match.group(2):
            continue
        system = nix_system(match.group(3))
        if system:
            platforms.setdefault(system, {})[match.group(1)] = (
                match.group(3),
                sri_sha256(url["digests"]["sha256"]),
            )
    return platforms


def main(major: str, path: Path) -> None:
    stable = re.compile(rf"{re.escape(major)}\.\d+\.\d+")
    releases = fetch_json(f"{BASE_URL}/json")["releases"]
    version = max((v for v in releases if stable.fullmatch(v)), key=version_key)

    current = json.loads(path.read_text())["version"] if path.exists() else None
    if current == version:
        print(f"  connector {major}.x already at {version}")
        return

    platforms = collect_platforms(version)
    data = {
        "version": version,
        "platforms": {
            system: {
                tag: {"platform": platform, "hash": sri}
                for tag, (platform, sri) in sorted(
                    platforms[system].items(), key=lambda item: int(item[0][2:])
                )
            }
            for system in SYSTEM_ORDER
            if system in platforms
        },
    }
    path.write_text(json.dumps(data, indent=2) + "\n")
    print(f"  connector {major}.x: {current} -> {version}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(f"usage: {sys.argv[0]} <major> <json-file>")
    main(sys.argv[1], Path(sys.argv[2]))
