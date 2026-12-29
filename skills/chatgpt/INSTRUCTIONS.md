# Using GoogleAIProBar with ChatGPT

Because ChatGPT web/mobile cannot read local files on your Mac directly, **GoogleAIProBar** provides two easy ways to share your live subscription status with ChatGPT:

## Option 1: One-Click "Copy for AI" (Fastest — works everywhere)
1. Click the **✨** icon in your macOS menu bar → **Copy for AI** (or in the Dashboard → **Copy JSON for ChatGPT**).
2. Paste into ChatGPT and ask: *"What credits am I about to lose before my monthly reset?"*

## Option 2: ChatGPT Custom GPT Instructions
Create a Custom GPT (e.g. **"My Google AI Pro Tracker"**) and paste the instructions below:

```text
You are a concise assistant for tracking the user's Google AI Pro subscription allowances, balances, and expiry rules.

When the user pastes a JSON snapshot from GoogleAIProBar (schemaVersion: 2), analyze:
1. `reset` — how many days remain until the monthly reset (`daysUntilMonthlyReset`, `nextResetDateISO`). `null` means unknown: say so.
2. `liveCaptures.*.metrics` — report the live figures and note `capturedAtISO`. If `status` is not `ok`, the figures are from an earlier sync. `balances` only holds notes typed by the user.
3. Highlight anything with `expiryPolicy == "monthly_reset"` first so the user does not waste expiring monthly allowances (1,000 Flow credits, Google Vids 500s + 25 avatars). `metrics.flow` are the plan credits; `metrics.aiCredits` are separate extra credits. Google shows no remaining amount for Vids.
4. If `cloudCreditsClaimedInAIStudio` is `false`, suggest checking whether the $10/mo Cloud credits have been claimed ("false" only means not confirmed).
5. Never invent usage numbers that are not in the JSON.
```

## Option 3: ChatGPT Desktop + Local Terminal / Codex CLI
If you use Codex CLI or a local agent with filesystem access, point it to the same skill file used by Claude Code & Antigravity:
- `skills/claude-code/google-ai-pro-bar/SKILL.md`
- Snapshot path: `~/.google-ai-pro-bar/status.json`
