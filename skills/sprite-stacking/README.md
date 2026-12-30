# Sprite Stacking

![Sprite Stacking](cover.webp)

![360-degree stacked voxel rotation preview](preview/spin.gif)

Build `360°` rotatable fake-3D stacked-slice pixel sprites, articulated multi-part rigs and 16-direction sprite sheets from **4 orthographic 2D pixel views**, **existing `.glb` / `.obj` 3D models**, or **declarative JSON voxel recipes** (`.stack.json`).

## What it needs

- **`.glb` / `.obj` 3D models & `.stack.json` voxel recipes (`scripts/bake_stack.mjs`)**: Node.js 20+ only (zero third-party npm or Python packages required). Includes HTML5 Canvas 2D (`runtime/stack2d-engine.js`) and Godot 4 (`templates/GodotSpriteStack.gd`) runtimes plus 18 starter recipes in `examples/`.
- **4-view 2D pixel carving & articulated `VoxelVolume` rigs (`scripts/views_to_slices.py`, `scripts/articulate.py`)**: Python 3 with `pillow` and `numpy`, plus optional `omg gen image` for generating 4-view orthographic sheets.

## Try it

> Bake an existing `airship.glb` 3D model (or a `.stack.json` voxel cottage recipe with brick walls and roof tiles) into a 360-degree rotatable sprite stack and a 16-direction pixel sprite sheet with ground shadows.

> Generate a 4-view orthographic pixel sheet of a retro red rally car, carve it into 36 stacked slices, and render it driving and drifting in 360 degrees on Canvas.

## Upstream & Author

- [danielwh2/sprite-stacking](https://github.com/danielwh2/sprite-stacking) (`v0.1.1`, MIT) — Daniel White ([danielwh2](https://github.com/danielwh2))
- [nativejie/pixel-stack-skill](https://github.com/nativejie/pixel-stack-skill) (MIT) — [nativejie](https://github.com/nativejie)
