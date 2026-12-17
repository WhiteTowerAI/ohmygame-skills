---
name: anime-2d-character-style
description: "Maintain 2D anime/hand-drawn character consistency across portraits, CGs, and skeletal rigs: turnaround model sheets, dynamic portrait relighting & breathing motion (assets/portrait-relight.js), Live2D/Spine layer splitting, and scripts/check_foot_slide.mjs locomotion gate."
metadata:
  ohmygame-title: "Anime 2D Character Style"
  ohmygame-title-zh-CN: "二次元 2D 角色美术"
  ohmygame-description: "Keep 2D anime characters consistent across turnarounds, dynamic rim-lit portraits, and skeletal rigs."
  ohmygame-description-zh-CN: "保持 2D 二次元角色在三视图、动态补光呼吸立绘与骨骼动画中的高度一致，并检测滑步。"
---

# Anime & Hand-Drawn 2D Character Pipeline

Keep 2D characters on-model across expressions, CGs, and animations, and bring static cutouts to life without uncanny limb sliding.

## 1. Lock the Character Turnaround Sheet First

Before generating multiple story CGs, expressions, or 3D/video derivatives (`omg gen video` / `omg gen 3d`), generate **one master Character Turnaround Sheet** (`omg gen image --aspect-ratio 16:9`):
- Front, 3/4, side, and back full-body views on a neutral flat background (`#E8E6E3`), consistent head-to-body ratio, exact hair silhouette, clothing trim colors, and signature accessory placement.
- Pass this master sheet as reference context for subsequent expression deltas or outfit states so faces and costumes never drift between scenes.

## 2. Bring Static Cutouts Alive (`assets/portrait-relight.js`)

For card games, RPG dialogue portraits, and visual novels where full Live2D/Spine rigging is overkill:
- Cut out the full-body or bust character (`omg image cutout <file> --trim`).
- Render through [`assets/portrait-relight.js`](assets/portrait-relight.js) to add **ambient rim-light tinting**, **pointer/torch-reactive directional edge lighting**, **subtle breathing chest/shoulder wave**, and **upper-strand hair sway** at 60fps on a standard Canvas.

## 3. Skeletal Layer Splitting & Foot-Slide Gate (`scripts/check_foot_slide.mjs`)

When animating 2D characters on a Spine/Live2D-style skeleton:
1. **Layer Cut & Occlusion Backfill**: Split into `hair_back`, `cloak_back`, `torso`, `head`, `eyes_mouth`, `arm_far`, `leg_far`, `leg_near`, `arm_near`, `hair_front`. Paint clean occluded pixels behind joints so rotations never expose transparent gaps, and darken far-side limbs by `12–18%` value so near/far legs read clearly in side view.
2. **Locomotion Gate**: Export per-frame contact telemetry (`{ frame, plantedFootX, plantedFootY, nearLimbLuma, farLimbLuma }`) and run:
   ```bash
   node <SKILL_DIR>/scripts/check_foot_slide.mjs walk-metrics.json --max-slide-px 2.0
   ```
   Fix heel-peel bone drift until `slidePxMax <= 2.0` before shipping walk/run cycles.
