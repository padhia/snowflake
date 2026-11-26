{
  fetchPypi,
  snowflake-core,
}:

snowflake-core.overridePythonAttrs (old: rec {
  version = "1.15.0";
  src = fetchPypi {
    pname = "snowflake_core";
    inherit version;
    hash = "sha256-0YGCOnhyfuexSWRhcS+fDD9kNluVr1SOmBBPIKF9lpg=";
  };
  doCheck = false;
  pythonRelaxDeps = true; # FIXME: update to certifi:2026.10.23
})
