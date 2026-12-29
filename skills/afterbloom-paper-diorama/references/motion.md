# Vehicle and resident animation

Press **M** in the bank scene or launch it with `godot --path godot -- --motion` from the working copy. The motion study puts a pedestrian on the bridge, a farmer near the beds, a utility truck on the far road and a hovercar on a short flight. Press Space to stop the scene and L to check the lights. The demo shows several eras together for inspection. In a story scene choose transport appropriate to the setting.

## Working parts

[Motion](../assets/godot/motion.gd) supplies pure atlas selectors and a small demonstration route. Reuse the selectors on new paths. Replace the route coordinates, height, foreground order and timing for the new site. These travel paths are examples. The atlases and their drawing methods come from the original 2D game.

| Source | Cell and anchor | Direction and time |
| --- | --- | --- |
| [NPCs](../assets/aseprite/scripts_iso/build_iso_characters.lua) | 16 × 24, feet at (8,22) | Rows SE, SW, NE, NW. Columns idle, step A, pass, step B. One walk uses all four at 5.6 frames/s for an adult in play. The editable sheet also carries durations 220, 130, 110, 130 ms for inspection. |
| [Road vehicles](../assets/aseprite/scripts_iso/build_field_vehicles.lua) | 32 × 28, wheels at (16,24) | Column = 2 × direction + wheel pose. Same direction order as the people. At rest select 0 within the pair. At travel speed alternate at 6.5 frames/s. Rows 0–4 are the broom cart, electric sweeper, wheelbarrow, covered delivery cart and electric utility vehicle. |
| [Hovercar](../assets/aseprite/scripts_iso/build_iso_hovercar.lua) | 32 × 24, pin (16,18) | Columns clockwise from screen east through eight headings. Row 0 shut and row 1 open. Use the projected tangent for heading and keep the door shut until docked. |

The four walking sheets are `iso_villager_a`, `iso_villager_b`, `iso_farmer` and `iso_mayor`. Each has 16 real frames. [Costume details](../assets/aseprite/scripts_iso/iso_resident_details.lua) preserve leg contact. Reserve crimson for the mayor. Check the rear view against the front at the same scale. Let the load move with the vehicle. Keep a stationary cab or resident in its rest pose instead of cycling.

## Put one subject on a route

1. Project the path on the map plane. For each turn derive the screen direction after rotation. Hold the last valid heading when stopped. Use the pose function on projected travel, before adding lift or bob.
2. Sample movement between fixed simulation steps. Snap only the final display position at the current zoom. Progressively lift the feet onto the bridge and restore the correct depth relative to the deck. A rider cannot share an independent walking sprite on the ground.
3. Assign the same source rectangle in all passes. The cast pivots at the contact point and moves away from it with height. The mirror grows downward with altitude. Avoid adding a second generic shadow. Switch the matching normal and emission maps with the vehicle. The utility atlas has four intentional lamp texels one pixel beyond the front of the cab.
4. Check a start, stop, direction change, prolonged pause, removal, light change and a complete loop. A floating boot, a rotating chassis without a corresponding cast, or an open door in flight fails review. A field vehicle has two wheel poses per direction. For a different body type, design the silhouette and both contacts before producing all headings.

Run `godot --headless --path godot --script res://motion_checks.gd` after import. The suite samples 281 instants, checks all direction selectors and tests return to the still study. Visual judgements about trajectory clearance and contact require live inspection.
