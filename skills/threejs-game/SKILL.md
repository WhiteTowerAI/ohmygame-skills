---
name: threejs-game
description: "Build polished Three.js browser games instead of flat box demos: single daylight art direction, fixed-timestep physics, ACESFilmic + selective Bloom + fog (assets/threejs-rapier-starter.js), multi-camera & 0.25x motion hook (assets/world-taste-hook.js), and 10-point visual audit."
metadata:
  ohmygame-title: "Three.js 3D Game"
  ohmygame-title-zh-CN: "Three.js 3D 实战"
  ohmygame-description: "Build polished Three.js games with daylight art presets, fixed-timestep physics, selective Bloom, and visual audits."
  ohmygame-description-zh-CN: "告别灰白方块 Demo：自带日光美术预设、固定步长物理、ACES 色调映射、选择性泛光与多机位巡检。"
---

# Three.js Gameplay Systems & World-Taste Art Direction

Turn 3D web game requests into responsive, visually authored browser worlds rather than grey `BoxGeometry` tech demos. Combines gameplay/physics engineering (`majidmanzarpour/threejs-game-skills`, MIT; `awesome-gamedev`, Apache-2.0) with 3D art direction & multi-camera verification (`StarKnightt/world-taste` by Prasenjit Nayak, MIT).

## 1. Design & Art-Direction Contract Before Meshes

Before building geometry, lock three compact specs:
- **Core Loop Contract**: `Player [verb] to [objective] while [pressure] creates risk -> [reward] / [fast retry]`. Every clause maps to real input and state within the first 45 seconds.
- **Single Cohesive World Direction ([`references/art-directions.md`](references/art-directions.md))**: Pick **one** daylight-first direction (fixing sun angle/color, sky-tinted shadows, aerial-perspective fog, palette, and one signature detail). Never blend conflicting moods ("golden hour at night with neon") unless building an explicit time-of-day cycle.
- **Camera Readability & OhMyGame Asset Sourcing**:
  - Hard-surface modular props, architecture, vehicles, and mechanical parts: author watertight meter-scaled `.glb` models in milliseconds via `sculta` (`Sculta-Pipe`) if installed, rather than stacking grey `THREE.BoxGeometry` primitives.
  - Organic hero/creature 3D models: `omg gen 3d "..." --save-as assets/raw/hero.glb`, then clean/decimate/ground-snap (`Y = 0`) with `model-cleanup-3d` if installed; skyboxes/decals via `omg gen image`; synced SFX/ambience via `omg gen audio` (or WebAudio fallback). Never prompt for raw third-party API keys.

## 2. Production Runtime Foundation ([`assets/threejs-rapier-starter.js`](assets/threejs-rapier-starter.js))

1. **Fixed-Timestep Physics (`1/60s` Accumulator)**: Step simulation in deterministic `FIXED_DT = 1 / 60` increments (capped at `0.1s` delta) with visual interpolation across 60Hz/144Hz monitors, reading `world.timeScale` so `0.25x` slow-motion audits work cleanly.
2. **Authored Light & Three-Effect Post Discipline**:
   - Enable `ACESFilmicToneMapping`, `SRGBColorSpace`, sky-tinted hemisphere fill + directional sun shadows (`±25m` frustum, `2048` map), rendering at device pixel ratio (capped at `2`, never `< 1`).
   - Restrict post-processing strictly to **three effects**: tone mapping, `UnrealBloomPass` (`HalfFloatType`, `threshold: 0.85`, `strength: 0.35` on real emitters only), and distance fog (`FogExp2`). Skip film grain, chromatic aberration, or vignette crush unless requested.
3. **Zero-Allocation Hot Loop & Disposal**: Reuse module-level scratch `THREE.Vector3` / `Quaternion` inside `setAnimationLoop` and dispose `geometry`, `material`, and `texture` on level teardown.

## 3. Multi-Camera, `0.25x` Motion & 10-Point Visual Gate

- Wire [`assets/world-taste-hook.js`](assets/world-taste-hook.js) (`installWorldTaste`) with named views (`?cam=hero`, `wide`, `ground`, `away`, `motion`) and `setTimeScale`, plus `?hud=0` clean capture support.
- Capture active-play shots (`omg play --step shot`) across cameras, verify moving characters/vehicles at `0.25x` speed against [`references/motion.md`](references/motion.md) (zero foot-sliding), and fix any category `< 3/5` or slop-list hit in [`references/visual-scorecard.md`](references/visual-scorecard.md).
