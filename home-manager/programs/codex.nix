{
  programs.codex = {
    enable = true;
    # Preserve settings written by Codex and its plugins.
    mutableSettings = true;
    enableMcpIntegration = true;
    settings = {
      # Nix owns Codex updates.
      check_for_update_on_startup = false;
      # Keep login tokens in the OS keyring, falling back to auth.json where
      # none is available, such as a locked GNOME keyring over SSH.
      cli_auth_credentials_store = "auto";
      # Read repositories that only ship Claude Code instructions.
      project_doc_fallback_filenames = [ "CLAUDE.md" ];
      features.workspace_dependencies = false;
      plugins = {
        # Account defaults stay installed. Apply local enablement overrides.
        _default.enabled = true;
        "openai-templates@openai-curated-remote".enabled = false;
        "work-pets@openai-curated-remote".enabled = false;
      };
    };
  };
}
