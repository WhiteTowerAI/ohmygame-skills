---
name: threejs-procedural-materials
description: "Author macro-grade, zero-texture procedural Three.js `MeshPhysicalMaterial` surfaces that never tile or blur up close: growth-ring timber with pores, medullary rays, end grain, and oil/lacquer finishes; true-conductor PBR steel, brass, gold, copper, and aged patina under prefiltered PMREM window cards; woven linen/silk/wool cloth with thread-weave normals, sheen, folds, seams, and backlit translucency; and torn-deckle fibrous washi/cotton/kraft paper."
license: MIT
metadata:
  ohmygame-title: "Three.js Procedural PBR Materials"
  ohmygame-title-zh-CN: "Three.js 零贴图超写实程序化材质"
  ohmygame-description: "Build zero-texture procedural Three.js materials for growth-ring wood, true-conductor metals, woven translucent cloth, and torn-deckle fibrous paper."
  ohmygame-description-zh-CN: "无需外部图片贴图，基于纯程序化 MeshPhysicalMaterial 构建耐受微距审视的年轮木纹、真导体拉丝包浆金属、经纬透光织物与和纸纤维。"
---

# Three.js Zero-Texture Procedural PBR Materials (`threejs-procedural-materials`)

Eliminate grey plastic `MeshStandardMaterial` defaults, black-hole unreflected metals, and blurry tiled photo textures in 3D games, inventory item inspectors, card boards, and architectural close-ups.

> **OhMyGame Viewport & WebView Contract**: When embedding Three.js or WebGL2 canvases inside OhMyGame projects, avoid `<script type="importmap">`, `THREE.FloatType` with `LinearFilter`, and multisampled `HalfFloatType` FBOs on mobile WebViews; pass `updateStyle = false` to `renderer.setSize(w, h, false)` with `alpha: false` when opaque, guard `0x0` detached-iframe startup dimensions with a `960x640` fallback, and re-sync via `ResizeObserver`.

## Material Modules & Reference Implementations

Read the matching material guide and copy its procedural shader/canvas-baked map generator from the bundled reference builds:

| Material Family | Bundled Reference Build | Technical Guide | Key Physical Parameters |
| :--- | :--- | :--- | :--- |
| **Timber, Joinery & Carved Wood** | [`assets/wood-demo.html`](assets/wood-demo.html) | [`references/wood-material.md`](references/wood-material.md) | 3D solid-coordinate growth rings, cathedral figure, open pores, medullary rays, checks, tool marks, true end-grain cross-sections, and oil/wax/lacquer clearcoat |
| **True-Conductor Metals (Steel, Brass, Gold, Copper, Iron)** | [`assets/metal-demo.html`](assets/metal-demo.html) | [`references/metal-material.md`](references/metal-material.md) | `metalness: 1.0`, measured F0 specular tint (no diffuse mud), brushed anisotropy, edge wear & oxidation patina, bevels that catch highlights, and dark studio bright-window PMREM environment cards |
| **Woven Cloth, Banners, Cloaks & Tapestries** | [`assets/cloth-demo.html`](assets/cloth-demo.html) | [`references/cloth-material.md`](references/cloth-material.md) | Thread-level warp/weft normal map, `sheen` + anisotropic silk/wool highlights, UV-unwarped folds, thick hems, stitch seams, frayed edges, fold cavity occlusion, and thin-fabric subsurface transmission |
| **Washi, Cotton Rag, Parchment & Scrolls** | [`assets/paper-demo.html`](assets/paper-demo.html) | [`references/paper-material.md`](references/paper-material.md) | Baked cellulose fibre & tooth relief, laid/chain lines, torn deckle edges with stray fibres, 4-layer sheet thickness, rolled corners/creases, fibre-wicked ink, toasted age margins & backlit glow |

## Core Material Rules

1. **Lighting & Material Are One System**: A conductor metal (`metalness: 1`) reflects its environment; without structured bright cards or sky/horizon contrast in a `PMREMGenerator` environment map (paired with [`threejs-landscape`](../threejs-landscape/SKILL.md) outdoors), perfect PBR metal renders as dark grey plastic.
2. **Solid 3D Coordinates Over Stretched UVs on Wood**: Evaluate wood growth rings in 3D object space (`pos.xyz`) so carved bevels, turned handles, and end-grain cuts automatically show authentic ring cross-sections without UV seams.
3. **Micro-Roughness Variation Carries Realism**: Flat constant roughness (`roughness: 0.4`) always looks synthetic. Drive roughness from the material's own physical structure — lower on burnished ridges and oil coats, higher inside open wood pores, tarnished recesses, cloth crevices, and dry paper fibres.
