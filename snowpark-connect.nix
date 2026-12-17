{
  lib,
  buildPythonPackage,
  fetchPypi,
  wheelUnpackHook,
  pypaInstallHook,
  jdk,
  makeWrapper,

  aiobotocore,
  certifi,
  cloudpickle,
  fsspec,
  gcsfs,
  googleapis-common-protos,
  grpcio,
  grpcio-status,
  jpype1,
  numpy,
  pandas,
  protobuf,
  py4j,
  pyarrow,
  s3fs,
  snowflake-core,
  snowflake-snowpark-python,
  sqlglot,
}:

let
  inherit (lib.importJSON ./snowpark-connect.json) version hash;

  mkSnowparkDepsWheel =
    {
      pname,
      version,
      hash,
    }:
    buildPythonPackage {
      inherit pname version;
      pyproject = false;

      src = fetchPypi {
        inherit version hash;
        pname = lib.replaceStrings [ "-" ] [ "_" ] pname;
        format = "wheel";
        dist = "py3";
        python = "py3";
      };

      nativeBuildInputs = [
        wheelUnpackHook
        pypaInstallHook
      ];

      # Skip heavy byte-compilation and import checks on pure JAR wheels
      dontUsePythonBytecode = true;
      doCheck = false;
    };

  snowpark-connect-deps-1 = mkSnowparkDepsWheel {
    pname = "snowpark-connect-deps-1";
    version = "3.56.7";
    hash = "sha256-WgLOJfJOs6Kaw8MXHIbDrxZ8o1VuQ4r/dpsEYzEvZSE=";
  };

  snowpark-connect-deps-2 = mkSnowparkDepsWheel {
    pname = "snowpark-connect-deps-2";
    version = "3.56.7";
    hash = "sha256-Vn9IUGuN1seAgyEKpudBugV9WpuM5F1Yt6EiUPW6el0=";
  };
in

buildPythonPackage rec {
  pname = "snowpark-connect";
  inherit version;
  pyproject = false;

  src = fetchPypi {
    inherit version hash;
    pname = "snowpark_connect";
    format = "wheel";
    dist = "py3";
    python = "py3";
  };

  nativeBuildInputs = [
    wheelUnpackHook
    pypaInstallHook
    makeWrapper
  ];

  dependencies = [
    snowpark-connect-deps-1
    snowpark-connect-deps-2
    aiobotocore
    certifi
    cloudpickle
    fsspec
    gcsfs
    googleapis-common-protos
    grpcio
    grpcio-status
    jpype1
    numpy
    pandas
    protobuf
    py4j
    pyarrow
    s3fs
    snowflake-core
    snowflake-snowpark-python
    sqlglot
  ]
  ++ snowflake-snowpark-python.optional-dependencies.pandas;

  # Ensure the local Spark Connect JVM process finds Nix's JDK
  makeWrapperArgs = [
    "--set"
    "JAVA_HOME"
    "${jdk.home}"
    "--prefix"
    "PATH"
    ":"
    "${lib.makeBinPath [ jdk ]}"
  ];

  pythonImportsCheck = [ "snowflake.snowpark_connect" ];
}
