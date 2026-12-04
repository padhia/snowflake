{
  lib,
  buildPythonPackage,
  fetchPypi,
  setuptools,

  httpx,
  h2,
  typing-extensions,
  snowflake-connector-python,
  websockets,
  protobuf,
}:

buildPythonPackage rec {
  pname = "snowflake-sandbox-python";
  version = "0.2.2a8";
  pyproject = true;

  src = fetchPypi {
    inherit version;
    pname = "snowflake_sandbox_python";
    hash = "sha256-j0SEHYiUiNH41FqVapwUhN9jAekVQ9FTmCUSzMBTSTk=";
  };

  build-system = [ setuptools ];

  pythonRelaxDeps = [
    "websockets"
    "protobuf"
  ];

  dependencies = [
    httpx
    h2 # httpx[http2]
    typing-extensions
    snowflake-connector-python
    websockets
    protobuf
  ];

  doCheck = false;
  pythonImportsCheck = [ "snowflake.sandbox" ];

  meta = {
    description = "Snowflake sandboxes — Python SDK and CLI";
    license = lib.licenses.asl20;
  };
}
