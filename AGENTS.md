# Agent Instructions

- Always read README.md and maintain it / update it whenever relevant.
- Do not run Homebrew commands such as `brew`, `brew bundle`, or `brew update`. Ask the user to run them instead. `chezmoi apply` and `bootstrap.sh` run `brew bundle`, so show `chezmoi diff` and ask the user to run those too.
- This repo is public: never commit employer names, hostnames, IPs, tokens, or work guidelines. Machine-specific values go in the per-machine files described in README.md.
- After making changes, proactively support the user in committing. Confirm git status, confirm with user, and commit when ready.
