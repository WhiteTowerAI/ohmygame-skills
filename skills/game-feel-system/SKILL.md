---
name: game-feel-system
description: "Inject visceral impact, responsiveness, and visual hierarchy into 2D/3D action games using drop-in assets/game-feel.js: Hitstop freeze frames, Trauma-squared screenshake, squash-and-stretch springs, hit-flash, Coyote Time, and Input Buffering."
metadata:
  ohmygame-title: "Game Feel System"
  ohmygame-title-zh-CN: "打击感与手感系统"
  ohmygame-description: "Add hitstop freeze frames, trauma screen shake, squash-and-stretch, hit flash, coyote time, and input buffering."
  ohmygame-description-zh-CN: "为 2D/3D 动作游戏注入顿帧、创伤震屏、挤压拉伸、受击闪白、土狼时间与输入缓冲。"
---

# Game Feel, Juice & Visual Hierarchy System

Eliminate floaty, unresponsive "prototype feel" by pairing disciplined screen contrast with the reusable `GameFeelController` in [`assets/game-feel.js`](assets/game-feel.js). Inspired by `abagames/agentic-gamedev-skills` (`maximizing-game-feel` & `directing-game-visuals`, MIT).

## 1. Three-Layer Visual Hierarchy (Readability First)

Juice multiplies clarity; it must never blind the player:
- **Background (`15–30%` contrast, low saturation)**: Subtle parallax or muted grid; never draw bright outlines on non-interactive scenery.
- **Interactive Actors & Player (`85–100%` contrast, crisp silhouette)**: Highest value separation on screen.
- **Lethal Hazards & Projectiles (Distinct hot hue + motion pulse)**: Must read instantly in peripheral vision even during heavy particle bursts.

## 2. Drop-In Feel Primitives ([`assets/game-feel.js`](assets/game-feel.js))

Import `GameFeelController` into your main update loop (`const simDt = feel.step(rawDt)`):

1. **Hitstop / Impact Freeze (`feel.triggerHitstop(0.055)`)**:
   - Light hit: `30–45ms`; Heavy crit / parry / boss kill: `65–110ms`.
   - Freeze gameplay physics while keeping camera shake and hit-flash active so the blow lands with weight!
2. **Quadratic Trauma Screenshake (`feel.addTrauma(0.35)`)**:
   - Shake amplitude scales with `trauma * trauma` (smoothly decaying `1.8/s`), giving sharp initial kicks without nauseating lingering wobble. Always offer a shake scale setting (`0.0–1.0`).
3. **Damped Squash & Stretch (`feel.TriggerSquash(1.3, 0.72)`)**:
   - Jump launch: stretch tall `(0.78, 1.28)`. Landing: squash wide `(1.28, 0.75)`. Area stays `~1.0` (`sx * sy ≈ 1`).
4. **Coyote Time (`100ms`) & Input Buffering (`120ms`)**:
   - Use `feel.updateGrounded(isOnFloor, dt)` and `feel.bufferAction('jump', 0.12)` + `feel.consumeBuffered('jump')` so jumps pressed 3 frames before landing or 3 frames after leaving a ledge always fire cleanly.
