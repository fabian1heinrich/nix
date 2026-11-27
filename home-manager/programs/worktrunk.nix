{
  config,
  lib,
  pkgs,
  ...
}:
{
  home.packages = [ pkgs.worktrunk ];

  programs.zsh.initContent = ''
    if command -v wt >/dev/null 2>&1; then eval "$(command wt config shell init zsh)"; fi

    # Keep Worktrunk's worktree-first, newest-commit order in the Tab menu.
    zstyle ':completion:*:wt:*' sort false
    zstyle ':fzf-tab:complete:wt:*' fzf-flags --no-sort
  '';

  xdg.configFile."worktrunk/config.toml".text = ''
    worktree-path = "~/worktrees/{{ owner }}/{{ repo }}/{{ branch | sanitize }}"

    [aliases]
    # Worktrunk treats bare "cat" as unset and falls back to less.
    commit-preview = "GIT_PAGER='cat -' wt step commit --dry-run {{ args }}"
    m = "git diff --cached --exit-code --stat -- && wt merge --commit --stage=none -- {{ args }}"

    [commit]
    stage = "all"

    [commit.generation]
    command = "${lib.getExe config.programs.codex.package} exec --ephemeral --sandbox=read-only -m gpt-5.6-luna -c model_reasoning_effort=low -"

    [merge]
    ff = false
    squash = true
    commit = true
    rebase = false
    remove = false

    [remove]
    delete-branch = false

    [list]
    full = true
    branches = true
    remotes = true
    json-schema = 2

    [switch]
    cd = true
  '';
}
