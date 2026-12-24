---
name: threejs-elemental-vfx
description: "Build AAA-grade real-time Three.js elemental combat and environmental VFX using 5 bundled procedural modules: ray-marched buoyant fire, helical fire whirls, fire-lit smoke, and smouldering ground (`assets/fire-fx.mjs`); CPU dendritic frost SDF growth and Snell/Fresnel shattering ice spikes (`assets/frost-energy.mjs`, `assets/frost-growth.mjs`); stepped-leader branching lightning and storm orbs (`assets/storm-energy.mjs`); and refractive ray-marched water orbs, splash crowns, and Voronoi crystal shatter (`assets/tide-crystal.mjs`)."
license: MIT
metadata:
  ohmygame-title: "Three.js Elemental Combat VFX"
  ohmygame-title-zh-CN: "Three.js 实时四大元素战斗特效引擎"
  ohmygame-description: "Five reusable Three.js VFX modules for ray-marched buoyant fire & smoke, dendritic frost & shattering ice, stepped-leader lightning, and refractive water & crystal."
  ohmygame-description-zh-CN: "内置火焰烟雾旋涡、CPU 树突冰霜与折射碎冰、阶梯先导闪电链、光线步进水球与晶簇爆裂 5 套硬核 Three.js 实时特效模块。"
---

# Three.js Real-Time Elemental Combat & World VFX (`threejs-elemental-vfx`)

Avoid generic single-color particle spheres, scrolling orange cones, or painted snowflake decals. Each elemental language here pairs physical optical structure with shared scene lighting, ground interaction, and strict flash-rate caps (`<= 3` impact flashes/second).

> **OhMyGame Viewport & WebView Contract**: When embedding Three.js or WebGL2 canvases inside OhMyGame projects, avoid `<script type="importmap">`, `THREE.FloatType` with `LinearFilter`, and multisampled `HalfFloatType` FBOs on mobile WebViews; pass `updateStyle = false` to `renderer.setSize(w, h, false)` with `alpha: false` when opaque, guard `0x0` detached-iframe startup dimensions with a `960x640` fallback, and re-sync via `ResizeObserver`.

## Bundled Procedural VFX Engines & Specifications

Pass your game's existing `THREE` namespace into each module so no duplicate Three.js runtime is loaded, and read the corresponding reference specification before wiring or customizing a spell/hazard:

| Elemental Domain | Drop-in Runtime Module(s) | Complete Architecture & Scorecard | Signature Physical & Visual Mechanisms |
| :--- | :--- | :--- | :--- |
| **Fire, Charcoal Smoke & Embers** | [`assets/fire-fx.mjs`](assets/fire-fx.mjs) | [`references/fire-smoke.md`](references/fire-smoke.md) | Buoyancy-accelerating ray-marched flames (slow white-hot root -> stretched red tips), clumped fire tongues, helical fire whirl, premultiplied fire-lit charcoal smoke, curl-field cooling embers, heat-haze refraction & world-space smouldering ground heat map |
| **Dendritic Frost, Ice Spikes & Blizzard** | [`assets/frost-energy.mjs`](assets/frost-energy.mjs), [`assets/frost-growth.mjs`](assets/frost-growth.mjs) | [`references/ice-frost.md`](references/ice-frost.md) | Space-competing CPU dendritic frost tree baked to SDF feathers, half-space ray-traced faceted ice spikes (Snell refraction, Fresnel, total internal reflection, Beer-Lambert blue, internal fractures) shattering into convex tumbling shards, wind-parted freezing mist & helical blizzard powder |
| **Stepped-Leader Lightning & Storm Domain** | [`assets/storm-energy.mjs`](assets/storm-energy.mjs) | [`references/lightning-energy.md`](references/lightning-energy.md) | Stepped-leader branching strip trees (white core + violet-blue corona + afterglow), plasma-arc storm-cloud orb with dry-brush shadow streamer, ground crack crawlers reflected in wet stone, refraction air bursts & two-tone ink impact frames |
| **Refractive Water Orbs, Lashes & Crystals** | [`assets/tide-crystal.mjs`](assets/tide-crystal.mjs) | [`references/water-crystal.md`](references/water-crystal.md) | Ray-marched deforming water orb with inverted horizon refraction & caustic web, beaded rope streams & lopsided aerated splash crowns, half-space Snell/exit-dispersion crystal growth with resonance climb & Voronoi heightfield shatter |

## Integration Guardrails

1. **World Coupling**: Every elemental effect must light the floor and nearby actors (firelight flicker, lightning ground strike + wet reflection, frost rime + contact shadow, water floor caustics). Never drop an isolated additive emitter into an unreacting room.
2. **Five-Beat Spell Arc**: Author playable casts in distinct readable beats — **anticipation/charge -> release/travel -> contact/eruption -> peak sustain -> physical aftermath** (smouldering needles, resting convex ice chips, fading ionized afterglow, draining veil & ripple rings) — synchronized with gameplay hitboxes on a deterministic simulation clock.
3. **Photosensitivity & Frame Budget**: Cap high-contrast impact inversions/flashes strictly at **3 flashes per second**, reuse pre-allocated GPU buffers/instanced meshes across casts, and dispose geometries/materials/render targets cleanly on scene teardown.
