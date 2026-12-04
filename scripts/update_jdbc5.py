"""Refresh snowflake-jdbc5 runtime dependency metadata in a Nix file from the Maven POM."""

import base64
import hashlib
import re
import sys
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

METADATA_URL = (
    "https://repo1.maven.org/maven2/net/snowflake/snowflake-jdbc-native/"
    "maven-metadata.xml"
)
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


def fetch_release() -> str:
    with urllib.request.urlopen(METADATA_URL) as response:
        root = ET.fromstring(response.read())
    release = root.findtext("versioning/release")
    if not release:
        raise SystemExit("Maven metadata has no release version")
    return release


def artifact_hash(version: str, classifier: str) -> str:
    url = (
        "https://repo1.maven.org/maven2/net/snowflake/snowflake-jdbc-native/"
        f"{version}/snowflake-jdbc-native-{version}-{classifier}.jar"
    )
    with urllib.request.urlopen(url) as response:
        digest = hashlib.sha256(response.read()).digest()
    return "sha256-" + base64.b64encode(digest).decode("ascii")


def render_dependencies(dependencies: list[dict[str, str | None]]) -> str:
    entries = [ENTRY.format(**dependency) for dependency in dependencies]
    return "\n".join(["    dependencies = [", *entries, "    ];"])


def update_artifacts(src: str, version: str) -> str:
    updated, count = re.subn(r'  version = "[^"]+";', f'  version = "{version}";', src, count=1)
    if count != 1:
        raise SystemExit("could not find JDBC version")
    for classifier in ("linux-x86_64", "linux-aarch_64", "osx-aarch_64"):
        hash_value = artifact_hash(version, classifier)
        pattern = rf'(classifier = "{re.escape(classifier)}";\n\s+hash = )"[^"]+";'
        updated, count = re.subn(pattern, rf'\1"{hash_value}";', updated, count=1)
        if count != 1:
            raise SystemExit(f"could not find hash for {classifier}")
    return updated


def main(path: Path) -> None:
    src = path.read_text()
    version = fetch_release()
    updated = update_artifacts(src, version)
    dependencies = fetch_dependencies(version)
    block = render_dependencies(dependencies)
    updated, count = re.subn(
        r"    dependencies = \[.*?\n    \];",
        lambda _: block,
        updated,
        count=1,
        flags=re.DOTALL,
    )
    if count != 1:
        raise SystemExit("could not find JDBC dependency block")
    path.write_text(updated)
    print(
        f"  snowflake-jdbc5 updated to {version}: {len(dependencies)} dependencies"
    )


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(f"usage: {sys.argv[0]} <nix-file>")
    main(Path(sys.argv[1]))
