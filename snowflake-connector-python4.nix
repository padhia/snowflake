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
  asn1crypto,
  boto3,
  botocore,
  certifi,
  charset-normalizer,
  cryptography,
  filelock,
  idna,
  packaging,
  platformdirs,
  pyjwt,
  pyopenssl,
  pytz,
  requests,
  sortedcontainers,
  tomlkit,
  typing-extensions,
  pandas,
  pyarrow,
  keyring,
}:

let
  data = lib.importJSON ./snowflake-connector-python4.json;
  inherit (data) version platforms;

  pyTag = "cp" + lib.replaceStrings [ "." ] [ "" ] python.pythonVersion;
  wheel =
    platforms.${stdenv.system}.${pyTag}
      or (throw "snowflake-connector-python4: unsupported platform/python ${stdenv.system}/${pyTag}");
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
    asn1crypto
    boto3
    botocore
    certifi
    charset-normalizer
    cryptography
    filelock
    idna
    packaging
    platformdirs
    pyjwt
    pyopenssl
    pytz
    requests
    sortedcontainers
    tomlkit
    typing-extensions
  ];

  optional-dependencies = {
    pandas = [
      pandas
      pyarrow
    ];
    secure-local-storage = [ keyring ];
  };

  doCheck = false;
  pythonImportsCheck = [ "snowflake.connector" ];
}
