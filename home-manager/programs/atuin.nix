{ config, ... }:
{
  programs.atuin = {
    enable = true;
    enableZshIntegration = true;
    settings.logs.dir = "${config.xdg.stateHome}/atuin/logs";
  };

  # Let Atuin own Ctrl-R while keeping fzf's file and directory widgets.
  programs.fzf.historyWidget.command = "";
}
