# Bootstrap / dotfiles
brew "chezmoi"

# Core CLI
brew "git"
brew "gh"
brew "curl"
brew "wget"
brew "rsync"
brew "jq"
brew "ripgrep"
brew "fd"
brew "fzf"
brew "tree"
brew "bat"
brew "eza"
brew "zoxide"
brew "tmux"
brew "git-delta"
brew "direnv"
brew "just"
brew "hyperfine"
brew "btop"
brew "dust"
brew "dua-cli"
brew "yazi"
brew "shellcheck"

# Shell
brew "starship"
brew "antidote"

# Dev tooling
brew "uv"
brew "mise"
brew "pnpm"
brew "yt-dlp"

# Mac automation helpers
brew "mas"
brew "dockutil"

# Browsers
cask "google-chrome"
# Ardia comes from its project's own tap, not homebrew/cask.
tap "ardia-browser/tap"
cask "ardia-browser/tap/ardia"

# Editors
cask "visual-studio-code"
cask "grok-build-app"  # formerly the "cursor" cask; installs Grok Build.app
cask "t3-code"  # T3 Code: GUI for coding agents (Hyper+D in Tinycast)
cask "raycast-agents"  # Raycast Agents: client for AI coding agents (standalone; Hyper+R)

# Terminal
cask "ghostty"

# Productivity
# Tinycast: launcher, clipboard history and window management (replaces
# Raycast and Magnet). Settings: apps/tinycast/settings.json (see README).
cask "tinycast"
cask "notion"
cask "obsidian"
cask "slack"
cask "zoom"
cask "figma"
cask "1password"
cask "1password-cli"

# Window / input helpers
cask "alt-tab"
cask "mos"

# Containers
cask "orbstack"

# Fonts
cask "font-fira-code-nerd-font"
cask "font-geist-mono-nerd-font"
cask "font-mononoki-nerd-font"
# Ghostty's CJK fallback. macOS only ships it as an on-demand download.
cask "font-biz-udgothic"

# Opt-in entries. run_onchange_10_packages.sh.tmpl sets these variables from
# chezmoi data (enableKarabiner, enableTouchIdSudo). brew only passes HOMEBREW_*
# variables through to the Brewfile.
cask "karabiner-elements" if ENV["HOMEBREW_DOTFILES_KARABINER"] == "1"
brew "pam-reattach" if ENV["HOMEBREW_DOTFILES_TOUCH_ID_SUDO"] == "1"

# Manual / future:
# - App Store automation can be added later with `mas "App", id: 123`.
# - Docker Desktop is intentionally omitted; OrbStack is the container app.
# - Rectangle and Magnet are intentionally omitted; Tinycast handles windows.
