#!/bin/sh
set -eu

force=false
if [ "${1:-}" = "--force" ]; then
  force=true
elif [ "${1:-}" = "--help" ] || [ "${1:-}" = "-h" ]; then
  cat <<'EOF'
Usage: sh scripts/seed-agents.sh [--force]

Seed Claude Code settings and its statusline, plus Codex writable paths.

Default behavior is conservative: create missing files and skip existing files.
With --force, existing files are backed up next to the original (.backup-<ts>)
before being replaced. Rerun with --force after editing a payload file in the
repo to resync it onto this machine.

EOF
  exit 0
elif [ -n "${1:-}" ]; then
  echo "unknown argument: $1" >&2
  exit 2
fi

script_dir="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"
payload_dir="$script_dir/seed-agents"
if [ ! -d "$payload_dir" ]; then
  echo "payload directory not found: $payload_dir" >&2
  exit 1
fi

backup_path() {
  target="$1"
  timestamp="$(date +%Y%m%d-%H%M%S)"
  echo "$target.backup-$timestamp"
}

# Back up an existing target when --force; returns 1 (skip) when the target
# exists and --force was not given.
guard_target() {
  target="$1"
  mkdir -p "$(dirname "$target")"
  if [ -e "$target" ]; then
    if [ "$force" != true ]; then
      echo "skip existing $target"
      return 1
    fi
    backup="$(backup_path "$target")"
    cp -p "$target" "$backup"
    echo "backed up $target to $backup"
  fi
  return 0
}

# Write stdin to a target with the given mode (used for generated settings.json).
write_file() {
  target="$1"
  mode="$2"
  guard_target "$target" || return 0
  tmp="$target.tmp.$$"
  cat >"$tmp"
  chmod "$mode" "$tmp"
  mv "$tmp" "$target"
  echo "wrote $target"
}

# Copy a payload file to a target with the given mode.
copy_file() {
  src="$1"
  target="$2"
  mode="$3"
  guard_target "$target" || return 0
  tmp="$target.tmp.$$"
  cp "$src" "$tmp"
  chmod "$mode" "$tmp"
  mv "$tmp" "$target"
  echo "wrote $target"
}

# Baseline settings. Intentionally omits "model" so a new machine keeps Claude
# Code's own default; set the model per-machine afterwards.
write_file "$HOME/.claude/settings.json" 600 <<EOF
{
  "env": {
    "BASH_DEFAULT_TIMEOUT_MS": "300000",
    "BASH_MAX_TIMEOUT_MS": "3600000"
  },
  "permissions": {
    "allow": [
      "WebSearch",
      "WebFetch",
      "Bash(pnpm typecheck *)",
      "Bash(git init *)",
      "Bash(git add *)"
    ],
    "defaultMode": "auto"
  },
  "statusLine": {
    "type": "command",
    "command": "~/.claude/statusline.sh",
    "padding": 1
  },
  "sandbox": {
    "excludedCommands": ["gh *"],
    "filesystem": {
      "allowWrite": ["~/.cache/uv", "~/.agents/runs"]
    }
  },
  "enabledPlugins": {},
  "includeCoAuthoredBy": false,
  "enableWorkflows": true,
  "effortLevel": "high",
  "autoMemoryEnabled": false,
  "skipDangerousModePermissionPrompt": true,
  "skipAutoPermissionPrompt": true,
  "skipWorkflowUsageWarning": true,
  "theme": "auto",
  "preferredNotifChannel": "ghostty",
  "switchModelsOnFlag": false,
  "autoCompactEnabled": false,
  "tui": "fullscreen"
}
EOF

# Authored content from the tracked payload, copied verbatim.
copy_file "$payload_dir/statusline.sh" "$HOME/.claude/statusline.sh" 755

# Codex rewrites config.toml itself (trust list, app state), so add only this
# table, and only when it is missing. Without it, Codex's sandbox blocks the
# shared uv cache and the skills' run directory.
codex_config="$HOME/.codex/config.toml"
mkdir -p "$(dirname "$codex_config")"
if grep -q '^\[sandbox_workspace_write\]' "$codex_config" 2>/dev/null; then
  echo "keep existing [sandbox_workspace_write] in $codex_config"
else
  cat >>"$codex_config" <<EOF

[sandbox_workspace_write]
writable_roots = ["$HOME/.cache/uv", "$HOME/.agents/runs"]
EOF
  echo "added [sandbox_workspace_write] to $codex_config"
fi

echo "Agent CLI seed complete."
