---
name: puzzle
description: "Design discrete grid and logic puzzle games (Match-3 cascades, Sokoban crate-pushing, sliding/merging tiles, Sudoku/Nonogram) in any engine: pure apply(state, move) -> (state, events) model, RNG-inclusive exact undo stack, cascade input locking, dead-square detection, and scripts/verify_puzzle_board.mjs BFS solver and level difficulty checks."
metadata:
  ohmygame-title: "Puzzle"
  ohmygame-title-zh-CN: "益智解谜游戏"
  ohmygame-description: "Design Match-3, Sokoban, and grid logic puzzles with pure event playback, exact undo stacks, and BFS level checks."
  ohmygame-description-zh-CN: "设计三消、推箱子与网格逻辑解谜，涵盖纯函数事件回放、精确撤销栈与 BFS 关卡可解性校验。"
---

# Discrete Grid & Logic Puzzle Architecture

Adapted from `gamedev-skills/awesome-gamedev-agent-skills` (`skills/genres/puzzle`, Apache-2.0) for OhMyGame projects. Owns the **board rules engine**: pure state-event separation, multi-step cascade stabilization, RNG-inclusive exact undo, and solver-verified level ordering.

## When to Use

- Match-3 / tile-matching cascades (Candy Crush / Bejeweled style), push/block puzzles (Sokoban), merge/slide boards (2048 / Threes), rule-mutating puzzles (Baba Is You style), or pure deduction grids (Nonogram / Mines / Sudoku).
- Fixing desynced cascade animations, undo stacks that let players reroll random tile drops, unsolvable scrambled boards, or levels whose difficulty spikes out of order.

## Core Workflow

1. **Separate Pure Board Truth from Event Playback**
   - Model the board strictly as plain serializable data (`grid`, `moveCount`, `score`, **`rngState`**) updated only through a pure transition `applyMove(state, move) -> { nextState, events }`.
   - Never let tweet/tween callbacks read or mutate half-updated cells! The simulation resolves the full cascade chain synchronously into an ordered `events` array (`swap`, `match_cleared`, `special_spawned`, `gravity_drop`, `refill`), and the renderer plays `events` sequentially while **locking or queueing new player input** until playback completes.

2. **Match-3 & Cascade Invariants**
   - **Pre-Match-Free Start with `>= 1` Legal Move**: On initial board generation (8×8 or 9×9, 5–6 colors), reject or fix pre-existing 3-in-a-row runs AND verify at least one legal swap produces a match; auto-shuffle (preserving specials) on mid-game deadlock, and pulse a subtle hint after `5 seconds` of idle.
   - **Decide Specials Before Clearing**: Detect `5-line` (color bomb), `L/T-5` (area bomb), and `4-line` (line clear) on the full matched union *before* zeroing matched cells, spawning the special at the player's swapped destination tile. Loop `findMatches -> spawnSpecials -> clear -> gravity -> refill` until a pass finds zero matches.

3. **Sokoban, Logic Grids & Exact RNG-Safe Undo**
   - **Snapshot RNG State on Undo**: Every undo frame MUST include `rngState` alongside `grid` — otherwise undoing and repeating a move rerolls fresher random refills! Verify `hash(undo(apply(state, move))) === hash(state)` across 1,000 random moves.
   - **Generate Backwards or Solver-Gate Every Level**: Random forward scrambles create unsolvable Sokoban / sliding-tile parity traps. Author levels or generate backwards via valid inverse moves (crate pulls), precompute static **dead corners** (non-goal 2-wall corners) to warn immediately, and run a BFS/IDA* solver (`scripts/verify_puzzle_board.mjs`) to verify solvability and **sort levels by minimum moves / states explored** while introducing one new mechanic at a time (`teach -> test -> combine`).
   - Expose `window.__OHMYGAME_PLAYTEST__ = () => ({ state, level, moves, undoDepth, animating, solved })`.

## Automated Solver & Undo Hash Verifier (`scripts/verify_puzzle_board.mjs`)

Verify 1,000-step RNG-safe undo hash equality, Match-3 initial board legality (zero pre-matches + `>= 1` legal swap across 2,000 boards), and BFS minimum-move solvability for Sokoban levels:

```bash
node <SKILL_DIR>/scripts/verify_puzzle_board.mjs --self-test
node <SKILL_DIR>/scripts/verify_puzzle_board.mjs ./data/sokoban-levels.json
```
