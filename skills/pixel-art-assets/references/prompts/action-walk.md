# Walk action sheet

A looping animation while the character walks.

Aspect ratio: 4:3. To add direction, such as an outfit detail, put `Additional direction: …` on the first line.

```text
**GLOBAL PIXEL ART STYLE REQUIREMENTS**

**PIXEL DENSITY: CLASSIC PIXELS**

Default logical size per frame: 64×64 pixels. With 4 columns and 3 rows, the complete sheet is 256×192 logical pixels. These dimensions describe each cell and the complete sheet separately.

Use a classic 16-bit game grid with medium square pixels and compact clusters. Use 2–3 hard-edged tones per major material. Actively remove secondary detail, even from an already pixelated reference. Merge repeated patterns into a few readable marks. Do not reproduce a fine-pixel design with merely larger pixel blocks. Pixel construction takes priority over detail reduction: keep visible square-pixel clusters and stair-step contours on outer silhouettes, diagonals, curves, and internal color boundaries at this density. Simplified shapes must still be built from pixels; do not turn them into smooth flat vector shapes. Use no more than 16 colors across all artwork in the full output, plus one plain background color or transparency. Reuse the palette across every view and frame.

Logical dimensions are design targets, not provider output dimensions. Enlarge the complete composition using one uniform nearest-neighbor scale. Derive visible block size from the complete logical canvas and actual output size, never from a fixed output-width example. Preserve square pixels; if the output aspect ratio differs, leave plain margins rather than stretching pixels or adding detail.

ANIMATION DETAIL BUDGET: Preserve main structural shapes and essential identity marks; merge repeated decoration into a few compact clusters. For faces, if present, use simple eye clusters and a few major hair or fur groups; omit shaded irises and multiple glints. Apply the same detail choices to the supplied subject in every frame, whether it is a person, creature, or object. Spend the budget on readable motion, not changing texture or ornament.

Create authentic low-resolution 2D game pixel art, designed natively on the selected logical pixel grid rather than as a high-resolution illustration with a pixelation filter.

Use uniformly sized square pixels, deliberate pixel clusters, stepped contours, readable silhouettes, and crisp hard-edged shading. The density instructions set the logical dimensions, palette, shading depth, and retained detail.

**REFERENCE DESIGN, NOT REFERENCE RENDERING**

Use references to identify the requested subject, silhouette, proportions, major structures, primary colors, and identity-defining features. Preserve pose, camera angle, or composition only where the task explicitly requires them. With no reference, follow the user's subject description.

Rebuild the rendering on the selected pixel grid, even when the reference is already pixel art. Do not inherit the reference's pixel density, shading complexity, texture frequency, or amount of decoration. Map essential reference colors into the selected palette. Keep identity-defining features recognizable at that density; merge or omit details that cannot be represented clearly.

For related assets, views, or animation frames, maintain consistent pixel scale, palette, shading depth, and subject identity. Enlarged portraits and close-ups use the same logical pixel scale and selected detail budget; additional space does not authorize a finer rendering style.

Strictly avoid smooth illustration, photorealism, 3D rendering, anti-aliasing, gradients, blurred edges, vector linework, photographic texture, random speckling, and inconsistent pixel sizes. Small deliberate clusters are allowed when they form readable details at the selected density.

**SPRITE PIXEL BUDGET**

Design every complete animation cell at the specified per-frame logical size. Build the complete sheet from those cells before uniform nearest-neighbor enlargement. A larger provider output must show larger square pixel blocks, never additional detail between logical pixels. Keep the layout grid invisible.

Use one shared palette and shading depth across every frame. Preserve essential reference hues by mapping them into this palette. Keep every contour and interior feature on the same logical grid.

First establish the subject design on the pixel grid, then animate that design. Preserve the same simplified features in every frame. Recognizable identity comes from the hairstyle or head silhouette, main costume shapes, primary color blocks, body proportions, and essential equipment or species traits. Keep only a few defining symbols or markings; simplify or omit secondary accessories, facial micro-detail, trim, and texture to fit the detail budget. Reference identity does not require preserving decoration that exceeds it. Use the same retained features in every frame rather than adding omitted details back during motion. Keep motion readable and do not change texture or ornament between frames.

Use the supplied image as the character design reference. Preserve identity and essential colors while simplifying rendering detail.

Create ONE sprite sheet showing 12 successive frames of the character performing ONE complete natural FORWARD WALKING cycle in place, arranged in a 3-row by 4-column grid, read left to right, top to bottom.

Keep the same recognizable hairstyle or head silhouette, main outfit shapes, primary color blocks, essential equipment, body proportions, scale, and camera angle in every frame. Reuse the selected density's retained features; do not reproduce every facial detail or secondary accessory.

CRITICAL FIXED CHARACTER POSITION:
Keep the character's head, torso, and hips in exactly the same screen position in every frame, as if all 12 frames were drawn on one fixed game sprite canvas.
The character must NOT gradually shift left or right between frames.
Do not independently center the full silhouette of each pose.
Keep the main body at the same position within each cell while the legs and arms animate around it.
Maintain the same character size and baseline in all 12 frames.
When the frames are overlaid, the torso and hips should remain aligned.
The character walks IN PLACE while visually facing and walking toward SCREEN-RIGHT.

Use equal-sized cells, the same plain background color as the reference image, and no visible grid lines, labels, or extra characters.

WALKING MECHANICS:
Create a complete natural forward walking cycle with two alternating steps.
The NEAR-SIDE leg leads during the first half and the FAR-SIDE leg leads during the second half.
Keep both legs anatomically consistent, with the same near/far identity in every frame.

During each foot's planted phase, that foot moves gradually from SCREEN-RIGHT to SCREEN-LEFT relative to the stationary torso.
During its swing phase, that foot lifts, bends beneath the hips, and moves from SCREEN-LEFT toward SCREEN-RIGHT to prepare for the next step.

F01: Near-side foot contacts the ground in front, far-side foot trails behind.
F02: Weight shifts onto the near-side foot; far-side heel lifts.
F03: Far-side knee bends and moves beneath the body.
F04: Far-side leg passes close beside the near-side supporting leg, with the lifted foot beneath the hips.
F05: Far-side leg swings forward toward screen-right; near-side heel rises.
F06: Far-side foot reaches forward toward landing.

F07: Far-side foot contacts the ground in front, near-side foot trails behind.
F08: Weight shifts onto the far-side foot; near-side heel lifts.
F09: Near-side knee bends and moves beneath the body.
F10: Near-side leg passes close beside the far-side supporting leg, with the lifted foot beneath the hips.
F11: Near-side leg swings forward toward screen-right; far-side heel rises.
F12: Near-side foot reaches forward toward landing, smoothly returning to F01.

MOTION REQUIREMENTS:
Both legs must alternate naturally.
Include two distinct passing poses with the legs close together.
At least one foot remains grounded at every moment, including F06 and F12 while the opposite foot prepares to land.
Arms swing opposite the legs.
No backward walking, moonwalking, shuffling, repeated poses, hopping, or jumping.
No whole-body horizontal drifting or sliding across the cells.
Do not mirror the whole character or duplicate the first six frames in the second half.
Make frame 12 transition smoothly into frame 1 without duplicating the first frame.

PIXEL ART STYLE:
Render genuine low-resolution 2D game sprite pixel art.
Use a square-pixel grid at the selected density, deliberate pixel clusters, stepped hard outlines, and its matching color budget.
Render armor, hair, and cloth detail as compact clusters at the selected density.
Preserve the character identity and colors, but NOT the reference's smooth illustration rendering.
No anti-aliasing, gradients, blurry edges, fine realistic textures, or smooth digital painting.

OUTPUT:
Exactly one static 4-column by 3-row sprite sheet with 12 chronological frames.
Every frame must have the same fixed body position, character scale, ground baseline, and background color.

FRAME REGISTRATION FOR GRID SPLITTING
Fill the entire canvas with exactly 4 columns and 3 rows of equal-sized rectangular cells, with no outer margins, padding, gutters, or visible separators. Keep one complete character and all moving parts inside each cell. Use a single fixed camera and constant character scale; never auto-center, crop, zoom, or rescale individual poses. Fix the ground baseline at 90% of each cell height and the pelvis horizontal anchor at 50% of each cell width. Fit the tallest pose within approximately 80% of the cell height and preserve that scale across all 12 frames, leaving room for motion. Anchor to the body and ground, not the changing silhouette's bounding-box center. Use a uniform plain background matching the reference. These frame numbers describe motion only; do not draw text, labels, grid lines, borders, or extra characters.
```
