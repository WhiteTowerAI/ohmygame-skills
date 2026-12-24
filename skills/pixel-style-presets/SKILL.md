---
name: pixel-style-presets
description: "Generate and deterministically quantize 10 curated true-pixel art styles (320x180 dithered Japanese, coastal, and pastoral landscapes; 4x5 jewel prop sheets, 16x16 12-color micro icons, and 3/3/2 pastel prop clusters; 2x2 and 3:2 twin chibi vignettes; 16-color round animal stickers; and strict 2-color linocut prints) via omg gen image and scripts/pixelize_preset.py."
metadata:
  ohmygame-categories: art-style assets
  ohmygame-title: "Pixel Style Presets"
  ohmygame-title-zh-CN: "精选像素画风库"
  ohmygame-description: "Generate and deterministically grid-snap 10 curated true-pixel art presets spanning 16:9 landscapes, prop sheets, 16x16 icons, chibi vignettes, stickers, and 2-color prints."
  ohmygame-description-zh-CN: "内置 10 套真像素美术预设（日系抖动/海滨/田园风景、宝石道具表、16×16 微图标、Q 版角色、圆滚贴纸与双色版画）及网格色板确定性量化校验工具。"
---

# Curated Pixel Style Presets (`pixel-style-presets`)

> **OhMyGame Integration Note**:
> - Complements `pixel-art-style` (general engine Nearest-Neighbor filtering and 9-slice UI rules) with **10 art-directed, grid-verified pixel presets** and a single deterministic post-processor ([`scripts/pixelize_preset.py`](scripts/pixelize_preset.py)).
> - Diffusion models rarely emit exact native lattices or hard color caps on their own. Always pair `omg gen image` with `scripts/pixelize_preset.py quantize --preset <id>` (`Pillow` + `numpy`: use `python3` if `import numpy, PIL` succeeds, `uv run --with pillow --with numpy python3` if `uv` is installed, or auto-bootstrap `/tmp/omg-py-venv` once via `python3 -m venv /tmp/omg-py-venv && /tmp/omg-py-venv/bin/pip install -q numpy pillow`) so the delivered PNG passes integer lattice alignment and exact color-count checks.
> - Never write generated or intermediate files into `<SKILL_DIR>`; save raw and quantized assets inside the user's game workspace (such as `assets/raw/` and `assets/sprites/` or `public/assets/`).

Provides 10 production-tested pixel-art visual styles spanning `16:9` game backdrops, inventory prop sheets, `16x16` retro HUD icons, chibi character sheets, creature stickers, and 2-color woodblock prints.

## Preset Catalog Overview

| Preset ID | Native Grid | Default Out | Palette Rule | Dither | Best For |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `japanese-landscape` | `320x180` | `1920x1080` (`x6`) | `<= 64` colors | Yes | Atmospheric anime/VN & side-scroller backdrops with sky/mist dither |
| `seaside-daily` | `320x180` | `1920x1080` (`x6`) | `<= 60` flat colors | No | Calm coastal, harbor, and waterside slice-of-life game scenes |
| `pastoral-landscape` | `320x180` | `1280x720` (`x4`) | `<= 48` flat colors | No | Warm golden-ochre & jade countryside, farms, windmills, and valleys |
| `jewel-prop-sheet` | `160x178` | `960x1068` (`x6`) | `<= 94` flat colors (`#817F72` bg) | No | 4x5 (20-item) high-saturation RPG & crafting inventory sheets |
| `micro-icon-16` | `16x16` | `1024x1024` (`x64`) | Exact 12-color fixed hexes | No | Ultra-crisp `16x16` HUD badges, pickups, and retro skill icons |
| `pastel-prop-cluster` | `145x145` | `1160x1160` (`x8`) | `<= 37` flat colors (`#D5BAB3` bg) | No | Cozy 3/3/2 top-down 3/4 food, botanical, and collectible icon sets |
| `quad-chibi-grid` | `96x96` | `1056x1056` (`x11`) | `<= 43` flat colors (4 pastel cells) | No | 2x2 four-character party/NPC roster cards (`48x48` per quadrant) |
| `twin-chibi-vignette` | `96x64` | `1056x704` (`x11`) | Exact 19-color rose/mint/cream | No | 3:2 two-character story vignettes, dialogue cards, and title scenes |
| `round-animal-sticker` | `96x96` | `960x960` (`x10`) | `<= 16` flat pastel colors | No | Mascot badges, pet collection icons, and emote stickers |
| `two-tone-print` | `144x144` | `1008x1008` (`x7`) | Exact **2 colors** (`#FFF1BC` + ink) | No | Nautical/alchemical codex illustrations, tarot cards, and book stamps |

## Bundled Files

- [`scripts/pixelize_preset.py`](scripts/pixelize_preset.py) - Unified CLI (`list`, `quantize`, `verify`) handling aspect-ratio center cropping, border/quadrant background drift flattening, fixed-palette or median-cut quantization, `2`-color paper/ink thresholding, integer Nearest-Neighbor scaling, and round-trip lattice auditing.
- [`scripts/presets.json`](scripts/presets.json) - Machine-readable grid, scale, dither, and hex palette definitions for all 10 presets.
- [`references/presets-guide.md`](references/presets-guide.md) - Ready-to-fill `omg gen image` prompt templates, hex anchor lists, composition ratios, and character attire rules for every preset.
- [`preview/presets_overview.webp`](preview/presets_overview.webp) and `preview/01_*.png`-`preview/10_*.png` - Grid-verified reference samples for each preset.

## Workflow

1. **Select the matching preset and read its prompt template**:
   Open [`references/presets-guide.md`](references/presets-guide.md) (and inspect the corresponding `preview/0X_*.png` sample when visual grounding helps) to pick the right preset ID and `omg_aspect_ratio`.

2. **Generate the raw image with `omg gen image`**:
   Fill the preset's prompt template from [`references/presets-guide.md`](references/presets-guide.md), keeping all explicit Hex codes and negative constraints intact:

   ```bash
   omg gen image "<filled prompt from references/presets-guide.md>" \
     --aspect-ratio 16:9 \
     --save-as assets/raw/harbor_bg.png
   ```

   - For `quad-chibi-grid` and `twin-chibi-vignette`, always dress human and female characters in modest full-length trousers, overalls, or ankle-length robes/skirts meeting boots (never bare legs or short skirts).

3. **Snap onto the exact pixel lattice & quantize deterministically**:
   Run [`scripts/pixelize_preset.py`](scripts/pixelize_preset.py) to convert the raw diffusion output into a verified true-pixel PNG (pass `--scale 1` or `--native-out` when exporting `1x` native-resolution game textures):

   ```bash
   # Upscaled showcase PNG + 1x native 320x180 game texture in one pass
   python3 "<SKILL_DIR>/scripts/pixelize_preset.py" quantize \
     --preset seaside-daily \
     --in assets/raw/harbor_bg.png \
     --out assets/backgrounds/harbor_1080p.png \
     --native-out public/assets/backgrounds/harbor_320x180.png

   # Strict 2-color woodblock print (--ink navy, --ink teal, or --ink auto)
   python3 "<SKILL_DIR>/scripts/pixelize_preset.py" quantize \
     --preset two-tone-print \
     --ink navy \
     --in assets/raw/codex_fishbowl.png \
     --out public/assets/codex/fishbowl.png
   ```

4. **Verify and slice/cutout for engine use (when needed)**:
   - `quantize` automatically runs `verify` and prints `OK <file> (<WxH>, x<scale>, <N> colors)`. You can also audit any existing PNG directly:

     ```bash
     python3 "<SKILL_DIR>/scripts/pixelize_preset.py" verify --preset micro-icon-16 public/assets/icons/*.png
     ```

   - When turning solid-backdrop prop presets (`micro-icon-16`, `jewel-prop-sheet`, `pastel-prop-cluster`, `round-animal-sticker`) into transparent game sprites, quantize first (`--scale 1` or `--native-out`) so background pixels flatten to a single exact Hex color, then strip the solid background cleanly (`omg image cutout <file> --trim` or key out `bg_hex`).

## Gotchas

- **Only `japanese-landscape` uses dithering**: The other 9 presets rely on crisp flat color clusters (`dither: false`). Never enable dithering on `two-tone-print`, `micro-icon-16`, or `round-animal-sticker`, or noisy single-pixel speckles will break their clean silhouettes.
- **Subject framing on `two-tone-print` and `round-animal-sticker`**: Diffusion models sometimes draw the still-life or animal too large, touching the inset border frame. Keep the explicit `50-55%` width (or `30-45` logical pixels) margin instruction in the prompt, and visually inspect the quantized output to confirm the inset frame and margins remain unobstructed.
