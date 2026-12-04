#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$script_dir"

# Packages that nix-update can auto-detect versions for (PyPI / GitHub)
# Simple packages updated by nix-update. Packages with platform matrices or custom
# source/dependency metadata are handled by dedicated functions below.
nix_update_packages=(
  snowflake-cli
  snowflake-connector-python
  snowflake-snowpark-python
  snowflake-ml-python
  modin
)

# Custom packages:
#   snowflake-core                 - overridden nixpkgs package
#   snowflake-sandbox-python       - PyPI pre-releases only (alpha versions)
#   snowpark-connect               - custom compatibility/dependency pins
#   snowflake-connector-python5   - per-platform/per-python wheel matrix
#   snowflake-jdbc5                - Maven version, classifier hashes, and POM metadata

failed=()
run_nix_update() {
  local pkg="$1"
  echo ">>> Updating $pkg with nix-update"
  # Work around Nix 2.35 dirty-flake source handling when supported.
  nix flake archive --json >/dev/null
  if ! nix run nixpkgs#nix-update -- --flake "$pkg" "${@:2}"; then
    echo "  !! $pkg update failed (nix-update/Nix compatibility or package error)" >&2
    failed+=("$pkg")
  fi
}

for pkg in "${nix_update_packages[@]}"; do
  run_nix_update "$pkg" "$@"
done

update_connector5() {
  python3 "$script_dir/scripts/update_connector5.py" "$script_dir/snowflake-connector-python5.nix"
}

update_pypi_source() {
  python3 "$script_dir/scripts/update_pypi.py" "$@"
}

update_snowpark_connect() {
  update_pypi_source "$script_dir/snowpark-connect.nix" snowpark-connect
}

update_snowflake_core() {
  update_pypi_source "$script_dir/snowflake-core.nix" snowflake-core
}

update_snowflake_sandbox() {
  update_pypi_source --pre "$script_dir/snowflake-sandbox-python.nix" snowflake-sandbox-python
}

echo ">>> Updating snowflake-connector-python5"
if ! update_connector5; then
  echo "  !! snowflake-connector-python5 update failed"
  failed+=("snowflake-connector-python5")
fi

echo ">>> Updating snowpark-connect metadata"
if ! update_snowpark_connect; then
  echo "  !! snowpark-connect update failed"
  failed+=("snowpark-connect")
fi

echo ">>> Updating snowflake-core metadata"
if ! update_snowflake_core; then
  echo "  !! snowflake-core update failed"
  failed+=("snowflake-core")
fi

echo ">>> Updating snowflake-sandbox-python (pre-releases included)"
if ! update_snowflake_sandbox; then
  echo "  !! snowflake-sandbox-python update failed"
  failed+=("snowflake-sandbox-python")
fi

update_jdbc5() {
  python3 "$script_dir/scripts/update_jdbc5.py" "$script_dir/snowflake-jdbc5.nix"
}

echo ">>> Updating snowflake-jdbc5 dependencies"
if ! update_jdbc5; then
  echo "  !! snowflake-jdbc5 dependency update failed"
  failed+=("snowflake-jdbc5")
fi

if ((${#failed[@]})); then
  printf 'Failed updates: %s\n' "${failed[*]}" >&2
  exit 1
fi
