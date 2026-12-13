{
  lib,
  stdenv,
  stdenvNoCC,
  fetchurl,
  unzip,
  zip,
  patchelf,
}:

# Snowflake JDBC Driver 5.x (Universal Core), platform-specific native jar.
# The classifier jar carries only its own platform's libjdbc_bridge and no dependencies;
# slf4j, protobuf and jackson are declared as runtime dependencies in the Maven POM.
# On Linux (glibc) the library needs libgcc_s.so.1, so its RUNPATH is extended with the
# gcc runtime. Darwin libraries only reference system frameworks and are installed unmodified.
let
  version = "5.0.0";

  artifacts = {
    x86_64-linux = {
      classifier = "linux-x86_64";
      hash = "sha256-tq6Ve4Q0w72Y8I2+Jime0TARkHWDQ8I3bPVDDqRX9CQ=";
    };
    aarch64-linux = {
      classifier = "linux-aarch_64";
      hash = "sha256-/FR2ODkiChZCfjhTwhfuL0P8y8igAfwVM3h1WxuDsik=";
    };
    aarch64-darwin = {
      classifier = "osx-aarch_64";
      hash = "sha256-WWlmV6P2k/dhUyLfML+chCkJfknm8S3COKgiMLIDJeg=";
    };
  };

  artifact =
    artifacts.${stdenv.hostPlatform.system}
      or (throw "snowflake-jdbc5: unsupported platform ${stdenv.hostPlatform.system}");
  jarName = "snowflake-jdbc-native-${version}-${artifact.classifier}.jar";
in
stdenvNoCC.mkDerivation {
  pname = "snowflake-jdbc5";
  inherit version;

  src = fetchurl {
    url = "https://repo1.maven.org/maven2/net/snowflake/snowflake-jdbc-native/${version}/${jarName}";
    inherit (artifact) hash;
  };

  dontUnpack = true;

  nativeBuildInputs = [
    unzip
    zip
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [ patchelf ];

  installPhase =
    if stdenv.hostPlatform.isLinux then
      ''
        runHook preInstall

        work=$(mktemp -d)
        unzip -q "$src" -d "$work"
        for so in "$work"/net/snowflake/client/internal/unicore/native/linux-*-gnu/libjdbc_bridge.so; do
          patchelf --add-rpath "${lib.makeLibraryPath [ stdenv.cc.cc.lib ]}" "$so"
          patchelf --print-rpath "$so" >> "$out/nix-support/runtime-deps"
        done

        mkdir -p "$out/share/java"
        (cd "$work" && zip -q -X -r "$out/share/java/${jarName}" .)

        runHook postInstall
      ''
    else
      ''
        runHook preInstall

        mkdir -p "$out/share/java"
        cp "$src" "$out/share/java/${jarName}"

        runHook postInstall
      '';

  passthru = {
    inherit jarName;
    inherit (artifact) classifier;
    dependencies = [
      { org = "org.slf4j"; name = "slf4j-api"; version = "2.0.20"; }
      { org = "com.google.protobuf"; name = "protobuf-java"; version = "4.36.2"; }
      { org = "com.fasterxml.jackson.core"; name = "jackson-databind"; version = "2.22.4"; }
      { org = "com.fasterxml.jackson.core"; name = "jackson-core"; version = "2.22.4"; }
      { org = "com.fasterxml.jackson.core"; name = "jackson-annotations"; version = "2.22"; }
    ];
  };

  meta = with lib; {
    description = "Snowflake JDBC Driver 5.x (Universal Core), native library for one platform";
    homepage = "https://github.com/snowflakedb/drivers/tree/main/jdbc";
    license = licenses.asl20;
    sourceProvenance = with sourceTypes; [
      binaryBytecode
      binaryNativeCode
    ];
    platforms = builtins.attrNames artifacts;
  };
}
