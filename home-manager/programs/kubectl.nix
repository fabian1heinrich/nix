# kubectl preferences (kuberc), cache and credential plugin, kept under XDG
# paths so that ~/.kube holds nothing managed here and can be deleted.
{ config, pkgs, ... }:
let
  kuberc = "kube/kuberc";
in
{
  # Provides kubectl-oidc_login, the only allowed credential plugin below.
  home.packages = [ pkgs.kubelogin-oidc ];

  home.sessionVariables = {
    KUBERC = "${config.xdg.configHome}/${kuberc}";
    KUBECACHEDIR = "${config.xdg.cacheHome}/kube";
  };

  # JSON is valid YAML and avoids the %YAML header that kubectl's
  # multi-document kuberc parser rejects.
  xdg.configFile.${kuberc}.text = builtins.toJSON {
    apiVersion = "kubectl.config.k8s.io/v1beta1";
    kind = "Preference";
    defaults = [
      {
        # Let the API server merge and track field ownership.
        command = "apply";
        options = [
          {
            name = "server-side";
            default = "true";
          }
        ];
      }
      {
        # Preview exactly what a server-side apply would change.
        command = "diff";
        options = [
          {
            name = "server-side";
            default = "true";
          }
        ];
      }
    ];
    # No interactive delete default: kubecolor only stops buffering for an
    # explicit -i, so the prompt stays hidden, and without a TTY kubectl
    # cancels the delete but exits 0. Pass -i by hand instead.
    # Only kubelogin may run as an exec credential plugin. Kubeconfigs must
    # call kubectl-oidc_login directly: allowing `kubectl oidc-login` would
    # allow kubectl, and with it every kubectl plugin.
    credentialPluginPolicy = "Allowlist";
    credentialPluginAllowlist = [ { command = "kubectl-oidc_login"; } ];
  };
}
