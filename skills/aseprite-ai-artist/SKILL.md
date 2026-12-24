---
name: aseprite-ai-artist
description: "Refine, fix, recolor, shade, rig, animate, critique, and export existing or new pixel-art assets in Aseprite (live open window or headless batch mode via @pebbly/aseprite-ai-artist MCP) backed by 62 pixel-craft rulebooks, 2,006 palettes, ASCII palette-index grid diffs, and cold-read pixel critique."
license: MIT
metadata:
  version: "0.9.0"
  ohmygame-title: "Aseprite AI Artist"
  ohmygame-title-zh-CN: "Aseprite 像素精修师"
  ohmygame-description: "Refine, shade, re-palette, rig, and animate existing pixel-art assets in live or headless Aseprite with 62 pixel-craft rulebooks and ASCII grid diffs."
  ohmygame-description-zh-CN: "专攻已有像素美术资产的无损精修、色相偏移受光、调色板收敛、分层拆件绑定与帧动画打磨，内置 62 篇像素工艺规则库与 Aseprite 实时/无头桥接流程。"
---

# Aseprite AI Artist — Pixel Asset Refinement & Studio Craft

> **OhMyGame Asset-Refinement Positioning**:
> - **Primary role**: Surgical refinement and iteration on **existing pixel-art assets** (`.aseprite`, `.ase`, or imported `.png` sprites/tilesets) — cleaning AI-generated pixel tells ([`references/rules/92-generated-art-tells.md`](references/rules/92-generated-art-tells.md)), repairing silhouettes/hands/faces via palette-locked ASCII grid diffs ([`references/workflows/fix.md`](references/workflows/fix.md)), replacing flat brightness shading with hue-shifted volume ([`references/workflows/shade.md`](references/workflows/shade.md)), converging muddy colors onto disciplined ramps ([`references/workflows/palette.md`](references/workflows/palette.md)), splitting baked sprites onto animatable limb layers ([`references/workflows/rig.md`](references/workflows/rig.md)), authoring tagged cycles ([`references/workflows/animate.md`](references/workflows/animate.md)), and running blind cold-read QA ([`references/workflows/review.md`](references/workflows/review.md)) before engine export ([`references/workflows/export.md`](references/workflows/export.md)).
> - **Runtime modes**:
>   1. **MCP Server (`@pebbly/aseprite-ai-artist`, recommended when Aseprite 1.3+ & Node 22.6+ are present)**: Drives either the user's **open Aseprite window** (`mode="live"`, every edit is a single `Ctrl+Z` transaction) or a **headless batch Aseprite** (`npx -y @pebbly/aseprite-ai-artist serve --headless --aseprite <PATH>`). See [`references/install.md`](references/install.md) and [`references/tools.md`](references/tools.md).
>   2. **Aseprite CLI Fallback (when MCP is not configured but Aseprite is installed)**: Discover Aseprite at `/Applications/Aseprite.app/Contents/MacOS/aseprite` (macOS), `Aseprite.exe` / Steam `steamapps/common/Aseprite` (Windows), or `aseprite` on `PATH` for `--batch --script` Lua operations and packed/grid sheet exports.
>   3. **No-Aseprite Graceful Fallback (when Aseprite is NOT installed locally)**:
>      - **Explicit Aseprite / `.aseprite` / `.ase` / `--live` requests**: Stop and clearly tell the user Aseprite 1.3+ is not installed (never corrupt or fake binary `.aseprite` files).
>      - **General `.png` / `.gif` pixel-art refinement, shading, palette, or new sprite requests (Aseprite not named)**: Do **not** block or error out. Briefly note once that Aseprite is not installed (outputs will be `.png` / `.gif` + JSON rather than `.aseprite`), apply the 62 craft rulebooks ([`references/rules/README.md`](references/rules/README.md)), 2,006 palettes ([`knowledge/palettes.json`](knowledge/palettes.json)), snapshot-before-edit guard, and cold-read critique ([`references/workflows/review.md`](references/workflows/review.md)), and execute pixel operations via installed zero-Aseprite skills (such as `proper-pixel-art`, `pixel-art-studio`, or `generate2dsprite`) or a non-destructive Python/Node pixel script.

## Non-Negotiable Refinement Laws

1. **Inspect Before Touching Any Pixel**: Always read the existing sprite's dimensions, color mode, layer hierarchy, frame tags, slices, and palette first (`sprite_info` + `look op="preview"` + `look op="ascii"` on the target region). Never guess layer names or overwrite an `.aseprite` source file during export.
2. **Snapshot & Fix — Never Redraw What Already Works**:
   - Before modifying an existing asset, save a scratch snapshot (`.aseprite` / `.png` or exact ASCII grid rows).
   - Scope edits tightly with layer targets, rectangular regions, or selections. Read the region via `look op="ascii" rulers=false`, edit only the faulty glyph cells, and write back in **one** batched `draw` (`kind="grid"`) or `recolor` transaction.
   - If a refinement pass alters more than ~25% of a layer's opaque pixels when the user only asked for a localized touch-up, restore the snapshot and apply a tighter edit.
   - Verify every edit with `look op="diff"` (`changedBounds` must match only the intended part) and `validate`.
3. **Respect Aseprite Boundaries & Graceful PNG Fallback**: If the user asked to edit an open document in their live Aseprite window and `preflight` reports `not_connected`, never edit that `.aseprite` file behind their back on disk (their next save would destroy your edit or theirs) — ask once whether to attach the live window or run headless to a new output path. Likewise, if Aseprite is not installed at all and the request explicitly targets `.aseprite`/`.ase` or names Aseprite, stop and report the missing dependency; if the request only targets `.png`/`.gif` assets without naming Aseprite, inform the user once and proceed cleanly via Runtime Mode 3 above rather than blocking.
4. **Eliminate Generated-Art Tells ([`references/rules/92-generated-art-tells.md`](references/rules/92-generated-art-tells.md))**:
   - Fix mixels (inconsistent pixel scales), pillow shading, staircase jaggies, orphan single-pixel noise speckles, and muddy near-duplicate RGB colors (`palette op="analyze"` + `snap`).
   - Apply proper **hue-shifted shading** ([`references/workflows/shade.md`](references/workflows/shade.md)): rotate shadows toward cool blue/violet and highlights toward warm yellow/amber rather than sliding pure lightness.
   - On character sprites, keep silhouettes readable at `1x` and follow project art direction (for female characters, maintain modest full-length robes, trousers, or leggings meeting boots — never bare legs or short skirts).
5. **Cold-Read Critique Gate (`>= 7/10`, Zero `BLOCKING` Findings)**: Before declaring an asset done, run [`references/workflows/review.md`](references/workflows/review.md) (or delegate to a fresh critic subagent with [`references/specialists/pixel-critic.md`](references/specialists/pixel-critic.md) that has not seen your prompt intent) and decide fixes by blind A/B comparison against the pre-edit snapshot.

## Workflow Router

Start with [`references/workflows/studio.md`](references/workflows/studio.md) for multi-step requests, or jump directly to the matching workflow:

| Task / User Request | Workflow Reference | Key Focus |
| :--- | :--- | :--- |
| **Refine / touch up existing art** ("fix the hands", "clean up AI noise", "make it sharper") | [`references/workflows/fix.md`](references/workflows/fix.md) | Tight region scoping, ASCII grid patch, `look op="diff"` bounds check |
| **Add volume / fix flat or pillow shading** | [`references/workflows/shade.md`](references/workflows/shade.md) | Upper-left or authored light key, hue-shifted ramps, material speculars |
| **Repair sprawling colors or apply retro palette** | [`references/workflows/palette.md`](references/workflows/palette.md) | Converge near-duplicates, snap off-palette pixels, search 2,006 palettes in [`knowledge/palettes.json`](knowledge/palettes.json) |
| **Audit quality / "why does this sprite look off?"** | [`references/workflows/review.md`](references/workflows/review.md) | Cold read at `1x`, mechanical jaggie/orphan/banding checks, scored critique |
| **Split a flat character into animatable limbs** | [`references/workflows/rig.md`](references/workflows/rig.md) | Standard bottom-to-top Z-ordered limb layers (`back_arm` -> `torso` -> `head` -> `front_arm`) |
| **Animate idle, walk, run, jump, or attack cycles** | [`references/workflows/animate.md`](references/workflows/animate.md) | Key poses, non-metronome frame durations (ms), tagged loops, `filmstrip` & `onion` checks |
| **Build or deduplicate seamless tilesets** | [`references/workflows/tileset.md`](references/workflows/tileset.md) | Tile grid lock, edge wrap verification, autotile bitmasks, Tiled/Godot export |
| **Export spritesheets, JSON atlases, GIFs, 9-slices** | [`references/workflows/export.md`](references/workflows/export.md) | Engine-matched Phaser / PixiJS / Godot / Tiled sheet layout, frame tags, 9-patch centers & pivots |
| **Scope an open-ended new sprite request** | [`references/workflows/brief.md`](references/workflows/brief.md) | Lock canvas size, view, palette, outline style, and light in one message |
| **Turn reference art or concept sheets into PixelSpec** | [`references/workflows/concept.md`](references/workflows/concept.md) | Concept prompt / reference import without blind downscale pixelization |
| **Initialize a clean `.aseprite` document** | [`references/workflows/new.md`](references/workflows/new.md) | Canvas dimensions, RGB/Indexed mode, transparent index 0, starter layers |
| **Draw a new sprite from silhouette to crisp pixels** | [`references/workflows/draw.md`](references/workflows/draw.md) | Silhouette block-in -> form -> hue-shifted shade -> selective outline -> bitmap text ([`knowledge/fonts/pixel5x7.json`](knowledge/fonts/pixel5x7.json)) |

## 62 Pixel-Art Craft Rulebooks (`references/rules/`)

Never draw or refine from vague intuition — read the 2–3 rule files matching the subject first (full index in [`references/rules/README.md`](references/rules/README.md)):

| Subject Domain | Bundled Rule Files |
| :--- | :--- |
| **Core Laws & Review** | [`00-core-principles.md`](references/rules/00-core-principles.md), [`01-palette-and-color.md`](references/rules/01-palette-and-color.md), [`02-shading-and-light.md`](references/rules/02-shading-and-light.md), [`03-silhouette-and-form.md`](references/rules/03-silhouette-and-form.md), [`04-outlines-and-edges.md`](references/rules/04-outlines-and-edges.md), [`05-animation.md`](references/rules/05-animation.md), [`06-layers-and-rigging.md`](references/rules/06-layers-and-rigging.md), [`07-review-checklist.md`](references/rules/07-review-checklist.md) |
| **Line, Clusters, AA & Scale** | [`10-lines-and-curves.md`](references/rules/10-lines-and-curves.md), [`11-clusters-and-noise.md`](references/rules/11-clusters-and-noise.md), [`12-anti-aliasing.md`](references/rules/12-anti-aliasing.md), [`13-dithering-and-texture.md`](references/rules/13-dithering-and-texture.md), [`14-readability-and-scale.md`](references/rules/14-readability-and-scale.md) |
| **Color & Material Surfaces** | [`20-color-for-pixel-art.md`](references/rules/20-color-for-pixel-art.md), [`21-limited-and-platform-palettes.md`](references/rules/21-limited-and-platform-palettes.md), [`22-materials-hard.md`](references/rules/22-materials-hard.md), [`23-materials-soft.md`](references/rules/23-materials-soft.md), [`24-lighting-scenarios.md`](references/rules/24-lighting-scenarios.md) |
| **Characters, Faces, Hands & Views** | [`30-proportions-by-size.md`](references/rules/30-proportions-by-size.md), [`31-anatomy-and-pose.md`](references/rules/31-anatomy-and-pose.md), [`32-heads-and-faces.md`](references/rules/32-heads-and-faces.md), [`33-eyes-and-expressions.md`](references/rules/33-eyes-and-expressions.md), [`34-hands-and-feet.md`](references/rules/34-hands-and-feet.md), [`35-hair-and-clothing.md`](references/rules/35-hair-and-clothing.md), [`36-character-design.md`](references/rules/36-character-design.md), [`37-views-and-directions.md`](references/rules/37-views-and-directions.md), [`38-portraits.md`](references/rules/38-portraits.md) |
| **Locomotion, Combat & Subpixel Motion** | [`40-timing-and-spacing.md`](references/rules/40-timing-and-spacing.md), [`41-idle-and-breathing.md`](references/rules/41-idle-and-breathing.md), [`42-walk-and-run.md`](references/rules/42-walk-and-run.md), [`43-jump-fall-land.md`](references/rules/43-jump-fall-land.md), [`44-attacks-and-impacts.md`](references/rules/44-attacks-and-impacts.md), [`45-secondary-motion.md`](references/rules/45-secondary-motion.md), [`46-subpixel-animation.md`](references/rules/46-subpixel-animation.md), [`47-top-down-animation.md`](references/rules/47-top-down-animation.md) |
| **Creatures, Animals & Monsters** | [`50-quadrupeds.md`](references/rules/50-quadrupeds.md), [`51-animal-gaits.md`](references/rules/51-animal-gaits.md), [`52-birds-and-flight.md`](references/rules/52-birds-and-flight.md), [`53-small-creatures.md`](references/rules/53-small-creatures.md), [`54-monster-design.md`](references/rules/54-monster-design.md) |
| **Environments, Water, Foliage & Tiles** | [`60-skies-and-atmosphere.md`](references/rules/60-skies-and-atmosphere.md), [`61-landscapes-and-terrain.md`](references/rules/61-landscapes-and-terrain.md), [`62-parallax-backgrounds.md`](references/rules/62-parallax-backgrounds.md), [`63-trees-and-foliage.md`](references/rules/63-trees-and-foliage.md), [`64-water.md`](references/rules/64-water.md), [`65-ground-rocks-grass.md`](references/rules/65-ground-rocks-grass.md), [`66-tiles-and-autotiling.md`](references/rules/66-tiles-and-autotiling.md), [`67-architecture-and-interiors.md`](references/rules/67-architecture-and-interiors.md) |
| **Isometric, Props & Vehicles** | [`70-perspective.md`](references/rules/70-perspective.md), [`71-isometric.md`](references/rules/71-isometric.md), [`72-3d-forms.md`](references/rules/72-3d-forms.md), [`73-props-and-items.md`](references/rules/73-props-and-items.md), [`74-vehicles-and-machines.md`](references/rules/74-vehicles-and-machines.md), [`75-rotation-and-turnarounds.md`](references/rules/75-rotation-and-turnarounds.md) |
| **VFX, HUD Icons, Fonts & Anti-AI Slop** | [`80-vfx-fire-smoke-magic.md`](references/rules/80-vfx-fire-smoke-magic.md), [`81-impacts-and-game-feel.md`](references/rules/81-impacts-and-game-feel.md), [`82-particles-and-weather.md`](references/rules/82-particles-and-weather.md), [`83-ui-and-icons.md`](references/rules/83-ui-and-icons.md), [`84-bitmap-fonts.md`](references/rules/84-bitmap-fonts.md), [`90-platform-styles.md`](references/rules/90-platform-styles.md), [`91-composition-and-scenes.md`](references/rules/91-composition-and-scenes.md), [`92-generated-art-tells.md`](references/rules/92-generated-art-tells.md) |

## Specialist Subagent Briefs & MCP Reference

- **Specialist subagent prompts** (for delegating isolated stages): [`references/specialists/palette-smith.md`](references/specialists/palette-smith.md), [`references/specialists/rig-builder.md`](references/specialists/rig-builder.md), [`references/specialists/animation-director.md`](references/specialists/animation-director.md), and [`references/specialists/pixel-critic.md`](references/specialists/pixel-critic.md).
- **18 MCP Tools & Extension Setup**: [`references/tools.md`](references/tools.md), [`references/install.md`](references/install.md), and [`references/palettes.md`](references/palettes.md).
