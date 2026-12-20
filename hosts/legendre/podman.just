set default-list

podman := "env -u CONTAINER_CONNECTION -u CONTAINER_HOST podman"
docker := "env -u DOCKER_CONTEXT -u DOCKER_HOST docker"
machine_format := "{{.Rootful}} {{.ConnectionInfo.PodmanSocket.Path}}"
running_format := "{{if .Running}}{{.Name}}{{end}}"
machine_name_format := "{{.Name}}"

# `machine list` appends `*` to the default machine's `Name`, which `machine
# inspect` does not accept back. Machine names cannot contain `*`.
machine_names := "sed -e 's/\\*$//' -e '/^$/d'"

# An unsupported mode fails here rather than falling through to the rootless
# machine.
select_machine := '''
case "$mode" in
  rootless) machine=podman; connection=podman; rootful=false ;;
  rootful) machine=podman-rootful; connection=podman-rootful-root; rootful=true ;;
  *) echo "unsupported podman mode: $mode (expected rootless or rootful)" >&2; exit 1 ;;
esac
'''

# Create if necessary and start a macOS Podman VM and its Docker context
[macos]
podman-create mode="rootless":
    #!/usr/bin/env bash
    set -euo pipefail
    mode={{ quote(mode) }}
    {{ select_machine }}
    init=(machine init)
    [[ "$rootful" == true ]] && init+=(--rootful)
    init+=("$machine")
    {{ podman }} machine inspect "$machine" >/dev/null 2>&1 || {{ podman }} "${init[@]}"
    # A machine that already existed skipped `machine init` above, so it may
    # not match the requested mode.
    inspected="$({{ podman }} machine inspect --format '{{ machine_format }}' "$machine")"
    read -r actual socket <<<"$inspected"
    [[ "$actual" == "$rootful" ]] || { echo "$machine has Rootful=$actual" >&2; exit 1; }
    if {{ docker }} context inspect "$machine" >/dev/null 2>&1; then action=update; else action=create; fi
    {{ docker }} context "$action" "$machine" --docker "host=unix://$socket" >/dev/null
    # Only one machine may forward the Docker API socket.
    running="$({{ podman }} machine list --format '{{ running_format }}' | {{ machine_names }})"
    if [[ -n "$running" && "$running" != "$machine" ]]; then
      {{ podman }} machine stop "$running"
    fi
    [[ "$running" == "$machine" ]] || {{ podman }} machine start "$machine"

# Delete all macOS Podman VMs, their cached images and matching Docker contexts
[macos]
podman-delete:
    #!/usr/bin/env bash
    set -euo pipefail
    machines="$({{ podman }} machine list --format '{{ machine_name_format }}' | {{ machine_names }})"
    # Unlike `machine rm`, reset also removes the cached machine images.
    {{ podman }} machine reset --force
    # Contexts named after `podman-create` machines can outlive their machine.
    # Machine names cannot contain whitespace.
    for context in $machines podman podman-rootful; do
      if {{ docker }} context inspect "$context" >/dev/null 2>&1; then
        {{ docker }} context rm --force "$context" >/dev/null
        echo "Removed Docker context $context"
      fi
    done
