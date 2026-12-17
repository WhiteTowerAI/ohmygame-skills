---
name: create-game-assets
description: "Plan, batch-generate, and deterministically normalize consistent 2D game asset families with omg gen image, omg image cutout, and scripts/normalize_sprites.py (feet-anchor alignment, halo cleanup, uniform canvas sizing, and in-game screenshot QA)."
metadata:
  ohmygame-title: "Create Game Assets"
  ohmygame-title-zh-CN: "2D 批量资产制作"
  ohmygame-description: "Batch-generate cohesive 2D sprite families, strip backgrounds cleanly, and normalize bottom-center anchors."
  ohmygame-description-zh-CN: "批量生成风格统一的 2D 游戏精灵系列，干净抠图去杂边并统一脚底居中锚点与画布尺寸。"
---

# Create & Normalize Game Assets

Stop generating one-off mismatched sprites that float at random heights or carry white/green cutout halos. Lock one visual target, batch-generate asset families in parallel, normalize pivots deterministically, and verify inside a live `omg play` screenshot.

## Workflow

1. **Approve the Visual Target First**
   - Define one concrete style block before generating a family: camera elevation (side-view, 3/4 top-down, 2:1 isometric), light direction (top-left 45°), line weight, surface shading (cel 3-tone, painted, lit pixel), and 5–8 anchor hex colors.
   - Generate **1 hero reference sample** first (`omg gen image "..." --save-as assets/ref-hero.png`), inspect it as an image, and only batch-generate the rest of the cast/props once the sample reads cleanly.

2. **Parallel Batch Generation & Free Local Cutout**
   - Queue sibling assets concurrently so generation finishes in one wait:
     ```bash
     omg gen image "..." --aspect-ratio 1:1 --save-as assets/raw/knight.png --wait 0
     omg gen image "..." --aspect-ratio 1:1 --save-as assets/raw/goblin.png --wait 0
     omg job wait <id1> <id2>
     ```
   - Strip solid backgrounds locally for free:
     ```bash
     omg image cutout assets/raw/knight.png --trim
     ```

3. **Deterministic Feet-Anchor & Scale Normalization (`scripts/normalize_sprites.py`)**
   Raw cutouts have arbitrary bounding boxes, causing characters to jitter or hover above platforms. Run the bundled normalizer across every character/prop folder:
   ```bash
   python3 <SKILL_DIR>/scripts/normalize_sprites.py assets/raw assets/sprites --canvas 128x128 --subject-height 96 --bottom-pad 4
   ```
   Every output PNG shares the exact `128×128` frame with its lowest opaque foot pixel planted at `(64, 124)`, de-haloing semi-transparent fringe pixels and writing `assets/sprites/manifest.json` (`anchor: { x: 0.5, y: 0.9688 }`).

4. **In-Context Verification & Credits**
   - Boot the game and capture an active gameplay frame via `omg play --step shot`; read the screenshot to verify figure-ground contrast and relative character scale.
   - Record any third-party CC0 / CC BY / open-source assets in `CREDITS.md`.
