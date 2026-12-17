# Run action sheet

A looping animation while the character runs or dashes.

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

Create ONE static sprite sheet containing exactly 12 successive animation frames, arranged in a 3-row by 4-column grid, read left to right, top to bottom.

Keep the same recognizable hairstyle or head silhouette, main outfit shapes, primary color blocks, essential equipment, body proportions, character scale, and camera angle in every frame. Reuse the selected density's retained features; do not reproduce every facial detail, armor decoration, or secondary accessory.

Use 12 equal-sized cells, consistent character proportions, the same plain background color as the reference image, and no visible grid lines, labels, text, or extra characters.

PIXEL ART STYLE:
Render genuine low-resolution 2D game sprite pixel art with clear square pixels, intentional pixel clusters, stepped hard outlines, the selected color budget, and density-appropriate shading.
Preserve the reference character's identity and colors, but do not copy smooth illustration rendering or fine realistic textures.
No anti-aliasing, gradients, blurry edges, high-frequency details, or smooth digital painting.
Keep the same pixel size and rendering style across all twelve frames.

ANIMATION:
Create one complete natural FORWARD RUNNING cycle in place. The character faces and runs toward SCREEN-RIGHT.

CRITICAL FIXED CHARACTER POSITION:
Keep the character's torso and hips in approximately the same horizontal position within every cell, as if drawn on one fixed game sprite canvas.
Allow natural small vertical bouncing and forward body lean.
Do not shift the whole character horizontally between frames.
Do not independently center or resize the full silhouette.

RUNNING MECHANICS:
The NEAR-SIDE leg leads in the first half; the FAR-SIDE leg leads in the second half.
Keep both legs anatomically consistent, with the same near/far identity in every frame.
A supporting foot moves from SCREEN-RIGHT to SCREEN-LEFT relative to the torso during stance.
The recovering leg bends sharply, its heel folds toward the buttocks, then the knee passes beneath the hips and swings toward SCREEN-RIGHT.
Include brief low flight phases, not exaggerated jumps.
Alternate single-leg support with flight; do not show both feet grounded together.
Arms swing opposite the legs, with bent elbows and a stronger drive than walking.

FRAME SEQUENCE:
F01: NEAR-SIDE foot lands in front; FAR-SIDE leg trails behind.
F02: NEAR-SIDE knee compresses and absorbs the landing; FAR-SIDE heel folds upward.
F03: NEAR-SIDE foot pushes backward; FAR-SIDE bent knee passes beneath the hips.
F04: NEAR-SIDE foot leaves the ground; FAR-SIDE knee drives forward.
F05: Brief low flight; FAR-SIDE leg extends forward toward landing.
F06: FAR-SIDE foot descends; NEAR-SIDE leg folds into recovery.
F07: FAR-SIDE foot lands in front; NEAR-SIDE leg trails behind.
F08: FAR-SIDE knee compresses; NEAR-SIDE heel folds upward.
F09: FAR-SIDE foot pushes backward; NEAR-SIDE bent knee passes beneath the hips.
F10: FAR-SIDE foot leaves the ground; NEAR-SIDE knee drives forward.
F11: Brief low flight; NEAR-SIDE leg extends forward toward landing.
F12: NEAR-SIDE foot descends, naturally connecting to F01.

F01 and F07 must show opposite landing legs.
F03 and F09 must show clear knee-passing poses.
F02 and F08 must show grounded weight absorption.
During flight, both feet are above the fixed ground baseline.
Do not create repeated wide-stride poses, moonwalking, excessive jumping, or missing leg recovery.
Do not mirror the whole character or duplicate the first six frames in the second half.
Make F12 transition smoothly into F01 without duplicating the first frame.

OUTPUT:
Exactly one static 4-column by 3-row sprite sheet containing 12 chronological frames.

FRAME REGISTRATION FOR GRID SPLITTING
Fill the entire canvas with exactly 4 columns and 3 rows of equal-sized rectangular cells, with no outer margins, padding, gutters, or visible separators. Keep one complete character and all moving parts inside each cell. Use a single fixed camera and constant character scale; never auto-center, crop, zoom, or rescale individual poses. Fix the ground baseline at 90% of each cell height and the pelvis horizontal anchor at 50% of each cell width. Fit the tallest pose within approximately 80% of the cell height and preserve that scale across all 12 frames, leaving room for motion. Anchor to the body and ground, not the changing silhouette's bounding-box center. Use a uniform plain background matching the reference. These frame numbers describe motion only; do not draw text, labels, grid lines, borders, or extra characters.
```
