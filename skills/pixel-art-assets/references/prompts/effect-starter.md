# Effect sprite sheet

A pixel-art effect as one 4 × 3 sheet on a transparent background. The prompt starts as a fire hit; describe the effect instead.

Aspect ratio: 1:1. Replace the fire-hit description on the first line with the effect.

```text
Color direction: preserve the effect's original palette consistently across every frame.

Timing direction: keep the sample rhythm: a balanced buildup, peak impact, and fade-out.

**GLOBAL PIXEL ART STYLE REQUIREMENTS**

Create authentic low-resolution 2D game pixel art, designed natively on the selected logical pixel grid rather than as a high-resolution illustration with a pixelation filter.

Use uniformly sized square pixels, deliberate pixel clusters, stepped contours, readable silhouettes, and crisp hard-edged shading. The density instructions set the logical dimensions, palette, shading depth, and retained detail.

**REFERENCE DESIGN, NOT REFERENCE RENDERING**

Use references to identify the requested subject, silhouette, proportions, major structures, primary colors, and identity-defining features. Preserve pose, camera angle, or composition only where the task explicitly requires them. With no reference, follow the user's subject description.

Rebuild the rendering on the selected pixel grid, even when the reference is already pixel art. Do not inherit the reference's pixel density, shading complexity, texture frequency, or amount of decoration. Map essential reference colors into the selected palette. Keep identity-defining features recognizable at that density; merge or omit details that cannot be represented clearly.

For related assets, views, or animation frames, maintain consistent pixel scale, palette, shading depth, and subject identity. Enlarged portraits and close-ups use the same logical pixel scale and selected detail budget; additional space does not authorize a finer rendering style.

Strictly avoid smooth illustration, photorealism, 3D rendering, anti-aliasing, gradients, blurred edges, vector linework, photographic texture, random speckling, and inconsistent pixel sizes. Small deliberate clusters are allowed when they form readable details at the selected density.

**PIXEL DENSITY: CLASSIC PIXELS**

Default logical size per frame: 64×64 pixels. With 4 columns and 3 rows, the complete sheet is 256×192 logical pixels. These dimensions describe each cell and the complete sheet separately.

Use a classic 16-bit game grid with medium square pixels and compact clusters. Use 2–3 hard-edged tones per major material. Actively remove secondary detail, even from an already pixelated reference. Merge repeated patterns into a few readable marks. Do not reproduce a fine-pixel design with merely larger pixel blocks. Pixel construction takes priority over detail reduction: keep visible square-pixel clusters and stair-step contours on outer silhouettes, diagonals, curves, and internal color boundaries at this density. Simplified shapes must still be built from pixels; do not turn them into smooth flat vector shapes. Use no more than 16 colors across all artwork in the full output, plus one plain background color or transparency. Reuse the palette across every view and frame.

Logical dimensions are design targets, not provider output dimensions. Enlarge the complete composition using one uniform nearest-neighbor scale. Derive visible block size from the complete logical canvas and actual output size, never from a fixed output-width example. Preserve square pixels; if the output aspect ratio differs, leave plain margins rather than stretching pixels or adding detail.

EFFECT DETAIL BUDGET: Use compact clusters for the core, outer edge, and a few motion-defining particles. Keep trails, arcs, droplets, and fragments readable without adding fine texture.

EFFECT PIXEL DENSITY RULES:

The final output must be a PNG with a real transparent alpha channel. Do not render any background plane, gradient, glow field, checkerboard, black, white, green, gray, blue, or other background color; pixels outside the effects must be fully transparent. If transparent output is unsupported, do not fake it with a colored background. Treat every cell as an independent square canvas. Keep every frame fully inside its own cell with a full 15% transparent margin on all four sides, including the ground contact or baseline. Keep the main effect within about 60% of the cell width and height; never let it fill the entire cell. No visual element, baseline, particle, glow, or shadow may touch, cross, or be clipped by the cell boundaries. Keep identical scale, baseline, camera framing, and ground point in every frame. Keep the full effect visible from top to bottom in every frame.

Create one complete 4-column by 3-row sprite sheet for a compact pixel-art fire impact. Read cells left to right, top to bottom: ignition, expanding flame burst, scattered sparks, fading embers. Transparent background, no labels, no borders, fixed center.
```
