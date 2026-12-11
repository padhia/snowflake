{
  lib,
  stdenv,
  buildPythonPackage,
  fetchPypi,
  python,
  pythonOlder,
  autoPatchelfHook,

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
  version = "5.3.0";

  platforms = {
    x86_64-linux = {
      cp311 = { platform = "manylinux_2_28_x86_64"; hash = "sha256-klxk0S1dhNKU9Yb+0z6RGjAFxCQctdRAaNsOfIDKwiM="; };
      cp312 = { platform = "manylinux_2_28_x86_64"; hash = "sha256-BHUcGoMw9cTZ9XGdKKCdRDV1AnNM6cQ7Ft+AumcxprI="; };
      cp313 = { platform = "manylinux_2_28_x86_64"; hash = "sha256-2PyZcg50wGzdPmId+RbAY27QolkuDao+5Q0x+kQ/4L0="; };
      cp314 = { platform = "manylinux_2_28_x86_64"; hash = "sha256-7n5apbooQQebwP+egSx7u3+7GTK7OjrkE7t99+gHX10="; };
      cp315 = { platform = "manylinux_2_28_x86_64"; hash = "sha256-dvd22SKVMWMCggYCDVJC3ZnBNNyUA63bq1pSBNyDdqk="; };
    };
    aarch64-linux = {
      cp311 = { platform = "manylinux_2_28_aarch64"; hash = "sha256-kh88ZpR+KY7IewgZH84kt1H1J4h6tbvbBHWmuEzjO6w="; };
      cp312 = { platform = "manylinux_2_28_aarch64"; hash = "sha256-pFadsRkx8DDSou3jbfdR1smEVFbVof4aPUJ8O9skbzA="; };
      cp313 = { platform = "manylinux_2_28_aarch64"; hash = "sha256-v1PsMbEUTbsDg0tKqrImiKFFRSsQ2bA4IqbItTKuMzA="; };
      cp314 = { platform = "manylinux_2_28_aarch64"; hash = "sha256-ZdzgkSvR1kS1xPUxUPGKgMIUG63WxZQUY0h7RT+b9T8="; };
      cp315 = { platform = "manylinux_2_28_aarch64"; hash = "sha256-dZS2YKcLv4k1ZGP4hKoubUfoQr9GT4pU4XNcyRV6G4s="; };
    };
    x86_64-darwin = {
      cp311 = { platform = "macosx_10_14_x86_64"; hash = "sha256-ICllpyv0sU4xarex8N7eDHdFAUVs3UosO7MMk3PueHQ="; };
      cp312 = { platform = "macosx_10_14_x86_64"; hash = "sha256-BLx+HCsOlUoewCO03Tx3+d3Il7tyvmzLy4/wdFviGgI="; };
      cp313 = { platform = "macosx_10_14_x86_64"; hash = "sha256-QYC1EoAlQ033kt0aJCP5s89QuvbSv5p8q8WQonhLLGQ="; };
      cp314 = { platform = "macosx_10_15_x86_64"; hash = "sha256-e5sXDmdyHMRsASKJiZDLaxExJbBW551NENv2QaN6TNk="; };
      cp315 = { platform = "macosx_10_15_x86_64"; hash = "sha256-srbrFukmtQCJ+EheHj9hh41+i9WCLkj/ubnZ6T5sb9Y="; };
    };
    aarch64-darwin = {
      cp311 = { platform = "macosx_11_0_arm64"; hash = "sha256-l/WwXFmupIp5cdp9brBu0MZtacBstOsTBiDWRMo0P9Q="; };
      cp312 = { platform = "macosx_11_0_arm64"; hash = "sha256-1hJqQJm8uvW3lkhlG//t7bfno5HJTThAdbR3nC/HW5M="; };
      cp313 = { platform = "macosx_11_0_arm64"; hash = "sha256-syXPQ7zSebPUAUgrzpdNnPU1TfKOND38gyIHx0GZ47Q="; };
      cp314 = { platform = "macosx_11_0_arm64"; hash = "sha256-xkuUn2VoPxeWNHknzc8cFcJtdyAQFAAb2S4/El10tik="; };
      cp315 = { platform = "macosx_11_0_arm64"; hash = "sha256-zZxrFcTom3S5UUWytPl+BUtPkMb8BmnJ22hCEdw6y3A="; };
    };
  };

  pyTag = "cp" + lib.replaceStrings [ "." ] [ "" ] python.pythonVersion;
  wheel =
    platforms.${stdenv.system}.${pyTag}
      or (throw "snowflake-connector-python5: unsupported platform/python ${stdenv.system}/${pyTag}");
in
buildPythonPackage {
  pname = "snowflake-connector-python";
  inherit version;
  format = "wheel";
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

  nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [ autoPatchelfHook ];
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
