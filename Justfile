set shell := ["bash", "-uc"]

import "hosts/legendre/podman.just"

default:
    @just --justfile "{{ justfile() }}" --working-directory "{{ justfile_directory() }}" --list

nix-eval:
    nix flake check --all-systems --no-build

nix-check:
    nix flake check

nix-shellcheck: (_nix-check-one "shellcheck")

nix-actionlint: (_nix-check-one "actionlint")

# Check Justfile formatting
check-justfile: (_nix-check-one "just")

_nix-check-one name:
    nix build --no-link .#checks.$(nix eval --raw --impure --expr builtins.currentSystem).{{ name }}

nix-fmt:
    nix fmt

nix-update:
    nix flake update

# Filesystem usage and VM/app sizes; avoids walking the Nix store
[macos]
storage-report:
    #!/usr/bin/env bash
    set -euo pipefail
    dir_size() {
      if [[ -d "$2" ]]; then
        du -sk "$2"
      else
        echo 0
      fi | awk -v label="$1" '{ printf "%-20s %6.1f GiB\n", label, $1 / 1048576 }'
    }
    df -k /nix | awk 'NR == 2 { printf "%-20s %6.1f GiB\n", "Nix volume", $3 / 1048576 }'
    dir_size "Podman VMs" "$HOME/.local/share/containers/podman/machine"
    dir_size "Colima VMs" "$HOME/.colima"
    dir_size "VS Code" "$HOME/Library/Application Support/Code"
    dir_size "Caches (readable)" "$HOME/Library/Caches" 2>/dev/null || true

# Slow file-by-file measurement of the Nix store
storage-report-nix:
    du -sh /nix/store

# List all Nix GC roots
storage-roots:
    nix-store --gc --print-roots

# Show GC roots retaining a particular store path
storage-why path:
    nix-store --query --roots {{ quote(path) }}

# Routine cleanup: caches, old Nix generations and stale build artifacts
[macos]
clean: clean-vscode clean-nix clean-homebrew clean-mole clean-projects

# Run the Linux Nix cleanup
[linux]
clean: clean-nix

# Routine cleanup, then permanently delete all container data, VMs and project caches
[macos]
clean-all: clean clean-podman clean-colima clean-project-caches

# Routine cleanup, then permanently delete all container data and project caches
[linux]
clean-all: clean clean-podman clean-project-caches

# Prune user and system profiles, collect garbage once, then optimise
clean-nix:
    #!/usr/bin/env bash
    set -euo pipefail
    profiles="${XDG_STATE_HOME:-$HOME/.local/state}/nix/profiles"
    if [[ -d "$profiles" ]]; then
      # Nix profiles point to a sibling generation link, e.g. home-manager-93-link.
      find -H "$profiles" -type l ! -lname '*/*' -lname '*-[0-9]*-link' -print0 \
        | xargs -0 -r -n 1 nix-env --delete-generations 1d --profile
    fi
    sudo -H "$(command -v nix-collect-garbage)" --delete-older-than 1d
    sudo -H "$(command -v nix-store)" --optimise --log-format bar

# Delete every macOS Podman VM, its disk and its matching Docker context
[macos]
clean-podman: podman-delete

# Delete all rootless and rootful Podman containers, images, networks and volumes
[linux]
clean-podman:
    podman system reset --force
    podman-rootful system reset --force

# Delete every Colima VM, its container data disk and its Docker context
[macos]
clean-colima:
    #!/usr/bin/env bash
    set -euo pipefail
    colima list --json | jq -r '.name' | while IFS= read -r profile; do
      colima delete --force --data "$profile"
    done

# Clear system and app caches with Mole; its whitelist protects ~/Downloads
[macos]
clean-mole:
    mo clean

# Review and purge stale build artifacts in ~/projects and ~/worktrees with Mole
[macos]
clean-projects:
    mo purge

# Delete every project-local .local/cache, whatever its age
clean-project-caches:
    #!/usr/bin/env bash
    set -euo pipefail
    # Mole only matches fixed directory names, so it cannot target this path.
    for root in ~/projects ~/worktrees; do
      [[ -d "$root" ]] || continue
      find "$root" -type d -path '*/.local/cache' -prune -exec rm -rf -- {} +
    done

# Clear only VS Code caches, including webview resource and updater caches
[macos]
clean-vscode:
    #!/usr/bin/env bash
    set -eu
    status=0
    pgrep -f '[V]isual Studio Code.app/Contents/|[C]ode Helper|[c]om.microsoft.VSCode.ShipIt' >/dev/null || status=$?
    [[ "$status" == 1 ]] || { echo 'Quit VS Code and its updater before clearing caches.' >&2; exit 1; }
    code="$HOME/Library/Application Support/Code"
    rm -rf -- "$code/Cache" "$code/Code Cache" "$code/GPUCache" "$code/CachedData" \
        "$code"/WebStorage/*/CacheStorage "$HOME/Library/Caches/com.microsoft.VSCode.ShipIt"

# Clear Homebrew caches
[macos]
clean-homebrew:
    /opt/homebrew/bin/brew cleanup --prune=all

switch-legendre:
    sudo -H env NIX_CONFIG="$(cat nix.conf)" nix run .#darwin-rebuild -- switch --flake .#legendre

switch-ubuntu-dev:
    nix run .#home-manager -- switch --flake .#ubuntu-dev

switch-ubuntu-system:
    nix run .#system-manager -- switch --flake .#ubuntu-dev --sudo

switch-ubuntu: switch-ubuntu-system switch-ubuntu-dev
