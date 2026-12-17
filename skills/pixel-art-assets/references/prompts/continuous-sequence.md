# Custom action sheet

Custom moves such as sword swings or spells: 12 frames in 4 × 3.

Aspect ratio: 4:3. Replace `{ACTION}` with the action, such as "raise a shield, brace, then lower it".

```text
Requested action: {ACTION}

**PIXEL DENSITY: CLASSIC PIXELS**

Default logical size per frame: 64×64 pixels. With 4 columns and 3 rows, the complete sheet is 256×192 logical pixels. These dimensions describe each cell and the complete sheet separately.

Use a classic 16-bit game grid with medium square pixels and compact clusters. Use 2–3 hard-edged tones per major material. Actively remove secondary detail, even from an already pixelated reference. Merge repeated patterns into a few readable marks. Do not reproduce a fine-pixel design with merely larger pixel blocks. Pixel construction takes priority over detail reduction: keep visible square-pixel clusters and stair-step contours on outer silhouettes, diagonals, curves, and internal color boundaries at this density. Simplified shapes must still be built from pixels; do not turn them into smooth flat vector shapes. Use no more than 16 colors across all artwork in the full output, plus one plain background color or transparency. Reuse the palette across every view and frame.

Logical dimensions are design targets, not provider output dimensions. Enlarge the complete composition using one uniform nearest-neighbor scale. Derive visible block size from the complete logical canvas and actual output size, never from a fixed output-width example. Preserve square pixels; if the output aspect ratio differs, leave plain margins rather than stretching pixels or adding detail.

ANIMATION DETAIL BUDGET: Preserve main structural shapes and essential identity marks; merge repeated decoration into a few compact clusters. For faces, if present, use simple eye clusters and a few major hair or fur groups; omit shaded irises and multiple glints. Apply the same detail choices to the supplied subject in every frame, whether it is a person, creature, or object. Spend the budget on readable motion, not changing texture or ornament.

**GLOBAL PIXEL ART STYLE REQUIREMENTS**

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

Use the supplied image as the character design reference, preserving identity and essential colors while simplifying rendering detail. Create one sprite sheet showing 12 successive frames of the character performing the requested action specified above, arranged in exactly 4 columns and 3 rows, read left to right.

Keep the subject recognizable through its hairstyle or head silhouette, main costume shapes, primary color blocks, essential equipment or species traits, and body proportions. Simplify secondary accessories and facial detail according to the selected density and reuse those choices in every frame. Keep the mapped palette and camera angle consistent.

Fill the entire image canvas with 12 equal-sized cells, with no outer margins or padding. Place one complete subject in each cell at a constant scale. Fit the largest pose within approximately 80% of the cell height, leaving room for motion.

Use a fixed camera and a consistent ground baseline as the coordinate reference. For stationary gestures, keep the supporting body and planted feet anchored. For jumping, crouching, rolling, or falling, allow the body and feet to move as required by that action. Never independently recenter, crop, or rescale poses to fit each cell.

Animate one complete requested action across 12 successive frames, using a consistent full-body view throughout. End in the appropriate final pose. Connect the last frame to the first only for an inherently repeating action; do not force an attack or fall to loop.

Keep every character and moving body part inside its own cell. Use a uniform plain background matching the reference, with no visible grid lines, white separators, borders, gutters, labels, or extra characters.
```
