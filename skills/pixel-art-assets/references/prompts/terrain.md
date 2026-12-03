# Map terrain

Planning a map's ground. For tiles that repeat, use the tileset.

Aspect ratio: 1:1. Replace `{SUBJECT}` with what the person asked for; leave the rest as it is.

```text
USER REQUEST: {SUBJECT}

**PIXEL DENSITY: CLASSIC PIXELS**

Design this single asset on a 160×160 logical scene canvas. If the requested composition uses another aspect ratio, expand the logical canvas to fit it while preserving square pixels and this subject detail budget.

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

Create authentic low-resolution pixel art MAP TERRAIN for a 2D video game: one continuous ground surface that a level designer can use directly as a game map area, based on the provided reference image and user description.

MANDATORY ASSET TYPE: CONTINUOUS MAP TERRAIN
Generate one cohesive ground area seen from the game camera. It is a playable map surface, not a scene illustration, story moment, landscape painting, tile atlas, sprite sheet, or isolated object.

REFERENCE INTERPRETATION
The reference is a source of terrain content, not a base image to restyle. Identify its biome, ground and surface materials, water, routes, elevation changes, and color relationships, then lay out a new map area from them. Do not keep the reference's camera angle, framing, horizon, sky, layout, or feature placement. Preserve the user's requested terrain and color relationships without imposing any predetermined biome, palette, or lighting mood. A pixelated copy of the reference is a failed result.

MAP LAYOUT
Fill the whole frame with ground; no sky, horizon, vanishing point, or empty backdrop. Follow the user's specified perspective; otherwise use consistent orthographic top-down, even when the reference is a side view, landscape photo, or illustration. Plan the area as level layout: a few large material regions, open walkable ground, and readable routes through the space. Let terrain continue past the frame edges so the area reads as part of a larger map.

MATERIAL DISTRIBUTION
Use a small set of ground materials suited to the biome, such as grass, dirt, sand, rock, snow, or mud. Give each material a distinct color family and arrange them in large readable zones with deliberate, natural-looking distribution rather than uniform noise or random patches.

ROADS AND PATHS
When the terrain calls for them, include roads, trails, or paths with consistent width, clear edges, and plausible connections between areas and to the frame edges. Paths must read as traversable at game scale.

WATER
When the terrain calls for it, include rivers, streams, lakes, ponds, or coastline as clear water bodies with a defined shoreline or bank. Rivers keep a continuous course. Keep water visually distinct from walkable ground.

TERRAIN BOUNDARIES
Make every material change, cliff edge, elevation step, shoreline, and path edge a clear, consistent boundary that implies how the player can move. Use simple stepped edge treatments repeated consistently across the map. Separate walkable and blocked areas readably.

FEATURES
Add rocks, vegetation, debris, or bridges only as sparse map features that support the layout. No characters, creatures, vehicles, buildings, interiors, narrative props, focal events, or dramatic lighting.

OUTPUT
Fill the requested terrain area without visible atlas grid lines, tile borders, labels, UI, or decorative presentation elements.

STRICTLY AVOID
Story-driven scene composition, sky or horizon, perspective landscapes, tileset atlases when not requested, predetermined green/brown/gray palettes, black-dominated or monochrome palettes unless requested, high-resolution pixel illustration, realistic micro-textures, noisy detail, gradients, anti-aliasing, mixed pixel scales, and blurry edges.

FINAL TARGET
A continuous retro pixel-art map terrain area with a clear layout, readable material zones, roads, water, and terrain boundaries, visibly discrete square pixels at the selected density, and a palette determined by the user's actual request.
```
