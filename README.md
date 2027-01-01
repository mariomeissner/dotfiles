# Dotfiles

Personal dotfiles for macOS on Apple Silicon and [Omarchy](https://omarchy.org/)
Linux, managed with [chezmoi](https://www.chezmoi.io/). One source tree serves
both: templates branch on `.chezmoi.os`, and `.chezmoiignore` skips files per
OS. See [Omarchy Linux](#omarchy-linux) for what differs there. Intel Macs are
not supported.

These dotfiles are public for transparency and portability, but they are tuned
for my own machines. Review the source before applying it elsewhere.

The setup favors explicit, reviewable changes: inspect drift with `chezmoi diff`,
then apply intentionally.

## What This Manages

- Homebrew formulae and casks via `Brewfile` (macOS)
- Arch packages via `packages-linux.txt` (Omarchy Linux)
- zsh login and interactive shell setup (macOS)
- A bash layer on top of Omarchy's defaults (Omarchy Linux)
- Shared shell aliases for both
- Git identity and default behavior
- SSH client defaults for GitHub, optionally through the 1Password SSH agent
- zsh plugins via Antidote
- Starship prompt configuration
- Node LTS via `mise`
- Python tooling via `uv`
- Ghostty terminal appearance
- Tinycast launcher, clipboard and window-management settings
- Shared AI guidelines for Claude Code, Codex, OpenCode, Grok and OMP
- Selected macOS defaults
- Dock setup
- A small set of personal helper scripts
- Empty per-machine files for local customisation
- Karabiner-Elements JIS→ANSI remaps, with Control and Caps Lock swapped so
  the Hyper key sits in the US position (opt-in via `enableKarabiner`)
- Cloud, Kubernetes and CI command-line tools (opt-in via `enableWorkTools`)
- Touch ID for sudo (opt-in via `enableTouchIdSudo`)

## Quick Start

On a new machine, run:

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/mariomeissner/dotfiles/main/bootstrap.sh)"
```

`bootstrap.sh` walks through every step and is safe to re-run: each step
checks whether it is already done and skips or resumes.

1. Apple's command line tools, which Git needs. It waits for the installer
   (macOS).
2. chezmoi, installed to `~/.local/bin`.
3. `chezmoi init` over HTTPS, so setup never depends on an SSH key. It asks
   for your Git name and email, whether to use the 1Password SSH agent, sign
   commits, and use Touch ID for sudo.
4. `chezmoi status`, an optional full diff, and a confirmation before
   `chezmoi apply`. Apply installs Homebrew, the Brewfile and the agent CLIs.
   With `enableTouchIdSudo` it sets up Touch ID for sudo first (you approve
   the sudo step), so the installs ask for a touch, not a password.
5. One pause for 1Password: sign in, set up your browser and its 1Password
   extension, and (with `use1PasswordSSH`) turn on the SSH agent and create a
   key.
6. `gh auth login` with the `admin:public_key` scope that uploading SSH keys
   needs.
7. SSH for GitHub. It adds GitHub's host keys, and with `use1PasswordSSH` it
   writes the 1Password key's public half to `~/.ssh/github.pub` and adds it
   to GitHub.
8. Claude Code settings and the shared AI guidelines.
9. Herdr's agent integrations, when `enableHerdr` is on.
10. Touch ID for sudo again, if enabled, to add `pam-reattach` once it is
    installed.
11. The health check, then a list of what is left for you.

It pauses with instructions when it needs you, for example to sign in to
1Password. On Linux it skips the macOS steps.

### Without the bootstrap

On macOS, install Apple's command line tools first (`xcode-select --install`)
and wait for them to finish. Then install chezmoi into `~/.local/bin`, which
is not on `PATH` until the dotfiles are applied, and preview before applying:

```sh
sh -c "$(curl -fsLS https://get.chezmoi.io/lb)" -- -b "$HOME/.local/bin"
~/.local/bin/chezmoi init mariomeissner/dotfiles
~/.local/bin/chezmoi diff
~/.local/bin/chezmoi apply
```

## Normal Workflow

Edit dotfiles in the source repo:

```sh
chezmoi cd
```

Preview and apply changes:

```sh
chezmoi diff
chezmoi apply
```

Update an existing machine from the repo:

```sh
chezmoi update
```

Common tasks are in the `justfile` (run `just` in the source repo to list
them):

- `just check`: the health check.
- `just diff`: `chezmoi diff`.
- `just lint`: shellcheck on the scripts and on every rendered hook.
- `just doctor`: `chezmoi doctor` plus AI guideline drift.
- `just seed`: seed Claude settings and resync AI guidelines.

If an app or manual edit changes a live file, preview the drift before importing
it into the repo:

```sh
chezmoi diff ~/.zprofile
chezmoi add --dry-run --verbose ~/.zprofile
chezmoi add ~/.zprofile
chezmoi cd
git diff -- dot_zprofile
```

If `chezmoi diff` shows a manual change you care about, stop and reconcile it.
Either incorporate it into the source repo, move it to a
[per-machine file](#per-machine-files), or discard it.

Re-running `chezmoi init` is safe. It keeps everything already saved in
`~/.config/chezmoi/chezmoi.toml` (every `[data]` value, nested tables, and
other sections such as `[diff]` or `[git]`), and asks again only for missing
answers. Comments in that file are not kept. `chezmoi init --prompt` asks
every question again.

## Repository Layout

- `bootstrap.sh`: one-command setup (not copied into `$HOME`).
- `justfile`: common tasks (not copied into `$HOME`).
- `Brewfile`: Homebrew CLI tools and apps (macOS).
- `packages-linux.txt`: official Arch packages (Omarchy Linux).
- `dot_gitconfig.tmpl`: Git identity and default behavior.
- `private_dot_ssh/private_config.tmpl`: SSH client defaults.
- `dot_zprofile`: login-shell Homebrew and environment setup.
- `dot_zshrc`: interactive zsh setup (macOS).
- `dot_bashrc`: Omarchy's stock `~/.bashrc` plus a personal layer (Linux).
- `private_dot_config/shell/aliases.sh`: aliases shared by zsh and bash.
- `agents/`: the personal AI guidelines (`rules/`) and their generator
  (`sync.sh`, installed as `agents-sync`).
- `create_*` files: empty per-machine files, created once and never managed.
- `apps/`: app settings that chezmoi links to in place (Tinycast).
- `dot_zsh_plugins.txt`: Antidote plugin list.
- `private_dot_config/`: managed files under `~/.config/`.
- `dot_local/`: managed files under `~/.local/`.
- `scripts/vendor-installers/`: idempotent installers for tools that manage
  their own binaries outside Homebrew.
- `scripts/lib.sh`: shared shell helpers (Homebrew environment, Dock restart).
- `scripts/`: helper scripts run manually or by chezmoi hooks.
- `run_*`: chezmoi scripts and hooks.

## Chezmoi Hooks

Chezmoi script prefixes control when setup scripts run:

- `run_once_before_*`: run once before applying files. This repo uses this to
  install Homebrew if it is missing.
- `run_onchange_*`: run when the rendered script changes. These hooks include
  checksums of their inputs, so changes to files like `Brewfile`, mise config,
  macOS defaults, or Dock setup trigger the relevant command again.

Current hooks:

- `run_once_before_00_install-homebrew.sh.tmpl`: install Homebrew if needed
  (macOS only, Apple Silicon only).
- `run_onchange_before_05_create-dirs.sh.tmpl`: create `herdrDefaultCwd` (only when
  `enableHerdr` is on).
- `run_onchange_10_packages.sh.tmpl`: run `brew bundle` on macOS, or
  `omarchy pkg add` with `packages-linux.txt` on Linux. It passes
  `enableKarabiner`, `enableTouchIdSudo` and `enableWorkTools` to the
  Brewfile, which installs Karabiner-Elements, pam-reattach and the work
  tools only when they are on.
- `run_onchange_15_mise-install.sh.tmpl`: run `mise install`.
- `run_onchange_20_macos-defaults.sh.tmpl`: apply selected macOS defaults
  (macOS only).
- `run_onchange_30_dock.sh.tmpl`: add this repo's apps to the Dock (macOS
  only; skipped when `enableDock` is off).
- `run_onchange_35_vendor-installers.sh.tmpl`: run idempotent installers for
  vendor-managed tools. On macOS it tries every installer, then fails if any
  failed, so the next apply retries.
- `run_onchange_40_yt-to-gobby.sh.tmpl`: prepare helper-script dependencies
  (only when `enableYtToGobby` is set; otherwise renders empty and is skipped).
- `run_onchange_after_45_tinycast.sh.tmpl`: turn on Tinycast's settings file
  and add its custom commands (macOS only).
- `run_onchange_after_50_agents-sync.sh.tmpl`: regenerate each agent's
  guidelines when the personal rules or the generator change.

The macOS defaults and Dock hooks restart Dock after changing preferences or
items. They verify the `com.apple.Dock.agent` launch service comes back and
kickstart it if launchd leaves it stopped.

## Installed Tools

Command-line tools:

- `chezmoi`: manages these dotfiles and applies them to `$HOME`.
- `git`: provides version control.
- `gh`: manages GitHub auth, repositories, pull requests, and SSH keys from the terminal.
- `curl`: fetches URLs and installer scripts.
- `wget`: downloads files from the web.
- `jq`: queries and transforms JSON.
- `rg`: searches text quickly.
- `fd`: finds files with a modern interface.
- `fzf`: provides fuzzy selection for files, history, and command output.
- `tree`: prints directory trees.
- `bat`: previews files with syntax highlighting.
- `eza`: lists files with modern formatting.
- `zoxide`: jumps to frequently used directories.
- `tmux`: runs persistent terminal sessions.
- `git-delta`: renders readable, syntax-highlighted Git diffs.
- `direnv`: loads reviewed per-project environment variables.
- `just`: runs project commands from `justfile` recipes.
- `hyperfine`: benchmarks shell commands.
- `btop`: monitors CPU, memory, disk, and processes.
- `dust`: summarizes disk usage by directory.
- `dua`: inspects disk usage interactively.
- `yazi`: browses files from the terminal.
- `shellcheck`: lints shell scripts (`just lint`).
- `starship`: renders the shell prompt.
- `antidote`: manages zsh plugins.
- `uv`: manages Python tools and project environments. Its cache stays in
  the default `~/.cache/uv`; `scripts/seed-claude.sh` lets the Claude and
  Codex sandboxes write there.
- `mise`: manages runtime versions such as Node.
- `pnpm`: manages JavaScript packages.
- `yt-dlp`: downloads video and metadata for personal workflows.
- `mas`: installs Mac App Store apps when authenticated.
- `dockutil`: updates the macOS Dock.

Vendor-managed command-line tools:

- Claude Code: installed with Anthropic's native installer instead of Homebrew
  because the native channel updates faster. The installer owns
  `~/.local/bin/claude` and `~/.local/share/claude/`; user settings and history
  live under `~/.claude/`. This repo does not manage `~/.claude` with chezmoi.
  `sh scripts/seed-claude.sh` writes baseline settings and the status line,
  merging into an existing `settings.json` (existing values win). It also
  lets the Claude and Codex sandboxes write to the uv cache, and keeps Claude
  session history for a year instead of the default 30 days.
- Codex CLI, Grok CLI, OMP and (with `enableHerdr`) Herdr: installed with
  their official standalone installers. Their binaries live in `~/.local/bin`, ahead of application or
  package-manager copies on `PATH`. The installer hook bootstraps a missing
  binary but does not update an existing installation. The wrappers suppress
  installer-generated shell startup blocks because this repo exclusively owns
  `~/.zprofile` and `~/.zshrc`. Use `herdr update`, `codex update`,
  `grok update`, and `omp update` for their ongoing updates.
- Coding-agent CLI home directories are app state, not chezmoi targets. This
  applies to Claude Code, Codex, Grok, OMP, and similar tools added later. Keep
  their settings, memory, skills, plugins, histories, hooks, and generated
  integration files out of managed dotfiles; use explicit seed scripts for
  first-machine setup instead. Guidelines are the exception: see
  [AI guidelines](#ai-guidelines).
- Herdr integrations (only with `enableHerdr`; see [Herdr](#herdr)): generated
  by Herdr itself, not vendored in this repo.
  Run `herdr update`, then `herdr integration install claude` and
  `herdr integration install codex` after Herdr reports outdated integrations.
  For Grok and OMP, run `herdr integration install grok` and
  `herdr integration install omp`; `herdr integration status` shows which are
  current. Herdr adds its SessionStart hook to `~/.claude/settings.json`; the
  Claude seed merges into that file in either order. Files such as
  `~/.claude/hooks/herdr-agent-state.sh`, `~/.codex/herdr-agent-state.sh`,
  and `~/.codex/hooks.json` are Herdr-owned generated files.

To add another vendor-managed tool, create an idempotent installer under
`scripts/vendor-installers/`, then add a checksum line for it to
`run_onchange_35_vendor-installers.sh.tmpl` so chezmoi reruns the installer
group when that script changes. These scripts should install missing tools and
leave ongoing updates to the vendor tool itself when possible.

Applications:

- Google Chrome: primary browser.
- Ardia: second browser (open-source Chromium browser, from its own Homebrew
  tap `ardia-browser/tap`).
- Visual Studio Code: editor.
- Grok Build (formerly Cursor; cask `grok-build-app`): AI-assisted editor.
- T3 Code (cask `t3-code`) and Raycast Agents (cask `raycast-agents`, standalone,
  not the Raycast launcher): GUIs for coding agents.
- Ghostty: terminal emulator.
- Tinycast: launcher, clipboard history and window management (replaces
  Raycast and Magnet).
- Notion: notes and workspace app.
- Obsidian: local Markdown knowledge base.
- Slack: team chat.
- Zoom: video calls.
- Figma: design tool.
- 1Password: password manager and SSH agent.
- 1Password CLI: command-line access to 1Password (`op run`).
- AltTab: window switcher.
- Mos: mouse scrolling helper.
- Finicky: routes links to a browser or app. Its rules stay in an unmanaged
  `~/.finicky.js`.
- Spotify: music.
- OpenUsage: usage tracker for coding agents.
- OrbStack: local containers and Linux machines.
- Karabiner-Elements: only with `enableKarabiner`.

Fonts:

- Fira Code Nerd Font: coding font with icon glyphs.
- Geist Mono Nerd Font: coding font with icon glyphs.
- Mononoki Nerd Font: coding font with icon glyphs.
- BIZ UDGothic: Ghostty's Japanese fallback. macOS only ships it as an
  on-demand download, so the Brewfile installs it.

## Manual Setup

Some setup remains intentionally manual:

- Apple ID / App Store login
- iCloud
- Touch ID enrolment
- Privacy permissions such as Accessibility (Tinycast, AltTab, Mos), Screen
  Recording, and Full Disk Access
- Sign-ins: 1Password, browsers, Slack, Notion, Zoom
- 1Password SSH agent and SSH key (the bootstrap explains the steps)
- App-specific settings for editors and browsers
- Ardia: no settings file is managed here. Turn on **Settings › General ›
  Sync** (free, end-to-end encrypted files in iCloud Drive › Ardia Sync, no
  account) and sync Pinned Tabs and Groups, Extensions, Bookmarks and
  Settings; leave Passwords off (1Password handles them). On a new Mac, enter
  the 24-word recovery phrase from **Connect Another Device…**. On the work
  Mac, sync only the personal profile.

## GitHub SSH Key

GitHub HTTPS URLs are not globally rewritten to SSH. Use an explicit SSH URL,
such as `git@github.com:owner/repository.git`, for repositories that should
authenticate with an SSH key. HTTPS through gh's token works everywhere,
never prompts, and needs no key; the bootstrap clones this repo that way.

There are two modes, chosen by `use1PasswordSSH` at `chezmoi init`.

**1Password (recommended):** the private key lives in 1Password and never
touches the disk. `~/.ssh/config` points GitHub at the 1Password agent with
`IdentityFile ~/.ssh/github.pub` (the public half) and `IdentitiesOnly`. The
bootstrap writes that file and adds it to GitHub. See [1Password](#1password).

**On-disk key (default):** the managed config uses `~/.ssh/id_ed25519`.
Create it manually:

```sh
mkdir -p ~/.ssh
chmod 700 ~/.ssh
ssh-keygen -t ed25519 -C "$(git config --global user.email)" -f ~/.ssh/id_ed25519
ssh-add --apple-use-keychain ~/.ssh/id_ed25519   # macOS; on Linux: ssh-add ~/.ssh/id_ed25519
```

Add the public key to GitHub. Uploading keys needs the `admin:public_key`
scope, which a plain `gh auth login` does not request:

```sh
gh auth login -h github.com -p https -w -s admin:public_key
# or, if already logged in: gh auth refresh -h github.com -s admin:public_key
gh ssh-key add ~/.ssh/id_ed25519.pub --title "$(hostname)-$(date +%Y-%m-%d)"
ssh -T git@github.com
```

Keep private host aliases, raw IPs, temporary keys, and machine-specific SSH
overrides in `~/.ssh/config.local`, which the managed SSH config includes
first.

## 1Password

`use1PasswordSSH`, asked for by `chezmoi init` and off by default, sends SSH
to GitHub through the 1Password agent. On macOS the socket is
`~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock`; on Linux
it is `~/.1password/agent.sock`. To turn it on later, run
`chezmoi init --prompt` (or edit `~/.config/chezmoi/chezmoi.toml`), then
`chezmoi apply` and rerun the bootstrap to set up the key.

1Password asks for approval when an app first uses a key, and asks again
after 1Password locks. In 1Password > Settings > Developer, asking for
approval per application (not per terminal session) and remembering approval
until 1Password locks keeps prompts rare.

Tested on the personal Mac (December 2026) from a background shell, the way
a coding agent runs:

| | 1Password unlocked | 1Password locked, prompt unanswered |
|---|---|---|
| SSH to GitHub | works, no prompt | fails after ~5 s ("agent refused operation") |
| Commit signed by 1Password | works, no prompt | fails after ~1 s, no commit written |
| HTTPS with gh's token | works | works |

Background work fails fast rather than hanging, but anything that needs the
1Password key fails while 1Password is locked. So gh's `git_protocol` is
always HTTPS (clones made with `gh repo clone` push with gh's token and never
need 1Password), and commits are not signed: signing would break agents'
commits on every lock. SSH through 1Password remains available for remotes
you set to `git@github.com:` yourself.

Secrets are not part of `chezmoi apply`, so applying never needs an unlocked
vault. Load them per command with `op run` and `op://` references, for
example:

```sh
# .env.op (safe to commit: references only)
OPENAI_API_KEY=op://Personal/OpenAI/credential

op run --env-file=.env.op -- some-command
```

## Per-Machine Files

The repo is shared by every machine, personal and work. Each machine adapts
through three unmanaged files. chezmoi creates them once, nearly empty, and
never touches them again. Everything works when they are missing.

| Purpose | File | Loaded by |
|---|---|---|
| Shell | `~/.config/shell/local.sh` | sourced last by `~/.zshrc` and `~/.bashrc` |
| Git | `~/.config/git/local` | `[include]` at the end of `~/.gitconfig` |
| SSH | `~/.ssh/config.local` | `Include` near the top of `~/.ssh/config` |

Values that templates use, such as `herdrDefaultCwd`, have one default in
`.chezmoidata.toml`; override them per machine under `[data]` in
`~/.config/chezmoi/chezmoi.toml`.

### Several Git identities on one machine

`chezmoi init` sets one default identity per machine. To use a different email
for some repositories, add rules to `~/.config/git/local`, for example on a
work machine whose default is the work address:

```ini
# Personal repositories use the personal address, wherever they are cloned.
[includeIf "hasconfig:remote.*.url:https://github.com/your-user/**"]
    path = ~/.config/git/personal
[includeIf "hasconfig:remote.*.url:git@github.com:your-user/**"]
    path = ~/.config/git/personal
# A new repository has no remote yet; this folder rule covers it.
[includeIf "gitdir:~/Projects/personal/"]
    path = ~/.config/git/personal
```

```ini
# ~/.config/git/personal
[user]
    email = you@example.com
```

With one GitHub account, add and verify each email under GitHub > Settings >
Emails, so commits from both link to your profile. `just check` prints the
email Git would use in the current repository.

## AI Guidelines

Guidelines are built from layers. A layer is a folder with a `rules/`
directory of Markdown files, linked into `~/.config/agents/layers.d/`. This
repo links its own `agents/` folder there as `10-personal`. Another repo, such
as a private work repo, adds a layer by linking its own folder with a later
name, for example `50-work`. A machine-only layer works the same way.

`agents-sync` joins the linked layers in name order and writes one file per
installed agent:

| Agent | File |
|---|---|
| Claude Code | `~/.claude/CLAUDE.md` |
| Codex | `~/.codex/AGENTS.md` |
| OpenCode | `~/.config/opencode/AGENTS.md` |
| Grok | `~/.grok/AGENTS.md` |
| OMP | `~/.omp/agent/AGENTS.md` |

These files are generated copies, so run `agents-sync` after editing a rule.
`chezmoi apply` runs it when the personal rules change, and
`agents-sync --check` (also in `just doctor` and `just check`) reports a file
that is missing or stale. A rule file whose front matter names `targets`
reaches only those agents; `rules/90-omp.md` is for OMP alone.

`agents-sync` runs a pinned [rulesync](https://github.com/dyoshikawa/rulesync)
through `npx`, so it needs Node. It overwrites the files above without a
backup, and replaces a symlink left there by an older setup.

`~/.config/agents/local.md` from the previous design is no longer read. Move
anything you still want into a layer, then delete it.

## Tinycast

`~/.config/tinycast/settings.json` is a symlink to
`apps/tinycast/settings.json` in this repo. Tinycast rewrites that file on
every settings change and keeps the symlink, so changes made in the app show
up as a `git diff` in the source repo: commit or discard them. Keys the file
leaves out keep the app's own values.

`chezmoi apply` runs `scripts/tinycast.js`, which turns on the settings file
(Settings > Backup > Settings File) so Tinycast imports it at its next launch.
After that, edits in either place sync both ways; Tinycast writes the file back
(listing every setting) the next time you change something in the app. The file
must stay strict JSON (no comments).

Tinycast keeps custom commands and their shortcuts out of the settings file, so
`scripts/tinycast.js` also writes those into Tinycast's preferences. To add
one, edit `COMMANDS` there. It keeps commands made in the app, but it does not
copy them back to this repo. If Tinycast is open, quit and reopen it to load
the change. Tinycast does not document this format, so an update could break it
(written for 0.23.0).

Current choices: Option+Space opens the launcher, clipboard history keeps 30
days and skips password managers, and nothing shows in the menu bar (no icon,
no next meeting). Window shortcuts follow Magnet's layout, which Tinycast
replaces: Ctrl+Option + arrows for halves, U/I/J/K quarters, D/F/G thirds,
E/T two-thirds, Return to maximise, C to center, Delete to restore, and
Ctrl+Option+Cmd + Left/Right to move to the previous/next display. Command
names come from Tinycast's `WindowCommand.swift`; a command the file leaves
out of `windowManagement.shortcuts` is unbound. Tinycast needs Accessibility
permission (System Settings > Privacy & Security) to move windows.

Caps Lock is the Hyper key (Ctrl+Option+Cmd+Shift while held; a tap on its own
does nothing). Hyper + Escape turns Caps Lock on or off, through
`~/.local/bin/toggle-caps-lock`. Hyper + a letter opens or switches to an app:

| Key | App | Key | App |
|---|---|---|---|
| A | Ardia | S | Slack |
| B | Chrome | P | 1Password |
| C | Claude | F | Finder |
| D | T3 Code | V | VS Code |
| T | Ghostty | G | Grok Bot |
| R | Reminders | N | Notes |
| L | Linear | E | Grok Build (Cursor) |
| K | Raycast Agents | M | Spotify |

`applications.apps` keys them by bundle ID. Tinycast keeps a shortcut for an
app that is not installed yet and applies it once the app appears (quit and
reopen Tinycast if it doesn't pick a new app up). An installed app the file
leaves out loses its shortcut.

## Herdr

Herdr (an agent multiplexer) is opt-in and off by default. With
`enableHerdr = true` under `[data]` in `~/.config/chezmoi/chezmoi.toml`,
`chezmoi apply` installs it into `~/.local/bin`, manages
`~/.config/herdr/config.toml`, and creates `herdrDefaultCwd`; the bootstrap
then installs its Claude, Codex, Grok and OMP integrations.

### Before enabling it on the next Mac

It was installed once on the personal Mac and then removed before it was
used, so these are still open:

1. Set `enableHerdr = true`, run `chezmoi apply`, then rerun `bootstrap.sh`.
   Check `herdr integration status` shows claude, codex, grok and omp as
   current.
2. Herdr's Claude integration adds a SessionStart hook to
   `~/.claude/settings.json`, and its Codex integration creates
   `~/.codex/config.toml` (`[features] hooks = true`) and `~/.codex/hooks.json`.
   Check those don't clash with your own settings; `herdr integration
   uninstall <agent>` removes the hooks again (it leaves Codex's
   `config.toml`).
3. Optionally repeat the 1Password test from a Herdr pane (see
   [1Password](#1password)); it was run from a background shell, not Herdr.
4. Review `private_dot_config/herdr/config.toml.tmpl` against the current
   Herdr release (it was written for v0.9).
5. On Omarchy, Herdr comes from pacman; the health check only requires it
   when `enableHerdr` is on.

## Touch ID For Sudo

`enableTouchIdSudo` (asked at init on macOS) installs `pam-reattach`, which
makes Touch ID work inside tmux and Herdr. The bootstrap shows the lines and
asks before writing `/etc/pam.d/sudo_local` with sudo. That file survives macOS
updates. It is never written by `chezmoi apply`.

The bootstrap writes the file before it applies, because Homebrew drops
sudo's cached password every time it starts. Without Touch ID, each cask that
needs sudo asks for the password again. After the apply it rewrites the file
once to add the `pam-reattach` line.

## Omarchy Linux

On Omarchy the repo adapts to what Omarchy already provides instead of
replacing it.

- **Shell:** stays on bash, because Omarchy's aliases, functions, and
  environment are built on it. `dot_bashrc` keeps Omarchy's stock lines and
  adds a personal layer: direnv, uv completions, pnpm, `OPENCODE_ENABLE_EXA`,
  the shared aliases, and `~/.config/shell/local.sh`. Omarchy's rc already
  initializes mise, zoxide, fzf, and starship. The zsh files are macOS-only.
- **Omarchy-owned files are not managed:** `~/.config/ghostty`,
  `~/.config/starship.toml`, and `~/.config/herdr` are generated by Omarchy
  (theme colors, a Herdr keymap mirroring its tmux config). Managing them here
  would fight theme switching and Omarchy updates.
- **Packages:** `run_onchange_10_packages.sh.tmpl` installs
  `packages-linux.txt` with `omarchy pkg add` when the list changes. Omarchy
  already ships git, gh, rg, fd, fzf, bat, eza, zoxide, starship, uv, mise,
  btop, and tmux.
- **Agent CLIs:** Claude Code and Codex come from Omarchy's agent-accounts
  wrappers, and Herdr (when `enableHerdr` is on) from pacman. The vendor installer hook only bootstraps
  tools that are missing entirely (grok and OMP), and a failing installer warns
  instead of aborting `chezmoi apply`.
- **Git:** Omarchy's `~/.config/git/config` is still read; `~/.gitconfig`
  overrides it where they overlap, including `pull.rebase = false` so `git pull`
  stays fast-forward-only as on macOS. The editor is `nvim` on Linux.
- **SSH:** `IgnoreUnknown UseKeychain` keeps the shared config valid for Linux
  OpenSSH. With `use1PasswordSSH`, the agent socket is
  `~/.1password/agent.sock`.
- **gh:** `~/.config/gh/hosts.yml` is not managed (gh rewrites it); gh keeps its
  token in gnome-keyring.
- **Bootstrap:** skips the command line tools and Touch ID steps.

## Health Check

After applying:

```sh
sh scripts/health-check.sh   # or: just check
```

The health check is read-only and checks the current OS: Homebrew, macOS
defaults, and apps on macOS; Omarchy, packages, agent CLIs, bash startup, and
SSH config parsing on Linux. On both it checks pending chezmoi changes, the
Git identity, gh login, SSH to GitHub, AI guideline drift, and (when enabled)
the 1Password agent and Touch ID for sudo. Each failure prints a suggested fix.
Required setup failures return a non-zero exit code; optional/manual items are
warnings. When yt-to-gobby or Herdr config is present on the machine, it also
verifies `HERMES_YT_HOST` is set and that Herdr's `new_cwd` directory exists.
Herdr is only checked when `enableHerdr` is on.

## Secrets And Local Configuration

This repo intentionally does not store secrets.

Machine-specific credentials, tokens, remote hosts, and private environment
values belong in the [per-machine files](#per-machine-files), or in 1Password
loaded with `op run`.

Git identity is asked for during `chezmoi init` and stored in the local chezmoi
config, not hard-coded in the managed `.gitconfig`. Init rejects empty or
placeholder values.

Chezmoi's `private_` path prefix sets restrictive file permissions on disk
(`600`); it does not hide those files from git. Keep machine-specific values in
`~/.config/chezmoi/chezmoi.toml` under `[data]`, for example:

```toml
[data]
    herdrDefaultCwd = "~/Projects/myorg"
```

## Included Utilities

Personal helper scripts live under `.local/bin/`, with supporting shell config
under `.config/zsh/custom/` (macOS).

The included `yt-to-gobby` helper expects user-provided environment values for
its upload target and is not meant to be a general-purpose public service.

It is **opt-in** and off by default. The `enableYtToGobby` flag defaults to
`false` in `.chezmoidata.toml`, so every machine skips it unless told
otherwise — including unattended bootstraps. When disabled, its files
(`.local/bin/yt-to-gobby`, `.local/share/yt-to-gobby`,
`.config/zsh/custom/yt-to-gobby.zsh`) are ignored and the dependency-install
hook renders empty.

To enable it on a personal machine, override the flag in that machine's local
`~/.config/chezmoi/chezmoi.toml` (which takes precedence over the repo
default). Applying fails with instructions if `hermesYtHost` is missing:

```toml
[data]
    enableYtToGobby = true
    hermesYtHost = "root@your.vps.ip"
```
