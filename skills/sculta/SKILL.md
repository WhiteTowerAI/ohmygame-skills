---
name: sculta
description: "Model watertight hard-surface 3D props, modular architecture, vehicles, and mechanical parts in milliseconds via Sculta-Pipe (sculta / sculta-3d WASM CLI or MCP), rendering 4-view studio PNGs and meter-scaled glTF .glb with zero AI credits or Blender. Use omg gen 3d for organic characters."
metadata:
  ohmygame-title: "Sculta Parametric 3D"
  ohmygame-title-zh-CN: "Sculta 参数化 3D 建模"
  ohmygame-description: "Model watertight hard-surface 3D props, modular architecture, and vehicles to meter-scaled GLB in milliseconds."
  ohmygame-description-zh-CN: "毫秒级参数化生成水密硬表面 3D 道具、模块化建筑与载具 GLB，无需 AI 额度或 Blender。"
---

# Sculta Parametric & Hard-Surface 3D Modeling for Games

Use **Sculta** (`wrong-nebula/sculta` / npm `sculta-3d`) whenever a 3D or 2.5D game needs **hard-surface props, modular level architecture, vehicles, weapons, mechanical parts, furniture, board-game pieces, or CAD/3D-printable solids**. Instead of stacking raw `THREE.BoxGeometry` primitives in game code or spending `omg gen 3d` credits on geometric objects, author a compact declarative `.sculta` script (`Sculta-Pipe`), verify strict watertight manifold topology (`WT=ok`), inspect its zero-GPU 4-view studio PNG render in milliseconds, and export a meter-scaled glTF 2.0 `.glb` straight into `public/models/`.

## 1. Asset Routing Boundaries

- **Use `sculta` for**:
  - Modular environment kits (stone arches, walls, pillars, stairs, bridges, towers, sci-fi corridors, doors, crates, barrels, chests, lanterns).
  - Hard-surface vehicles, turrets, mechs, weapons, coins, pickups, traps, involute gears, and 3D-printable `.stl` / `.3mf` / `.step` parts.
  - Procedural in-browser 3D mesh generation via `sculta-3d` / `sculta-3d/edge` (~0.8 MB zero-import WASM).
- **Use `omg gen 3d` + `model-cleanup-3d` for**:
  - Organic sculpted characters, creatures, monsters, foliage, and rigged humanoids.
- **Use `sprite-stacking` for**:
  - Retro 2D pixel-art slice-stacked fake-3D sprites rendered on 2D Canvas / PixiJS / Phaser.

## 2. Running Sculta (Native CLI, Zero-Install `npx` WASM, or MCP)

Use the bundled wrapper [`scripts/run_sculta.mjs`](scripts/run_sculta.mjs), which runs a fast syntax preflight (catching `//` comments or missing `bevel()` edge selectors), resolves a local `sculta` binary (`PATH` or `~/.local/bin/sculta`), and falls back automatically to zero-install `npx -y -p sculta-3d sculta`:

```bash
# Validate syntax, evaluate in strict manifold mode, export GLB, and render a 4-view studio PNG
node <SKILL_DIR>/scripts/run_sculta.mjs build assets/sculta/archway.sculta \
  --out public/models/archway.glb \
  --preview .ohmygame/previews/archway-quad.png \
  --lint
```

Direct CLI & MCP equivalents when `sculta` or `sculta-mcp` is configured:

```bash
# Print the ~485-token official Sculta-Pipe language spec
npx -y -p sculta-3d sculta spec

# Strict transactional evaluation + full multi-part scene export + 4-view PNG
npx -y -p sculta-3d sculta eval --strict --critique --scene \
  --out public/models/prop.glb \
  --render .ohmygame/previews/prop-quad.png \
  assets/sculta/prop.sculta
```

For multi-turn interactive modeling in MCP-capable agents, Sculta's stdio MCP server (`npx -y -p sculta-3d sculta-mcp`) exposes 4 tools (`eval`, `inspect`, `tx`, `export`) in a ~900-token schema with copy-on-write checkpoints (`tx`).

## 3. Game-Ready `Sculta-Pipe` Rules

Read [`references/sculta-pipe-cheatsheet.md`](references/sculta-pipe-cheatsheet.md) for full primitive signatures and copyable game-prop recipes. Follow these five rules on every `.sculta` asset:

1. **Z-Up Authoring -> Y-Up Meter `.glb` Export**:
   - `Sculta-Pipe` uses **Z-up** (`X` width, `Y` depth, `Z` vertical height). Sculta's `.glb` exporter automatically converts geometry to **glTF 2.0 Y-up** scaled in **meters**.
   - Default unit is meters (`1.0 = 1m`: crate `0.8`, doorway `2.2`, turret `1.6`). If you declare `units("mm")` for fine mechanical parts, Sculta still scales exported `.glb` files to meters automatically while keeping millimeters in `.step` / `.3mf`.
2. **Ground-Origin Snap (`Z = 0`) & Relational Stacking**:
   - Land every game prop's base flush on `Z = 0` (`| align("z", "min", 0)` or `| align_z0(0)`) and stack upper sub-parts relationally (`| on(base)`) so the exported `.glb` rests cleanly on `Y = 0` in Three.js without sinking or floating.
3. **Underscore `_` Prefix for Helpers & Oversized Cutters**:
   - Prefix intermediate boolean cutters and construction solids with `_` (e.g., `_bore = cyl(0.25, 1.4)`). Sculta exports **only non-underscored named parts** into the final `.glb` scene.
   - Make `cut(...)` tools extend `+0.02m` (`+1mm`) past the host surface so booleans never leave coplanar zero-thickness slivers.
4. **Semantic Edge Bevels & Distinct PBR Material Slots**:
   - Always pass a semantic edge-selector string first to `bevel()` — `"vertical"`, `"top_rim"`, `"bottom_rim"`, `"outer_rim"`, `"sharp"`, or `"all"` (never bare `bevel(0.05)`). Catching highlights on beveled edges immediately eliminates flat CG programmer-art edges under `threejs-game` lighting.
   - Assign named PBR materials (`| mat("aged_bronze", color=(0.46, 0.34, 0.18), metallic=0.82, roughness=0.34)`) to distinct sub-parts, use `| unwrap()` when UVs are needed, and `| decimate(0.5)` if dense curves exceed `5,000` triangles.
5. **Comments Use `#` Only**:
   - `Sculta-Pipe` comments start with `#` (never `//` or `/* */`).

## 4. Visual & Geometric Verification Gate

Never ship a blind `.glb` into a game scene without checking two outputs:
1. **Strict Manifold & Contact Lint**: Keep `--strict` enabled. If Sculta exits with code `3` (`SCULTA_BOOLEAN_APPROXIMATE`), adjust cutter clearance or bevel width rather than forcing `--no-strict`. On multi-part assemblies, check `lint` contact relations (`CONTACT` vs unintended `INTERSECTING` or floating `DISJOINT` parts).
2. **Inspect the 4-View Studio PNG**: View the generated `--preview` (`quad` 4-view SSAO + silhouette render) to verify silhouette proportions, bevel readability, material contrast, and `Z = 0` ground alignment before loading the `.glb` in Three.js and capturing an in-game `omg play --step shot`.
