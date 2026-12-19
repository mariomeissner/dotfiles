#!/bin/sh
set -u

failures=0
warnings=0

pass() {
  printf "PASS  %s\n" "$1"
}

# fail/warn MESSAGE [FIX]: FIX is printed as a suggested next step.
fail() {
  printf "FAIL  %s\n" "$1"
  [ -n "${2:-}" ] && printf "      fix: %s\n" "$2"
  failures=$((failures + 1))
}

warn() {
  printf "WARN  %s\n" "$1"
  [ -n "${2:-}" ] && printf "      fix: %s\n" "$2"
  warnings=$((warnings + 1))
}

# mise-managed runtimes (node) are on PATH only in an activated shell.
if [ -d "$HOME/.local/share/mise/shims" ]; then
  PATH="$HOME/.local/share/mise/shims:$PATH"
fi

script_dir="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"

# chezmoi data value, e.g. data .use1PasswordSSH -> true/false.
data() {
  chezmoi execute-template "{{ $1 }}" 2>/dev/null || true
}

require_cmd() {
  if command -v "$1" >/dev/null 2>&1; then
    pass "command available: $1"
  else
    fail "missing required command: $1" "chezmoi apply (runs brew bundle / omarchy pkg add)"
  fi
}

optional_cmd() {
  if command -v "$1" >/dev/null 2>&1; then
    pass "optional command available: $1"
  else
    warn "missing optional/manual command: $1" "chezmoi apply"
  fi
}

check_vendor_tool() {
  cmd=$1
  expected_path=$2
  actual_path=$(command -v "$cmd" 2>/dev/null || true)

  if [ -z "$actual_path" ]; then
    fail "missing vendor-managed command: $cmd" "chezmoi apply (reruns the vendor installers)"
    return
  fi

  if [ "$actual_path" = "$expected_path" ]; then
    pass "vendor-managed command path: $cmd"
  else
    warn "$cmd expected $expected_path, got $actual_path"
  fi
}

check_vendor_shell_blocks() {
  for file in "$HOME/.zprofile" "$HOME/.zshrc"; do
    [ -f "$file" ] || continue

    if grep -Eq '^# >>> (Codex|grok) installer >>>$' "$file"; then
      fail "vendor installer block found in managed shell file: $file" "chezmoi apply $file"
    fi
  done
}

check_chezmoi_source() {
  expected_source=$(cd "$(dirname "$0")/.." && pwd)
  actual_source=$(chezmoi source-path 2>/dev/null)

  if [ -z "$actual_source" ]; then
    fail "chezmoi source path could not be read" "chezmoi init (or run bootstrap.sh)"
    return
  fi

  if [ ! -d "$actual_source" ]; then
    fail "chezmoi source path missing: $actual_source" "run bootstrap.sh to clone it"
    return
  fi

  if [ "$actual_source" = "$expected_source" ]; then
    pass "chezmoi source path points to this repo"
  else
    fail "chezmoi source path expected $expected_source, got $actual_source" "run the health check from the chezmoi source: sh \"\$(chezmoi source-path)/scripts/health-check.sh\""
  fi
}

check_default() {
  domain=$1
  key=$2
  expected=$3
  actual=$(defaults read "$domain" "$key" 2>/dev/null)
  if [ "$actual" = "$expected" ]; then
    pass "$domain $key = $expected"
  else
    fail "$domain $key expected $expected, got ${actual:-<unset>}" "sh scripts/macos-defaults.sh"
  fi
}

check_app() {
  app_path=$1
  app_name=$(basename "$app_path" .app)
  if [ -d "$app_path" ]; then
    pass "app installed: $app_name"
  else
    warn "app missing/manual: $app_name" "chezmoi apply (runs brew bundle)"
  fi
}

expand_home() {
  if [ "$1" = "~" ]; then
    printf '%s\n' "$HOME"
  elif [ "${1#\~/}" != "$1" ]; then
    printf '%s/%s\n' "$HOME" "${1#\~/}"
  else
    printf '%s\n' "$1"
  fi
}

check_yt_to_gobby() {
  if [ ! -x "$HOME/.local/bin/yt-to-gobby" ]; then
    return
  fi

  zsh_cfg="$HOME/.config/zsh/custom/yt-to-gobby.zsh"
  if [ ! -f "$zsh_cfg" ]; then
    fail "yt-to-gobby installed but missing $zsh_cfg" "chezmoi apply"
    return
  fi

  host=$(
    grep '^export HERMES_YT_HOST=' "$zsh_cfg" 2>/dev/null \
      | sed -E 's/^export HERMES_YT_HOST="([^"]*)".*/\1/' \
      | head -1
  )
  if [ -z "$host" ]; then
    fail "yt-to-gobby enabled but HERMES_YT_HOST is empty" "set hermesYtHost under [data] in ~/.config/chezmoi/chezmoi.toml, then chezmoi apply"
    return
  fi

  pass "yt-to-gobby HERMES_YT_HOST configured"
}

check_herdr_cwd() {
  config="$HOME/.config/herdr/config.toml"
  if [ ! -f "$config" ]; then
    return
  fi

  new_cwd=$(
    grep -E '^new_cwd[[:space:]]*=' "$config" 2>/dev/null \
      | sed -E 's/^new_cwd[[:space:]]*=[[:space:]]*"([^"]*)".*/\1/' \
      | head -1
  )
  if [ -z "$new_cwd" ]; then
    fail "herdr config missing new_cwd in [terminal]" "chezmoi apply ~/.config/herdr/config.toml"
    return
  fi

  expanded=$(expand_home "$new_cwd")
  if [ -d "$expanded" ]; then
    pass "herdr new_cwd exists: $new_cwd"
  else
    fail "herdr new_cwd missing on disk: $new_cwd" "mkdir -p $new_cwd"
  fi
}

check_chezmoi_status() {
  if ! status_out=$(chezmoi status 2>&1); then
    fail "chezmoi status failed: $(printf '%s' "$status_out" | tail -1)" "chezmoi init, then chezmoi diff"
    return
  fi
  pending=$(printf '%s' "$status_out" | grep -c . || true)
  if [ "$pending" = 0 ]; then
    pass "chezmoi status is empty"
  else
    warn "chezmoi has $pending pending change(s)" "chezmoi diff, then chezmoi apply"
  fi
}

check_git_identity() {
  name=$(git config --global user.name 2>/dev/null || true)
  email=$(git config --global user.email 2>/dev/null || true)
  case "$name|$email" in
    "|"* | *"|" )
      fail "Git identity is not set" "chezmoi init, then chezmoi apply ~/.gitconfig"
      ;;
    "Git user name|"* | *"|Git user email")
      fail "Git identity is a placeholder ($name <$email>)" "chezmoi init (asks again), then chezmoi apply ~/.gitconfig"
      ;;
    *)
      pass "Git identity: $name <$email>"
      here=$(git config user.email 2>/dev/null || true)
      if [ -n "$here" ] && [ "$here" != "$email" ]; then
        printf "INFO  Git uses %s in %s\n" "$here" "$(pwd)"
      fi
      ;;
  esac
}

check_gh_login() {
  if ! command -v gh >/dev/null 2>&1; then
    return
  fi
  if gh auth status -h github.com >/dev/null 2>&1; then
    pass "gh is logged in to github.com"
  else
    fail "gh is not logged in" "gh auth login -h github.com -p https -w -s admin:public_key"
  fi
}

check_1password_agent() {
  [ "$(data .use1PasswordSSH)" = true ] || return 0
  case "$(uname -s)" in
    Darwin) sock="$HOME/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock" ;;
    *) sock="$HOME/.1password/agent.sock" ;;
  esac
  if [ ! -S "$sock" ]; then
    fail "1Password SSH agent socket missing" "1Password > Settings > Developer > Use the SSH agent"
  elif ! SSH_AUTH_SOCK="$sock" ssh-add -l >/dev/null 2>&1; then
    fail "1Password SSH agent has no keys (or 1Password is locked)" "unlock 1Password and add an SSH Key item"
  else
    pass "1Password SSH agent offers keys"
  fi
  if [ ! -f "$HOME/.ssh/github.pub" ]; then
    fail "SSH public key ~/.ssh/github.pub missing" "rerun bootstrap.sh (it writes the key from 1Password)"
  fi
}

check_ssh_github() {
  if [ "$(data .use1PasswordSSH)" != true ] && [ ! -f "$HOME/.ssh/id_ed25519" ]; then
    warn "no SSH key for GitHub (HTTPS via gh still works)" "turn on use1PasswordSSH (chezmoi init --prompt) or see README \"GitHub SSH key\""
    return
  fi
  out=$(ssh -T -o BatchMode=yes -o ConnectTimeout=10 git@github.com 2>&1 || true)
  if printf '%s' "$out" | grep -q "successfully authenticated"; then
    pass "SSH to GitHub works"
  elif printf '%s' "$out" | grep -q "agent refused operation"; then
    warn "SSH to GitHub refused by the 1Password agent" "unlock 1Password (or approve its prompt), then ssh -T git@github.com"
  else
    fail "SSH to GitHub failed: $(printf '%s' "$out" | tail -1)" "ssh -T git@github.com; check the key is on GitHub (gh ssh-key list)"
  fi
}

check_agent_guidelines() {
  if out=$(sh "$script_dir/agent-guidelines.sh" --check 2>&1); then
    pass "AI guidelines in sync"
  else
    fail "AI guidelines drift:" "sh scripts/agent-guidelines.sh (backs up files it did not write)"
    printf '%s\n' "$out" | grep -v '^ok' | sed 's/^/      /'
  fi
}

check_touch_id() {
  [ "$(data .enableTouchIdSudo)" = true ] || return 0
  if grep -q '^auth.*pam_tid.so' /etc/pam.d/sudo_local 2>/dev/null; then
    pass "Touch ID for sudo enabled"
  else
    warn "enableTouchIdSudo is on but /etc/pam.d/sudo_local has no pam_tid.so" "rerun bootstrap.sh"
  fi
}

check_common() {
  echo
  echo "Checking identity, GitHub and agents..."
  check_chezmoi_status
  check_git_identity
  check_gh_login
  check_1password_agent
  check_ssh_github
  check_agent_guidelines
}

case "$(uname -s)" in
  Darwin)
    echo "Checking required commands..."
    for cmd in brew chezmoi git gh rg fd fzf bat eza zoxide starship uv mise node pnpm delta direnv just hyperfine btop dust dua yazi; do
      require_cmd "$cmd"
    done

    if [ -f "${HOMEBREW_PREFIX:-/opt/homebrew}/share/antidote/antidote.zsh" ]; then
      pass "antidote Homebrew script available"
    else
      fail "missing required Homebrew antidote script" "chezmoi apply (runs brew bundle)"
    fi

    check_chezmoi_source

    echo
    echo "Checking managed app config..."
    check_yt_to_gobby
    check_herdr_cwd

    echo
    echo "Checking optional commands..."
    for cmd in mas dockutil; do
      optional_cmd "$cmd"
    done

    echo
    echo "Checking vendor-managed commands..."
    check_vendor_tool claude "$HOME/.local/bin/claude"
    if [ "$(data .enableHerdr)" = true ]; then
      check_vendor_tool herdr "$HOME/.local/bin/herdr"
    fi
    check_vendor_tool codex "$HOME/.local/bin/codex"
    check_vendor_tool grok "$HOME/.local/bin/grok"
    check_vendor_tool omp "$HOME/.local/bin/omp"
    check_vendor_shell_blocks

    echo
    echo "Checking shell startup..."
    # Start zsh the way a new terminal does (a pty and a TERM); without them,
    # plugins complain about TERM and zle even though nothing is wrong.
    zsh_term=$TERM
    case "$zsh_term" in ''|dumb) zsh_term=xterm-256color ;; esac
    zsh_err=$(TERM="$zsh_term" script -q /dev/null zsh -lic exit 2>&1 </dev/null | tr -d '\r\b' | sed 's/\^D//g' | grep -v '^[[:space:]]*$' || true)
    if [ -z "$zsh_err" ]; then
      pass "zsh interactive login shell starts without errors"
    else
      fail "zsh interactive login shell printed errors: $(printf '%s' "$zsh_err" | head -1)" "zsh -lic exit"
    fi
    check_touch_id

    echo
    echo "Checking selected macOS defaults..."
    check_default com.apple.dock orientation left
    check_default com.apple.dock autohide 1
    check_default com.apple.dock tilesize 41
    check_default NSGlobalDomain ApplePressAndHoldEnabled 0
    check_default NSGlobalDomain KeyRepeat 2
    check_default NSGlobalDomain InitialKeyRepeat 15
    check_default com.apple.finder ShowPathbar 1
    # shellcheck source=lib.sh
    . "$script_dir/lib.sh"
    if defaults_need_relogin; then
      warn "key repeat and press-and-hold were set after this login" "log out and back in (or restart)"
    fi

    echo
    echo "Checking selected apps..."
    check_app "/Applications/Google Chrome.app"
    check_app "/Applications/Ardia.app"
    check_app "/Applications/Grok Build.app"
    check_app "/Applications/Visual Studio Code.app"
    check_app "/Applications/Ghostty.app"
    check_app "/Applications/Tinycast.app"
    check_app "/Applications/1Password.app"
    check_app "/Applications/Notion.app"
    check_app "/Applications/Slack.app"
    check_app "/Applications/Obsidian.app"
    check_app "/Applications/OrbStack.app"

    check_common
    ;;
  Linux)
    echo "Checking required commands..."
    for cmd in omarchy chezmoi git gh rg fd fzf bat eza zoxide starship uv mise pnpm delta direnv just hyperfine btop dust dua yazi; do
      require_cmd "$cmd"
    done

    check_chezmoi_source

    echo
    echo "Checking managed app config..."
    check_yt_to_gobby

    echo
    echo "Checking agent CLIs..."
    # On Omarchy these come from Omarchy itself (agent-accounts wrappers or
    # pacman), so only check that they resolve, not where.
    for cmd in claude codex; do
      require_cmd "$cmd"
    done
    if [ "$(data .enableHerdr)" = true ]; then
      require_cmd herdr
    fi
    for cmd in grok omp; do
      optional_cmd "$cmd"
    done

    echo
    echo "Checking shell startup..."
    if bash -lic 'echo shell ok' >/dev/null 2>&1; then
      pass "bash interactive login shell starts"
    else
      fail "bash interactive login shell failed" "bash -lic exit"
    fi

    if ssh -G github.com >/dev/null 2>&1; then
      pass "ssh config parses"
    else
      fail "ssh config failed to parse (ssh -G github.com)" "ssh -G github.com"
    fi

    check_common
    ;;
esac

echo
echo "Health check complete: $failures failure(s), $warnings warning(s)."

if [ "$failures" -gt 0 ]; then
  exit 1
fi

exit 0
