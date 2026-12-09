{ ... }:
{
  imports = [
    ../../home-manager/profiles/workstation.nix
    ../../home-manager/programs/snapzy.nix
  ];

  xdg.configFile."just/justfile".source = ./podman.just;
}
