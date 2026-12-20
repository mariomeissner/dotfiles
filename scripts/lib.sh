# shellcheck shell=sh
# Shared helpers for the scripts in this directory, chezmoi hooks, and
# bootstrap.sh. POSIX sh; source it, don't run it.

# Homebrew lives in /opt/homebrew (this repo supports Apple Silicon Macs only).
# Put it on PATH for scripts started from a shell that predates the install.
brew_shellenv() {
  if [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  fi
}

# Restart the Dock and make sure launchd brings com.apple.Dock.agent back;
# kickstart it if launchd leaves it stopped.
dock_running() {
  launchctl print "gui/$(id -u)/com.apple.Dock.agent" 2>/dev/null | grep -q "state = running"
}

wait_for_dock() {
  i=0
  while [ "$i" -lt 20 ]; do
    dock_running && return 0
    i=$((i + 1))
    sleep 0.25
  done
  return 1
}

restart_dock() {
  service="gui/$(id -u)/com.apple.Dock.agent"
  killall Dock >/dev/null 2>&1 || true
  wait_for_dock && return 0

  echo "Dock did not restart automatically; kickstarting $service..."
  launchctl kickstart -k "$service" >/dev/null 2>&1 || true
  wait_for_dock && return 0

  echo "Warning: Dock still does not appear to be running."
}

# Succeeds when scripts/macos-defaults.sh ran after the current login, so key
# repeat and press-and-hold (read at login) are not active yet.
defaults_need_relogin() {
  marker="$HOME/.local/state/dotfiles/macos-defaults-applied"
  lw_pid="$(pgrep -x loginwindow | head -1)"
  [ -f "$marker" ] && [ -n "$lw_pid" ] || return 1
  login_at="$(LC_ALL=C date -j -f '%a %b %d %T %Y' \
    "$(ps -o lstart= -p "$lw_pid" | tr -s ' ' | sed 's/^ //; s/ $//')" +%s 2>/dev/null)" || return 1
  [ "$(stat -f %m "$marker")" -gt "$login_at" ]
}
