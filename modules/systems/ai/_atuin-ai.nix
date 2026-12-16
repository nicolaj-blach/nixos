{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  openssl,
}:

rustPlatform.buildRustPackage rec {
  pname = "atuin-ai";
  version = "0.1.0-unstable-2026-11-23";

  src = fetchFromGitHub {
    owner = "atuinsh";
    repo = "atuin-ai";
    rev = "c1514876b950a915656592d7fe555f994db1b7e4";
    hash = "sha256-Yfhln16VyyiuxeR02KLPBP8RPCySdt+smFYUhKi1vAQ=";
  };

  sourceRoot = "${src.name}/client";
  cargoHash = "sha256-uxaxxJ4k5/KPd6PbTXjaf0pHUUyA445bd8UE4DQcVf4=";

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ openssl ];

  postInstall = ''
    mkdir -p "$out/share/atuin-ai"
    "$out/bin/atuin-ai" init zsh > "$out/share/atuin-ai/init.zsh"
  '';

  meta = {
    description = "Standalone Atuin AI shell agent";
    homepage = "https://github.com/atuinsh/atuin-ai";
    license = lib.licenses.mit;
    mainProgram = "atuin-ai";
    platforms = lib.platforms.linux;
  };
}
