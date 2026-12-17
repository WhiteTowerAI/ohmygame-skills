---
name: card-game
description: "Design card games, roguelike deckbuilders (Slay the Spire / Balatro style), and TCGs in any engine: unique-ID single-zone invariant, limbo play resolution, data-driven effect interpreter, capped trigger stack/queue, dedicated seeded Fisher-Yates shuffle, and scripts/verify_deck_zones.mjs 10,000-turn conservation checks."
metadata:
  ohmygame-title: "Card Game"
  ohmygame-title-zh-CN: "卡牌与构筑游戏"
  ohmygame-description: "Design deckbuilders and card games with strict zone conservation, effect pipelines, and seeded shuffles."
  ohmygame-description-zh-CN: "设计肉鸽牌组构筑与卡牌游戏，涵盖区域守恒、数据驱动效果管线、触发上限与随机种子洗牌。"
---

# Card Games & Roguelike Deckbuilders

Adapted from `gamedev-skills/awesome-gamedev-agent-skills` (`skills/genres/card-game`, Apache-2.0) for OhMyGame projects. Owns the **card rules engine**: zone conservation, atomic cost/target commitment, data-driven effect ops, deterministic trigger ordering, and unbiased seeded shuffles.

## When to Use

- Roguelike deckbuilders (Slay the Spire / Monster Train), poker/scoring synergy builders (Balatro style), lane/tactical card battlers, solitaire variants, or TCG/CCG combat.
- Fixing duplicated or vanishing cards, draw-reshuffle bugs where a played card draws itself, infinite trigger loops, streaky/biased shuffles, or broken cancelled-targeting states.

## Core Workflow

1. **Fix the Numerical Frame & 1-Energy Power Budget First**
   Write down the baseline frame before designing individual cards:
   - *Deckbuilder baseline*: `10-12` starter cards, `5` drawn per turn, `3` energy per turn, hand discarded at turn end (`handCap = 10`), `3-choose-1` + `Skip` card reward after combat, plus **card removal** at shops/events (deck thinning is half the strategy!).
   - *1-Energy Baseline*: Define what `1 Energy` buys (e.g., `6 Damage` OR `5 Block` OR `1.5 Cards Drawn`), then price `0/1/2/3`-cost cards and conditional synergies against that yardstick.

2. **Enforce the Single-Zone & Limbo Resolution Invariant**
   - Give every runtime card instance a **monotonically unique `instanceId`** (never remove from arrays by `cardDefId`, which breaks when holding two Strikes!).
   - Every `instanceId` lives in **exactly one zone** at any moment: `drawPile`, `hand`, `limbo` (`inPlay`), `discardPile`, or `exhaustPile`.
   - **Limbo Rule**: When playing a card that draws cards (e.g., *"Deal 5, Draw 2"*), move it from `hand` -> **`limbo`** first, resolve all its operations (including reshuffling `discardPile -> drawPile` if `drawPile` empties), and move `limbo` -> `discardPile` (or `exhaustPile`) **only after** its effects complete. Moving to `discardPile` early lets a draw card reshuffle and draw *itself*!

3. **Cards as Data + One Effect Interpreter**
   - Never write 60 bespoke imperative `onPlay()` closures that mutate UI and state directly.
   - Express cards as declarative operation lists (`[{ op: "damage", amount: 8, target: "selected" }, { op: "applyStatus", id: "vulnerable", stacks: 2 }]`) executed by **one pure interpreter** that emits visual events (`card_moved`, `damage_dealt`, `shield_gained`, ` reshuffled`) for the UI animation queue to play sequentially.

4. **Atomic Play Validation & Capped Trigger Resolution**
   - **Validate -> Pay -> Commit**: Verify energy cost, playability restrictions, and valid target selection *before* mutating mana or zones; cancelling target drag must leave board and RNG untouched.
   - **Trigger Ordering & Depth Cap**: Pick FIFO queue (standard for PvE deckbuilders/relics) or LIFO stack (response-heavy TCGs), sort simultaneous triggers deterministically (`player -> relics left-to-right -> status ID -> enemies left-to-right`), and **cap trigger depth** (e.g., `MAX_TRIGGER_STEPS = 100` per player action) so `Relic A <-> Relic B` infinite loops halt cleanly instead of freezing the tab.

5. **Dedicated Seeded Fisher-Yates Shuffle**
   - Give the deck its own seeded PRNG state (separate from particle/VFX randomness) and use exact backward Fisher-Yates (`j = floor(rng() * (i + 1))` for `i` from `n - 1` down to `1` — **never** `array.sort(() => Math.random() - 0.5)`, which is severely biased!).
   - Expose enemy **next-turn Intent** clearly above PvE foes (`Attack 11`, `Block 8 + Buff`), and expose `window.__OHMYGAME_PLAYTEST__` with zone counts, energy, player/enemy HP, and playable hand indices.

## Automated Conservation & Chi-Square Verifier (`scripts/verify_deck_zones.mjs`)

Run the bundled verifier (10,000 random legal turns checking zero card duplication/loss across limbo reshuffles, trigger-loop depth capping, and 24,000-trial `4!`-permutation chi-square shuffle uniformity):

```bash
node <SKILL_DIR>/scripts/verify_deck_zones.mjs --self-test
```
