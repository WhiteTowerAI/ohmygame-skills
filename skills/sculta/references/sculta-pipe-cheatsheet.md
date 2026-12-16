# Sculta-Pipe Syntax Cheat Sheet & Game Asset Recipes

## 1. Core Rules

- **Coordinate system**: `Sculta-Pipe` is **Z-up** (`X` right, `Y` forward/depth, `Z` up). Native `.glb` export converts automatically to **glTF 2.0 Y-up** in **meters**.
- **Units**: Default is meters (`1.0 = 1m`). Optional `units("mm")` at top of file for mechanical/3D-print dimensions (`.glb` still exports scaled to meters; `.step`/`.3mf` retain `mm`).
- **Comments**: `#` only (`//` and `/* */` throw syntax errors).
- **Export visibility**: Variables starting with `_` (e.g. `_cutter`, `_blank`) are private helpers; all public named variables export as named nodes/parts in the `.glb` scene.

## 2. Primitives

| Primitive | Signature | Typical Game / CAD Use |
| --- | --- | --- |
| `box` | `box(sx, sy, sz)` | Walls, crates, plinths, plates, beams |
| `cyl` | `cyl(r, h, segs=32, axis=z)` | Pillars, barrels, wheel hubs, drill bores |
| `pipe` | `pipe(ro, ri, h)` | Cannon barrels, rings, hollow towers, bushings |
| `cone` | `cone(r0, r1, h)` | Turret noses, roof spires, funnels, thrusters |
| `sphere` / `torus` | `sphere(r)` · `torus(R, r)` | Domes, orbs, rivets, handles, bumper rings |
| `gear` | `gear(z, m=2.0, h=10, bore=8)` | Clockwork traps, steampunk machinery, puzzle gears |
| `thread` | `thread(r0, r1, pitch, turns)` | Industrial bolts, screw shafts, mechanical props |
| `revolve` | `revolve([(r, z), ...], segs=40)` | Potions, vases, chess pieces, columns, thrusters |
| `loft` / `sweep` | `loft([(z, [(x, y), ...]), ...])` · `sweep(profile2d, path3d)` | Hulls, blades, horns, curved arches |
| `tube` | `tube([(x, y, z), ...], r=0.05)` | Cables, handrails, pipes, roll cages |
| `text3d` | `text3d("A1", height=0.2, depth=0.04)` | Crate stencils, floor numbers, sci-fi bulkhead signs |

## 3. Operators, Selectors & Placement

- **Edge/face selectors**: `"vertical"`, `"horizontal"`, `"top_rim"`, `"bottom_rim"`, `"outer_rim"`, `"top"`, `"sides"`, `"sharp"`, `"all"`.
- **Bevel / Fillet**: `| bevel("vertical", 0.04, segs=3)` or `| bevel("top_rim", 0.02, segs=2)`. Always pass the selector string first. Avoid running `bevel()` after organic `tube` or dense `revolve` ops.
- **Hollow / Shell**: `| shell(0.05, open_top=true)` hollows crates, chests, bowls, or enclosures with uniform wall thickness.
- **Booleans (`add` / `cut`)**:
  - Single offset: `| add(_boss, at=(0, 0, 0.4))` or `| cut(_bore, at=(0, 0, 0))`
  - Batch pattern: `| cut(_bolt_hole, at=[(-0.3, -0.2, 0), (0.3, -0.2, 0), (-0.3, 0.2, 0), (0.3, 0.2, 0)])`
  - Always extend cutters slightly beyond the cut face so faces are never coplanar.
- **Spatial Snapping & Repetition**:
  - `| align("z", "min", 0)` / `| align_z0(0)` — plant bottom flush on `Z = 0` ground plane.
  - `| on(base_part)` — rest bottom of part flush on top of `base_part`.
  - `| pattern_linear(...)` / `| pattern_radial(n, r=...)` — repeat battlements, bolts, or columns cleanly.
- **Materials & Mesh Conditioning**:
  - `| mat("name", color=(r, g, b), metallic=0.0..1.0, roughness=0.0..1.0)` — linear/sRGB `0..1` tuple exported into glTF PBR material factors.
  - `| unwrap()` — generate LSCM UV coordinates for `.glb` export.
  - `| decimate(0.5)` — topology-preserving QEM triangle reduction for mobile/web budgets.

## 4. Copyable Game Prop Recipes

### Recipe A — Stylized Beveled Supply Crate (`0.9m` cube, 2 PBR materials)

```sculta
# Meter-scale sci-fi / stylized supply crate planted at Z = 0 (zero interpenetration)
_cavity = box(0.82, 0.82, 0.82) | align("z", "min", 0.04)
_recess_x = box(0.94, 0.58, 0.58) | align("z", "center", 0.45)
_recess_y = box(0.58, 0.94, 0.58) | align("z", "center", 0.45)

crate_frame = box(0.90, 0.90, 0.90)
  | bevel("all", 0.045, segs=2)
  | align("z", "min", 0)
  | cut(_cavity)
  | cut(_recess_x)
  | cut(_recess_y)
  | mat("frame_steel", color=(0.20, 0.24, 0.30), metallic=0.72, roughness=0.36)

crate_panels = box(0.816, 0.816, 0.816)
  | bevel("all", 0.03, segs=2)
  | align("z", "min", 0.042)
  | mat("amber_cargo", color=(0.82, 0.52, 0.16), metallic=0.15, roughness=0.58)
```

### Recipe B — Modular Stone Courtyard Archway (`3.2m` wide × `3.8m` tall)

```sculta
# Modular dungeon / courtyard stone arch with plinths and keystone
_opening_box = box(1.80, 1.20, 2.30) | align("z", "min", -0.05)
_opening_arch = cyl(0.90, 1.20, segs=32, axis=y) | align("z", "center", 2.25)

arch_wall = box(3.20, 0.72, 3.60)
  | bevel("vertical", 0.06, segs=2)
  | align("z", "min", 0)
  | cut(_opening_box)
  | cut(_opening_arch)
  | mat("warm_limestone", color=(0.68, 0.64, 0.57), metallic=0.04, roughness=0.82)

plinth_left = box(0.86, 0.92, 0.32)
  | bevel("top_rim", 0.04, segs=2)
  | align("x", "center", -1.15)
  | align("z", "min", 0)
  | mat("dark_basalt", color=(0.32, 0.33, 0.36), metallic=0.06, roughness=0.78)

plinth_right = box(0.86, 0.92, 0.32)
  | bevel("top_rim", 0.04, segs=2)
  | align("x", "center", 1.15)
  | align("z", "min", 0)
  | mat("dark_basalt", color=(0.32, 0.33, 0.36), metallic=0.06, roughness=0.78)
```

### Recipe C — Clockwork Puzzle Spur Gear (`mm` units -> auto-scaled `.glb`)

```sculta
units("mm")
_lightening_hole = cyl(9, 30, segs=24)

puzzle_gear = gear(24, m=3.0, h=14, bore=16)
  | cut(_lightening_hole, at=[(22, 0, 0), (-22, 0, 0), (0, 22, 0), (0, -22, 0)])
  | align("z", "min", 0)
  | mat("polished_brass", color=(0.83, 0.64, 0.26), metallic=0.88, roughness=0.26)
```
