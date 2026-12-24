{
  config,
  lib,
  pkgs,
  ...
}:
let
  worktreeRoot = "${config.home.homeDirectory}/worktrees";
  # worktree-path places each worktree under its repository owner.
  ownWorktrees = "${worktreeRoot}/fabian1heinrich";
  direnv = lib.getExe config.programs.direnv.package;

  worktreeContext = ''
    ## Worktree Workflow

    Keep each coding task in its own Worktrunk worktree, so the default-branch
    checkout stays clean and parallel agents do not collide.

    - Sessions normally start inside their task worktree. Stay in it, reuse it
      for follow-up requests on the same task, and treat it as the only
      worktree the session owns; do not edit sibling worktrees unless the user
      explicitly asks.
    - Keep changes out of the default-branch checkout unless the user explicitly
      requests working there. If a session starts in the default-branch
      checkout, create a task worktree with `wt switch --create <branch>`
      before the first edit, choosing a descriptive branch name, without
      waiting to be asked.
    - `wt` cannot change the working directory across tool calls; after
      creating a worktree from the default-branch checkout, set the working
      directory explicitly to the new worktree path.
    - Use `wt` rather than built-in agent worktree features, so worktrees land
      in the configured location and run the repository's Worktrunk hooks.
    - Worktree setup for the user's repositories needs no approval: direnv and
      mise trust their worktrees, and a Worktrunk user hook copies
      `.worktreeinclude` files. If `wt` asks for approval, the project declares
      its own commands: do not pass `--yes` or add approvals; stop and show the
      user the commands.
    - If `wt` is unavailable in the agent shell, use
      `nix shell nixpkgs#worktrunk -c wt ...`.
    - Finish with `wt merge` or a PR flow when the change is ready. Before
      cleanup, make sure useful work is committed, merged, or otherwise
      intentionally preserved.
  '';
in
{
  home.packages = [ pkgs.worktrunk ];
  programs.codex.marketplaces.worktrunk = pkgs.worktrunk.src;
  # Routes Claude Code's built-in worktrees through wt and marks sessions in
  # `wt list`; loaded as a personal plugin matching the installed wt.
  programs.claude-code.plugins.worktrunk = "${pkgs.worktrunk.src}/plugins/worktrunk";

  # Global agent guidance, loaded into every Claude Code and Codex session.
  programs.claude-code.context = worktreeContext;
  programs.codex.context = worktreeContext;

  # Trust the .envrc and mise configs in worktrees of the owner's repositories,
  # including later changes to them; other owners' worktrees keep the prompts.
  programs.direnv.config.whitelist.prefix = [ ownWorktrees ];
  programs.mise.globalConfig.settings.trusted_config_paths = [ ownWorktrees ];

  programs.zsh.initContent = ''
    if command -v wt >/dev/null 2>&1; then eval "$(command wt config shell init zsh)"; fi

    # Keep Worktrunk's worktree-first, newest-commit order in the Tab menu.
    zstyle ':completion:*:wt:*' sort false
    zstyle ':fzf-tab:complete:wt:*' fzf-flags --no-sort
  '';

  xdg.configFile."worktrunk/config.toml".text = ''
    worktree-path = "${worktreeRoot}/{{ owner }}/{{ repo }}/{{ branch | sanitize }}"

    [aliases]
    # Worktrunk treats bare "cat" as unset and falls back to less.
    commit-preview = "GIT_PAGER='cat -' wt step commit --dry-run {{ args }}"
    # Start an agent in a new task worktree: `wt claude <branch>`. direnv exec
    # loads the worktree's .envrc, which -x would otherwise skip.
    claude = "wt switch --create {{ args }} -x ${direnv} -- exec . ${lib.getExe config.programs.claude-code.package}"
    codex = "wt switch --create {{ args }} -x ${direnv} -- exec . ${lib.getExe config.programs.codex.package}"

    [commit]
    # Commit only staged changes; pass --stage=all to include everything.
    stage = "none"

    [commit.generation]
    command = "${lib.getExe config.programs.codex.package} exec --ephemeral --sandbox=read-only -m gpt-5.6-luna -c model_reasoning_effort=low -"

    [merge]
    ff = false
    squash = true
    commit = true
    rebase = true
    remove = false

    [list]
    full = true
    branches = true
    remotes = true
    json-schema = 2

    [switch]
    cd = true

    [post-switch]
    # Keep VS Code's opened folder aligned with switches from its terminal.
    vscode = 'if [ "$TERM_PROGRAM" = vscode ]; then code --reuse-window {{ worktree_path }}; fi'

    # Copy .worktreeinclude files into new worktrees of the owner's
    # repositories. User hooks need no approval.
    [projects."github.com/fabian1heinrich/*".pre-start]
    env = "[ ! -e .worktreeinclude ] || wt step copy-ignored"
  '';
}
