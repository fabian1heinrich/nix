{
  config,
  lib,
  pkgs,
  ...
}:
let
  colorConfig = "kube/color.yaml";
in
{
  programs.kubecolor = {
    enable = true;
    enableAlias = true;
    enableZshIntegration = true;
  };

  # Upstream writes settings to ~/.kube/color.yaml; keep it under XDG instead.
  home.sessionVariables.KUBECOLOR_CONFIG = "${config.xdg.configHome}/${colorConfig}";

  xdg.configFile.${colorConfig}.source = (pkgs.formats.yaml { }).generate "kubecolor-settings" {
    kubectl = lib.getExe pkgs.kubectl;
    preset = "dark";
  };
}
