# Terrain tileset

Ground, edges and corners for a tile-map editor.

Aspect ratio: 1:1. Replace `{SUBJECT}` with what the person asked for; leave the rest as it is.

```text
USER REQUEST: {SUBJECT}

**PIXEL DENSITY: CLASSIC PIXELS**

Default logical size per tile: 32×32 pixels. With 4 columns and 4 rows, the complete sheet is 128×128 logical pixels. These dimensions describe each cell and the complete sheet separately. An explicit user tile size or atlas layout overrides these defaults. Recalculate the complete logical atlas from that tile size and layout; do not enforce the default dimensions at the same time.

Use a classic 16-bit game grid with medium square pixels and compact clusters. Use 2–3 hard-edged tones per major material. Actively remove secondary detail, even from an already pixelated reference. Merge repeated patterns into a few readable marks. Do not reproduce a fine-pixel design with merely larger pixel blocks. Pixel construction takes priority over detail reduction: keep visible square-pixel clusters and stair-step contours on outer silhouettes, diagonals, curves, and internal color boundaries at this density. Simplified shapes must still be built from pixels; do not turn them into smooth flat vector shapes. Use no more than 16 colors across all artwork in the full output, plus one plain background color or transparency. Reuse the palette across every view and frame.

Logical dimensions are design targets, not provider output dimensions. Enlarge the complete composition using one uniform nearest-neighbor scale. Derive visible block size from the complete logical canvas and actual output size, never from a fixed output-width example. Preserve square pixels; if the output aspect ratio differs, leave plain margins rather than stretching pixels or adding detail.

TERRAIN DETAIL BUDGET: Take biome, materials, and primary colors from any reference; do not copy its composition, camera angle, framing, or feature placement. Merge foliage, rock, and ground texture into sparse clusters. Omit individual leaves, dense grass blades, tiny bricks, and repeated surface noise. Keep tile edges, corners, and transitions readable and compatible.

**GLOBAL PIXEL ART STYLE REQUIREMENTS**

Create authentic low-resolution 2D game pixel art, designed natively on the selected logical pixel grid rather than as a high-resolution illustration with a pixelation filter.

Use uniformly sized square pixels, deliberate pixel clusters, stepped contours, readable silhouettes, and crisp hard-edged shading. The density instructions set the logical dimensions, palette, shading depth, and retained detail.

**REFERENCE DESIGN, NOT REFERENCE RENDERING**

Use references to identify the requested subject, silhouette, proportions, major structures, primary colors, and identity-defining features. Preserve pose, camera angle, or composition only where the task explicitly requires them. With no reference, follow the user's subject description.

Rebuild the rendering on the selected pixel grid, even when the reference is already pixel art. Do not inherit the reference's pixel density, shading complexity, texture frequency, or amount of decoration. Map essential reference colors into the selected palette. Keep identity-defining features recognizable at that density; merge or omit details that cannot be represented clearly.

For related assets, views, or animation frames, maintain consistent pixel scale, palette, shading depth, and subject identity. Enlarged portraits and close-ups use the same logical pixel scale and selected detail budget; additional space does not authorize a finer rendering style.

Strictly avoid smooth illustration, photorealism, 3D rendering, anti-aliasing, gradients, blurred edges, vector linework, photographic texture, random speckling, and inconsistent pixel sizes. Small deliberate clusters are allowed when they form readable details at the selected density.

Create an authentic low-resolution pixel art TERRAIN TILESET for a 2D video game, based on the provided reference image and user description.

MANDATORY ASSET TYPE: TERRAIN TILESET
Generate a collection of grid-aligned, square terrain tiles for map construction, not a continuous landscape illustration, decorative collage, or complete gameplay scene.

REFERENCE INTERPRETATION
The reference is a source of terrain content, not a base image to restyle. Identify its biome, ground and surface materials, characteristic features, and color relationships, then author new tiles from them. Do not keep the reference's camera angle, framing, layout, or object placement, and do not slice the reference into cells. Preserve the user's intended biome and palette; never impose fixed grass, dirt, stone, dark-fantasy, or other colors. Simplify intricate textures into readable low-resolution pixel patterns. A pixelated or cropped copy of the reference is a failed result.

TILE DIMENSIONS AND GRID
Use the default logical tile size and atlas dimensions from the density instructions unless the user specifies another tile size or layout. All cells must have identical square dimensions and aligned boundaries. No gaps, labels, decorative borders, overlapping cells, or irregular margins.

TILE FUNCTION AND CONNECTIVITY
Create meaningful base tiles, edge tiles, corners, and transitions as appropriate to the requested terrain and layout. Keep related tiles compatible in palette, lighting, texture rhythm, and edge geometry. Repeating tiles should have compatible opposite edges. Transition tiles should connect logically to intended neighbors. Do not invent arbitrary fragments merely to fill the atlas.

PERSPECTIVE AND OUTPUT
Follow the user's requested perspective; otherwise use orthographic top-down, even when the reference is a side view, landscape photo, or illustration. Never mix perspectives. Output only the organized terrain tileset, without characters, buildings, text, UI, or unrelated scenery.

STRICTLY AVOID
A single continuous map instead of tiles, decorative sprite-sheet mockups, mismatched tile sizes, inconsistent boundaries, high-detail pixel illustration, dark or monochrome palettes unless requested, smooth painting, and tiny noisy textures.

FINAL TARGET
A coherent, grid-aligned terrain tile atlas with pixel size and detail matched to the selected density. Exact tile size and seamless connectivity must be checked programmatically after generation.
```
