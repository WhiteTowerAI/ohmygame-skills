---
name: pixel-liquid-gif
description: "Procedurally generate crisp 64x64 cel-shaded pixel-art liquid animations (100 curated presets + custom vessels, fluid motions, and particle effects) as animated GIFs or transparent PNG sprite strips for RPG potions, cafe/bartending games, and lab UIs."
metadata:
  ohmygame-categories: assets art-style
  ohmygame-title: "Pixel Liquid GIF"
  ohmygame-title-zh-CN: "像素液体动图"
  ohmygame-description: "Procedurally generate 100+ crisp 64x64 cel-shaded pixel-art liquid animations as GIFs or transparent PNG sprite strips."
  ohmygame-description-zh-CN: "纯程序化生成 100+ 款 64×64 赛璐珞像素液体动图（炼金药水、咖啡奶茶、熔岩试剂），支持导出 GIF 与透明 PNG 精灵帧表。"
---

# Pixel Liquid GIF & Sprite-Strip Generator (`pixel-liquid-gif`)

> **OhMyGame Integration Note**:
> - Pure procedural local generator (`numpy` + `Pillow`) requiring zero AI image-generation credits. Resolve Python without halting: use `python3` if `python3 -c "import numpy, PIL"` succeeds, `uv run --with numpy --with pillow python3` if `uv` is installed, or auto-bootstrap `/tmp/omg-py-venv` once (`[ -x /tmp/omg-py-venv/bin/python ] || (python3 -m venv /tmp/omg-py-venv && /tmp/omg-py-venv/bin/pip install -q numpy pillow)`).
> - Never write generated files into `<SKILL_DIR>`. Always target a directory inside the user's game project (such as `assets/sprites/liquids/` or `public/assets/potions/`).
> - For Phaser, PixiJS, HTML5 Canvas 2D, or Godot games, pass `--transparent --spritesheet --scale 1` (native `64x64` frames) or `--scale 2` (`128x128` frames) to export lossless RGBA horizontal PNG sprite strips ready for direct engine playback.

Packages a deterministic `64x64` pixel-art fluid animation engine with **100 curated presets** across 10 categories, 10 parametric vessel silhouettes, 6 wave-physics motion modes, and 11 particle/garnish effects.

## When to Use

- Batch-generating cohesive animated RPG alchemy potions, poison vials, flasks, or molten element icons with zero frame-to-frame AI flicker.
- Creating animated drinks (espresso, matcha latte, brown-sugar boba tea, fizzy sodas, cocktails) for cafe, tavern, bartending, or cooking simulation games.
- Exporting either standalone animated `.gif` previews (default `4x` nearest-neighbor `256x256`) or transparent RGBA horizontal `.png` sprite strips (`32` frames for seamless loops; `40` frames for pour/fizz/layered fills).

## Bundled Scripts & Catalog

- [`scripts/liquid_engine.py`](scripts/liquid_engine.py) - Parametric `64x64` RGBA fluid & vessel renderer supporting preset IDs, categories, custom hex palettes, `--transparent`, and `--spritesheet`.
- [`scripts/build_sheets.py`](scripts/build_sheets.py) - Builds a `10x10` overview contact atlas (`atlas_100.png`) and an interactive live-playing `index.html` gallery from a directory of generated GIFs.
- [`scripts/catalog.json`](scripts/catalog.json) and [`references/catalog.md`](references/catalog.md) - Full searchable index of all 100 presets (`001`-`100`) across `nature`, `coffee`, `tea`, `soda`, `cocktail`, `potion`, `lab`, `element`, `sweet`, and `cyber`.

## Workflow

1. **Browse or pick presets** from [`references/catalog.md`](references/catalog.md) or via CLI:

   ```bash
   python3 "<SKILL_DIR>/scripts/liquid_engine.py" --list
   ```

2. **Generate presets or whole categories into the game project**:

   ```bash
   # Specific presets as 256x256 GIFs (051 health potion, 052 mana potion, 054 poison vial)
   python3 "<SKILL_DIR>/scripts/liquid_engine.py" --id 051 052 054 --out assets/potions

   # Transparent native 64x64 RGBA PNG sprite strips + GIFs for an entire RPG potion set
   python3 "<SKILL_DIR>/scripts/liquid_engine.py" \
     --category potion \
     --scale 1 \
     --transparent \
     --spritesheet \
     --out public/assets/potions
   ```

3. **Compose a custom liquid formula** by pairing any vessel, motion, effect, and 6-7 hex colors (`bg,deep,mid,hi,bright,accent[,layer2]`):

   ```bash
   # Direct transparent RGBA PNG sprite strip (32 frames x 64x64 = 2048x64)
   python3 "<SKILL_DIR>/scripts/liquid_engine.py" --custom \
     --vessel wine_glass \
     --motion swirl \
     --effect sparkles \
     --colors "#1c1a2e,#4a228e,#8444d6,#b87aff,#e2c2ff,#7ef4ff" \
     --scale 1 \
     --transparent \
     --out public/assets/potions/astral_goblet_strip.png
   ```

4. **Load in Web Game Engines with Nearest-Neighbor Filtering**:
   - `boil`, `drip`, and `swirl` presets output **32-frame seamless loops** (`frameWidth = 64 * scale`, `frameHeight = 64 * scale`, ~12.5 FPS).
   - `pour`, `fizz`, and `layered` presets output **40-frame fill animations** (Frame 0 starts as an empty vessel, fills through Frame 17, rebounds with a standing-wave shimmer, and settles full by Frame 39; for static inventory thumbnails, display Frame `24` rather than Frame `0`).

## Building Blocks

- **Vessels (`--vessel`)**: `tumbler`, `beaker`, `round_flask`, `erlenmeyer`, `wine_glass`, `coffee_mug`, `boba_cup`, `potion_bottle`, `teacup`, `test_tube`
- **Motion Modes (`--motion`)**: `pour`, `boil`, `fizz`, `layered` (uses optional 7th `layer2` hex color), `drip`, `swirl`
- **Effects (`--effect`)**: `none`, `bubbles`, `steam`, `foam`, `ice`, `boba`, `embers`, `sparkles`, `vapor`, `petals`, `citrus`

## Gotchas

- **Empty Frame 0 on `pour` / `fizz` / `layered` modes**: Fill modes intentionally begin with an empty cup on Frame 0 so pouring plays from start to full. When extracting a single static icon frame or using an always-full looping idle icon in an RPG inventory grid, pick `swirl`, `boil`, or `drip` (all 32 frames full and seamlessly looping) or index into Frame `24+` of a `pour` strip.
- **Keep Nearest-Neighbor scaling in CSS and WebGL**: Always render with `image-rendering: pixelated` or `NearestFilter` so `1px` glass highlights and cel-shaded liquid bands stay razor-sharp.
