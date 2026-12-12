{
  fetchFromGitHub,
  rustPlatform,
  snowflake-connector-python,
}:

snowflake-connector-python.overridePythonAttrs (old: rec {
  version = "5.3.0";
  src = fetchFromGitHub {
    owner = "snowflakedb";
    repo = "drivers";
    tag = "snowflake-connector-python/${version}";
    hash = "sha256-tGL1NH59iacbQeqNG6TkQqbi4a6Ngnd7COh18PdsyAE=";
  };
  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit (old) pname;
    inherit version src;
    hash = "sha256-wqteXh/UeKo1oOA38/Ybb6ryHCkVb1nEj9RpK64wqe4=";
  };
  doCheck = false;

  preBuild = (old.preBuild or "") + ''
    unset AWS_LC_SYS_USE_SYSTEM
  '';
})
