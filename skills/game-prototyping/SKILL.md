---
name: game-prototyping
description: "Validate core game mechanics with zero-cost greybox primitives before spending omg gen asset credits, then wrap proven loops into full arcade flows (title, rounds, combo scoring, instant restart). Use for new original game ideas, MVPs, or 'make a quick playable prototype'."
metadata:
  ohmygame-title: "Game Prototyping"
  ohmygame-title-zh-CN: "灰盒快速原型"
  ohmygame-description: "Validate core game loops with zero-cost greybox shapes before generating art, wrapped in a playable arcade flow."
  ohmygame-description-zh-CN: "零资产成本快速搭建灰盒原型验证核心玩法，再无缝包装成完整可玩的街机循环。"
---

# Game Prototyping & Arcade Loop Closure

Validate whether a core mechanic is genuinely fun **before** spending the user's `omg gen` image/3D/audio quota, then wrap the working loop in a complete arcade shell so it never feels like an unfinished tech demo.

## Phase 1: Zero-Credit Greybox Spike

1. **Write the 3-line Prototype Contract** (in code comments or `PROTOTYPE.md`, never a 10-page doc):
   - **Core Verb & Question**: `"Player [verbs] to [goal] while [pressure] creates risk."`
   - **Degenerate Play Guard**: Name why *standing still*, *holding one button*, or *blind mashing* loses to timed/aimed play.
   - **Keep / Kill Signal**: Observable behavior within 30 seconds of `omg play` (e.g., "dodging into near-miss range charges counter-shot cleanly").
2. **Greybox First (Spend 0 Credits)**:
   - Use clean geometric shapes with high-contrast silhouettes (dark background, bright player, distinct hazard hue, neutral walls) and `procedural-game-audio` WebAudio synthesis if installed.
   - Do **not** call `omg gen image` or `omg gen 3d` until the core loop runs cleanly in `omg play` and passes input/collision feel checks.
3. **Expose Playtest State Immediately**:
   - Wire `window.__OHMYGAME_PLAYTEST__ = () => ({ state, score, combo, lives, tick, player })` from line 1 so `omg play` verifies real state transitions rather than guessing from pixels.

## Phase 2: Arcadifying the Loop (Anti-Demo Closure)

Once the greybox verb works, integrate or adapt [`assets/arcade-loop-shell.js`](assets/arcade-loop-shell.js) so every playable build ships with complete game ceremony:

1. **Five Mandatory States**: `TITLE` (with live background motion / 1-line control prompt, enters play in 1 keypress/tap) -> `ROUND_INTRO` (0.6s banner, spawns safe) -> `PLAYING` (escalating wave/speed curve every 15–30s) -> `GAME_OVER` (cause-of-death callout, best score diff, 1-key `<400ms` instant restart) -> `PAUSED`.
2. **Risk-Reward Score Economy**: Reward skilled play (combo multiplier with decay timer, grazing/near-miss bonus, speed clear) rather than pure survival time so idle camping never tops the leaderboard.
3. **OhMyGame SDK Hookup**: When saving high scores or adding leaderboards, run `omg sdk setup` (`game.storage` / `game.leaderboard`) — never invent custom backend endpoints.
4. **Verify**: Run `omg play` across `TITLE -> PLAYING -> GAME_OVER -> instant restart` and confirm zero state leaks on run 2.
