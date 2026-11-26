self:
{
  config,
  lib,
  pkgs,
  ...
}:

# Home-manager module that exposes the nixified Snowflake JDBC 5.x jar as a local Ivy2
# repository entry under the real Maven coordinates (net.snowflake:snowflake-jdbc-native).
# Coursier/Mill consult ~/.ivy2/local before Maven Central, so the patched jar is used on
# Nix machines and Central is used everywhere else.
let
  cfg = config.programs.snowflake-jdbc;
  jdbc = cfg.package;

  org = "net.snowflake";
  module = "snowflake-jdbc-native";
  rev = jdbc.version;
  base = "${cfg.ivy2Dir}/local/${org}/${module}/${rev}";

  depXml = d: ''<dependency org="${d.org}" name="${d.name}" rev="${d.version}" conf="compile->default"/>'';
in
{
  options.programs.snowflake-jdbc = {
    enable = lib.mkEnableOption "the Snowflake JDBC 5.x driver as a local Ivy2 dependency";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.snowflake-jdbc5;
      defaultText = lib.literalExpression "snowflake.packages.\${system}.snowflake-jdbc5";
      description = "Package providing the platform-specific JDBC jar.";
    };

    ivy2Dir = lib.mkOption {
      type = lib.types.str;
      default = ".ivy2";
      description = "Ivy2 home directory, relative to the user's home.";
    };
  };


  config = lib.mkIf cfg.enable {
    home.file = {
      # ivy2Local pattern: [type]s/[artifact](-[classifier]).[ext], no version in the filename
      "${base}/jars/${module}-${jdbc.classifier}.jar".source = "${jdbc}/share/java/${jdbc.jarName}";

      "${base}/ivys/ivy.xml".text = ''
        <ivy-module version="2.0" xmlns:e="http://ant.apache.org/ivy/extra">
          <info organisation="${org}" module="${module}" revision="${rev}"/>
          <configurations>
            <conf name="compile"/>
            <conf name="runtime" extends="compile"/>
            <conf name="default" extends="runtime"/>
          </configurations>
          <publications>
            <artifact name="${module}" type="jar" ext="jar" conf="compile,runtime,default"
                      e:classifier="${jdbc.classifier}"/>
          </publications>
          <dependencies>
            ${lib.concatMapStringsSep "\n    " depXml jdbc.dependencies}
          </dependencies>
        </ivy-module>
      '';
    };
  };
}
