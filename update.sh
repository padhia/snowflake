#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$script_dir"

# Packages that nix-update can auto-detect versions for (PyPI / GitHub)
# Simple packages updated by nix-update. Packages with platform matrices or custom
# source/dependency metadata are handled by dedicated functions below.
nix_update_packages=(
  snowflake-cli
  snowflake-snowpark-python
  snowflake-ml-python
  modin
)

# Custom packages:
#   snowflake-sandbox-python       - PyPI pre-releases only (alpha versions)
#   snowpark-connect               - custom compatibility/dependency pins
#   snowflake-connector-python     - PyPI 5.x wheels with platform/Python hashes
#   snowflake-connector-python4    - pinned 4.x connector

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
  python3 "$script_dir/scripts/update_connector_wheels.py" 5 "$script_dir/snowflake-connector-python.json"
}

update_connector4() {
  python3 "$script_dir/scripts/update_connector_wheels.py" 4 "$script_dir/snowflake-connector-python4.json"
}

update_pypi_source() {
  python3 "$script_dir/scripts/update_pypi.py" "$@"
}

update_snowpark_connect() {
  update_pypi_source "$script_dir/snowpark-connect.nix" snowpark-connect "$script_dir/snowpark-connect.json"
}

update_snowflake_sandbox() {
  update_pypi_source --pre "$script_dir/snowflake-sandbox-python.nix" snowflake-sandbox-python
}

echo ">>> Updating snowflake-connector-python (PyPI 5.x wheels)"
if ! update_connector5; then
  echo "  !! snowflake-connector-python update failed"
  failed+=("snowflake-connector-python")
fi

echo ">>> Updating snowflake-connector-python4 (PyPI 4.x wheels)"
if ! update_connector4; then
  echo "  !! snowflake-connector-python4 update failed"
  failed+=("snowflake-connector-python4")
fi

echo ">>> Updating snowpark-connect metadata"
if ! update_snowpark_connect; then
  echo "  !! snowpark-connect update failed"
  failed+=("snowpark-connect")
fi

echo ">>> Updating snowflake-sandbox-python (pre-releases included)"
if ! update_snowflake_sandbox; then
  echo "  !! snowflake-sandbox-python update failed"
  failed+=("snowflake-sandbox-python")
fi

check_pypi_deps() {
  python3 "$script_dir/scripts/check_pypi_deps.py" "$script_dir"
}

echo ">>> Checking PyPI dependency lists against Nix files"
if ! check_pypi_deps; then
  echo "  !! PyPI dependency check found missing dependencies"
  failed+=("pypi-dependency-check")
fi

if ((${#failed[@]})); then
  printf 'Failed updates: %s\n' "${failed[*]}" >&2
  exit 1
fi
