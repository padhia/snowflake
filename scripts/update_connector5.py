"""Update snowflake-connector-python 5.x version and per-platform wheel hashes in a Nix file."""

import base64
import json
import re
import sys
import urllib.request
from pathlib import Path
from typing import Any

BASE_URL = "https://pypi.org/pypi/snowflake-connector-python"
STABLE_5X = re.compile(r"5\.\d+\.\d+")
# Skips free-threaded (cp314t) and abi3 wheels via the matching python/abi tags.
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
    if platform.endswith("x86_64"):
        arch = "x86_64"
    elif platform.endswith(("aarch64", "arm64")):
        arch = "aarch64"
    else:
        return None

    if platform.startswith("manylinux"):
        os_name = "linux"
    elif platform.startswith("macosx"):
        os_name = "darwin"
    else:
        return None
    return f"{arch}-{os_name}"


def collect_platforms(version: str) -> dict[str, dict[str, tuple[str, str]]]:
    platforms: dict[str, dict[str, tuple[str, str]]] = {}
    for url in fetch_json(f"{BASE_URL}/{version}/json")["urls"]:
        match = WHEEL.fullmatch(url["filename"])
        if not match or match.group(1) != match.group(2):
            continue
        system = nix_system(match.group(3))
        if system is None:
            continue
        sri = sri_sha256(url["digests"]["sha256"])
        platforms.setdefault(system, {})[match.group(1)] = (match.group(3), sri)
    return platforms


def render_platforms(platforms: dict[str, dict[str, tuple[str, str]]]) -> str:
    lines = ["  platforms = {"]
    for system in SYSTEM_ORDER:
        if system not in platforms:
            continue
        lines.append(f"    {system} = {{")
        for tag in sorted(platforms[system], key=lambda value: int(value[2:])):
            platform, sri = platforms[system][tag]
            lines.append(
                f'      {tag} = {{ platform = "{platform}"; hash = "{sri}"; }};'
            )
        lines.append("    };")
    lines.append("  };")
    return "\n".join(lines)


def main(path: Path) -> None:
    releases = fetch_json(f"{BASE_URL}/json")["releases"]
    version = max((v for v in releases if STABLE_5X.fullmatch(v)), key=version_key)

    src = path.read_text()
    current_match = re.search(r'version = "([^"]+)";', src)
    if current_match is None:
        raise SystemExit(f"could not find version in {path}")
    current = current_match.group(1)
    if current == version:
        print(f"  snowflake-connector-python5 already at {version}")
        return

    block = render_platforms(collect_platforms(version))
    src = re.sub(r'version = "[^"]+";', f'version = "{version}";', src, count=1)
    src = re.sub(
        r"  platforms = \{\n.*?\n  \};",
        lambda _: block,
        src,
        count=1,
        flags=re.DOTALL,
    )
    path.write_text(src)
    print(f"  snowflake-connector-python5: {current} -> {version}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(f"usage: {sys.argv[0]} <nix-file>")
    main(Path(sys.argv[1]))
