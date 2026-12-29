# Rendering the paper island

The [runnable controller](../assets/godot/bank.gd) connects five original Godot canvas shaders. Treat the following as a trace of a frame. Sections marked **City extension** explain how the production game handles a larger moving world.

## 1. Keep a common coordinate system

Use a native `Node2D` with nearest sampling. See [the project settings](../assets/godot/project.godot) for lossless texture defaults, mipmaps off, alpha edge repair off and a 1280 × 720 canvas. Keep units in source pixels until the integer camera zoom. The study shows two screen pixels per source pixel. Load the PNG as RGBA without filtering. When packaging a game, use the engine's resource loader for imported textures and preserve numeric data maps.

[Grid math](../assets/godot/scripts/iso/iso_grid_math.gd) rotates logical cells clockwise before projection. A turn maps `(x,z)` to `(H-1-z,x)` and swaps width and height. Subtract half the rotated size minus half a cell to get centred `dx,dz`.

```text
world_x = 16 * (dx - dz)
world_y =  8 * (dx + dz) - 8 * (max(0, elevation) - 1)
```

Meadow is elevation 1. Remove the elevation term before inverse picking. At neutral height `dx = (world_x/16 + world_y/8)/2` and `dz = (world_y/8 - world_x/16)/2`. Restore the centre, then undo the turn. On a slope test candidates against their true surface. Keep a continuous logical position for walkers and snap the final render point.

For a 14 × 14 slab, (6.5,6.5) projects to (0,0), matching (256,144) in the 512 × 320 canvas. A two-by-two lot has its bottom tip 16 pixels below the centre. Subtract the matching sprite anchor there. Sort walkers and footprints by the same rotated diagonal. The original stride is 8, or 4 when the sum of map dimensions exceeds 416. Use the centre of the rotated bounds for a multi-cell sort key. Preserve small depth offsets for rails, occupants and moving attachments.

## 2. Build the passes

| Back to front in the study | Input and work | Observable check |
| --- | --- | --- |
| Paper, separate background layer | [Paper](../assets/godot/shaders/iso/iso_paper_backdrop.gdshader) uses a full-viewport surface, cream by day, apricot at dusk, indigo at night | The margin remains clean. Stars keep their source pitch. |
| River bed −32, surface −28 | The bed extends under the bank. [Water](../assets/godot/shaders/iso/iso_water_reflection.gdshader) clips the live reflected scene to the river mask, then distorts and breaks highlights | The reflection remains under the source. No mirror on the meadow. |
| Ground −24 | A single slab with per-pixel normals uses the [grade shader](../assets/godot/shaders/iso/iso_diorama_grade.gdshader) | The rim stays sharp. Water shows through the opening. |
| Cast shadows −14 | A transparent native-resolution viewport draws the actual current silhouettes. [Composite](../assets/godot/shaders/iso/iso_shadow_composite.gdshader) clips the merged result to the island | Overlaps avoid doubled darkness. A gust updates the same tips. |
| Sorted objects | Apply registered normals and emission to the selected regions. Draw far wood, trunk and leaves in order | Chimneys, roof returns and feet agree with the shadow. |
| Atmosphere 2020 | [Atmosphere](../assets/godot/shaders/iso/iso_atmosphere_overlay.gdshader) blends shafts and local pools inside a feathered island boundary | No glowing rectangle at the image edge. UI remains independent. |

The two off-screen surfaces cover the same 512 × 320 world window. A separate sprite draws each current region in each pass. Reuse the source frame, pivot, visibility and phase. Update those surfaces on pose, lighting or layout changes. Keep the water clock continuous between mirror updates. The study compresses reflected subjects vertically at the foot. **City extension.** Reflect each wall strip about its own toe and hide the deck above a bridge arch. Share a padded visible mirror across tiles. Keep local mask sampling separate from world-space waves. Rebuild on camera, geometry, light and weather changes. Invalidate freshly exposed pixels.

## 3. Make light consistent

Assign the same dusk, night, rain and seasonal weights to the passes that need them. The study uses normalized directions from this table. Local lights use `(world_x, world_y, radius, intensity)`, up to eight per grade. Keep emission recessed. Shadows respond to the sun by day and a nearby source at night.

| Preset | Direction before normalization | Composite target at full coverage |
| --- | --- | --- |
| Day | (−0.60, 0.72, 0.35) | 0.41 dry, 0.23 rain |
| Dusk | (−0.78, 0.48, 0.40) | 0.49 dry, 0.29 rain |
| Night | (0.42, 0.72, 0.55) | 0.58 |

For the study's daylight cast, map a sprite's local X along (1,0) and its local Y along (−0.76,−0.36) about the base. Extend the Y axis to (−1.06,−0.42) at dusk. Preserve negative local height above the pivot. Cast the current silhouette once into a common mask. Reject substitute ellipses, boxes and blurred cutouts. Keep contact shading distinct from the projection.

## 4. City extension

- Use a fixed simulation clock and interpolate visible positions. Derive light, wind, seasonal change and weather from shared state. A frozen world suppresses new water and rain impulses. Stop world time during pause. Let menu transitions use wall time.
- In the production river, use the bank distance and moving wave slope. The trail texture's green channel carries fresh impacts to a double-buffered, 2:1 shallow-water simulation. Damp waves near the bank and advancing ice. Accept a rain hit only in visible, unlocked open water. At a tile seam, preserve the world origin of both buffers. Sleep idle passes. On resume suppress stale hits.
- Bind roof caps only to exposed roofs. Protect openings and water from snow. Use the same wind region on tree caps, normals, colour and silhouettes. On the ground, trail depth affects snow dents. Verify winter with one still and a moving walker.
- Cull with extra space for the longest cast, tall structures and off-screen reflection sources. Batch repeated layers, cache unchanged material bindings and limit texture readback to inspection. Never trade silhouette accuracy for frame rate.
- Keep the selector, build ghost and final drawing on a shared frame specification. If the ghost displays a sheet, check the atlas region before changing its scale. If horizontal lighting reverses under a flip, invert the normal's X component once. If a sort fails only after turning, inspect the rotated footprint before modifying z offsets.
