#!/bin/sh
set -eu

force=false
if [ "${1:-}" = "--force" ]; then
  force=true
elif [ "${1:-}" = "--help" ] || [ "${1:-}" = "-h" ]; then
  cat <<'EOF'
Usage: sh scripts/seed-claude.sh [--force]

Seed Claude Code preferences on a new machine, plus Codex's writable paths.

Writes a baseline ~/.claude/settings.json and copies statusline.sh from
scripts/seed-claude/. It does NOT set a model, write guidelines (see
agents/sync.sh) or manage Herdr-generated files.

settings.json: if it already exists (for example because a Herdr
integration created it first), the baseline is merged in with jq and the
existing values win. With --force the baseline values win instead; keys the
baseline does not set, such as Herdr's hooks, are always kept.

statusline.sh: created when missing, skipped when present. With --force it
is replaced.

With --force, a file is backed up (.backup-<ts>) before it changes.

~/.codex/config.toml: gains a [sandbox_workspace_write] table when it has
none; --force does not replace an existing one.

Run this before `herdr integration install claude`, which adds Herdr's
hooks to the same settings.json.
EOF
  exit 0
elif [ -n "${1:-}" ]; then
  echo "unknown argument: $1" >&2
  exit 2
fi

script_dir="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"
payload_dir="$script_dir/seed-claude"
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
# Code's own default, and "hooks", which Herdr's integration owns.
baseline=$(mktemp)
trap 'rm -f "$baseline"' EXIT HUP INT TERM
cat >"$baseline" <<'EOF'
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
  "cleanupPeriodDays": 365,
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

settings="$HOME/.claude/settings.json"
mkdir -p "$HOME/.claude"
if [ ! -e "$settings" ]; then
  cp "$baseline" "$settings.tmp.$$"
  chmod 600 "$settings.tmp.$$"
  mv "$settings.tmp.$$" "$settings"
  echo "wrote $settings"
elif ! command -v jq >/dev/null 2>&1; then
  echo "skip existing $settings (install jq to merge the baseline into it)"
else
  merged=$(mktemp)
  if [ "$force" = true ]; then
    jq -s '.[0] * .[1]' "$settings" "$baseline" >"$merged"
  else
    jq -s '.[0] * .[1]' "$baseline" "$settings" >"$merged"
  fi
  if jq -e --slurpfile a "$settings" --slurpfile b "$merged" -n '$a == $b' >/dev/null; then
    rm -f "$merged"
    echo "keep existing $settings (baseline already present)"
  else
    if [ "$force" = true ]; then
      backup="$(backup_path "$settings")"
      cp -p "$settings" "$backup"
      echo "backed up $settings to $backup"
    fi
    chmod 600 "$merged"
    mv "$merged" "$settings"
    echo "merged baseline into $settings"
  fi
fi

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
