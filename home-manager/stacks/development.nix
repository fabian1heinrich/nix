# Coding workflow: editors, VCS, Nix maintenance, and AI assistants.
{ pkgs, ... }:
{
  imports = [
    ../programs/claude-code.nix
    ../programs/codex.nix
    ../programs/direnv.nix
    ../programs/gh.nix
    ../programs/git.nix
    ../programs/herdr.nix
    ../programs/just.nix
    ../programs/lazygit.nix
    ../programs/mcp.nix
    ../programs/mise.nix
    ../programs/nh.nix
    ../programs/vscode
    ../programs/worktrunk.nix
  ];

  home.packages = with pkgs; [
    httpie # HTTP client
    nixd # Nix language server
    nixfmt # Nix formatter
    opentofu # Infrastructure as Code tool
    shellcheck # Shell script linter
  ];
}
