{ lib, pkgs, ... }:
{
  programs.claude-code = {
    enable = true;
    # Preserve settings written by Claude Code, such as /config choices.
    mutableSettings = true;
    enableMcpIntegration = true;

    # Diagnostics and navigation for Nix files.
    lspServers.nix = {
      command = lib.getExe pkgs.nixd;
      extensionToLanguage.".nix" = "nix";
    };

    # Keep credentials out of the context. These rules cover Claude's file
    # tools, not shell commands.
    settings.permissions.deny = [
      "Read(**/.env)"
      "Read(**/.env.local)"
      "Read(**/.env.*.local)"
      "Read(~/.ssh/**)"
      "Read(~/.config/sops/age/**)"
      "Read(~/Library/Application Support/sops/age/**)"
      "Read(~/.config/gh/hosts.yml)"
      "Read(~/.codex/auth.json)"
      "Read(~/.docker/config.json)"
    ];
  };
}
