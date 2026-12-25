{ pkgs, ... }:
let
  # Wired Weasel home server, reached over Tailscale on the cable, on Wi-Fi and
  # away alike.
  node = "wired-weasel-node";
in
{
  imports = [
    ../../home-manager/profiles/workstation.nix
    ../../home-manager/programs/mole.nix
    ../../home-manager/programs/snapzy.nix
    ../../home-manager/programs/ssh.nix
  ];

  xdg.configFile."just/justfile".source = ./podman.just;

  # The signed Homebrew cask installs the Herdr desktop app; see homebrew.nix.
  programs.herdr.desktop.package = null;

  # Used by VS Code Remote-SSH and herdr; herdr saves the machine itself with
  # `herdr machine add` (see the wired-weasel README). The key's passphrase
  # comes from the macOS Keychain.
  programs.ssh.settings.${node} = {
    # The short MagicDNS name keeps the tailnet's ID and addresses out of this
    # public repository.
    HostName = "wired-weasel";
    # Only this host key is accepted, under the alias however the name
    # resolves: if anything else answers, for example with Tailscale off, ssh
    # refuses. The host keeps its keys on the data disk across reinstalls.
    HostKeyAlias = node;
    UserKnownHostsFile = toString (
      pkgs.writeText "${node}-known-hosts" ''
        ${node} ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII7hPXZl3OQOvR0FbWcfr4sehgQ6Ecr5HmI4HqRLKBA6
      ''
    );
    StrictHostKeyChecking = "yes";
    User = "fabian";
    IdentityFile = "~/.ssh/id_ed25519";
    IdentitiesOnly = true;
    AddKeysToAgent = true;
    UseKeychain = true;
    ServerAliveInterval = 30;
  };
}
