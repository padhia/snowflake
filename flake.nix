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
        snowpark-connect = py-final.callPackage ./snowpark-connect.nix { };

        snowflake-snowpark-python = py-final.callPackage ./snowflake-snowpark-python.nix {
          mypy-protobuf = py-final.mypy-protobuf_3_6;
          snowflake-connector-python = py-final.snowflake-connector-python4;
        };

        snowflake-connector-python4 = py-final.callPackage ./snowflake-connector-python4.nix {
          fetchFromGitHub = py-final.pkgs.fetchFromGitHub;
        };

        snowflake-connector-python = py-final.callPackage ./snowflake-connector-python.nix {
          snowflake-connector-python = py-prev.snowflake-connector-python;
          fetchFromGitHub = py-final.pkgs.fetchFromGitHub;
          rustPlatform = py-final.pkgs.rustPlatform;
        };
      };

      overlays.default = final: prev: {
        snowsql = prev.callPackage ./snowsql.nix { };
        snowflake-cli = final.callPackage ./snowflake-cli.nix {
          snowflake-cli = prev.snowflake-cli;
        };
        snowflake-jdbc5 = prev.callPackage ./snowflake-jdbc5.nix { };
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
            inherit (pkgs) snowsql snowflake-cli snowflake-jdbc5;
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
      homeModules.default = import ./snowflake-jdbc-hm.nix self;
    };
}
