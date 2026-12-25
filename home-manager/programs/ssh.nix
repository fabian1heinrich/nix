# Nix owns ~/.ssh/config completely; hosts add their entries under
# programs.ssh.settings. No implicit defaults: only what is declared is written.
{
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
  };
}
