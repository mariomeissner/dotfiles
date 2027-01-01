#!/bin/bash
# One-command setup for a new (or existing) machine: macOS on Apple Silicon,
# or Omarchy Linux.
#
#   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/mariomeissner/dotfiles/main/bootstrap.sh)"
#
# Safe to re-run: each step checks whether it is already done and skips or
# resumes. It pauses with instructions for manual steps and ends with a list
# of what is left for you.
#
# Environment overrides:
#   DOTFILES_REPO    clone URL (default: this repo over HTTPS)
#   DOTFILES_BRANCH  branch to clone on first run (default: the repo default)
set -euo pipefail

REPO="${DOTFILES_REPO:-https://github.com/mariomeissner/dotfiles.git}"
BRANCH="${DOTFILES_BRANCH:-}"
OS="$(uname -s)"
LEFT=()

bold() { printf '\033[1m%s\033[0m' "$*"; }
step() { printf '\n%s\n' "$(bold "==> $*")"; }
ok() { printf '    ok: %s\n' "$*"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '    warning: %s\n' "$*" >&2; }
later() { LEFT+=("$*"); }

# Prompts read from the terminal so they work under `bash -c "$(curl ...)"`.
ask() {
  local reply=""
  printf '%s [y/N] ' "$1" >/dev/tty
  read -r reply </dev/tty || true
  [[ "$reply" =~ ^[Yy] ]]
}

# pause MESSAGE: returns 1 if the user types "skip".
pause() {
  local reply=""
  printf '\n%s\n' "$1" >/dev/tty
  printf 'Press Enter when done, or type "skip": ' >/dev/tty
  read -r reply </dev/tty || true
  [ "$reply" != "skip" ]
}

# Ask for the password once and keep sudo's timestamp fresh until the script
# ends, so Homebrew, cask packages and the Touch ID step don't ask again.
SUDO_KEEPALIVE_PID=""
sudo_once() {
  [ -n "$SUDO_KEEPALIVE_PID" ] && return 0
  info "Some steps need administrator rights: enter your password once."
  sudo -v || return 1
  ( while kill -0 "$$" 2>/dev/null; do sudo -n true 2>/dev/null; sleep 50; done ) &
  SUDO_KEEPALIVE_PID=$!
}

finish() {
  [ -n "$SUDO_KEEPALIVE_PID" ] && kill "$SUDO_KEEPALIVE_PID" 2>/dev/null
  step "What's left for you"
  if [ "${#LEFT[@]}" -eq 0 ]; then
    info "Nothing. Open a new terminal to load the new shell setup."
  else
    local item
    for item in "${LEFT[@]}"; do
      printf '    - %s\n' "$item"
    done
    info ""
    info "Rerun this script any time; finished steps are skipped."
  fi
}
trap finish EXIT

# --------------------------------------------------------------------------
step "Platform"
case "$OS" in
  Darwin)
    if [ "$(uname -m)" != "arm64" ]; then
      echo "These dotfiles support Apple Silicon Macs only (found $(uname -m))." >&2
      exit 1
    fi
    ok "macOS $(sw_vers -productVersion) on Apple Silicon"
    ;;
  Linux)
    if command -v omarchy >/dev/null 2>&1; then
      ok "Omarchy Linux"
    else
      warn "Linux without Omarchy: package installs will be skipped"
    fi
    ;;
  *)
    echo "Unsupported OS: $OS" >&2
    exit 1
    ;;
esac

export PATH="$HOME/.local/bin:$PATH"
[ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"

# --------------------------------------------------------------------------
if [ "$OS" = Darwin ]; then
  step "Apple command line tools (Git needs them)"
  if xcode-select -p >/dev/null 2>&1; then
    ok "installed at $(xcode-select -p)"
  else
    xcode-select --install >/dev/null 2>&1 || true
    info "A system dialog asks to install the command line tools: click Install."
    info "Waiting for the installation to finish (this can take a while)..."
    until xcode-select -p >/dev/null 2>&1; do
      sleep 5
    done
    ok "installed"
  fi
fi

# --------------------------------------------------------------------------
step "chezmoi"
if command -v chezmoi >/dev/null 2>&1; then
  ok "$(command -v chezmoi)"
else
  sh -c "$(curl -fsLS https://get.chezmoi.io/lb)" -- -b "$HOME/.local/bin"
  ok "installed to ~/.local/bin/chezmoi"
fi

# --------------------------------------------------------------------------
step "Dotfiles source and local config"
SRC="$(chezmoi source-path 2>/dev/null || true)"
SRC="${SRC:-$HOME/.local/share/chezmoi}"
if [ -d "$SRC/.git" ]; then
  ok "using $SRC (branch $(git -C "$SRC" branch --show-current 2>/dev/null || echo '?'))"
  info "Checking ~/.config/chezmoi/chezmoi.toml (asks only for missing answers)..."
  chezmoi init
else
  info "Cloning $REPO over HTTPS (no SSH key needed)..."
  if [ -n "$BRANCH" ]; then
    chezmoi init --branch "$BRANCH" "$REPO"
  else
    chezmoi init "$REPO"
  fi
  SRC="$(chezmoi source-path)"
fi
ok "config ready"

data() { chezmoi execute-template "{{ $1 }}" 2>/dev/null; }

touchid="$(data .enableTouchIdSudo)"
touchid_answer=""

# Writes /etc/pam.d/sudo_local. Called before the apply, so Homebrew's sudo
# prompts become a touch, and again after it, once pam-reattach is installed.
touch_id_sudo() {
  local pam_file=/etc/pam.d/sudo_local
  local reattach=/opt/homebrew/lib/pam/pam_reattach.so
  local marker="Written by the dotfiles bootstrap."
  local content="# sudo_local: survives macOS updates. $marker
"
  if [ -f "$reattach" ]; then
    content="${content}auth       optional       $reattach ignore_ssh
"
  fi
  content="${content}auth       sufficient     pam_tid.so"

  if [ "$(cat "$pam_file" 2>/dev/null)" = "$content" ]; then
    ok "enabled in $pam_file"
    return 0
  fi
  if [ -e "$pam_file" ] && ! grep -qF "$marker" "$pam_file" && grep -qv '^#' "$pam_file"; then
    if grep -q '^auth.*pam_tid.so' "$pam_file"; then
      ok "already enabled in $pam_file"
    else
      later "Touch ID for sudo: $pam_file has other settings; add 'auth sufficient pam_tid.so' yourself"
    fi
    return 0
  fi

  if [ -z "$touchid_answer" ]; then
    info "This writes $pam_file with sudo:"
    printf '%s\n' "$content" | sed 's/^/      /'
    if ask "Enable Touch ID for sudo now?"; then
      touchid_answer=yes
    else
      touchid_answer=no
      later "Touch ID for sudo: rerun this script and answer yes"
    fi
  fi
  [ "$touchid_answer" = yes ] || return 0
  sudo_once
  printf '%s\n' "$content" | sudo tee "$pam_file" >/dev/null
  ok "enabled (new terminals: sudo asks for Touch ID)"
}

# --------------------------------------------------------------------------
step "Review and apply"
applied=false
if [ -z "$(chezmoi status)" ]; then
  ok "nothing to apply (chezmoi status is empty)"
  applied=true
else
  chezmoi status
  info ""
  info "A = new file, M = changed file, R = setup script to run."
  if ask "Show the full diff?"; then
    chezmoi diff
  fi
  info "Applying installs Homebrew, the Brewfile apps and the agent CLIs, and"
  info "may ask for your password. Live files that differ are overwritten."
  if ask "Apply now?"; then
    if [ "$OS" = Darwin ]; then
      # Homebrew drops sudo's cached password every time it starts, so with
      # a password each cask that needs sudo asks again.
      [ "$touchid" = true ] && touch_id_sudo
      sudo_once
    fi
    if chezmoi apply; then
      applied=true
      ok "applied"
    else
      warn "chezmoi apply failed; fix the error above and rerun this script"
      later "Finish chezmoi apply (it failed; rerun this script after fixing the error)"
    fi
  else
    later "Review \`chezmoi diff\` and run \`chezmoi apply\`, then rerun this script"
  fi
fi
[ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"
hash -r

use1p="$(data .use1PasswordSSH)"
# Match git_protocol in the managed ~/.config/gh/config.yml (always https),
# or gh auth login rewrites that file. The SSH step uploads the key itself.
gh_login_flags="-p https --skip-ssh-key"

# --------------------------------------------------------------------------
# Signing in to GitHub is easiest once the password manager and browser work,
# and the 1Password SSH key is set up in the same visit to the app.
if [ "$use1p" = true ]; then
  if [ "$OS" = Darwin ]; then
    sock="$HOME/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
  else
    sock="$HOME/.1password/agent.sock"
  fi
fi
agent_keys() {
  [ -n "${sock:-}" ] || return 0
  SSH_AUTH_SOCK="$sock" ssh-add -L 2>/dev/null | grep -v '^The agent has no identities' || true
}

need_gh=false
command -v gh >/dev/null 2>&1 && ! gh auth status -h github.com >/dev/null 2>&1 && need_gh=true
need_key=false
[ "$use1p" = true ] && [ -z "$(agent_keys)" ] && need_key=true

if [ "$need_gh" = true ] || [ "$need_key" = true ]; then
  step "1Password and browser"
  instructions="Before the GitHub login:
  1. Open 1Password and sign in.
  2. Set up your browser and install its 1Password extension, so you can
     sign in to GitHub there."
  if [ "$need_key" = true ]; then
    instructions="$instructions
  3. 1Password > Settings > Developer: turn on \"Use the SSH agent\".
     For background agents, ask approval per application (not per terminal
     session) and remember approval until 1Password locks.
  4. New Item > SSH Key > Add Private Key > Generate New Key (Ed25519).
     Title it e.g. \"GitHub\"."
  fi
  pause "$instructions" || later "Finish setting up 1Password and your browser, then rerun this script"
  if [ "$need_key" = true ]; then
    while [ -z "$(agent_keys)" ]; do
      pause "The 1Password SSH agent still offers no keys at:
  $sock
Check that 1Password is unlocked, the SSH agent is on, and an SSH Key item exists." || break
    done
  fi
else
  ok "1Password and GitHub are already set up"
fi

# --------------------------------------------------------------------------
step "GitHub CLI login"
scopes="admin:public_key"
if ! command -v gh >/dev/null 2>&1; then
  warn "gh is not installed yet"
  later "Log in to GitHub: gh auth login -h github.com $gh_login_flags -w -s $scopes"
elif gh auth status -h github.com >/dev/null 2>&1; then
  missing=""
  token_scopes="$(gh auth status -h github.com 2>&1 | grep -i 'token scopes' || true)"
  for scope in ${scopes//,/ }; do
    grep -q "$scope" <<<"$token_scopes" || missing="$missing${missing:+,}$scope"
  done
  if [ -n "$missing" ]; then
    info "Adding missing token scopes: $missing"
    gh auth refresh -h github.com -s "$missing"
  fi
  ok "logged in as $(gh api user --jq .login 2>/dev/null || echo '?')"
else
  info "Opening a browser to log in (HTTPS, scopes: $scopes)..."
  # shellcheck disable=SC2086 # gh_login_flags holds several words
  if gh auth login -h github.com $gh_login_flags -w -s "$scopes"; then
    ok "logged in"
  else
    later "Log in to GitHub: gh auth login -h github.com $gh_login_flags -w -s $scopes"
  fi
fi
gh_ready=false
gh auth status -h github.com >/dev/null 2>&1 && gh_ready=true

# --------------------------------------------------------------------------
step "SSH for GitHub"
mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"

if ssh-keygen -F github.com >/dev/null 2>&1; then
  ok "GitHub's host key is in ~/.ssh/known_hosts"
elif [ "$gh_ready" = true ]; then
  # GitHub's host keys from its API (fetched over HTTPS), not trust-on-first-use.
  if host_keys="$(gh api meta --jq '.ssh_keys[]')" && [ -n "$host_keys" ]; then
    printf '%s\n' "$host_keys" | sed 's/^/github.com /' >>"$HOME/.ssh/known_hosts"
    ok "added GitHub's published host keys to ~/.ssh/known_hosts"
  else
    warn "could not fetch GitHub's host keys"
  fi
fi

key_body() { awk '{print $1" "$2}' "$1"; }

if [ "$use1p" = true ]; then
  keys="$(agent_keys)"
  if [ -z "$keys" ]; then
    later "Set up the 1Password SSH agent and an SSH key, then rerun this script"
  else
    pub="$HOME/.ssh/github.pub"
    # ssh offers only the first key of a .pub file, so it holds exactly one.
    if [ -f "$pub" ] && [ "$(grep -c . "$pub")" -eq 1 ] && grep -qF "$(key_body "$pub")" <<<"$keys"; then
      ok "the public key in ~/.ssh/github.pub matches a key in 1Password"
    else
      count="$(printf '%s\n' "$keys" | wc -l | tr -d ' ')"
      choice=1
      if [ "$count" -gt 1 ]; then
        info "1Password offers several keys:"
        printf '%s\n' "$keys" | awk '{print "      " NR ") " $NF " (" $1 ")"}'
        choice=""
        while [ -z "$choice" ]; do
          printf 'Which key should GitHub use? [1-%s] ' "$count" >/dev/tty
          read -r choice </dev/tty || break
          if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt "$count" ]; then
            info "Enter a number from 1 to $count."
            choice=""
          fi
        done
      fi
      if [ -n "$choice" ]; then
        printf '%s\n' "$keys" | sed -n "${choice}p" >"$pub"
        chmod 644 "$pub"
        ok "wrote the public key to ~/.ssh/github.pub"
      else
        later "Choose the SSH key for GitHub: rerun this script"
      fi
    fi

    if [ -f "$pub" ] && [ "$gh_ready" = true ]; then
      title="$(scutil --get ComputerName 2>/dev/null || hostname -s) (1Password)"
      auth_keys="$(gh api user/keys --jq '.[].key' || true)"
      if grep -qF "$(key_body "$pub")" <<<"$auth_keys"; then
        ok "GitHub already has it as an authentication key"
      else
        gh ssh-key add "$pub" --type authentication --title "$title"
        ok "added it to GitHub as an authentication key"
      fi
    elif [ -f "$pub" ]; then
      later "Add ~/.ssh/github.pub to GitHub (gh ssh-key add ~/.ssh/github.pub)"
    fi
  fi
elif [ -f "$HOME/.ssh/id_ed25519" ]; then
  ok "using ~/.ssh/id_ed25519 (use1PasswordSSH is off)"
else
  info "No SSH key: use1PasswordSSH is off and ~/.ssh/id_ed25519 does not exist."
  info "HTTPS through gh works without one."
  later "Optional SSH key: turn on 1Password (chezmoi init --prompt) or see README \"GitHub SSH key\""
fi

if [ "$use1p" = true ] || [ -f "$HOME/.ssh/id_ed25519" ]; then
  # ssh -T exits 1 even on success, so check its message instead.
  ssh_out="$(ssh -T -o BatchMode=yes -o ConnectTimeout=10 git@github.com 2>&1 || true)"
  if grep -q "successfully authenticated" <<<"$ssh_out"; then
    ok "ssh -T git@github.com works"
  else
    later "SSH to GitHub does not work yet: check with ssh -T git@github.com"
  fi
fi

# --------------------------------------------------------------------------
step "Coding agents: settings and guidelines"
if [ "$applied" = true ]; then
  sh "$SRC/scripts/seed-claude.sh"
  sh "$SRC/agents/sync.sh" && ok "guidelines in sync"
else
  later "Seed agents after applying: just seed (or sh scripts/seed-claude.sh)"
fi

# --------------------------------------------------------------------------
step "Herdr integrations"
if [ "$(data .enableHerdr)" != true ]; then
  info "skipped: enableHerdr is off (see README \"Herdr\")"
elif [ "$applied" != true ]; then
  info "skipped until the dotfiles are applied"
elif ! command -v herdr >/dev/null 2>&1; then
  later "Install Herdr (chezmoi apply runs its installer), then rerun this script"
else
  herdr_status="$(herdr integration status 2>/dev/null || true)"
  for agent in claude codex grok omp; do
    command -v "$agent" >/dev/null 2>&1 || continue
    if grep -q "^$agent: current" <<<"$herdr_status"; then
      ok "$agent integration current"
    elif herdr integration install "$agent"; then
      ok "$agent integration installed"
    else
      later "Herdr integration failed for $agent: herdr integration install $agent"
    fi
  done
fi

# --------------------------------------------------------------------------
if [ "$OS" = Darwin ] && [ "$touchid" = true ]; then
  step "Touch ID for sudo"
  touch_id_sudo
fi

# --------------------------------------------------------------------------
if [ "$OS" = Darwin ]; then
  step "Tinycast settings"
  # The apply turns the mirror on (scripts/tinycast.js). Tinycast creates the
  # "onboarded" file when its first-run setup is done.
  if [ "$(defaults read com.abueammar.tinycast settingsFileEnabled 2>/dev/null)" = 1 ]; then
    ok "Tinycast's settings file mirror is on"
  elif [ -d /Applications/Tinycast.app ]; then
    later "Tinycast: turn on its settings file: osascript -l JavaScript \"$SRC/scripts/tinycast.js\", then reopen Tinycast"
  fi
  if [ -d /Applications/Tinycast.app ] &&
    [ ! -e "$HOME/Library/Application Support/com.abueammar.tinycast/onboarded" ]; then
    later "Tinycast: open it and grant Accessibility when asked"
  fi
  # Key repeat and press-and-hold only take effect after logging in again.
  # shellcheck source=scripts/lib.sh disable=SC1091
  . "$SRC/scripts/lib.sh"
  if defaults_need_relogin; then
    later "Log out and back in (or restart) so key repeat and press-and-hold settings take effect"
  fi
  info "Other one-time app sign-ins and permissions: see README \"Manual setup\"."
fi

# --------------------------------------------------------------------------
step "Health check"
if [ -f "$SRC/scripts/health-check.sh" ]; then
  sh "$SRC/scripts/health-check.sh" || later "Fix the health check failures above"
fi
