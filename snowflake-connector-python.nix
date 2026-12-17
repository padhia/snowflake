{
  lib,
  stdenv,
  buildPythonPackage,
  fetchPypi,
  python,
  pythonOlder,
  autoPatchelfHook,
  wheelUnpackHook,
  pypaInstallHook,

  cryptography,
  protobuf,
  pytz,
  tomlkit,
  pandas,
  pyarrow,
}:

# Snowflake Python connector v5, built on the Rust-based universal driver.
# Installed from pre-built wheels (the sdist requires a full cargo workspace build);
# on Linux autoPatchelfHook rewrites the native extensions to use Nix store libraries.
let
  data = lib.importJSON ./snowflake-connector-python.json;
  inherit (data) version platforms;

  pyTag = "cp" + lib.replaceStrings [ "." ] [ "" ] python.pythonVersion;
  wheel =
    platforms.${stdenv.system}.${pyTag}
      or (throw "snowflake-connector-python: unsupported platform/python ${stdenv.system}/${pyTag}");
in
buildPythonPackage {
  pname = "snowflake-connector-python";
  inherit version;
  pyproject = false;
  disabled = pythonOlder "3.11";

  src = fetchPypi {
    inherit version;
    inherit (wheel) platform hash;
    pname = "snowflake_connector_python";
    format = "wheel";
    python = pyTag;
    abi = pyTag;
    dist = pyTag;
  };

  nativeBuildInputs = [
    wheelUnpackHook
    pypaInstallHook
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [ autoPatchelfHook ];
  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [ stdenv.cc.cc.lib ];

  dependencies = [
    cryptography
    protobuf
    pytz
    tomlkit
  ];

  optional-dependencies = {
    pandas = [
      pandas
      pyarrow
    ];
    pyarrow = [ pyarrow ];
  };

  doCheck = false;
  pythonImportsCheck = [ "snowflake.connector" ];

  meta = {
    description = "Snowflake Connector for Python (universal driver based)";
    homepage = "https://github.com/snowflakedb/drivers/tree/main/python";
    license = lib.licenses.asl20;
    platforms = builtins.attrNames platforms;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
