# Snowflake Nix Flake

A Nix flake providing Snowflake CLI tools, Python libraries, and development shells.

## Quick Start

```bash
# Enter a development shell with snowflake-connector-python
nix develop github:padhia/snowflake

# Run the Snowflake CLI directly
nix run github:padhia/snowflake#snowflake-cli -- --help

# Enter a Snowpark development environment
nix develop github:padhia/snowflake#snowpark
```

## Applications

| Package         | Description                                                                                                     | Platforms    |
| --------------- | --------------------------------------------------------------------------------------------------------------- | ------------ |
| `snowflake-cli` | Official [Snowflake CLI](https://docs.snowflake.com/en/developer-guide/snowflake-cli-v2/index) (`snow` command) | Linux, macOS |
| `snowsql`       | Legacy SQL CLI for running queries                                                                              | Linux only   |

### Running Applications

```bash
# Run without installing
nix run github:padhia/snowflake#snowflake-cli -- connection list

# Install to profile
nix profile install github:padhia/snowflake#snowflake-cli
```

## Python Packages

The following packages are available via the overlay:

| Package                      | Description                    | Notes                             |
| ---------------------------- | ------------------------------ | --------------------------------- |
| `snowflake-snowpark-python`  | Snowpark Python API            |                                   |
| `snowflake-connector-python` | Python connector for Snowflake | Updated when nixpkgs is outdated  |
| `snowflake-connector-python5` | Connector v5 (universal driver) | Pre-built wheels; conflicts with v4 |
| `snowflake-core`             | Core Snowflake library         | Updated when nixpkgs is outdated  |
| `snowflake-ml-python`        | Snowflake ML library           | May break with newer dependencies |
| `snowpark-connect`           | Spark Connect API for Snowpark | Requires JRE                      |
| `modin`                      | Scalable pandas replacement    |                                   |

## Java Packages

| Package           | Description                                                                 | Notes                                                                 |
| ----------------- | --------------------------------------------------------------------------- | --------------------------------------------------------------------- |
| `snowflake-jdbc5` | Snowflake JDBC Driver 5.0.0-RC2 (Universal Core), native library for this platform | Public preview; supports `x86_64-linux`, `aarch64-linux`, `aarch64-darwin`; jar in `share/java/`; declares slf4j-api, protobuf-java and jackson as runtime dependencies, which must be on the classpath |

```bash
# Classpath for a Java application; add slf4j-api, protobuf-java and jackson from Maven Central
CP="$(nix build --no-link --print-out-paths github:padhia/snowflake#snowflake-jdbc5)/share/java/*"
```

### Home Manager module

`homeModules.default` installs the jar as a local Ivy2 repository entry under the real Maven coordinates
(`net.snowflake:snowflake-jdbc-native`). Coursier and Mill check `~/.ivy2/local` before Maven Central, so
the Nix-patched jar is used on Nix machines and Central is used everywhere else.

```nix
{
  imports = [ inputs.snowflake.homeModules.default ];
  programs.snowflake-jdbc.enable = true;
}
```

The repository update script uses a hybrid strategy: simple packages use `nix-update`, while packages with platform matrices or custom metadata use dedicated PyPI/Maven metadata updaters. This avoids relying on generic flake evaluation for packages whose source layout requires special handling. The script reports and aggregates failures instead of silently skipping them.
Options: `package` and `ivy2Dir` (default `.ivy2`). The module reads runtime dependencies from the package's
`passthru.dependencies`; run `./update.sh` when updating the driver so that metadata is refreshed from the
published Maven POM.

## Development Shells

Pre-configured environments for Snowflake development. All shells include: `python`, `pip`, `ruff`, `uv`, `pytest`, and `venvShellHook`.

| Shell              | Packages                                                           |
| ------------------ | ------------------------------------------------------------------ |
| `default`          | `snowflake-connector-python`, `keyring`                            |
| `lab`              | `snowflake-connector-python`, `keyring`, `jupyterlab`, `streamlit` |
| `connector5`       | `snowflake-connector-python5`, `keyring`                           |
| `snowpark`         | `snowflake-snowpark-python`                                        |
| `snowpark-lab`     | `snowflake-snowpark-python`, `jupyterlab`, `streamlit`             |
| `ml`               | `snowflake-ml-python`                                              |
| `ml-lab`           | `snowflake-ml-python`, `jupyterlab`                                |
| `snowpark-connect` | `snowpark-connect` (includes JRE)                                  |

### Using Development Shells

```bash
# Default shell
nix develop github:padhia/snowflake

# Snowpark with JupyterLab
nix develop github:padhia/snowflake#snowpark-lab

# Use with direnv (add to .envrc)
use flake github:padhia/snowflake#snowpark
```

## Using the Overlay

Add the overlay to your flake to access all packages:

### In a Flake

```nix
{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    snowflake.url = "github:padhia/snowflake";
  };

  outputs = { nixpkgs, snowflake, ... }:
    let
      system = "x86_64-linux"; # or "aarch64-linux", "x86_64-darwin", "aarch64-darwin"
      pkgs = import nixpkgs {
        inherit system;
        overlays = [ snowflake.overlays.default ];
      };
    in {
      # Use CLI tools
      packages.${system}.default = pkgs.snowflake-cli;

      # Use Python packages
      devShells.${system}.default = pkgs.mkShell {
        packages = with pkgs.python313Packages; [
          snowflake-snowpark-python
          snowflake-connector-python
        ];
      };
    };
}
```

### In NixOS Configuration

```nix
{ pkgs, ... }:
{
  nixpkgs.overlays = [ inputs.snowflake.overlays.default ];

  environment.systemPackages = [
    pkgs.snowflake-cli
    pkgs.snowsql  # Linux only
  ];
}
```

### In Home Manager

```nix
{ pkgs, ... }:
{
  home.packages = [
    pkgs.snowflake-cli
    (pkgs.python3.withPackages (ps: [
      ps.snowflake-snowpark-python
      ps.snowflake-connector-python
    ]))
  ];
}
```

## Examples

### Create a Snowpark Project Shell

```nix
# flake.nix
{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    snowflake.url = "github:padhia/snowflake";
  };

  outputs = { nixpkgs, snowflake, ... }:
    let
      system = "aarch64-darwin";
      pkgs = import nixpkgs {
        inherit system;
        overlays = [ snowflake.overlays.default ];
      };
    in {
      devShells.${system}.default = pkgs.mkShell {
        packages = with pkgs; [
          snowflake-cli
          (python3.withPackages (ps: with ps; [
            snowflake-snowpark-python
            pandas
            pytest
          ]))
        ];
      };
    };
}
```

### Use with flake-parts

```nix
{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    snowflake.url = "github:padhia/snowflake";
  };

  outputs = inputs@{ flake-parts, snowflake, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" "aarch64-darwin" ];

      perSystem = { pkgs, system, ... }: {
        _module.args.pkgs = import inputs.nixpkgs {
          inherit system;
          overlays = [ snowflake.overlays.default ];
        };

        devShells.default = pkgs.mkShell {
          packages = [ pkgs.snowflake-cli ];
        };
      };
    };
}
```
