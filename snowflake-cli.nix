{
  lib,
  fetchFromGitHub,
  python3Packages,
  snowflake-cli,
}:

snowflake-cli.overridePythonAttrs (
  old:
  let
    snowflake-connector-python = lib.findFirst (
      p: (p.pname or "") == "snowflake-connector-python"
    ) (throw "snowflake-connector-python not found in snowflake-cli dependencies") old.dependencies;
  in
  rec {
    version = "3.36.0";
    src = fetchFromGitHub {
      owner = "snowflakedb";
      repo = "snowflake-cli";
      tag = "v${version}";
      hash = "sha256-w50rukuPhHxzSiimFE3yKcOJeekxMFYqVoYsV4NKbCE=";
    };
    dependencies = (old.dependencies or [ ]) ++ [
      (python3Packages.snowflake-sandbox-python.override {
        inherit snowflake-connector-python;
      })
    ];
    doCheck = false;
  }
)
