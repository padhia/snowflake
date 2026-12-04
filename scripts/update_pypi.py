"""Update version and hash of a PyPI source package in a Nix file (stable releases only unless --pre)."""

import base64
import json
import re
import sys
import urllib.request
from pathlib import Path
from typing import Any

PYPI_URL = "https://pypi.org/pypi/{name}/json"
STABLE_VERSION = re.compile(r"\d+(?:\.\d+)+")


def fetch_json(url: str) -> dict[str, Any]:
    with urllib.request.urlopen(url) as response:
        return json.load(response)


def version_key(version: str) -> tuple[int, ...]:
    return tuple(int(part) for part in version.split("."))


def sri_sha256(hex_digest: str) -> str:
    return "sha256-" + base64.b64encode(bytes.fromhex(hex_digest)).decode()


def main(path: Path, pypi_name: str, pre: bool = False) -> None:
    metadata = fetch_json(PYPI_URL.format(name=pypi_name))
    if pre:
        version = metadata["info"]["version"]
    else:
        versions = [v for v in metadata["releases"] if STABLE_VERSION.fullmatch(v)]
        if not versions:
            raise SystemExit(f"no stable releases found for {pypi_name}")
        version = max(versions, key=version_key)

    sdist = next(
        (
            item
            for item in metadata["releases"][version]
            if item["packagetype"] == "sdist"
        ),
        None,
    )
    if sdist is None:
        raise SystemExit(f"no source distribution found for {pypi_name} {version}")
    hash_value = sri_sha256(sdist["digests"]["sha256"])

    src = path.read_text()
    src, version_count = re.subn(
        r'(version = )"[^"]+";', rf'\1"{version}";', src, count=1
    )
    src, hash_count = re.subn(
        r'(hash = )"sha256-[^"]+";', rf'\1"{hash_value}";', src, count=1
    )
    if version_count != 1 or hash_count != 1:
        raise SystemExit(f"could not update version/hash in {path}")
    path.write_text(src)
    print(f"  {pypi_name}: {version} {hash_value}")


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if a != "--pre"]
    if len(args) != 2:
        raise SystemExit(f"usage: {sys.argv[0]} [--pre] <nix-file> <pypi-name>")
    main(Path(args[0]), args[1], pre="--pre" in sys.argv[1:])
