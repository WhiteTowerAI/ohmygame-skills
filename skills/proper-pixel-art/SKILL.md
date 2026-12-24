---
name: proper-pixel-art
description: "Fix messy AI-generated pseudo-pixel images/GIFs (uneven mixel grids, anti-aliased blurry edges, JPEG artifacts, background halos) back into true 1x resolution pixel art, or generate exact N×N (8–512) pixel sprites by pairing checkerboard reference canvases with omg gen image via scripts/proper_pixel_tool.py."
license: MIT
metadata:
  version: "2.0.0"
  ohmygame-categories: pixel-art assets art-style
  ohmygame-title: "Proper Pixel Art & Exact Grid Snapper"
  ohmygame-title-zh-CN: "AI 伪像素网格修复与精确控格"
  ohmygame-description: "Restore noisy/blurry AI pseudo-pixel art to crisp 1x pixel grids, or lock exact N×N dimensions via checkerboard reference canvases."
  ohmygame-description-zh-CN: "一键修复 AI 伪像素图的网格错位（Mixels）、抗锯齿糊边与压缩噪点，并支持用 N×N 棋盘格参照画布配合生图模型精确控死像素尺寸。"
---

# Proper Pixel Art — AI Pseudo-Pixel Cleanup & Exact `N×N` Checkerboard Grid (`proper-pixel-art`)

 Generative image models almost never output true `1x` pixel lattices on their own: asking for `"64x64 pixel art"` usually produces a `1024x1024` image with ~97 uneven cells (mixels), anti-aliased grey edge halos, and 15,000+ drifting RGB colors. This skill solves the problem at **both ends** using [`scripts/proper_pixel_tool.py`](scripts/proper_pixel_tool.py) (`Zero-dependency Python 3 stdlib (optional Pillow fast-path)` only — zero Rust/OpenCV compile required; full upstream `vendor/proper_pixel_art/` Hough-mesh pipeline and `vendor/pixeldetector.py` are also bundled when `opencv-python-headless` / `scipy` are available).

## Two Core Workflows

### Workflow A — Post-Fix Any Existing AI Pseudo-Pixel Image or GIF (`restore`)

Use whenever `omg gen image` or an uploaded sprite has uneven pixel blocks, blurry upscaling, or muddy color drift:

```bash
# Auto-detect latent pixel step & phase, strip border background to transparent,
# snap cells via center-trimmed medoid voting (zero averaging blur), cap to 24 colors,
# and write both a 1x game texture and a 4x showcase preview:
python3 "<SKILL_DIR>/scripts/proper_pixel_tool.py" restore   --in assets/raw/ai_boss.png   --native-out public/assets/sprites/boss_1x.png   --out assets/previews/boss_4x.png   --scale 4   --max-colors 24   --transparent-bg

# Audit any PNG's pixel lattice, semi-transparent halo count, and unique opaque colors:
python3 "<SKILL_DIR>/scripts/proper_pixel_tool.py" audit --in public/assets/sprites/boss_1x.png
```

### Workflow B — Exact `N×N` (`8`–`512`) Pixel Generation via Checkerboard Reference (`prep-canvas` -> `omg gen image` -> `read-canvas`)

When an asset must land on an **exact** grid (e.g. `16x16`, `32x32`, `48x48`, `64x64`, or `128x128`) with zero downscaling loss:

1. **Prepare the `N×N` checkerboard reference canvas**:
   ```bash
   python3 "<SKILL_DIR>/scripts/proper_pixel_tool.py" prep-canvas      --width 32 --height 32 --cell-px 8      --out assets/raw/grid_32x32.png
   ```
2. **Generate onto the checkerboard with `omg gen image`**:
   Pass `assets/raw/grid_32x32.png` as the reference image (`--image` / `--ref`) and instruct the model:
   *"Draw a 32x32 pixel-art treasure chest directly onto the inner checkerboard grid, filling each checkerboard square with one solid flat color, leaving untouched background checkerboard squares intact, crisp pixel clusters, no gradients or anti-aliasing."*
3. **Read back cell-by-cell into an exact `1x` (`32x32`) transparent PNG**:
   ```bash
   python3 "<SKILL_DIR>/scripts/proper_pixel_tool.py" read-canvas      --in assets/raw/redrawn_chest.png      --width 32 --height 32      --max-colors 16      --native-out public/assets/items/chest_32x32.png      --out assets/previews/chest_256.png --scale 8
   ```

## Guardrails

- **Medoid over Mean**: Never downsample pixel art with `BILINEAR`/`LANCZOS` or cell-mean averaging — averaging across a dark outline and bright fill invents muddy intermediate halos. `proper_pixel_tool.py` trims the outer 20% AA boundary of each detected cell and selects the true **medoid** pixel color.
- **Zero Semi-Transparent Edge Fringe**: Game sprites rendered with `NearestFilter` look dirty when `0 < alpha < 255` fringe pixels survive cutout. Verify `semi_transparent_pixels == 0` via `audit` before shipping.
