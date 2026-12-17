---
name: blind-playtest-qa
description: "Run fresh-player black-box blind playtests and screen readability audits using omg play and scripts/audit_hud_layout.mjs: catch missing onboarding, softlocks, overlapping HUD text, tiny unreadable labels, and mobile portrait/landscape viewport clipping."
metadata:
  ohmygame-title: "Blind Playtest QA"
  ohmygame-title-zh-CN: "盲测试玩与界面巡检"
  ohmygame-description: "Run fresh-player black-box playtests to catch onboarding gaps, softlocks, HUD overlap, and mobile clipping."
  ohmygame-description-zh-CN: "以全新玩家视角进行黑盒盲测，排查引导缺失、卡死、HUD 遮挡与移动端裁切问题。"
---

# Blind Playtest & Screen Readability QA

Developer white-box tests pass when code matches internal state, yet real players still bounce in 20 seconds because controls are unannounced, popups overlap the action, or buttons clip off mobile screens. Combine `omg play` screenshot inspection with [`scripts/audit_hud_layout.mjs`](scripts/audit_hud_layout.mjs).

## Phase 1: Fresh-Player Blind Playtest (`omg play`)

Pretend you have **never read the source code**:
1. Launch `omg play --step shot` on the initial screen and **read the screenshot image**:
   - Can a brand-new player tell what the game is, how to start, and what the primary control does without opening DevTools?
   - Enter gameplay using only visible buttons/prompts (`click text=...` or the single prompted key). If starting requires an unprompted secret key, **fail onboarding immediately**.
2. **Intent Legibility Gate** (at 10s and 30s active gameplay screenshots):
   - Looking *only* at the gameplay frame, verify three things are visually distinct: **who I control**, **what I want to hit/collect**, and **what hurts me**.
3. **Complete One Full Loop**:
   - Reach win or game-over, trigger "Play Again", and verify the second run starts cleanly with zero frozen overlays or NaN counters.

## Phase 2: Event-Frame Overlap & Mobile Viewport Audit (`scripts/audit_hud_layout.mjs`)

1. Have `window.__OHMYGAME_PLAYTEST__` expose visible HUD/button rects (`hudRects: Array.from(document.querySelectorAll('[data-hud], button')).map(...)`) or dump bounding boxes at peak combat + modal states across desktop (`1280×720`) and mobile (`390×844`).
2. Run the deterministic layout auditor:
   ```bash
   node <SKILL_DIR>/scripts/audit_hud_layout.mjs qa/hud-snapshot.json
   ```
   Fix every reported HUD-on-HUD collision, off-viewport overflow, safe-area violation, and `< 12px` illegible font size, then record findings in `qa/playtest-report.md`.
