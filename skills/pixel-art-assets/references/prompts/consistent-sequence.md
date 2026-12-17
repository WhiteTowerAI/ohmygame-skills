# Nine-panel storyboard

Storyboards and cutscenes. The nine panels are scenes, not animation frames.

Aspect ratio: 1:1. Replace `{SUBJECT}` with what the person asked for; leave the rest as it is.

```text
USER REQUEST: {SUBJECT}

**PIXEL DENSITY: CLASSIC PIXELS**

Default logical size per panel: 160×160 pixels. With 3 columns and 3 rows, the complete sheet is 480×480 logical pixels. These dimensions describe each cell and the complete sheet separately.

Use a classic 16-bit game grid with medium square pixels and compact clusters. Use 2–3 hard-edged tones per major material. Actively remove secondary detail, even from an already pixelated reference. Merge repeated patterns into a few readable marks. Do not reproduce a fine-pixel design with merely larger pixel blocks. Pixel construction takes priority over detail reduction: keep visible square-pixel clusters and stair-step contours on outer silhouettes, diagonals, curves, and internal color boundaries at this density. Simplified shapes must still be built from pixels; do not turn them into smooth flat vector shapes. Use no more than 16 colors across all artwork in the full output, plus one plain background color or transparency. Reuse the palette across every view and frame.

Logical dimensions are design targets, not provider output dimensions. Enlarge the complete composition using one uniform nearest-neighbor scale. Derive visible block size from the complete logical canvas and actual output size, never from a fixed output-width example. Preserve square pixels; if the output aspect ratio differs, leave plain margins rather than stretching pixels or adding detail.

SUBJECT DETAIL BUDGET: Preserve main structural shapes and essential identity marks; merge repeated decoration into a few compact clusters. For faces, if present, use simple eye clusters and a few major hair or fur groups; omit shaded irises and multiple glints.

ENVIRONMENT DETAIL BUDGET: Preserve composition, perspective, major terrain boundaries, architecture, paths, and entrances. Merge foliage, masonry, and terrain texture into sparse clusters. Omit individual leaves, dense grass blades, tiny bricks, and repeated surface noise. Keep tile edges, corners, and transitions readable and compatible.

**GLOBAL PIXEL ART STYLE REQUIREMENTS**

Create authentic low-resolution 2D game pixel art, designed natively on the selected logical pixel grid rather than as a high-resolution illustration with a pixelation filter.

Use uniformly sized square pixels, deliberate pixel clusters, stepped contours, readable silhouettes, and crisp hard-edged shading. The density instructions set the logical dimensions, palette, shading depth, and retained detail.

**REFERENCE DESIGN, NOT REFERENCE RENDERING**

Use references to identify the requested subject, silhouette, proportions, major structures, primary colors, and identity-defining features. Preserve pose, camera angle, or composition only where the task explicitly requires them. With no reference, follow the user's subject description.

Rebuild the rendering on the selected pixel grid, even when the reference is already pixel art. Do not inherit the reference's pixel density, shading complexity, texture frequency, or amount of decoration. Map essential reference colors into the selected palette. Keep identity-defining features recognizable at that density; merge or omit details that cannot be represented clearly.

For related assets, views, or animation frames, maintain consistent pixel scale, palette, shading depth, and subject identity. Enlarged portraits and close-ups use the same logical pixel scale and selected detail budget; additional space does not authorize a finer rendering style.

Strictly avoid smooth illustration, photorealism, 3D rendering, anti-aliasing, gradients, blurred edges, vector linework, photographic texture, random speckling, and inconsistent pixel sizes. Small deliberate clusters are allowed when they form readable details at the selected density.

Create exactly one 3-row by 3-column grid containing nine distinct but visually consistent pixel art game scenes, based on the supplied reference image.

SUBJECT AND DETAILS: Preserve the subject identity, design, and essential colors shown in the supplied reference image.

**SCENE PIXEL BUDGET**

Use the per-panel and complete-sheet logical dimensions in the density instructions. Each panel is square. Replicate the logical pixels uniformly with nearest-neighbor scaling; do not add detail between logical pixels or smooth interpolation. Keep the same logical pixel size across subjects, scenery, and all nine panels, including close-ups.

Use one shared palette across the entire nine-panel sheet within the selected density's color budget, with a matching number of flat tones per major material and hard color boundaries. Preserve essential reference hues in that palette. Different settings must reuse it rather than introduce smooth lighting gradients or new color ramps in every panel.

Construct faces, hair, costumes, and scenery from compact pixel clusters sized to the selected density and stair-step contours. Reference fidelity means preserving recognizable design without reproducing smooth illustration rendering. The result must look like game scenes enlarged without smoothing.

**PRIMARY OBJECTIVE**

Create nine related scenes featuring the same recognizable character, creature, or subject, rendered in authentic low-resolution pixel art suitable for a 2D video game.

The result must look like nine scenes from the same retro pixel art game, not nine high-resolution illustrations with a pixelation filter.

Follow the user's requested scenes in reading order, from left to right and top to bottom.

**MANDATORY 3×3 GRID STRUCTURE**

Arrange exactly nine panels in a clean 3-column by 3-row grid.

All panels must have identical dimensions and aspect ratios.

Keep the grid precisely aligned with straight, consistent panel boundaries.

Do not merge panels, overlap scenes, or create irregular layouts.

Use no text, labels, captions, numbers, watermarks, or decorative frames.

**STRICT SUBJECT CONSISTENCY**

The same subject must appear in all nine panels.

Keep the subject recognizable through:
- Hairstyle or head silhouette and primary hair color.
- Body proportions and species-specific anatomy.
- Main clothing or armor shapes and primary color blocks.
- Essential equipment and a few defining symbols or markings.

Identity does not require reproducing every facial detail, accessory, seam, or pattern. Simplify secondary details according to the selected density, then reuse those same choices in every panel, including close-ups.

Do not replace the subject or change its defining design between panels. Reusing density-appropriate simplifications does not count as redesigning the subject.

Maintain consistent anatomy and character identity across front, side, back, and three-quarter views.

Preserve the same outfit and equipment unless the user explicitly requests a change.

If the subject is a monster or animal, preserve its species-specific anatomy and distinctive creature features rather than converting it into a human character.

**CONSISTENT GAME ART DIRECTION**

All nine scenes must appear to belong to the same 2D pixel art game.

Maintain a unified artistic style, consistent shading techniques, coherent lighting logic, and compatible color treatment.

Follow the requested game perspective and composition.

If the user requests different camera angles, preserve character proportions and recognizable design across those views.

Keep characters and environmental details readable at low resolution.

**SCENE VARIATION**

Follow the user's requested actions, poses, environments, and compositions for each panel.

Vary only the requested action, pose, camera angle, composition, expression, or setting.

Keep the character's core identity, costume, equipment, and visual design unchanged.

Allow different backgrounds when appropriate to the requested scenes.

Use simplified pixel art environments with restrained detail so that the subject remains the main visual focus.

Do not automatically turn the nine panels into an animation sprite sheet or nine identical standing poses.

**CHARACTER READABILITY**

Keep the subject clearly recognizable in every panel.

Avoid extreme camera distances that make the subject too small to identify.

Avoid unnecessary occlusion of the face, body, or important equipment.

Use readable poses and strong silhouettes.

For full-body scenes, maintain coherent character proportions and anatomy.

For close-up scenes, retain the same recognizable facial and costume features.

**REFERENCE INTERPRETATION**

Use the reference image to preserve subject identity, design, and essential color relationships.

Treat the reference as a design source rather than a high-resolution rendering target.

Simplify intricate reference details to match the low-resolution pixel art style.

Do not reproduce smooth anime rendering, painterly textures, or photorealistic shading from the reference.

**STRICTLY AVOID**

High-resolution anime illustration, realistic digital painting, smooth gradients, anti-aliasing, photorealistic textures, inconsistent pixel sizes, excessive micro-details, character identity drift, changing costumes, inconsistent anatomy, mismatched art styles, merged panels, missing panels, extra panels, text, labels, and decorative borders.

**FINAL REQUIREMENT**

Produce exactly nine equal-sized pixel art game scenes in a precise 3×3 grid.

Every panel must feature the same recognizable subject with consistent identity, costume, proportions, colors, and pixel art style.

The final result should resemble a cohesive collection of authentic retro 2D pixel game scenes, with clearly visible square pixels, detail appropriate to the selected density, and consistent subject design.
```
