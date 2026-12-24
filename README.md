# Nix Configuration

Personal Nix, nix-darwin, and Home Manager configuration for macOS (`legendre`)
and Linux (`ubuntu-dev`).

## Getting started

Requirements are Nix, Git, and administrator access. macOS also needs the
Xcode Command Line Tools. The configured hosts are Apple Silicon
macOS (`fabian`) and x86_64 Ubuntu (`ubuntu-dev`); adjust `hostSpecs` in
`flake.nix` and the host modules before applying this to another machine.

From the repository root, load the settings from `nix.conf` and open a shell
with `just`, then apply the configuration for your operating system below.
This works before direnv or `just` is installed:

```bash
export NIX_CONFIG="$(cat nix.conf)"
nix shell .#just
```

### macOS

When migrating an existing installation, remove an empty
`/opt/homebrew/Library/Taps` directory once with
`rmdir /opt/homebrew/Library/Taps` before switching. This lets nix-homebrew
replace it with a Nix-managed symlink. If it contains taps, declare and preserve
those before moving the directory aside.

```bash
just switch-legendre
```

Activation installs Homebrew or migrates an existing installation while
preserving installed packages.

Each `just switch-legendre` checks configured Homebrew formulae and casks
against the catalogs in `flake.lock` and upgrades outdated entries, including
self-updating casks. Apps with built-in updaters can still advance between
switches. Mac App Store apps listed in `homebrew.masApps` use the latest
available store versions and require being signed in to the App Store.
Activation also uninstalls undeclared Homebrew packages through Bundle cleanup,
which finishes by running `brew cleanup` to remove old versions and cached
downloads using Homebrew's default cleanup policy.
Manual cache cleanup is also available through `just clean-homebrew`. App Store
apps outside `homebrew.masApps` are not upgraded by activation.

Daily maintenance runs through launchd in the `Europe/Berlin` timezone:

| Time | Task |
| --- | --- |
| 03:15 | System profile cleanup and Nix garbage collection with `--delete-older-than 1d` |
| 03:45 | `brew cleanup --prune=all` as `fabian`, pruning cached downloads regardless of age |
| 04:15 | Nix store optimisation to deduplicate identical files |

These jobs run independently of `just switch-legendre`. If the Mac is asleep
at the scheduled time, launchd runs the missed jobs when it wakes.
Run `just clean-nix` to include profiles in your home directory.
Homebrew keeps installed apps and required packages while removing old versions
and downloads.

To refresh the locked Nix inputs and Homebrew catalogs and apply the new versions,
run:

```bash
just nix-update
just switch-legendre
```

Add any additional taps declaratively in `hosts/legendre/homebrew.nix`;
imperative `brew tap` is disabled.

### Ubuntu

The `ubuntu-dev` user needs `sudo` access. Mount the data volume at `/media/data`
before applying the system configuration; Podman storage requires it.

```bash
just switch-ubuntu
```

Apply both system and user changes later with `just switch-ubuntu`, or use
`just switch-ubuntu-system` and `just switch-ubuntu-dev` separately.
The user and system Nix cleanup timers run daily at midnight and 03:15
respectively, using the same 24-hour cutoff as macOS.

## Development

The applied configuration installs direnv and its shell integration. Open a
new terminal, enter the repository, review `.envrc`, and run `direnv allow`.
It loads `nix.conf` and reloads when the settings change.

The applied configuration also installs `just` and the development tools. Run
`just` to list tasks.

Linux installer builds use the project-owned foreground VM in `byo-nixos`.
Run `just builder` from that repository when building on Apple Silicon.

Manage marketplace plugins with `codex plugin add` and `codex plugin remove`.
Home Manager configures local plugin settings in `home-manager/programs/codex.nix`
and provides the Worktrunk marketplace.

Workspace tools are disabled for the coding setup. To use the bundled
document tools again, set `programs.codex.settings.features.workspace_dependencies`
to `true`, apply Home Manager, and reopen the client. If the bundle is
missing, use **Reinstall tools** under **Workspace tools**.

## Storage maintenance

Nix has daily cleanup jobs, and on macOS Mole purges stale project build
artifacts weekly. Everything else runs only when invoked.

`just clean` is the routine cleanup and is safe to run at any time. On macOS it
runs `clean-vscode`, `clean-nix`, `clean-homebrew`, `clean-mole` and
`clean-projects`; quit VS Code and its updater first. On Linux it runs
`clean-nix`.

`just clean-all` runs `clean`, then permanently deletes all container data and
every project-local `.local/cache` without prompting. On macOS that includes
every Podman and Colima VM.

```bash
just storage-report                        # Five labeled sizes in GiB
just storage-report-nix                    # Optional slow scan of /nix/store
just storage-roots                         # List Nix GC roots
just storage-why /nix/store/…               # Explain why a store path is retained
just clean-nix                             # One-day profile cleanup, store GC and optimisation
just clean-mole                            # macOS: Mole's cache cleanup (`mo clean`)
just clean-projects                        # macOS: review and purge stale build artifacts (`mo purge`)
just clean-podman                          # Permanently delete all Podman data (and VMs on macOS)
just clean-colima                          # macOS: permanently delete all Colima VMs and their data
just clean-project-caches                  # Delete every project-local .local/cache
just clean-vscode                          # macOS: quit VS Code and its updater first
just clean-homebrew                        # macOS: Homebrew's native cleanup
```

`clean-nix` prunes profiles in the user's Nix state directory with
`nix-env --delete-generations 1d`. It then runs
`nix-collect-garbage --delete-older-than 1d` as root to prune system profiles
and collect garbage once, followed by full-store optimisation. Nix keeps the current
generation, generations from the past 24 hours, and the most recent generation
before the cutoff. A live `result` link or direnv GC root keeps its dependencies
regardless of age. GC can reclaim any unreachable store object immediately.
Nix's download and lookup cache settings control when it checks for fresh data.
Files in the user cache can remain on disk beyond 24 hours.

On macOS, `clean-podman` runs `podman-delete`. It forcibly removes every
running or stopped Podman VM and its disk, including containers, images, pods,
and volumes in both rootful and rootless storage, plus cached machine images.
It also removes each VM's matching Docker context. There is no age filter or
confirmation prompt. `just podman-create` creates a fresh VM when needed.
On Linux, it runs `podman system reset --force` for rootless storage and
`podman-rootful system reset --force` for rootful storage.

`clean-colima` deletes every Colima profile with `colima delete --force --data`,
including its VM, container data disk and Docker context.

`home-manager/programs/mole.nix` installs Mole on macOS and sets its scope.
`clean-projects` purges rebuildable artifacts such as `node_modules`, `dist`,
`target` and `.venv` in `~/projects` and `~/worktrees`. It preselects only
artifacts older than seven days and lets you review the list first. A weekly
launchd agent (Sunday 12:00) runs `mo purge --yes`, which removes only those
older artifacts. Mole's whitelist protects `~/Downloads` from both `mo clean`
and `mo purge`.

`clean-project-caches` deletes every `.local/cache` directory below
`~/projects` and `~/worktrees`, regardless of age; Mole only matches fixed
directory names and cannot target that path.

`clean-vscode` removes only `Cache`, `Code Cache`, `GPUCache`, `CachedData`,
`WebStorage/*/CacheStorage`, and the `com.microsoft.VSCode.ShipIt` updater cache.
It refuses to run while VS Code or its updater is running. Settings, extensions,
workspace/global state, local history, other web storage, and unsaved backups
are preserved.

`clean-homebrew` uses `brew cleanup --prune=all`. Other Library caches are left alone.
Commands fail normally on missing tools or inaccessible paths.
`storage-report` uses `df` for the Nix filesystem rather than walking every store
file. This reports filesystem usage, not the exact size of `/nix/store`.
It prints one labeled size per area in GiB, without command traces or VM details.
Missing directories count as zero.
The cache total covers readable files only; protected-cache errors are suppressed.
Use `storage-report-nix` for an exact directory scan; its first result can take
a minute or longer on a large store.
Just's `[macos]` attribute limits the Mac-specific recipes to macOS;
`clean-nix`, `storage-report-nix`, `storage-roots`, and `storage-why`
also work on Linux.

## Checks

```bash
just nix-fmt        # Format Nix files
just nix-eval       # Evaluate every host on every platform without building
just nix-check      # Evaluate every host and run the lint checks
just nix-shellcheck # Check .envrc
just nix-actionlint # Check GitHub Actions workflows
just check-justfile # Check Justfile formatting
```

CI uses one Linux job to evaluate every host configuration, check formatting,
and lint shell scripts, workflows, the Justfile, and every host's zshrc.
Host closures are only built when applying a configuration.

Stage new files with `git add` before running Nix so the flake can see them.
Update dependencies only when intended with `just nix-update`.

## Reusable Home Manager modules

`homeModules` exports every top-level `.nix` file in `home-manager/programs/`
(except its index) and each program directory containing `default.nix`, including
`vscode/`. For example, another flake can select
`imports = with nixRepo.homeModules; [ core zsh fzf git helix tmux ];`.
Exports make modules available; only imported modules apply their settings.
Program filenames determine export names, so keep them stable and put helpers
inside program directories. Non-Nix assets are ignored by discovery.

Modules expect this flake's package set. `legacyPackages.<system>` is nixpkgs
with `overlays.default` and the unfree allowlist applied; consumers can pass it
as `pkgs` (or `nixpkgs.pkgs`) instead of copying either.

`core` supplies shared home settings and uses the caller's `userConfig`.
`gnome-settings` supplies desktop preferences without the complete GNOME profile.
The existing `gnome` and `workstation` exports remain complete profiles.
Importing these modules does not apply the source overlay; add it only when
selected packages need it. Program modules own their helper packages and shell
integrations: FZF supplies its previews/completions and fzf-tab, Helix selects
the command-line editor, Git supplies its Oh My Zsh plugin, and Worktrunk sets
up its shell integration. Worktrees of the owner's repositories need no
approval prompts: direnv and mise trust their configs by path, and a Worktrunk
user hook copies `.worktreeinclude` files into each new one. Broot uses Home
Manager's native shell integration.

## Containers

The `.envrc` also configures project-local Docker/Podman connections.

On Legendre, Homebrew supplies Podman and Home Manager installs the global
Podman justfile. From any directory, run:

```bash
just -g podman-create         # Create or start the rootless VM (default)
just -g podman-create rootful # Create or start the rootful VM and stop the other VM
```

Type `just -g podman-` and press Tab in zsh to see the available recipes.
Inside this repository, the same recipes also work without `-g`.

Direnv follows the running VM. Keep Docker's global context at `default` with
`env -u DOCKER_CONTEXT docker context use default`.
`just -g podman-delete` deletes **all** Podman VMs, their containers, images,
volumes, cached machine images, and matching Docker contexts.

Ubuntu uses native Podman with a rootless user socket; `.envrc` sets
`DOCKER_HOST` for Docker-compatible tools. Use `podman-rootful` or
`podman-rootful compose` for rootful workloads.

## Layout

- `flake.nix`: host inventory and outputs
- `checks.nix`: flake checks
- `hosts/<name>/`: host-specific user and system modules
- `home-manager/profiles/`: complete user environments
- `home-manager/stacks/`: reusable capabilities composed by profiles
- `home-manager/programs/`: individual program configuration
- `Justfile`: build, check, switch, and maintenance commands

To add a host, add its modules under `hosts/<name>/` and a `hostSpecs` entry
in `flake.nix` selecting those modules and a Home Manager profile.
