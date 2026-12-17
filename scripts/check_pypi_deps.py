"""Flag PyPI runtime dependencies missing from Nix files that fetch packages with fetchPypi.

Exit status 1 when PyPI declares a requirement that the Nix `dependencies`
(or a defined `optional-dependencies` extra) does not list. Nix-only entries are informational.
"""

import json
import re
import sys
import urllib.request
from pathlib import Path
from typing import Any

PYPI_URL = "https://pypi.org/pypi/{name}/{version}/json"
FETCH_PYPI = re.compile(r"fetchPypi\s*\{[^}]*?pname\s*=\s*\"([^\"]+)\"", re.DOTALL)
REQ_NAME = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]*")
EXTRA = re.compile(r"extra\s*==\s*[\"']([^\"']+)[\"']")

# PyPI requirements intentionally not listed in Nix, keyed by Nix file name.
IGNORED: dict[str, set[str]] = {
    # the connector comes in through snowflake-snowpark-python
    "snowpark-connect.nix": {"snowflake-connector-python"},
}


def norm(name: str) -> str:
    return re.sub(r"[-_.]+", "-", name).lower()


def fetch_json(url: str) -> dict[str, Any]:
    with urllib.request.urlopen(url) as response:
        return json.load(response)


def names(block: str) -> set[str]:
    lines = (line.split("#", 1)[0] for line in block.splitlines())
    return {norm(t) for t in re.findall(r"[A-Za-z0-9][A-Za-z0-9._-]*", " ".join(lines))}


def nix_dependencies(src: str) -> set[str] | None:
    match = re.search(r"(?<![-\w])dependencies\s*=\s*\[(.*?)\]", src, re.DOTALL)
    return names(match.group(1)) if match else None


def nix_extras(src: str) -> dict[str, set[str]]:
    match = re.search(r"optional-dependencies\s*=\s*\{(.*?)\n\s*\};", src, re.DOTALL)
    if not match:
        return {}
    return {
        norm(extra): names(body)
        for extra, body in re.findall(r"([\w-]+)\s*=\s*\[(.*?)\];", match.group(1), re.DOTALL)
    }


def pypi_requirements(requires: list[str]) -> tuple[set[str], dict[str, set[str]]]:
    base: set[str] = set()
    extras: dict[str, set[str]] = {}
    for requirement in requires:
        name = norm(REQ_NAME.match(requirement).group(0))
        extra = EXTRA.search(requirement)
        if extra:
            extras.setdefault(norm(extra.group(1)), set()).add(name)
        else:
            base.add(name)
    return base, extras


def check(path: Path) -> list[str]:
    src = re.sub(r"#[^\n]*", "", path.read_text())
    fetch = FETCH_PYPI.search(src)
    data_file = re.search(r"importJSON\s+\./([\w.-]+)", src)
    if data_file:
        version = json.loads((path.parent / data_file.group(1)).read_text())["version"]
    else:
        pattern = re.compile(r"version\s*=\s*\"([^\"]+)\";")
        before = pattern.findall(src[: fetch.start()]) if fetch else []
        version = before[-1] if before else None
    deps = nix_dependencies(src)
    if not (fetch and version and deps is not None):
        return []

    pypi_name = fetch.group(1)
    info = fetch_json(PYPI_URL.format(name=pypi_name, version=version))["info"]
    base, extras = pypi_requirements(info.get("requires_dist") or [])
    ignored = IGNORED.get(path.name, set())

    missing = sorted(base - deps - ignored)
    nix_only = sorted(deps - base)
    problems = [f"{path.name} ({pypi_name} {version}): PyPI requires, Nix lacks: {', '.join(missing)}"] if missing else []
    if nix_only:
        print(f"  note: {path.name}: in Nix but not PyPI base requires: {', '.join(nix_only)}")

    for extra, members in nix_extras(src).items():
        gap = sorted(extras.get(extra, set()) - members - ignored)
        if gap:
            problems.append(f"{path.name} ({pypi_name} {version}) extra [{extra}]: PyPI requires, Nix lacks: {', '.join(gap)}")
    return problems


def main(root: Path) -> int:
    problems: list[str] = []
    for path in sorted(root.glob("*.nix")):
        problems += check(path)
    for problem in problems:
        print(f"  !! {problem}", file=sys.stderr)
    if not problems:
        print("  PyPI dependency lists match")
    return 1 if problems else 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(f"usage: {sys.argv[0]} <repo-root>")
    raise SystemExit(main(Path(sys.argv[1])))
