{ lib, pkgs, ... }:
{
  programs.lazygit = {
    enable = true;
    settings.customCommands = [
      {
        # Commit staged changes via `wt step commit` (message from Worktrunk's [commit.generation]).
        key = "<c-g>";
        context = "files";
        command = "${lib.getExe pkgs.worktrunk} step commit";
        output = "terminal";
        description = "Commit staged changes with a generated message";
      }
    ];
  };
}
