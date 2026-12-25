{
  lib,
  fetchPypi,
  buildPythonApplication,
  hatchling,
  click,
  typer,
  rich,
  shellingham,
  typing-extensions,
  certifi,
  configobj,
  gitpython,
  id,
  jinja2,
  jaraco-context,
  keyring,
  packaging,
  pluggy,
  prompt-toolkit,
  protobuf,
  pydantic,
  python-dotenv,
  pyyaml,
  requests,
  requirements-parser,
  setuptools,
  snowflake-connector-python,
  snowflake-sandbox-python,
  snowflake-snowpark-python,
  snowflake-core,
  tomlkit,
  urllib3,
  websocket-client,
  installShellFiles,
}:

let
  click_8_1 = click.overridePythonAttrs (_old: rec {
    version = "8.1.8";
    src = click.src.override {
      tag = version;
      hash = "sha256-pAAqf8jZbDfVZUoltwIFpov/1ys6HSYMyw3WV2qcE/M=";
    };
  });
  typer_0_17 = typer.overridePythonAttrs (_old: rec {
    version = "0.17.3";
    src = typer.src.override {
      tag = version;
      hash = "sha256-ir4RL1Cdq0ENr0ojiJvrdFaZHb4bF8q4rLcKeowliR0=";
    };
    postPatch = null;
    dependencies = [
      click_8_1
      rich
      shellingham
      typing-extensions
    ];
    doCheck = false;
  });
in
buildPythonApplication rec {
  pname = "snowflake-cli";
  version = "3.36.0";
  pyproject = true;

  src = fetchPypi {
    pname = "snowflake_cli";
    inherit version;
    hash = "sha256-RG+8+x0A1qqXUT2eoIT3RBhUKKtjHcMhLaKNNW3uL20=";
  };

  build-system = [ hatchling ];
  nativeBuildInputs = [ installShellFiles ];

  dependencies = [
    certifi
    click_8_1
    configobj
    gitpython
    id
    jinja2
    jaraco-context
    keyring
    packaging
    pluggy
    prompt-toolkit
    protobuf
    pydantic
    python-dotenv
    pyyaml
    requests
    requirements-parser
    rich
    setuptools
    snowflake-connector-python
    snowflake-sandbox-python
    snowflake-snowpark-python
    snowflake-core
    tomlkit
    typer_0_17
    urllib3
    websocket-client
  ];

  pythonRelaxDeps = true;
  pythonRemoveDeps = [ "pip" ];
  doCheck = false;

  meta = {
    description = "Snowflake CLI";
    homepage = "https://docs.snowflake.com/en/developer-guide/snowflake-cli-v2/index";
    license = lib.licenses.asl20;
    mainProgram = "snow";
  };
}
