---
name: roguelike
description: "Design run-based roguelikes, roguelites, and survivor/bullet-heaven games in any engine: strict run-vs-profile state separation, hierarchical sub-seeded RNG (preventing floor-1 combat from shifting floor-2 layouts), 3-4 act pacing, energy turn scheduling, symmetric shadowcast FOV, and 500-seed floor acceptance checks."
metadata:
  ohmygame-title: "Roguelike"
  ohmygame-title-zh-CN: "肉鸽与幸存者设计"
  ohmygame-description: "Design run-based roguelikes and survivors with run/profile isolation, sub-seeded RNG, FOV, and 500-seed checks."
  ohmygame-description-zh-CN: "设计局内局外隔离的肉鸽与幸存者游戏，涵盖分层子种子随机、能量回合、视野算法与 500 种子验收。"
---

# Roguelike & Roguelite Run Architecture

Adapted from `gamedev-skills/awesome-gamedev-agent-skills` (`skills/genres/roguelike`, Apache-2.0) for OhMyGame projects. Owns the **run lifecycle**: what resets on death, what persists across runs, how one master seed deterministically derives isolated sub-seeds, turn/wave scheduling, and automated multi-seed floor verification.

## When to Use

- Traditional turn-based grid roguelikes, real-time action roguelites (Hades / Binding of Isaac style), or survivor / bullet-heaven runs.
- Designing permadeath vs. meta-progression unlocks, seeded or daily runs, turn-order energy schedulers, symmetric field-of-view (FOV), or fixing runs where deaths feel cheap or RNG drifts across replays.
- Pair with `camera-and-controls` and `game-feel-system` for real-time combat feel, or `card-game` for roguelike deckbuilders.

## Core Workflow

1. **Lock the Sub-Genre Contract Early**
   - **Traditional Roguelike**: Grid + discrete turns, strict permadeath (run save invalidated on death), knowledge/positioning progression, energy-based turn scheduler.
   - **Action Roguelite / Survivor**: Real-time loop (`15-35 min` full run, first new-player death around `5-12 min`), 3-4 biomes/acts ending in a telegraphed boss, meaningful build-defining 3-choice draft at least every `90-180 seconds`.
2. **Split State Strictly: `RunState` vs. `ProfileState`**
   - `RunState` (seed, floor/wave, HP, current relics/weapons, active floor state): wiped completely on death or restart.
   - `ProfileState` (unlocked characters/items added to the draft pool, codex, best depth/score): persisted via OhMyGame SDK (`omg sdk setup` -> `game.storage` and `game.leaderboard` for daily/high-score seeds) or `localStorage` fallback.
   - Favor **horizontal meta-progression** (new build options, characters, reroll tokens) before raw flat stat inflation so run 1 remains winnable by skill.
3. **Derive Hierarchical Sub-Seeds (`scripts/verify_roguelike_seeds.mjs`)**
   - **Never share a single mutable RNG stream** across map generation, combat crits, particle VFX, and loot drops — swinging the sword an extra time on Floor 1 must never change Floor 2's layout or shop inventory!
   - Hash `(masterRunSeed, floorIndex, domain)` with FNV-1a / SplitMix32 into independent `Mulberry32` streams (`"map"`, `"spawns"`, `"shop"`, `"loot"`, `"combat"`). Never rely on non-deterministic object-key ordering or unseeded `Math.random()`.
4. **Enforce Turn & FOV Fairness (Grid Roguelikes)**
   - **Energy Turn Scheduler**: Each actor accumulates `energy += speed` per tick; actors with `energy >= ACTION_COST` (`100`) act in deterministic tie-break order and spend `ACTION_COST`. Grant energy *outside* the ready-actor drain loop so fast actors get clean `1:2:4` turn ratios without starving slow monsters.
   - **Symmetric FOV**: Use symmetric shadowcasting so `visible(A, B) === visible(B, A)` — monsters never snipe the player from unseen tiles around pillars.
5. **Gate Generated Floors & Death Telemetry**
   - Validate every generated floor before spawning the player: start-to-exit connectivity (BFS/flood-fill), key reachable *before* its locked door, and enemy spawn budget within `[minBudget, maxBudget]`. If a seed fails, retry with `(subSeed + attempt)` up to a cap.
   - **Death Screen Rule**: Always display `Run Seed`, `Floor / Time Reached`, **exact last damage source** (`killedBy`), and newly unlocked meta rewards, with `<400ms` 1-key instant retry.
   - Expose `window.__OHMYGAME_PLAYTEST__ = () => ({ state, seed, floor, hp, maxHp, build, killedBy })` for `omg play` verification.

## Common Gotchas & Fixes

- **Same seed produces a different Floor 2 after playing differently**: Combat or VFX consumed draws from the map RNG. Isolate sub-seeds per `(floor, purpose)`.
- **Double-move input races in turn-based mode**: Real-time `requestAnimationFrame` polling accepts two keypresses while animations play. Resolve exactly one player command, advance the energy scheduler until the player's next turn, and queue/ignore mid-turn input.
- **Stairs walled off or key spawned behind its own locked door**: Generator output accepted without a reachability pass. Run BFS with locked doors treated as walls until the key's region is visited.
- **Permadeath accidentally wipes meta unlocks**: `RunState` and `ProfileState` stored in one blob and overwritten on reset. Keep separate keys (`run_v1` vs `profile_v1`).

## Automated Verification (`scripts/verify_roguelike_seeds.mjs`)

Run the bundled verifier in headless mode or point it at your floor generator module (`export function generateFloor(seed, depth)` returning `{ width, height, walkable, start, exit, enemies }`):

```bash
node <SKILL_DIR>/scripts/verify_roguelike_seeds.mjs --self-test
node <SKILL_DIR>/scripts/verify_roguelike_seeds.mjs ./src/dungeon-gen.mjs --seeds 500 --depths 4
```

Checks cross-floor determinism (Floor 2 hash stays identical regardless of Floor 1 combat calls), 500-seed start-to-exit BFS reachability, and `50/100/200` speed `1:2:4` energy turn scheduling.
