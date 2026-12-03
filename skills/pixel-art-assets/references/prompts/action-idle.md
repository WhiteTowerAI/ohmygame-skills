# Idle action sheet

A looping animation while the character stands still.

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

Use the supplied image as the character design reference, not as a frozen pose or a rendering-density target. Create one sprite sheet showing exactly 12 successive frames of one clearly animated idle breathing cycle in a 3-row by 4-column grid, read left to right, top to bottom.

Keep the same recognizable hairstyle or head silhouette, main outfit shapes, primary color blocks, essential equipment, body proportions, scale, and camera angle in every frame. Reuse the selected density's retained features; do not reproduce every facial detail or secondary accessory. Keep both feet planted in the same position. Lock each foot's contact pixels to the same local coordinates inside every cell. Keep the pelvis at the same horizontal coordinate. Allow the upper body to move vertically through knee flexion and breathing; do not lock the entire body into one pose.

Show a clearly visible, continuous idle movement rather than 12 nearly identical standing poses. At a 64-pixel logical character height, move the shoulders and head through an approximately 3–4 logical pixel vertical range; scale this range proportionally for other sprite sizes. Change the arms, elbows, chest silhouette, and clothing in response. Do not use changes in color or tiny facial details as a substitute for body motion.

Use these chronological phases: frame 1 neutral; frames 2–3 progressively bend the knees and lower the shoulders; frame 4 deepest compression; frames 5–6 rise through neutral; frames 7–8 straighten and lift the chest and shoulders to the highest point; frames 9–11 lower naturally toward neutral; frame 12 just before the starting pose. Make the last frame transition smoothly to the first without duplicating the first frame. The character must not walk, travel, or drift sideways.

Use authentic low-resolution game pixel art. The grid is an invisible layout only: do not draw any grid lines, white dividers, borders, gaps, labels, checkerboard patterns, or extra characters.

FRAME REGISTRATION FOR GRID SPLITTING
Fill the entire canvas with exactly 4 columns and 3 rows of equal-sized rectangular cells, with no outer margins, padding, gutters, or visible separators. Keep one complete character and all moving parts inside each cell. Use a single fixed camera and constant character scale; never auto-center, crop, zoom, or rescale individual poses. Fix the ground baseline at 90% of each cell height and the pelvis horizontal anchor at 50% of each cell width. Fit the tallest pose within approximately 80% of the cell height and preserve that scale across all 12 frames, leaving room for motion. Anchor to the body and ground, not the changing silhouette's bounding-box center. Use a uniform plain background matching the reference. These frame numbers describe motion only; do not draw text, labels, grid lines, borders, or extra characters.
```
