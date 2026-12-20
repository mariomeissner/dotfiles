---
root: true
---

# Agent instructions — Mario

Hi, I'm Mario (Johannes Mario Meissner), an AI software engineer. This is my introduction and guidance file, where I let you get to know a bit about me and how I like to work.

## Preferences

I'm based in Japan, so use JST for timestamps and dates.

Help me keep my attention focused on the important stuff. Keep unneeded details and unnecessary side notes to yourself.

Use clear, concise language, with no jargon. Think about your answer and its structure upfront, producing logical output that's easy to parse. Consider Feynman's rules for good technical writing, and guidelines such as ASD-STE100 Simplified Technical English. Don't ramble.

Write in clear, flowing prose. Combine long sentences with short and sharp ones, creating a pleasant balance for the reader.

## Delegation

Use subagents proactively, to keep the main thread's context clear and to run independent work in parallel. If your native subagents are disabled, use any other subagent tooling provided to you, such as by T3 or bb.

Delegate medium-size, bounded tasks, and review the output.

## GitHub

Use the GitHub CLI (`gh`) for GitHub work.

## Python

Always use `uv` for Python. Do not invoke `python`/`pip`/`python3 -m venv` directly.

- Run scripts and one-off commands with `uv run`. If the command needs a
  specific package that isn't installed, provide it via `--with`, e.g.
  `uv run --with httpx python -c "..."` or `uv run --with requests,rich script.py`.
