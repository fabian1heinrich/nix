# Flake check construction. `flake.nix` owns the host inventory and decides
# what to check; this file decides how.
#
# Paths here are relative to the repository root, so this file must stay there.
{
  lib,
  pkgsFor,
}:
let
  # Shell scripts linted by ShellCheck.
  shellScripts = [
    (builtins.path {
      path = ./.envrc;
      name = "envrc.sh";
    })
  ];

  # Workflow files linted by actionlint, which also runs ShellCheck over the
  # `run:` blocks when shellcheck is on PATH.
  workflows = builtins.path {
    path = ./.github/workflows;
    name = "workflows";
  };

  justfile = builtins.path {
    path = ./Justfile;
    name = "Justfile";
  };

  # Forcing `drvPath` evaluates the derivation completely: every module, option,
  # and package reference. `seq` forces it without interpolating it into the
  # builder, so no string context is created and the check never gains a
  # dependency on a derivation this platform cannot build.
  mkEvalCheck =
    checkSystem: name: drv:
    (pkgsFor checkSystem).runCommand name { } (builtins.seq drv.drvPath ''touch "$out"'');

  mkShellcheck =
    system:
    let
      pkgs = pkgsFor system;
    in
    pkgs.runCommand "shellcheck" { nativeBuildInputs = [ pkgs.shellcheck ]; } ''
      shellcheck ${lib.escapeShellArgs shellScripts}
      touch "$out"
    '';

  mkActionlint =
    system:
    let
      pkgs = pkgsFor system;
    in
    pkgs.runCommand "actionlint"
      {
        nativeBuildInputs = [
          pkgs.actionlint
          pkgs.shellcheck
        ];
      }
      ''
        actionlint ${workflows}/*
        touch "$out"
      '';

  mkJustCheck =
    system:
    let
      pkgs = pkgsFor system;
    in
    pkgs.runCommand "just" { nativeBuildInputs = [ pkgs.just ]; } ''
      just --justfile ${justfile} --working-directory . --fmt --check
      just --justfile ${./hosts/legendre/podman.just} --working-directory . --fmt --check
      touch "$out"
    '';

  # `zsh -n` parses the generated zshrc without sourcing it, which covers the
  # hand-written ZLE widgets and functions in programs/zsh.nix.
  mkZshCheck =
    system: zshrcs:
    let
      pkgs = pkgsFor system;
    in
    pkgs.runCommand "zsh-syntax" { nativeBuildInputs = [ pkgs.zsh ]; } ''
      ${lib.concatStrings (
        lib.mapAttrsToList (host: text: "zsh -n ${pkgs.writeText "${host}-zshrc" text}\n") zshrcs
      )}
      touch "$out"
    '';
in
{
  # All checks exposed for one system.
  #
  # checkTargets :: { <name> = drv; }     host configurations
  # zshrcs       :: { <host> = text; }    generated zshrc contents
  #
  # Every host, native or foreign, gets only the eval check, so checks stay
  # fast after a nixpkgs bump. Switching a host builds its closure anyway.
  # Every host's zshrc is parsed on every platform, since only its text is used.
  forSystem =
    {
      checkSystem,
      checkTargets,
      zshrcs,
    }:
    (lib.mapAttrs' (
      name: drv: lib.nameValuePair "${name}-eval" (mkEvalCheck checkSystem "${name}-eval" drv)
    ) checkTargets)
    // {
      shellcheck = mkShellcheck checkSystem;
      actionlint = mkActionlint checkSystem;
      just = mkJustCheck checkSystem;
      zsh-syntax = mkZshCheck checkSystem zshrcs;
    };
}
