# GoogleAIProBar

A lightweight native macOS menu bar app (SwiftUI) that puts **all Google AI Pro subscription benefits, monthly credits, expiry rules, and live usage dashboards** in one place — and exports an **AI-readable JSON snapshot** so Claude, Codex, Antigravity, and ChatGPT can answer questions about your limits directly.

## Features

- **Menu Bar Popover + Full Dashboard Window**
  - Live figures for your Flow credits, Colab compute units, Cloud credits, API usage and storage, a reset countdown read from Flow, and one-click links to Gemini, Flow, Vids, and Colab.
  - Full dashboard with sidebar navigation and a complete catalog of Google AI Pro perks.
- **6 Embedded Live Usage Tabs (Single Shared Google Session)**
  - Sign in to Google once inside the app — all tabs share `WKWebsiteDataStore.default()`:
    - **Flow Credits (1,000/mo)** — `flow.google.com` (account panel)
    - **AI Credits (top-up)** — `one.google.com/ai/activity`
    - **Colab Compute Units** — `colab.research.google.com` (Runtime → View resources)
    - **Cloud Credits ($10/mo)** — `console.cloud.google.com/billing`
    - **AI Studio Usage** — `aistudio.google.com/usage`
    - **Google One Storage** — `one.google.com/storage`
- **Expiry & Reset Rules at a Glance**
  - **Expires monthly:** 1,000 Flow credits, Google Vids (500s Veo clips + 25 AI avatars). Google does not show a remaining amount for Vids, so the app lists the allowance only.
  - **90-day rollover:** Google Colab (200 compute units per month).
  - **12-month rollover:** $10/mo Google Cloud / Gemini API credits (accumulates, oldest spent first).
  - **Rolling quotas:** Antigravity (5h/weekly), Gemini App, Deep Research, NotebookLM, Gemini CLI, Code Assist, Jules.
  - **No expiry:** Google One 5 TB storage (+5 family members), Workspace AI, Firebase Studio, Google Home Premium, Google Meet Premium, YouTube Premium Lite.
- **AI-Readable Snapshot & Skills (`~/.google-ai-pro-bar/status.json`)**
  - Exports recognised figures (`metrics`), the visible page text, your reset countdown, notes and the full benefit/expiry catalog. Never cookies or credentials; e-mail addresses and billing account IDs are removed.
  - Syncs on launch and hourly in hidden pages, so the tabs you are using are never reloaded. If a page cannot be read, the last good figures stay, marked with their own time.
  - Includes ready-to-use skills for **Claude Code / Antigravity / Codex** (`skills/claude-code/google-ai-pro-bar/SKILL.md`) and **ChatGPT** (`skills/chatgpt/INSTRUCTIONS.md`), plus a one-click **Copy for AI** button.

## Requirements

- macOS 14 (Sonoma) or newer
- Xcode Command Line Tools / Swift 5.9+

## Build & Run

```bash
git clone https://github.com/jayjaybagus/google-ai-pro-bar.git
cd google-ai-pro-bar
./build_app.sh
open build/GoogleAIProBar.app
```

To install permanently in Applications:

```bash
cp -R build/GoogleAIProBar.app /Applications/
```

While developing, `./build_app.sh --restart` runs the tests, builds, and replaces the running app.

## Triggering a Sync from Scripts and AI Assistants

```bash
~/.google-ai-pro-bar/sync
```

The app writes this shortcut on launch. It starts the app if needed, waits for the sync (about 10–20 s) and prints the snapshot as JSON. Exit code `0`: all pages read, `2`: some pages not read (see `problem`), `3`: no response. Optional: `--timeout SECONDS` (default 120).

## Installing the AI Skill (Claude Code / Antigravity / Codex)

```bash
mkdir -p ~/.agents/skills/google-ai-pro-bar ~/.claude/skills/google-ai-pro-bar
cp skills/claude-code/google-ai-pro-bar/SKILL.md ~/.agents/skills/google-ai-pro-bar/SKILL.md
cp skills/claude-code/google-ai-pro-bar/SKILL.md ~/.claude/skills/google-ai-pro-bar/SKILL.md
```

Then just ask your AI assistant:
> *"Check my Google AI Pro limits and tell me what expires soon."*

## Privacy

Everything runs 100% locally on your Mac. The app does not send any data to third-party servers. Google login sessions stay inside Apple's standard `WKWebsiteDataStore`. The snapshot folder is readable by your user account only.

## License

MIT — see [LICENSE](LICENSE).
