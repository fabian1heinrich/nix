{
  config,
  lib,
  pkgs,
  userConfig,
  ...
}:
{
  programs.zsh.oh-my-zsh.plugins = lib.mkIf config.programs.git.enable [ "git" ];

  programs.git = {
    enable = true;
    ignores = [
      "**/.claude/settings.local.json"
      # direnv state, including project-local kubeconfigs.
      ".direnv/"
    ];
    settings = {
      user = {
        email = userConfig.email;
        name = userConfig.name;
      };
      init = {
        defaultBranch = "main";
      };
      credential = {
        # Use secure credential storage:
        # - macOS: osxkeychain (stores in Keychain)
        # - Linux: libsecret (stores in GNOME Keyring or similar)
        helper =
          if pkgs.stdenv.hostPlatform.isDarwin then
            "osxkeychain"
          else
            "${pkgs.gitFull}/bin/git-credential-libsecret";
      };
      # Useful defaults
      pull.rebase = false;
      pull.ff = "only";
      merge.ff = false;
      push.autoSetupRemote = true;
      core.autocrlf = "input";
    };
  };
}
