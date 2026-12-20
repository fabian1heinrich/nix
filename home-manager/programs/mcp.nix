# MCP servers shared by every agent that enables MCP integration.
{ lib, pkgs, ... }:
{
  programs.mcp = {
    enable = true;
    # NixOS, Home Manager, and nix-darwin options and packages.
    servers.nixos.command = lib.getExe pkgs.mcp-nixos;
  };
}
