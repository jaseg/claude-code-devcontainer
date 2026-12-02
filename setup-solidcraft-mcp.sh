#!/bin/bash
# Register the SolidCraft MCP server with Claude Code (user scope).
#
# Adds a `solidcraft` entry to `mcpServers` in Claude Code's .claude.json unless one is already
# there, so an entry the user edited is left alone. With CLAUDE_CONFIG_DIR set, Claude Code reads
# .claude.json from that folder rather than from $HOME (this is also why `solidcraft-cli mcp setup`,
# which always writes ~/.claude.json, isn't used). The server may read and write files under
# /workspace; without --allow-path it can only reach its own scratch and recovery folders.
#
# Runs from the image entrypoint on every container start and from post_install.py. Set
# SOLIDCRAFT_MCP=0 to skip it. Never fails: a problem is reported on stderr and the container
# starts anyway.

log() { echo "[setup-solidcraft-mcp] $*" >&2; }

case "${SOLIDCRAFT_MCP:-1}" in
  0 | false | no | off) exit 0 ;;
esac

cli=$(command -v solidcraft-cli) || { log "solidcraft-cli not found, skipping"; exit 0; }
command -v jq >/dev/null || { log "jq not found, skipping"; exit 0; }

config_dir="${CLAUDE_CONFIG_DIR:-$HOME}"
config="$config_dir/.claude.json"

if [[ -s "$config" ]]; then
  if ! jq -e 'type == "object"' "$config" >/dev/null 2>&1; then
    log "$config isn't a JSON object, leaving it alone"
    exit 0
  fi
  if jq -e '.mcpServers.solidcraft != null' "$config" >/dev/null; then
    exit 0
  fi
else
  mkdir -p "$config_dir" 2>/dev/null
fi

# Write a new file next to the old one and rename it over, so a crash never leaves half a file.
tmp=$(mktemp "$config.XXXXXX" 2>/dev/null) || { log "can't write in $config_dir, skipping"; exit 0; }
trap 'rm -f "$tmp"' EXIT

if [[ -s "$config" ]]; then src=("$config"); else src=(-n '{}'); fi
if ! jq --arg cli "$cli" '
    .mcpServers = ((.mcpServers // {}) + {
      solidcraft: {type: "stdio", command: $cli, args: ["mcp", "--allow-path", "/workspace"], env: {}}
    })' "${src[@]}" >"$tmp"; then
  log "couldn't update $config, skipping"
  exit 0
fi

if [[ -e "$config" ]]; then
  chmod --reference="$config" "$tmp" 2>/dev/null
else
  chmod 600 "$tmp"
fi
mv -f "$tmp" "$config" && log "SolidCraft MCP server added to $config"
exit 0
