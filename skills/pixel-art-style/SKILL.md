---
name: pixel-art-style
description: "Lock authentic sprite-sheet pixel-art aesthetics across AI models and Web engines: named Hex palettes, scripts/quantize_pixel_art.py grid snapping, Nearest filtering, and 9-slice HUDs. Use for pixel sprites/tilesets; use pixelcore for no-spritesheet WebGL2 lit scenes."
metadata:
  ohmygame-title: "Pixel Art Style"
  ohmygame-title-zh-CN: "像素美术风格"
  ohmygame-description: "Lock authentic sprite-sheet pixel art with Hex palettes, grid quantization, Nearest filtering, and 9-slice HUDs."
  ohmygame-description-zh-CN: "锁定纯正精灵图像素美学：显式色板、像素网格量化、最近邻采样与整数倍九宫格界面。"
---

# Pixel Art Style Mastery

Diffusion image generators break pixel art by default: they render high-resolution blurry gradients, uneven "mixels" (inconsistent pixel sizes), and semi-transparent halo edges. Follow this pipeline so generated and procedural pixel art looks hand-crafted and cohesive.

## Workflow

1. **Write a Pixel Anchor First (`assets/pixel-anchor.json`)**
   Lock four constants before calling `omg gen image`:
   - **Native grid size**: `16x16` or `24x24` (micro-arcade/items), `32x32` or `48x48` (action/RPG sprites), `64x64` or `128x128` (bosses/dialogue portraits).
   - **Explicit Hex Palette**: Pick from [`references/palettes.json`](references/palettes.json) (`sweetie-16`, `pico-8`, `endesga-32`, `gameboy-4`) and include the **literal Hex codes** in prompts — model weights ignore obscure palette names.
   - **Outline & Shading Rule**: `1px` dark colored outline (use the palette's darkest navy/plum, never `#000000` pure black on sprites), `2–3` flat cel tones per surface, zero gradients, zero drop-shadow blur, solid flat `#FF00FF` or `#00FF00` key background (or run `omg image cutout --trim`).

2. **Deterministic Downscale & Palette Snap (`scripts/quantize_pixel_art.py`)**
   After generating with `omg gen image` (and `omg image cutout`), normalize the raw PNG onto an exact integer pixel grid with hard 1-bit alpha and exact palette colors:
   ```bash
   python3 <SKILL_DIR>/scripts/quantize_pixel_art.py input.png output.png --width 32 --height 32 --palette sweetie-16 --palette-file <SKILL_DIR>/references/palettes.json
   ```
   This eliminates semi-transparent edge halos, mixels, and off-palette color drift.

3. **Engine Nearest-Neighbor Lock (Mandatory)**
   - **HTML/CSS Canvas**: `canvas { image-rendering: pixelated; image-rendering: crisp-edges; }`
   - **Canvas 2D**: `ctx.imageSmoothingEnabled = false;` (re-apply after every canvas resize!).
   - **PixiJS v8**: `TextureSource.defaultOptions.scaleMode = 'nearest';` and `roundPixels: true` on sprites/containers.
   - **Phaser**: `pixelArt: true` and `roundPixels: true` in `Phaser.Game` config.
   - **Three.js**: `tex.magFilter = THREE.NearestFilter; tex.minFilter = THREE.NearestFilter; tex.generateMipmaps = false;`

4. **9-Slice Pixel UI & Integer Zoom**
   - Scale all sprites and 9-slice HUD borders by **integer multiples only** (`2x`, `3x`, `4x`), never fractional `1.35x` scale which warps `1px` outlines.
