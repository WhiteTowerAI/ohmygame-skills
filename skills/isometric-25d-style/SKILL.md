---
name: isometric-25d-style
description: "Build 2.5D isometric games with exact 2:1 diamond grid math, mouse picking, viewport culling, seamless tile prompts, and topological multi-tile depth sorting (assets/iso-math-depth.js). Use for isometric RPGs, tactics, city builders, farm sims, or tower defense."
metadata:
  ohmygame-title: "Isometric 2.5D Style"
  ohmygame-title-zh-CN: "2.5D 等距斜视角"
  ohmygame-description: "Build 2.5D isometric worlds with exact 2:1 diamond grid math, picking, culling, and multi-tile depth sorting."
  ohmygame-description-zh-CN: "用精确 2:1 菱形网格数学、点选拾取、视口裁剪与多格拓扑深度排序构建 2.5D 等距世界。"
---

# Isometric 2.5D World & Depth Sorting

Isometric games break visually when AI guesses diamond math or sorts multi-tile buildings by simple screen `Y` alone (causing characters behind wide walls to draw on top of them). Use the verified `2:1` math and topological depth sorter in [`assets/iso-math-depth.js`](assets/iso-math-depth.js).

## Core Pipeline

1. **Lock the 2:1 Isometric Art Contract**
   - Standard pixel/2D isometric tiles use a **2:1 width-to-height diamond** (e.g., `64×32`, `128×64`, or `256×128`), camera pitch `~26.565°` (`arctan(0.5)`), top-left directional sun.
   - **Ground Tiles**: Must sit inside the exact `tileW × tileH` diamond footprint with seamless edges; prompt for isolated flat diamond tiles on a solid cutout background, then run `omg image cutout`.
   - **Props & Multi-Tile Buildings**: Anchor every sprite at the **bottom-most vertex of its base diamond** (`anchorX = 0.5`, `anchorY = 1.0` minus base thickness) and declare its grid footprint (`sizeCol × sizeRow`, e.g., `2×3` for a barn).
   - **Characters**: Anchor strictly between the character's feet (`(col, row)` float coordinates) so rotation across 4 or 8 directions never shifts world position.

2. **Two-Pass Pure Render Loop (Zero Per-Frame Allocations)**
   - **Pass 1 (Ground Layer)**: Compute visible `(col, row)` bounds via `visibleIsoBounds()`, draw only in-viewport ground tiles in back-to-front `(col + row)` order.
   - **Pass 2 (Objects & Actors)**: Sort dynamic actors and multi-tile buildings via `sortIsoRenderables(entities)` from [`assets/iso-math-depth.js`](assets/iso-math-depth.js), which performs topological occlusion sorting across `[minCol..maxCol, minRow..maxRow]` bounding boxes rather than naive point `Y` sorting.

3. **Red-Flag Checks Before Delivery**
   - Walk the player around all 4 sides of a `2×2` building or tall tree in `omg play` and inspect screenshots to confirm zero depth popping or clipping.
   - Click 4 diamond corners to verify `screenToGrid()` selects the exact hovered tile without half-tile offset drift.
