# Dotfiles tasks. Run `just` to list them.
set shell := ["bash", "-euo", "pipefail", "-c"]

default:
    @just --list

# Read-only health check of this machine
check:
    sh scripts/health-check.sh

# Show what `chezmoi apply` would change
diff:
    chezmoi diff

# shellcheck the scripts and every rendered chezmoi hook
lint:
    shellcheck -x -P SCRIPTDIR bootstrap.sh scripts/*.sh scripts/vendor-installers/*.sh scripts/seed-claude/statusline.sh private_dot_config/shell/aliases.sh
    for f in run_*.tmpl; do \
      out="$(chezmoi execute-template < "$f")"; \
      [ -z "$out" ] || printf '%s\n' "$out" | shellcheck -x -s sh - || { echo "in $f"; exit 1; }; \
    done

# chezmoi diagnostics plus AI guideline drift
doctor:
    chezmoi doctor
    sh scripts/agent-guidelines.sh --check

# Seed Claude settings and resync AI guidelines (safe to rerun)
seed:
    sh scripts/seed-claude.sh
    sh scripts/agent-guidelines.sh
