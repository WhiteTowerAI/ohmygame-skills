# Multi-angle views

The design from every side, or a reference for top-down movement.

Aspect ratio: 1:1. Replace `{SUBJECT}` with what the person asked for; leave the rest as it is.

```text
USER REQUEST: {SUBJECT}

**PIXEL DENSITY: CLASSIC PIXELS**

Default logical size per view: 64×64 pixels. With 3 columns and 3 rows, the complete sheet is 192×192 logical pixels. These dimensions describe each cell and the complete sheet separately.

Use a classic 16-bit game grid with medium square pixels and compact clusters. Use 2–3 hard-edged tones per major material. Actively remove secondary detail, even from an already pixelated reference. Merge repeated patterns into a few readable marks. Do not reproduce a fine-pixel design with merely larger pixel blocks. Pixel construction takes priority over detail reduction: keep visible square-pixel clusters and stair-step contours on outer silhouettes, diagonals, curves, and internal color boundaries at this density. Simplified shapes must still be built from pixels; do not turn them into smooth flat vector shapes. Use no more than 16 colors across all artwork in the full output, plus one plain background color or transparency. Reuse the palette across every view and frame.

Logical dimensions are design targets, not provider output dimensions. Enlarge the complete composition using one uniform nearest-neighbor scale. Derive visible block size from the complete logical canvas and actual output size, never from a fixed output-width example. Preserve square pixels; if the output aspect ratio differs, leave plain margins rather than stretching pixels or adding detail.

SUBJECT DETAIL BUDGET: Preserve main structural shapes and essential identity marks; merge repeated decoration into a few compact clusters. For faces, if present, use simple eye clusters and a few major hair or fur groups; omit shaded irises and multiple glints.

**GLOBAL PIXEL ART STYLE REQUIREMENTS**

Create authentic low-resolution 2D game pixel art, designed natively on the selected logical pixel grid rather than as a high-resolution illustration with a pixelation filter.

Use uniformly sized square pixels, deliberate pixel clusters, stepped contours, readable silhouettes, and crisp hard-edged shading. The density instructions set the logical dimensions, palette, shading depth, and retained detail.

**REFERENCE DESIGN, NOT REFERENCE RENDERING**

Use references to identify the requested subject, silhouette, proportions, major structures, primary colors, and identity-defining features. Preserve pose, camera angle, or composition only where the task explicitly requires them. With no reference, follow the user's subject description.

Rebuild the rendering on the selected pixel grid, even when the reference is already pixel art. Do not inherit the reference's pixel density, shading complexity, texture frequency, or amount of decoration. Map essential reference colors into the selected palette. Keep identity-defining features recognizable at that density; merge or omit details that cannot be represented clearly.

For related assets, views, or animation frames, maintain consistent pixel scale, palette, shading depth, and subject identity. Enlarged portraits and close-ups use the same logical pixel scale and selected detail budget; additional space does not authorize a finer rendering style.

Strictly avoid smooth illustration, photorealism, 3D rendering, anti-aliasing, gradients, blurred edges, vector linework, photographic texture, random speckling, and inconsistent pixel sizes. Small deliberate clusters are allowed when they form readable details at the selected density.

Create an authentic pixel art MULTI-ANGLE VIEW SHEET of one game subject, based on the provided reference image and user description.

MANDATORY LAYOUT: 3 × 3 VIEW GRID
Arrange exactly nine views of the same subject in an invisible 3-column by 3-row grid of equal square cells, laid out like a compass seen from above:
- Top row: back-left three-quarter view, back view, back-right three-quarter view.
- Middle row: left side view (facing screen-left), top-down overhead view looking straight down from above the head, right side view (facing screen-right).
- Bottom row: front-left three-quarter view, front view facing the viewer, front-right three-quarter view.

VIEW CONSISTENCY
Every view shows the same subject with identical design, proportions, colors, equipment, and markings, rotated in place. Use the same neutral standing or resting pose in every view; do not change pose, expression, or held items between views. Side and three-quarter views must turn the whole body consistently, not only the head. The overhead view shows the top of the head or body, shoulders, and anything visible from above, at the same scale.

SCALE AND ALIGNMENT
Use the same scale in every cell. Center each view in its cell with comparable margins, and keep feet or base on one shared baseline within each row. The complete subject must be visible in every cell without cropping.

REFERENCE INTERPRETATION
Use the reference to identify the subject's identity, silhouette, costume or markings, and main colors. Infer unseen sides plausibly and consistently from the visible design; do not invent new accessories or color changes on hidden sides.

OUTPUT
A plain flat background or transparency shared by all cells. No grid lines, borders, labels, arrows, text, numbers, shadows that cross cells, scenery, or additional characters.

STRICTLY AVOID
Fewer or more than nine views, repeated identical angles, mirrored views passed off as different angles when the subject is asymmetric, different poses between views, inconsistent scale, perspective drift, smooth illustration, anti-aliasing, gradients, and blurry edges.
```
