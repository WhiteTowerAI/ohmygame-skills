---
name: platformer
description: "Design responsive 2D/2.5D side-scrolling platformers (Mario / Celeste / Metroidvania style) in any engine: scripts/jump_tuner.mjs physics derivation from tile height and apex time, fixed-tick half-step integration, variable-height cut, apex hang, coyote/buffer consumption, corner correction, wall jumps, and moving-platform riders."
metadata:
  ohmygame-title: "Platformer"
  ohmygame-title-zh-CN: "平台跳跃游戏"
  ohmygame-description: "Design crisp 2D/2.5D platformers with tile-derived jump physics, variable jump height, coyote time, and wall jumps."
  ohmygame-description-zh-CN: "设计马里奥/蔚蓝级横版跳跃手感：按格推算跳跃物理、可变跳高、滞空、边缘修正与墙跳。"
---

# 2D Platformer Physics, Jump Feel & Level Metrics

Adapted from `gamedev-skills/awesome-gamedev-agent-skills` (`skills/genres/platformer`, Apache-2.0) for OhMyGame projects. Derives exact gravity and launch velocities from **tile-unit jump metrics** so platforming feels crisp and level gaps match real simulated reach at every frame rate.

## When to Use

- Side-scrolling action platformers (Celeste / Mario / Hollow Knight style), precision obstacle runners, or Metroidvanias.
- Fixing floaty jumps, frame-rate-dependent jump heights, double-jumping inside the coyote window, buffered short-hops turning into full jumps, head-bonk ceiling sticking, or snagging on tile seams.
- Pair with `game-feel-system` (landing dust, squash-and-stretch, hitstop) and `camera-and-controls` (platform-snapped Y deadzone, look-ahead, mobile touch buttons).

## Core Workflow

1. **Choose the Reference Feel & Derive Physics Constants (`scripts/jump_tuner.mjs`)**
   Never guess `gravity = 980` and `jumpVel = -400` by trial and error. Pick player metrics in **tiles and seconds** first:
   - **Crisp Precision (Celeste-like)**: `jumpHeight = 3.2-3.8 tiles`, `timeToApex = 0.28-0.34 s`, `fallGravityMultiplier = 1.6-2.0x`, `releaseCutGravity = 2.6-3.2x`, near-instant horizontal acceleration (`0.04-0.07 s` to top speed).
   - **Momentum Arcade (Mario-like)**: `jumpHeight = 4.0-4.8 tiles`, `timeToApex = 0.38-0.45 s`, `fallGravityMultiplier = 1.8-2.4x`, noticeable ground/air inertia (`0.12-0.20 s` to top speed), higher jump height at full sprint.
   - Run `node <SKILL_DIR>/scripts/jump_tuner.mjs` to compute exact `v0`, `riseGravity`, `fallGravity`, `terminalFallSpeed`, and maximum horizontal gap reach at your fixed physics tick (`60 Hz`).

2. **Execute the Feel Pipeline in Strict Fixed-Tick Order**
   Integrate movement on a fixed timestep (`1/60 s`) using velocity-Verlet / half-step (`y += (vy + nextVy) * 0.5 * dt`) so apex height never shifts between `30 FPS` and `144 FPS`, resolving in this exact order:
   1. **Jump Buffer (`0.08-0.12 s`) & Coyote Window (`0.08-0.12 s`)**: On jump fire, **immediately zero BOTH `coyoteTimer` and `jumpBufferTimer`** and refresh `coyoteTimer` *only* when grounded with downward/zero vertical speed (`vy >= 0` in Y-down coordinates) — otherwise fast double-taps fire two jumps inside one coyote window!
   2. **Buffered Short-Hop Check**: When a buffered jump fires on landing, immediately check whether the jump button is *already released*; if released, apply the short-hop velocity/gravity cut on frame 1 so buffered taps don't always force full-height jumps.
   3. **Apex Hang Bonus**: When `|vy| < apexThreshold`, apply `0.5-0.7x` gravity and `+10-15%` horizontal control for effortless mid-air micro-adjustment.
   4. **Ceiling Head-Bonk & Corner Correction**: If only the outer `3-5 px` edge of the player's top hitbox clips a ceiling corner while rising, nudge horizontally into the open gap instead of killing upward momentum; on a true ceiling hit, zero upward speed immediately.
   5. **Terminal Fall Cap**: Clamp fall speed so `maxFallSpeed * dt <= 0.45 * tileSize` to prevent tunneling through thin one-way platforms.

3. **Size Level Geometry to Measured Reach**
   - Keep critical-path ledges at least **`0.5 tiles` below** simulated max jump height and horizontal gaps at least **`1.0 tile` shorter** than simulated max running jump reach; reserve `90-95%` reach jumps strictly for optional secret collectibles.
   - Merge contiguous floor tiles into unified collision strips (and give the player a rounded/beveled collider) so the player never snags on internal tile seams.
   - Expose `window.__OHMYGAME_PLAYTEST__ = () => ({ state, player: { x, y, vx, vy, grounded }, checkpoint, deaths })`.

## Automated Jump Physics Calculator (`scripts/jump_tuner.mjs`)

Compute exact rise/fall gravity, launch speed, short-hop height, max horizontal gap reach, and tunneling safety warnings:

```bash
node <SKILL_DIR>/scripts/jump_tuner.mjs --height 3.5 --apex-time 0.32 --tile 16 --tick 60 --run-speed 7.5
```
