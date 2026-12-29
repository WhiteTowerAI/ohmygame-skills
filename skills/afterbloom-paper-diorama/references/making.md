# From a brief to pixels

## Set up one sample

Choose a gameplay question. For a bakery, can a player see the entrance and where the delivery cart stops? Specify the lot, front face, native frame, anchor, moving parts, era and regional construction. Draw the roof and working side as a single silhouette. Compare it with its neighbour without colour. If both read as cottages, change a volume or setback before drawing a sign.

Start in a clean output copy made by [the reproducer](reproduction.md). It contains the full dependencies for the study. The following links point to the matching sources in the pristine skill.

## Author a building

1. Follow [the two regional homes](../assets/aseprite/scripts_iso/build_iso_atlantic_cottages.lua) and [the second plan](../assets/aseprite/scripts_iso/architecture/houses.lua). A two-tile-square lot occupies 32 × 32 local units inside an 80 × 80 sprite. Its centre is (40,58), the front tip (40,74), the north corner (40,42). Keep a pixel of clearance at the edge. Taller art can expand upward while keeping the foot registered.
2. Use [the building library](../assets/aseprite/scripts_iso/iso_bldg_lib.lua) for projection and layers. With origin `ox,oy`, place a point at `x = ox + u - v`, `y = oy + floor((u+v)/2) - z`. A rise of one is a single pixel. The [plane painter](../assets/aseprite/scripts_iso/architecture/planes.lua) resolves overlaps by depth and writes colour, normal and light together.
3. Build from the ground up. Reserve the steps, door, side aisle, stair, tools, balcony, then the roof overhang. Try [the roof routines](../assets/aseprite/scripts_iso/architecture/roof.lua) for staggered courses and [the fittings](../assets/aseprite/scripts_iso/architecture/fittings.lua) for a real recess. A near railing must sit in front of the person it protects.
4. Pick colours by name from the GPL-loaded tables. Both included libraries read 96 entries. Use grouped ramps. For terracotta, try `#8C3A28 → #A34730 → #C85F40 → #DF7B57`. Keep the darkest turn under the lip. Limit the lightest edge to exposed tiles. Break a long course where construction changes. Keep doorway contrast above mortar contrast.
5. Keep `day`, `normal` and `emit` at identical dimensions. Decode a normal as +X right, +Y up, +Z toward camera. Fill every ink pixel's normal from the neighbouring face. Cover lit panes only. If a front post hides glass it must clear that emission too. Test day, dusk and night on the same pixels.
6. Preserve hidden source layers. [The finish pass](../assets/aseprite/scripts_iso/finish_iso_buildings.lua) paints the side structures, garden or dormer of the primary pair and applies stone detail to both arch orientations. It starts from the saved source to avoid accumulating retouches. Rebuild the base before the finish if the underlying drawing changes. The second plan paints its own finish.

## Author a tree

Follow the [maple builder](../assets/aseprite/scripts_iso/build_iso_maples.lua), [branch skeleton](../assets/aseprite/scripts_iso/maples/boughs.lua), [sprays](../assets/aseprite/scripts_iso/maples/sprays.lua), [accent marks](../assets/aseprite/scripts_iso/maples/accents.lua) and [slot painter](../assets/aseprite/scripts_iso/woodland/paint.lua).

- Build one exposed trunk with a fork. Place the leader off centre. Paint the shaded underside first, then an overlapping fan, a broken sunlit ridge and an attached tip. In a patch a dot leaves the layer below visible. Digits index named ramps. Make a few branch-specific patches instead of scattering highlights.
- A maple has seven 64 × 64 slots in a 448 × 64 master. Slot 0 is the trunk, 1 the rear wood, 2–6 foliage. Draw 1 then 0 then the leaf slots, all about the same (32,56) foot. Some other species use 48 × 64 cells. Read the builder's width and slot count before slicing.
- [Leaf tips](../assets/aseprite/scripts_iso/iso_leaf_tips.lua) derives five rows from one calm drawing. Row 0 is calm, 1–2 lean right and 3–4 left. Borrow only adjacent horizontal pixels in the same cell. Apply the identical operation to colour, normals and cap data. Return exactly to row 0. Winter wood combines rear branches then trunk.
- Test different rows within the same crown. For each slot take the intersection of all its rows' opaque pixels. Union those intersections across slots. That common core must be four-connected. Every optional tip must touch the core. This catches detached tips that disappear when testing only five complete rows.

## Author the bank

The [canvas builder](../assets/aseprite/scripts_iso/build_iso_diorama_canvas.lua) maps each pixel centre back to the grid. Paint a continuous island top and visible limestone and earth layers. Query a curved river, soften the meander under bridge abutments, expose the section at the rim and extend the bed a few pixels under the banks. Share a mask between layers. Keep the clip off the outer ink. Paint a grade change into the land before introducing road markings. The study's single canvas is specific to its view. A rotating game needs an authored ground solution at every turn.

## Rebuild a modified example

Run from the **output root** that contains `aseprite/` and `godot/`. The following commands replace generated files there. Keep manual experiments separately. The scripts use their own relative locations, and the two main builders need the directories prepared by the reproducer.

```sh
aseprite -b --script aseprite/scripts_iso/build_iso_diorama_canvas.lua
aseprite -b --script aseprite/scripts_iso/build_iso_atlantic_cottages.lua
aseprite -b --script aseprite/scripts_iso/build_bridge.lua
aseprite -b --script aseprite/scripts_iso/finish_iso_buildings.lua
aseprite -b --script aseprite/scripts_iso/architecture/houses.lua
aseprite -b --script aseprite/scripts_iso/build_iso_characters.lua
aseprite -b --script aseprite/scripts_iso/build_field_vehicles.lua
aseprite -b --script aseprite/scripts_iso/build_iso_hovercar.lua
aseprite -b --script aseprite/scripts_iso/build_iso_grove.lua
aseprite -b --script aseprite/scripts_iso/build_iso_maples.lua
aseprite -b --script aseprite/scripts_iso/build_iso_leaf_crowns.lua
godot --headless --path godot --import
godot --headless --path godot --script res://checks.gd
godot --path godot
```

### Try one variation

For an Era II Algarve house, open `aseprite/scripts_iso/architecture/houses.lua` in your working copy. Find `elseif E==2 then`, then the `if east then` block with the tiled eaves. Here `east` selects the Algarve and the other branch selects New England. Try changing the raised frontispiece while keeping the doorway, balcony and pivot fixed. Run just the `houses.lua` command above. It rewrites all ten second-plan masters and their PNGs, so keep any hand edits separately. Check the three files beginning `bldg_return_e2_cottage_algarve`. Reopen the study and press **2**. Compare the changed roof beside the unchanged coast.

For a new maple patch rebuild `build_iso_maples.lua`. Look at a full gust and a still return. Run the [read-only art check](../scripts/check_art.py) from the skill folder with `python3 -B scripts/check_art.py ../paper-copy/godot/assets/iso`, adjusting the output name. It checks supplied files by naming convention. A matching inventory and the original pixel hashes belong to the pristine rebuild only.
