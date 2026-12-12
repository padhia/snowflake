{
  fetchFromGitHub,
  snowflake-cli,
}:

snowflake-cli.overridePythonAttrs (old: rec {
  version = "3.36.0";
  src = fetchFromGitHub {
    owner = "snowflakedb";
    repo = "snowflake-cli";
    tag = "v${version}";
    hash = "sha256-w50rukuPhHxzSiimFE3yKcOJeekxMFYqVoYsV4NKbCE=";
  };
  doCheck = false;
})
