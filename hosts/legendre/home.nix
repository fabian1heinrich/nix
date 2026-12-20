{ ... }:
{
  imports = [
    ../../home-manager/profiles/workstation.nix
    ../../home-manager/programs/mole.nix
    ../../home-manager/programs/snapzy.nix
  ];

  xdg.configFile."just/justfile".source = ./podman.just;

  # The signed Homebrew cask installs the Herdr desktop app; see homebrew.nix.
  programs.herdr.desktop.package = null;
}
