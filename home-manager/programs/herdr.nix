{
  config,
  lib,
  pkgs,
  ...
}:
let
  herdr = lib.getExe config.programs.herdr.package;
  wt = lib.getExe pkgs.worktrunk;

  # Worktrunk creates and removes checkouts, so its worktree-path and hooks
  # apply; Herdr opens them as workspaces grouped under the repository.
  openInHerdr = "-x ${herdr} -- worktree open --cwd '{{ primary_worktree_path }}' --path '{{ worktree_path }}' --label '{{ branch }}' --focus";

  # Keep the output readable, then close the focused worktree's workspace
  # once COMMAND has removed its checkout.
  closeWorktreeAfter = command: ''
    ${command}; rc=$?
    printf '\nPress Enter to close. '; read -r _
    [ "$rc" -ne 0 ] || ${herdr} workspace close "$HERDR_ACTIVE_WORKSPACE_ID"
  '';

  # Lets agents in Herdr panes inspect and drive other panes and agents.
  herdrSkill = "${config.programs.herdr.package}/share/skills/herdr/herdr";

  hookPath = lib.makeBinPath [
    pkgs.python3
    pkgs.coreutils
  ];

  # Use Herdr's packaged integrations with explicit runtime dependencies.
  sessionHook = agent: {
    type = "command";
    command = ''PATH=${hookPath}:"$PATH" ${pkgs.runtimeShell} ${config.programs.herdr.package}/share/herdr/integrations/${agent}/herdr-agent-state.sh session'';
    timeout = 10;
  };

  # Show model, effort, context, session line changes, and the remaining
  # subscription rate-limit windows that Claude Code reports.
  claudeStatusLine = pkgs.writeShellApplication {
    name = "claude-statusline";
    runtimeInputs = [ pkgs.jq ];
    text = ''
      jq -r '[
        (.model.display_name + (if .effort.level then " (\(.effort.level))" else "" end)),
        "ctx \(.context_window.used_percentage // 0 | floor)%",
        ((.cost.total_lines_added // 0) as $added
          | (.cost.total_lines_removed // 0) as $removed
          | if $added + $removed > 0 then "+\($added) -\($removed)" else empty end),
        (.rate_limits.five_hour.used_percentage // empty | "5h \(100 - . | floor)% left"),
        (.rate_limits.seven_day.used_percentage // empty | "7d \(100 - . | floor)% left")
      ] | join(" · ")'
    '';
  };
in
{
  xdg.configFile."herdr/config.toml".onChange = lib.mkForce ''
    if ${herdr} status server --json | ${lib.getExe pkgs.jq} -e '.running' > /dev/null; then
      ${herdr} server reload-config > /dev/null || true
    fi
  '';

  programs.herdr = {
    enable = true;
    # Keep Herdr settings declarative, including removal of obsolete values.
    mutableSettings = false;
    settings = {
      onboarding = false;
      # Nix owns binary updates; keep agent-detection manifest updates enabled.
      update.version_check = false;
      theme.name = "terminal";
      terminal.default_shell = lib.getExe pkgs.zsh;
      # New panes, tabs, and workspaces inherit the source pane or workspace's directory.
      terminal.new_cwd = "follow";
      keys = {
        next_agent = "prefix+alt+j";
        previous_agent = "prefix+alt+k";
        focus_agent = "prefix+alt+1..9";
        last_pane = "prefix+backtick";
        # Worktrunk creates and removes checkouts; Herdr's picker opens existing ones.
        new_worktree = "";
        open_worktree = "prefix+shift+o";
        command = [
          {
            key = "prefix+shift+g";
            type = "popup";
            command = ''printf 'New worktree branch: '; read -r branch && ${wt} switch --create "$branch" --no-cd ${openInHerdr} || { printf 'Press Enter to close. '; read -r _; }'';
            description = "Worktrunk: create worktree";
          }
          # Merges, removes the worktree and branch, and closes its workspace.
          {
            key = "prefix+shift+m";
            type = "popup";
            command = closeWorktreeAfter "${wt} merge && ${wt} remove --foreground";
            description = "Worktrunk: merge and remove worktree";
          }
          {
            key = "prefix+alt+d";
            type = "popup";
            command = closeWorktreeAfter "${wt} remove --foreground";
            description = "Worktrunk: remove worktree";
          }
          # Agents share one layout: alt+<letter> starts, alt+shift+<letter> resumes.
          {
            key = "prefix+alt+c";
            type = "pane";
            command = lib.getExe config.programs.claude-code.package;
            description = "Start Claude";
          }
          {
            key = "prefix+alt+shift+c";
            type = "pane";
            command = "${lib.getExe config.programs.claude-code.package} --resume";
            description = "Resume Claude";
          }
          {
            key = "prefix+alt+x";
            type = "pane";
            command = lib.getExe config.programs.codex.package;
            description = "Start Codex";
          }
          {
            key = "prefix+alt+shift+x";
            type = "pane";
            command = "${lib.getExe config.programs.codex.package} resume --all";
            description = "Resume Codex";
          }
          {
            key = "prefix+t";
            type = "popup";
            command = "exec ${lib.getExe pkgs.zsh}";
            description = "Open scratch shell";
            width = "90%";
            height = "90%";
          }
          {
            key = "prefix+alt+g";
            type = "popup";
            command = lib.getExe config.programs.lazygit.package;
            description = "Open lazygit";
            width = "90%";
            height = "90%";
          }
        ];
      };
      ui = {
        sidebar_width = 32;
        pane_gaps = false;
        pane_outer_borders = false;
        pane_scrollbars = false;
        agent_panel_sort = "spaces";
        status_indicators = "symbols";
        prompt_new_tab_name = false;
        show_agent_labels_on_pane_borders = true;
        hide_tab_bar_when_single_tab = true;
        sidebar.agents.rows = [
          [
            "state_icon"
            "workspace"
            "tab"
          ]
          [
            "agent"
            "terminal_title_stripped"
          ]
        ];
        toast = {
          delivery = "terminal";
          delay_seconds = 2;
        };
        sound.enabled = false;
      };
      session.resume_agents_on_restore = true;
      experimental.pane_history = true;
    };
  };

  # The desktop app is a client of herdr-core: the module enables the core and
  # pins the app's `core` setting to it.
  programs.herdr.desktop = {
    enable = true;
    # The app saves its own settings, such as zoom and layout choices.
    mutableSettings = true;
  };
  # Desktop-app terminals use the same shell as the TUI.
  programs.herdr.core.settings.shell = [ (lib.getExe pkgs.zsh) ];

  programs.codex = {
    settings.features.hooks = true;
    # Show the remaining context and rate-limit windows in the footer.
    settings.tui.status_line = [
      "model-with-reasoning"
      "context-remaining"
      "five-hour-limit"
      "weekly-limit"
    ];
    hooks.SessionStart = [ { hooks = [ (sessionHook "codex") ]; } ];
    skills.herdr = herdrSkill;
  };

  programs.claude-code = {
    settings.statusLine = {
      type = "command";
      command = lib.getExe claudeStatusLine;
    };
    settings.hooks.SessionStart = [
      {
        matcher = "^(startup|resume|clear|compact|fork)$";
        hooks = [ (sessionHook "claude") ];
      }
    ];
    skills.herdr = herdrSkill;
  };
}
