# Mole cleans caches (`mo clean`) and stale project build artifacts
# (`mo purge`). Artifacts live in project and worktree checkouts, so purge scans
# only those; Downloads is never cleaned.
{ lib, pkgs, ... }:
{
  home.packages = [ pkgs.mole-cleaner ];

  # Replaces Mole's discovered defaults, so Downloads and cloud folders stay
  # out of the scan.
  xdg.configFile."mole/purge_paths".text = ''
    ~/projects
    ~/worktrees
  '';

  # Applies to both `mo clean` and `mo purge`. It replaces Mole's optional
  # defaults, none of which protect a path in use here.
  xdg.configFile."mole/whitelist".text = ''
    ~/Downloads
  '';

  launchd.agents.mole-purge = {
    enable = true;
    config = {
      # Removes only artifacts untouched for seven days.
      ProgramArguments = [
        (lib.getExe pkgs.mole-cleaner)
        "purge"
        "--yes"
      ];
      # launchd runs a missed interval after the Mac wakes.
      StartCalendarInterval = [
        {
          Weekday = 0;
          Hour = 12;
          Minute = 0;
        }
      ];
    };
  };
}
