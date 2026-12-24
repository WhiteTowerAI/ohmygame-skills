---
name: realtime-world-vfx
description: "Orchestrate dynamic game environments, real-time WebGL2/Three.js rendering, weather, water optics, procedural PBR materials, 2D normal-mapped relighting, fog of war, and elemental combat VFX across 2D pixel, card, and 3D browser games."
license: MIT
metadata:
  ohmygame-title: "Realtime World & VFX Studio"
  ohmygame-title-zh-CN: "实时环境与视觉表现总控"
  ohmygame-description: "Coordinate dynamic 2D/3D weather, water optics, terrain, WebGL2 post shaders, procedural PBR materials, and elemental combat VFX."
  ohmygame-description-zh-CN: "统筹 2D 像素与 3D 游戏的动态天气、水体光学、地形昼夜、WebGL2 后处理、法线重打光、程序化材质与实时元素特效。"
---

# Realtime World & VFX Studio (`realtime-world-vfx`)

Turn flat, static 2D canvases or plastic-looking 3D scenes into living, responsive game worlds with real-time lighting, weather, fluid optics, material micro-relief, and event-driven shader feedback.

> **OhMyGame Viewport & WebView Contract**: When embedding Three.js or WebGL2 canvases inside OhMyGame projects, avoid `<script type="importmap">`, `THREE.FloatType` with `LinearFilter`, and multisampled `HalfFloatType` FBOs on mobile WebViews; pass `updateStyle = false` to `renderer.setSize(w, h, false)` with `alpha: false` when opaque, guard `0x0` detached-iframe startup dimensions with a `960x640` fallback, and re-sync via `ResizeObserver`.

## 1. Diagnose the Scene Stack Before Adding Effects

1. **Identify the Renderer & Coordinate Space**:
   - **2D Canvas / Pixel Art (`Phaser`, `PixiJS`, raw `Canvas2D`)**: Never smear pixel grids by rotating sprites or pasting unanchored screen-space stickers. Anchor environmental motion to plate coordinates and run compositing through a single WebGL2 post chain.
   - **2D Illustrated Cards / Character Portraits**: Keep the original straight-alpha brushwork intact at rest and composite signed light deltas from aligned depth, normal, and roughness maps.
   - **3D WebGL / `Three.js`**: Allocate worst-case particle/instance buffers once at load (`setDrawRange` for weather density, GPU `InstancedMesh` vertex wind for grass), keep direct sun + sky/PMREM environment + aerial fog synchronized, and pass the project's single `THREE` instance into VFX/water modules rather than loading duplicate engines.
2. **Cohesive Environmental Budget**:
   - Every emitter (lightning bolt, fire whirl, lantern, crystal root glow, spell impact) must cast or spill shared light onto its surroundings rather than floating as an isolated additive blob.
   - Pair active atmosphere with `prefers-reduced-motion` and offscreen/tab-hidden pause guards so idle menus never burn GPU frames.

## 2. Route to Specialist Skills & Bundled Runtime Modules

Read only the specialist skills matching the target renderer and visual layer:

### 2D Pixel & Illustrated Worlds
- **Living 2D / Pixel Backdrops (Rain, Reflections, Swaying Foliage, Lightning, Motes)**: `../animated-pixel-backgrounds/SKILL.md` (ships `../animated-pixel-backgrounds/assets/starter.html` with 25 anchored depth layers).
- **2D WebGL2 Event-Driven Post-Processing Chain**: `../pixel-game-shaders/SKILL.md` (ships drop-in `../pixel-game-shaders/assets/post.js` for overlapping shockwave ripples, spell lens bends, chromatic aberration kicks, pixel light maps, heat haze, wet shimmer, and Bayer dithered fog).
- **2D Portrait, Sprite & Holographic Card Relighting**: `../relight-painted-surfaces/SKILL.md` (ships `../relight-painted-surfaces/assets/paint-light.js` and `../relight-painted-surfaces/scripts/bake_maps.py`).

### 3D Real-Time Environments, Water & Perception (`Three.js`)
- **Dynamic Rain, Storms, Lightning, Depth Snow & Four-Season Transitions**: `../threejs-weather/SKILL.md` (ships `../threejs-weather/assets/snow.mjs` and `../threejs-weather/demo/index.html`).
- **Polar-Grid Heightfield Terrain, GPU Wind Grass, Sky Domes, Sun Rays & Time-of-Day**: `../threejs-landscape/SKILL.md` (ships `../threejs-landscape/demo/index.html`).
- **Gerstner Open Ocean, Kelvin Wakes, Shallow Creeks, Harbour Reflections & Underwater God Rays**: `../threejs-water-optics/SKILL.md` (ships `../threejs-water-optics/assets/ocean.mjs`, `../threejs-water-optics/assets/creek-optics.mjs`, `../threejs-water-optics/assets/harbour-water.js`, and `../threejs-water-optics/assets/underwater-light.mjs`).
- **Wall-Aware Line-of-Sight Perception & Soft Single-Pass Fog of War**: `../implement-fog-of-war/SKILL.md`.

### 3D Combat VFX & Macro Procedural Materials (`Three.js`)
- **Elemental Combat & World VFX Engines (Fire/Smoke, Dendritic Frost/Ice, Stepped Lightning, Water/Crystal)**: `../threejs-elemental-vfx/SKILL.md` (ships `../threejs-elemental-vfx/assets/fire-fx.mjs`, `../threejs-elemental-vfx/assets/frost-energy.mjs`, `../threejs-elemental-vfx/assets/storm-energy.mjs`, and `../threejs-elemental-vfx/assets/tide-crystal.mjs`).
- **Zero-Texture Procedural PBR Materials (Timber, True-Conductor Metal, Woven Cloth, Fibrous Paper)**: `../threejs-procedural-materials/SKILL.md`.

## 3. Verification Discipline

- Expose deterministic stepping (`window.__step(frames)` or fixed `1/60s` simulation ticks) and clean HUD hiding (`?hud=0`) whenever building animated environments or combat VFX.
- Verify both **still crops at `1:1`** (checking pixel lattice crispness, contact shadows, specular roughness separation, and zero fog spokes/seams) and **multi-frame motion** (confirming loop continuity, no buffer reallocation hitches on weather transitions, and `0` WebGL/console errors).
