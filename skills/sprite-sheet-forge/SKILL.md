---
name: sprite-sheet-forge
description: "Generate, slice, chroma-clean (preserving 1px dark outlines), baseline-register, palette-lock, QA, and pack 2D pixel/HD game character, boss, prop, and VFX sprite sheets into Phaser, PixiJS, Aseprite JSON, and Godot 4 SpriteFrames atlases using omg gen image/video and scripts/sprite_forge.py."
license: "MIT AND Apache-2.0"
metadata:
  version: "1.0.0"
  ohmygame-categories: pixel-art assets
  ohmygame-title: "Sprite Sheet Forge"
  ohmygame-title-zh-CN: "2D 精灵切帧与引擎图集工坊"
  ohmygame-description: "Turn master stills, action-row sheets, or animation clips into chroma-cleaned, foot-aligned, palette-locked Phaser, PixiJS, Aseprite, and Godot atlases."
  ohmygame-description-zh-CN: "从提示词主设定图或动作序列图出发，自动保护 1px 描边抠图、脚底基准线对齐、统一调色板并一键导出 Phaser/PixiJS/Aseprite/Godot 引擎图集。"
---

# Sprite Sheet Forge — Master-Still to Engine Atlas Pipeline (`sprite-sheet-forge`)

> **OhMyGame Native Media Routing**:
> - Never prompt the user for raw third-party API keys or external CLIs (`codex`, `grok`, `higgsfield`). Always generate master stills and action-row sprite sheets via **`omg gen image`** (and image-to-video motion clips via **`omg gen video`** when animating complex characters from an approved master still), then run [`scripts/sprite_forge.py`](scripts/sprite_forge.py) (`Zero-dependency Python 3 stdlib (optional Pillow fast-path)`) to clean, register, unify palettes, QA, and pack engine-ready atlases.
> - For female characters, always specify dignified full-length trousers, robes, or opaque leggings meeting boots (never bare legs or short skirts).

## End-to-End Sprite Forge Workflow

1. **Lock One Master Still Before Multi-Action Sheets ([`references/master-still.md`](references/master-still.md))**:
   - Define the target logical pixel height (`32px`, `48px`, `64px`, `96px`), camera elevation (side-view vs `3/4` top-down), light direction, and outline rule ([`references/pixel-looks.md`](references/pixel-looks.md), [`references/hibit.md`](references/hibit.md)).
   - Generate the character's neutral idle master still on a high-contrast solid chroma backdrop (`#00FF00` bright green, or `#FF00FF` magenta if the character wears green) so `1px` dark outlines survive extraction cleanly:
     ```bash
     omg gen image "64x64 pixel-art armored paladin in full plate and white cape, side-view idle stance, crisp 1px dark outline, flat #00FF00 chroma green background, no ground shadow, no text"        --aspect-ratio 1:1 --save-as assets/raw/paladin_master.png
     ```

2. **Generate Action-Row Sheets or Motion Clips ([`references/action-recipes.md`](references/action-recipes.md), [`references/animation-planning.md`](references/animation-planning.md))**:
   - **Action-Row Sheet Route (Props, VFX, Icons, crisp `4`–`6` frame pixel loops)**: Pass `paladin_master.png` as reference to `omg gen image` requesting an exact `R × C` grid (e.g. `3 rows × 4 columns`: row 1 `idle`, row 2 `walk`, row 3 `attack`) on the same solid `#00FF00` background with uniform cell spacing.
   - **Image-to-Video Route (Fluid multi-beat attacks)**: Generate a short clip from `paladin_master.png` via `omg gen video`, extract key pose frames into a folder, and pass that folder to `sprite_forge.py slice-and-pack`.

3. **Chroma-Clean, Register Feet Baselines, Unify Palette & Export Engine Atlases**:
   Run [`scripts/sprite_forge.py`](scripts/sprite_forge.py) to peel the chroma backdrop (protecting `1px` dark outlines from green/magenta erosion), register every frame's bounding box onto a fixed `--cell-w × --cell-h` canvas pinned at `bottom-center`, lock all frames onto a single shared palette, and emit ready-to-load engine bundles:

   ```bash
   python3 "<SKILL_DIR>/scripts/sprite_forge.py" slice-and-pack      --in assets/raw/paladin_3x4_green.png      --out-dir public/assets/sprites/paladin      --name paladin      --rows 3 --cols 4      --tags idle,walk,attack      --cell-w 64 --cell-h 64      --anchor bottom-center      --key green      --colors 28      --fps 10
   ```

   **Outputs written automatically**:
   - `paladin_sheet.png` — Clean transparent RGBA sprite sheet (`0` semi-transparent fringe pixels).
   - `paladin_atlas.json` — Phaser 3/4 & PixiJS v8 hash atlas with `"anchor": {"x": 0.5, "y": 1.0}`.
   - `paladin_aseprite.json` — Aseprite JSON-array metadata with `frameTags` (`idle`, `walk`, `attack`).
   - `paladin_godot.tres` — Ready-to-mount Godot 4 `SpriteFrames` resource (`AtlasTexture` regions + loop speeds).
   - `paladin_preview.gif` & `paladin_qa.png` — `2x` animated loop and QA contact sheet with red foot-baseline ruler.

4. **Visual QA Gate ([`references/engine-export.md`](references/engine-export.md), [`references/runtime-integration.md`](references/runtime-integration.md))**:
   Open `<name>_qa.png` and verify every grounded frame touches the red baseline line without vertical bobbing, weapon tips are never clipped at cell borders, and `1px` dark outlines remain intact.

## Specialist References

- Character proportions, silhouettes & battle figures: [`references/battle-figures.md`](references/battle-figures.md), [`references/character-animation.md`](references/character-animation.md), [`references/frames-and-clips.md`](references/frames-and-clips.md)
- Breakable boss limbs & multi-part destructibles: [`references/modes.md`](references/modes.md), [`references/processing.md`](references/processing.md)
- Palette discipline & prompt structure: [`references/palette-and-pixels.md`](references/palette-and-pixels.md), [`references/prompt-rules.md`](references/prompt-rules.md)
