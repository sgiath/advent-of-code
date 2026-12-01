{ pkgs, ... }:
let
  beamPackages = pkgs.beamMinimal29Packages;
in
{
  # EXLA 1.1 / XLA 0.11 headers (tsl/concurrency/future.h) do not compile with GCC 16; XLA is built
  # with Clang upstream. Revert to the default GCC stdenv once `mix deps.compile exla` passes on it.
  stdenv = pkgs.clangStdenv;
  packages = with pkgs; [
    git
    # Lynx (Lean proofs in tests) builds with the toolchain pinned in `lean-toolchain`
    elan
  ];

  languages = {
    nix.enable = true;
    shell.enable = true;
    elixir = {
      enable = true;
      package = beamPackages.elixir_1_20;
      lsp.enable = false;
    };
  };

  dotenv.disableHint = true;
  env = {
    ERL_AFLAGS = "+pc unicode -kernel shell_history enabled";
    ELIXIR_ERL_OPTIONS = "+sssdio 128";
  };

  git-hooks.hooks = {
    shellcheck.enable = true;
    nixfmt.enable = true;
    prettier = {
      enable = true;
      settings.print-width = 98;
    };
  };
}
