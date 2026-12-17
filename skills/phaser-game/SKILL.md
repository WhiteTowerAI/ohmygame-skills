---
name: phaser-game
description: "Structure Phaser 4 / 3.90 browser games without restart state leaks or HUD overlap bugs: Scene init() state resets, parallel launch('hud') overlays, Arcade Physics object pools, delta-scaled motion, and __OHMYGAME_PLAYTEST__ hooks (assets/phaser-scene-starter.js)."
---

# Phaser Game Architecture & Arcade Physics

Prevent the three classic Phaser failure modes — **stale variables after restart**, **HUD disappearing when calling `scene.start`**, and **GC lag from spawning/destroying bullets every frame** — using [`assets/phaser-scene-starter.js`](assets/phaser-scene-starter.js).

## Core Rules

1. **Detect Installed Version First**
   - Read `package.json` before coding; do not silently rewrite a pinned Phaser 3.90 project as Phaser 4 or vice versa.
2. **Reset Run State in `init(data)`, NEVER in `constructor()`**
   - Phaser reuses the **same `Scene` instance** across `this.scene.restart()`. Any array, score, timer, or flag initialized only in `constructor()` leaks dirty state into Run 2! Always reset every mutable field inside `init(data)` and clean custom listeners on `this.events.once('shutdown', ...)`.
3. **Parallel Overlay HUD (`launch` vs `start`)**
   - `this.scene.start('hud')` **stops** the gameplay scene! Always run HUD in parallel via `this.scene.launch('hud')`, communicate score/HP events via `this.registry` or `this.game.events`, and stop `'hud'` cleanly on `'gameover'`.
4. **Arcade Physics Pooling & Delta Scaling**
   - Use `this.physics.add.group({ classType: ..., maxSize: 120, runChildUpdate: false })` with `get()` + `setActive(true).setVisible(true)` and `disableBody(true, true)` on impact — never `destroy()` pooled projectiles mid-combat.
   - Multiply non-physics manual translations in `update(time, delta)` by `(delta / 1000)`.
5. **Playtest Bridge & SDK**
   - Expose `window.__OHMYGAME_PLAYTEST__` returning `{ activeScenes, score, hp, enemiesAlive }` and route leaderboards/saves/rooms through `@ohmygame/game-sdk`.
