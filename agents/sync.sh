#!/bin/sh
# Write every installed coding agent's user-level guidelines from the layers
# linked in ~/.config/agents/layers.d.
#
# A layer is a folder with a rules/ directory of Markdown files. Layers are
# joined in the order of their link names (10-personal, 50-work, ...).
#
# Usage: agents-sync [--check]
#   --check  write nothing; exit 1 if any agent's file is missing or stale.
set -eu

# Pinned because rulesync releases often and its output format can change.
rulesync_version=52.0.0

mode=sync
case "${1:-}" in
  "") ;;
  --check) mode=check ;;
  -h | --help)
    sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'
    exit 0
    ;;
  *)
    echo "unknown argument: $1" >&2
    exit 2
    ;;
esac

if ! command -v npx >/dev/null 2>&1; then
  echo "agents-sync needs npx (install Node, for example with mise)" >&2
  exit 1
fi

layers_dir="${XDG_CONFIG_HOME:-$HOME/.config}/agents/layers.d"
set --
for link in "$layers_dir"/*; do
  [ -e "$link" ] || continue
  layer=$(CDPATH='' cd -P -- "$link" && pwd)
  if [ ! -d "$layer/rules" ]; then
    echo "layer $link has no rules/ directory" >&2
    exit 1
  fi
  set -- "$@" "$layer"
done
if [ "$#" -eq 0 ]; then
  echo "no layers linked in $layers_dir" >&2
  exit 1
fi

status=0
targets=

# add_target <command> <agent home> <rulesync target> <guideline file>
add_target() {
  command -v "$1" >/dev/null 2>&1 || [ -d "$2" ] || return 0
  targets="${targets:+$targets,}$3"
  [ -L "$4" ] || return 0
  # rulesync writes through a symlink, which would overwrite the file an
  # older setup linked here.
  if [ "$mode" = check ]; then
    echo "STALE    $4 is a symlink; run agents-sync to replace it"
    status=1
  else
    rm "$4"
    echo "removed symlink $4"
  fi
}

add_target claude "$HOME/.claude" claudecode "$HOME/.claude/CLAUDE.md"
add_target codex "$HOME/.codex" codexcli "$HOME/.codex/AGENTS.md"
add_target opencode "$HOME/.config/opencode" opencode "$HOME/.config/opencode/AGENTS.md"
add_target grok "$HOME/.grok" grokbuild "$HOME/.grok/AGENTS.md"
add_target omp "$HOME/.omp" omp "$HOME/.omp/agent/AGENTS.md"

if [ -z "$targets" ]; then
  echo "no coding agents installed; nothing to write"
  exit 0
fi

# rulesync reads rulesync.jsonc from the working directory; an empty one keeps
# a stray config from changing the result.
workdir=$(mktemp -d)
trap 'rm -rf "$workdir"' EXIT HUP INT TERM
cd "$workdir"

set -- generate --global --features rules --targets "$targets" --input-roots "$@"
[ "$mode" = check ] && set -- "$@" --check
npx --yes "rulesync@$rulesync_version" "$@" || status=1

exit "$status"
