#!/bin/bash
# Image entrypoint: per-start setup that has to work however the container is started
# (devcontainer CLI, VS Code, or a plain `docker run` / `podman run`), then the given command.
/usr/local/bin/setup-solidcraft-mcp

if [[ $# -eq 0 ]]; then
  set -- /bin/bash
fi
exec "$@"
