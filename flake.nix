{
  description = "Snowflake tools, packages and development shells";

  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
  inputs.flake-utils.url = "github:numtide/flake-utils";

  outputs =
    {
      self,
      nixpkgs,
      flake-utils,
    }:
    let
      pyOverlay = py-final: py-prev: {
        protoc-wheel-0 = py-final.callPackage ./protoc-wheel-0.nix { };

        modin = py-final.callPackage ./modin.nix { };
        snowflake-ml-python = py-final.callPackage ./snowflake-ml-python.nix {
          snowflake-connector-python = py-final.snowflake-connector-python4;
        };

        snowflake-sandbox-python = py-final.callPackage ./snowflake-sandbox-python.nix {
          snowflake-connector-python = py-final.snowflake-connector-python4;
        };

        snowflake-snowpark-python = py-final.callPackage ./snowflake-snowpark-python.nix {
          mypy-protobuf = py-final.mypy-protobuf_3_6;
          snowflake-connector-python = py-final.snowflake-connector-python4;
        };

        snowflake-core = py-prev.snowflake-core.overridePythonAttrs (old: {
          dependencies = map (
            d: if d == py-final.snowflake-connector-python then py-final.snowflake-connector-python4 else d
          ) old.dependencies;
        });

        snowpark-connect = py-final.callPackage ./snowpark-connect.nix { };
        snowflake-connector-python4 = py-final.callPackage ./snowflake-connector-python4.nix { };
        snowflake-connector-python = py-final.callPackage ./snowflake-connector-python.nix { };
      };

      overlays.default = final: prev: {
        snowsql = final.callPackage ./snowsql.nix { };
        snowflake-cli = final.python3Packages.callPackage ./snowflake-cli.nix {
          installShellFiles = final.installShellFiles;
          snowflake-connector-python = final.python3Packages.snowflake-connector-python4;
        };
        pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [ pyOverlay ];
      };

      eachSystem = flake-utils.lib.eachDefaultSystem (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
            overlays = [ self.overlays.default ];
          };

          devShells =
            let
              pyShell =
                pyPkgs: name: addPkgNames:
                pkgs.mkShell {
                  inherit name;
                  venvDir = "./.venv";
                  buildInputs =
                    with pyPkgs;
                    [
                      python
                      pip
                      pkgs.ruff
                      pkgs.uv
                      venvShellHook
                      pytest
                    ]
                    ++ (map (name: pyPkgs.${name}) addPkgNames);
                };
              py3Shell = pyShell pkgs.python3Packages;

            in
            {
              default = py3Shell "snowflake" [
                "snowflake-connector-python"
                "keyring"
              ];
              lab = py3Shell "snowflake-lab" [
                "snowflake-connector-python"
                "keyring"
                "jupyterlab"
                "streamlit"
              ];
              connector4 = py3Shell "snowflake-connector4" [
                "snowflake-connector-python4"
                "keyring"
              ];
              snowpark = py3Shell "snowpark" [ "snowflake-snowpark-python" ];
              snowpark-lab = py3Shell "snowpark-lab" [
                "snowflake-snowpark-python"
                "jupyterlab"
                "streamlit"
              ];
              ml = py3Shell "ml" [ "snowflake-ml-python" ];
              ml-lab = py3Shell "ml-lab" [
                "snowflake-ml-python"
                "jupyterlab"
              ];

              snowpark-connect = pkgs.mkShell {
                name = "snowpark-connect";
                venvDir = "./.venv";
                buildInputs = with pkgs.python312Packages; [
                  python
                  pip
                  pkgs.ruff
                  pkgs.uv
                  pkgs.jre
                  venvShellHook
                  pytest
                  snowpark-connect
                ];
              };
            };

          packages = {
            inherit (pkgs) snowsql snowflake-cli;
            inherit (pkgs.python3Packages)
              snowflake-connector-python
              snowflake-connector-python4
              snowflake-snowpark-python
              snowflake-ml-python
              modin
              ;
            inherit (pkgs.python312Packages)
              snowpark-connect
              ;
          };

        in
        {
          inherit devShells packages;
        }
      );
    in
    {
      inherit (eachSystem) devShells packages;
      inherit overlays;
    };
}
