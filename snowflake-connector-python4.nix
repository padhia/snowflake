{
  buildPythonPackage,
  fetchFromGitHub,
  cython,
  setuptools,
  asn1crypto,
  boto3,
  botocore,
  certifi,
  charset-normalizer,
  cryptography,
  filelock,
  idna,
  keyring,
  packaging,
  pandas,
  platformdirs,
  pyarrow,
  pyjwt,
  pyopenssl,
  pytz,
  requests,
  sortedcontainers,
  tomlkit,
  typing-extensions,
}:

buildPythonPackage rec {
  pname = "snowflake-connector-python";
  version = "4.8.1";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "snowflakedb";
    repo = "snowflake-connector-python";
    tag = "v${version}";
    hash = "sha256-Jz2HzSwio1RNx5Fl7QX+1AQ43DYsnLZHnC8BJTreLiU=";
  };

  build-system = [
    cython
    setuptools
  ];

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
    secure-local-storage = [ keyring ];
    pandas = [
      pandas
      pyarrow
    ];
  };

  pythonRelaxDeps = true;
  doCheck = false;

  preBuild = ''
    export SNOWFLAKE_NO_BOTO=1
  '';
}
