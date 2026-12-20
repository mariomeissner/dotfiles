#!/bin/sh
set -eu

echo "Applying macOS defaults..."

restart_dock() {
  uid=$(id -u)
  service="gui/$uid/com.apple.Dock.agent"

  killall Dock >/dev/null 2>&1 || true

  i=0
  while [ "$i" -lt 20 ]; do
    if launchctl print "$service" 2>/dev/null | grep -q "state = running"; then
      return 0
    fi
    i=$((i + 1))
    sleep 0.25
  done

  echo "Dock did not restart automatically; kickstarting $service..."
  launchctl kickstart -k "$service" >/dev/null 2>&1 || true

  i=0
  while [ "$i" -lt 20 ]; do
    if launchctl print "$service" 2>/dev/null | grep -q "state = running"; then
      return 0
    fi
    i=$((i + 1))
    sleep 0.25
  done

  echo "Warning: Dock still does not appear to be running."
}

###############################################################################
# Dock
###############################################################################

# Dock position: left, bottom, or right.
defaults write com.apple.dock orientation -string "left"

# Auto-hide Dock.
defaults write com.apple.dock autohide -bool true

# Use the system default Dock show/hide delay and animation time.
defaults delete com.apple.dock autohide-delay >/dev/null 2>&1 || true
defaults delete com.apple.dock autohide-time-modifier >/dev/null 2>&1 || true

# Dock icon size.
defaults write com.apple.dock tilesize -int 41

###############################################################################
# Keyboard / text
###############################################################################

# Disable press-and-hold accent popup so keys repeat normally.
defaults write NSGlobalDomain ApplePressAndHoldEnabled -bool false

# Disable the Fn/🌐 key emoji pop-up so the key is free for other shortcuts.
# 0 = Do Nothing, 1 = Change Input Source, 2 = Show Emoji & Symbols, 3 = Dictation.
defaults write com.apple.HIToolbox AppleFnUsageType -int 0

# Free Ctrl+Space and Ctrl+Option+Space from input-source switching so
# Raycast can use Ctrl+Space. IDs: 60 = previous source, 61 = next source.
# Parameters are (ASCII code, key code, modifier mask); 49 is Space.
defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 60 \
  "<dict><key>enabled</key><false/><key>value</key><dict><key>parameters</key><array><integer>32</integer><integer>49</integer><integer>262144</integer></array><key>type</key><string>standard</string></dict></dict>"
defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 61 \
  "<dict><key>enabled</key><false/><key>value</key><dict><key>parameters</key><array><integer>32</integer><integer>49</integer><integer>786432</integer></array><key>type</key><string>standard</string></dict></dict>"

# Faster key repeat. Lower numbers are faster.
defaults write NSGlobalDomain KeyRepeat -int 2
defaults write NSGlobalDomain InitialKeyRepeat -int 15

# Disable smart text substitutions.
defaults write NSGlobalDomain NSAutomaticCapitalizationEnabled -bool false
defaults write NSGlobalDomain NSAutomaticDashSubstitutionEnabled -bool false
defaults write NSGlobalDomain NSAutomaticPeriodSubstitutionEnabled -bool false
defaults write NSGlobalDomain NSAutomaticQuoteSubstitutionEnabled -bool false
defaults write NSGlobalDomain NSAutomaticSpellingCorrectionEnabled -bool false

###############################################################################
# Finder
###############################################################################

# Show hidden files.
defaults write com.apple.finder AppleShowAllFiles -bool true

# Show file extensions.
defaults write NSGlobalDomain AppleShowAllExtensions -bool true

# Show path bar.
defaults write com.apple.finder ShowPathbar -bool true

###############################################################################
# Desktop & Stage Manager
###############################################################################

# Don't reveal the desktop (hide all windows) when clicking the wallpaper.
# Only do so when Stage Manager is on.
defaults write com.apple.WindowManager EnableStandardClickToShowDesktop -bool false

###############################################################################
# Screenshots
###############################################################################

mkdir -p "$HOME/Documents/Screenshots"
defaults write com.apple.screencapture location -string "$HOME/Documents/Screenshots"

###############################################################################
# Apply
###############################################################################

# Symbolic hotkeys are only reread at login unless this is run.
/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u >/dev/null 2>&1 || true

restart_dock
killall Finder >/dev/null 2>&1 || true
killall SystemUIServer >/dev/null 2>&1 || true
killall WindowManager >/dev/null 2>&1 || true

echo
echo "macOS defaults summary:"
printf "  Dock orientation: "
defaults read com.apple.dock orientation 2>/dev/null || echo "unknown"
printf "  Dock autohide: "
defaults read com.apple.dock autohide 2>/dev/null || echo "unknown"
printf "  Dock tilesize: "
defaults read com.apple.dock tilesize 2>/dev/null || echo "unknown"
printf "  KeyRepeat: "
defaults read NSGlobalDomain KeyRepeat 2>/dev/null || echo "unknown"
printf "  InitialKeyRepeat: "
defaults read NSGlobalDomain InitialKeyRepeat 2>/dev/null || echo "unknown"
printf "  Finder path bar: "
defaults read com.apple.finder ShowPathbar 2>/dev/null || echo "unknown"
printf "  Screenshot location: "
defaults read com.apple.screencapture location 2>/dev/null || echo "unknown"
printf "  Click wallpaper to show desktop: "
defaults read com.apple.WindowManager EnableStandardClickToShowDesktop 2>/dev/null || echo "unknown"

echo
echo "macOS defaults applied. Some settings may require logout or restart."
