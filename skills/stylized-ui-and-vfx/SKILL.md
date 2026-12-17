---
name: stylized-ui-and-vfx
description: "Eliminate generic 'AI SaaS blue-purple slop' from game UIs and add high-craft tactile HUD skins, asymmetric interruptible UI motion (assets/tactile-game-ui.css), and WebGL/Three.js elemental VFX shaders (lightning, frost, water caustics in assets/elemental-vfx-shaders.js)."
metadata:
  ohmygame-title: "Stylized UI and VFX"
  ohmygame-title-zh-CN: "风格化界面与特效"
  ohmygame-description: "Craft tactile themed game HUDs with 0ms interruptible motion and WebGL elemental shaders (lightning, frost, fire)."
  ohmygame-description-zh-CN: "告别通用 AI 蓝紫风，提供高质感实体感 HUD 动效与雷电、冰霜、火焰等 WebGL 元素特效着色器。"
---

# Stylized Diegetic Game UI & Elemental Shader VFX

Prevent games from looking like generic AI-generated SaaS dashboards, and pair tactile world-grounded interfaces with crisp optical/shader VFX.

## 1. Anti-AI-Slop Game UI Audit

Before delivering any title screen, HUD, shop, or card frame, eliminate these five AI defaults:
1. **No SaaS Indigo/Purple Glass Cards**: Never wrap game HUDs in `#6366f1 -> #a855f7` gradients, `rounded-2xl` Tailwind dashboard boxes, or emoji icons (`⚔️ 💰 ❤️`) in place of drawn/SVG icons.
2. **World-Grounded Material Palette**: Match HUD chrome to the game's fiction — hammered brass & parchment (fantasy), worn industrial caution stripes & phosphor amber (sci-fi), ink-wash rice paper (wuxia), or crisp high-contrast arcade bevels.
3. **Asymmetric Tactile Motion ([`assets/tactile-game-ui.css`](assets/tactile-game-ui.css))**:
   - Frequent controls (buttons, cards, hotbar slots) react at **`0ms` on `:active` / pointerdown** (`touch-action: manipulation`), enter fast (`90–140ms`), and exit faster (`80–110ms`).
   - Use **CSS transitions** (interruptible retargeting) rather than rigid `@keyframes` on interactive elements; animate `transform` and `opacity` only, and emerge drawers/tooltips from their trigger origin instead of teleporting to screen center.

## 2. High-Craft Elemental Shader VFX ([`assets/elemental-vfx-shaders.js`](assets/elemental-vfx-shaders.js))

For WebGL / Three.js combat, spells, environmental hazards, and rare card foils, import the ready-to-run procedural GLSL shaders in [`assets/elemental-vfx-shaders.js`](assets/elemental-vfx-shaders.js) instead of basic single-color particle spheres:
- `LIGHTNING_ARC_FRAGMENT`: Procedural jagged electric discharge with hot white core, corona bloom, and impact flicker beats.
- `FROST_CRYSTAL_FRAGMENT`: Voronoi ice crystalline facets with directional rim frost growth and shatter threshold.
- `WATER_CAUSTICS_FRAGMENT`: Dual-layer refractive caustic network with shoreline foam highlight.
