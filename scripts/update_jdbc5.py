"""Refresh snowflake-jdbc5 runtime dependency metadata in a Nix file from the Maven POM."""

import re
import sys
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

POM_URL = (
    "https://repo1.maven.org/maven2/net/snowflake/snowflake-jdbc-native/"
    "{version}/snowflake-jdbc-native-{version}.pom"
)
POM_NS = {"m": "http://maven.apache.org/POM/4.0.0"}
ENTRY = '      {{ org = "{org}"; name = "{name}"; version = "{version}"; }}'


def fetch_dependencies(version: str) -> list[dict[str, str | None]]:
    with urllib.request.urlopen(POM_URL.format(version=version)) as response:
        root = ET.fromstring(response.read())

    dependencies = []
    for dependency in root.findall("m:dependencies/m:dependency", POM_NS):
        scope = dependency.findtext("m:scope", default="compile", namespaces=POM_NS)
        if scope not in ("compile", "runtime"):
            continue
        dependencies.append(
            {
                "org": dependency.findtext("m:groupId", namespaces=POM_NS),
                "name": dependency.findtext("m:artifactId", namespaces=POM_NS),
                "version": dependency.findtext("m:version", namespaces=POM_NS),
            }
        )
    if not dependencies or not all(all(item.values()) for item in dependencies):
        raise SystemExit("JDBC POM has no complete compile/runtime dependencies")
    return dependencies


def render_dependencies(dependencies: list[dict[str, str | None]]) -> str:
    entries = [ENTRY.format(**dependency) for dependency in dependencies]
    return "\n".join(["    dependencies = [", *entries, "    ];"])


def main(path: Path) -> None:
    src = path.read_text()
    version_match = re.search(r'  version = "([^"]+)";', src)
    if not version_match:
        raise SystemExit("could not find JDBC version")
    version = version_match.group(1)

    dependencies = fetch_dependencies(version)
    block = render_dependencies(dependencies)
    updated, count = re.subn(
        r"    dependencies = \[.*?\n    \];",
        lambda _: block,
        src,
        count=1,
        flags=re.DOTALL,
    )
    if count != 1:
        raise SystemExit("could not find JDBC dependency block")
    path.write_text(updated)
    print(
        f"  snowflake-jdbc5 dependencies refreshed for {version}: {len(dependencies)} entries"
    )


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(f"usage: {sys.argv[0]} <nix-file>")
    main(Path(sys.argv[1]))
