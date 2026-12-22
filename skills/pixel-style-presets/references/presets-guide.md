# 10 Curated Pixel-Art Style Presets (`presets-guide.md`)

Complete `omg gen image` prompt templates, lattice rules, hex palettes, and composition constraints for all 10 presets in [`scripts/presets.json`](../scripts/presets.json). After generating a raw image with `omg gen image`, always normalize and verify it with [`scripts/pixelize_preset.py`](../scripts/pixelize_preset.py).

## 1. Landscapes (`320x180`, 16:9)

### 1.1 `japanese-landscape` - Dithered Japanese Pixel Landscape

- **Native Grid & Delivery**: `320x180` (`16:9`), `6x` nearest-neighbor -> `1920x1080` (use `--scale 1` for native `320x180` game backdrops).
- **Palette & Dither**: `<= 64` colors, **keep ordered pixel dithering** (`dither: true`) across sky gradients, mist bands, and soft shadow transitions.
- **Outline & Composition**: Lineless color-plane junctions (no heavy black outlines); layered foreground framing, atmospheric midground/distant ridges, expressive clouds; optional tiny distant figure seen from behind.
- **`omg gen image` (`--aspect-ratio 16:9`) Prompt Template**:

```text
True pixel-art 16:9 Japanese anime background landscape composed on a 320x180 integer square pixel lattice, shown with 6x nearest-neighbor upscale. Maximum 64 colors total with visible ordered checkerboard pixel dithering across sky, mist, and shadow transitions; crisp hard pixel edges, zero anti-aliasing.
Scene: {scene}.
Time and lighting: {time_of_day}.
Optional focal detail: {subject_or_omit}.
Layered foreground framing, atmospheric midground and distant ridges, expressive clouds. Shape edges through adjacent flat color planes rather than dark outlines, fading contrast with distance. Full-bleed game backdrop, no text, watermark, signature, borders, or UI.
```

### 1.2 `seaside-daily` - Flat Coastal & Harbor Daily Landscape

- **Native Grid & Delivery**: `320x180` (`16:9`), `6x` nearest-neighbor -> `1920x1080`.
- **Palette & Dither**: `<= 60` flat colors, **zero dithering** (`dither: false`). Anchor hexes: sky blue `#A9CDE7`, cloud white `#EBF4EF`, mist blue `#9CB8C9`, sea blue `#537F9C`, paddy green `#91A66A`, seawall taupe `#B3A390`, foreground shadow `#344B5A`.
- **Outline & Composition**: Sky and water together occupy `65-80%` of the frame with the horizon at `40-60%` height; everyday coastal props (seawall steps, moored skiff, bicycle, stilt hut) placed off-center; at most one low distant shore (no tall stacked mountain ranges); sparse horizontal `1px` water ripples; `1px` local dark lines only on eaves, railings, or boat gunwales.
- **`omg gen image` (`--aspect-ratio 16:9`) Prompt Template**:

```text
Original flat-shaded 16:9 coastal daily pixel-art landscape on a 320x180 logical pixel grid, upscaled 6x nearest-neighbor to 1920x1080. Strictly flat hard-edged pixel clusters, maximum 60 colors, zero dithering, zero gradients, zero anti-aliasing.
Scene: {coastal_scene}.
Anchor palette: sky blue #A9CDE7, cloud white #EBF4EF, mist blue #9CB8C9, sea blue #537F9C, paddy green #91A66A, seawall #B3A390, near shadow #344B5A.
Sky and water fill 65-80% of the canvas with the horizon at 40-60% height and everyday props placed off-axis; at most one low distant shore (no tall stacked mountain ranges). 2-4 flat cel shades per material, cooler and lower-contrast in the distance, sparse horizontal pixel water ripples, local 1px dark accents only on eaves/railings/gunwales. No full black outlines, text, numbers, logos, or watermarks.
```

### 1.3 `pastoral-landscape` - Golden Ochre & Jade Pastoral Countryside

- **Native Grid & Delivery**: `320x180` (`16:9`), `4x` nearest-neighbor -> `1280x720`.
- **Palette & Dither**: `<= 48` flat colors, **zero dithering** (`dither: false`), dominated by golden ochre, muted jade/teal greens, cream sunlight, and hazy blue-green distance.
- **Outline & Composition**: Fine controlled square pixel clusters, near-invisible outlines, clear foreground flora/rocks, midground rural landmark (haystacks, stone windmill, viaduct, lighthouse, beehives), and misty blue-green horizon ridges.
- **`omg gen image` (`--aspect-ratio 16:9`) Prompt Template**:

```text
Full-bleed 16:9 naturalistic countryside pixel-art landscape on a 320x180 logical pixel grid, intended for 4x nearest-neighbor output at 1280x720. Roughly 48 flat colors dominated by golden ochre, muted jade and teal greens, cream sunlight, and hazy blue-green distance.
Scene: {countryside_scene}.
Fine controlled square pixel clusters, near-invisible outlines, stepped flat shading, zero dithering, zero blur or smooth gradients. Clear foreground, midground, and atmospheric distance. No heavy black outlines, borders, text, numbers, signage, logos, or watermarks.
```

## 2. Props & Inventory Icons

### 2.1 `jewel-prop-sheet` - 4x5 Jewel-Tone Inventory Prop Sheet

- **Native Grid & Delivery**: `160x178`, `6x` nearest-neighbor -> `960x1068` (generate with `--aspect-ratio 4:5`).
- **Palette & Dither**: `<= 94` flat colors, **zero dithering**, uniform warm medium-gray backdrop `#817F72`.
- **Outline & Composition**: Exactly **20 distinct front-facing icons** arranged in **4 rows x 5 equal columns** with clean gutters; crisp dark outlines, high-saturation jewel-tone ramps, blocky pale specular highlights, and a `1-2px` tall flat color-matched horizontal shadow bar directly beneath each icon.
- **`omg gen image` (`--aspect-ratio 4:5`) Prompt Template**:

```text
Portrait pixel-art game inventory sprite sheet on a strict 160x178 logical pixel grid (6x nearest-neighbor to 960x1068). Subject: 20 distinct {prop_theme} with varied front-facing silhouettes.
Arrange exactly 20 individual icons in 4 rows by 5 equal columns with even gutters on a completely flat warm medium-gray backdrop #817F72. Give every icon its own short flat horizontal color-matched shadow bar 1-2 logical pixels tall directly beneath it. Chunky square pixel steps, crisp dark outlines, high-saturation jewel-tone color ramps, and blocky pale specular highlights; up to 94 flat colors total, zero gradients, zero dithering, zero anti-aliasing, no tile frames, no text, digits, or watermarks.
```

### 2.2 `micro-icon-16` - 16x16 12-Color Retro Micro Icon

- **Native Grid & Delivery**: `16x16` (`1:1`), `64x` nearest-neighbor -> `1024x1024` for showcase cards, or `--scale 1` / `--scale 4` (`16x16` / `64x64`) for in-game HUDs.
- **Exact 12-Color Fixed Palette**: `#2B2338` (deep muted purple backdrop), `#3A2514` (`1px` dark brown outline), `#F2A41C`, `#C9730E`, `#1C1826`, `#FAF6EA`, `#FFD35A`, `#DED0B5`, `#D0E3E9`, `#FFFFFF`, `#FEE9A8`, `#FFF3C3`.
- **Outline & Composition**: Single centered icon spanning ~`13` logical cells on its longest axis, bold contiguous color blocks readable at `16x16`, upper-left flat highlights.
- **`omg gen image` (`--aspect-ratio 1:1`) Prompt Template**:

```text
True 16x16 ultra-low-resolution pixel-art inventory icon enlarged 64x by nearest-neighbor to 1024x1024 edge-to-edge. Subject: {single_icon_subject}, centered and spanning roughly 13 cells on its longest axis.
Every edge sits on the exact 16x16 square lattice with contiguous solid-color cells. 1 logical pixel dark brown stepped silhouette outline (#3A2514), flat upper-left highlights, solid deep muted purple background #2B2338. Use ONLY colors from this 12-color palette: #2B2338 #3A2514 #F2A41C #C9730E #1C1826 #FAF6EA #FFD35A #DED0B5 #D0E3E9 #FFFFFF #FEE9A8 #FFF3C3. Single icon only; no grid lines, borders, dithering, gradients, anti-aliasing, text, or watermarks.
```

### 2.3 `pastel-prop-cluster` - 3/3/2 Cozy Pastel Prop Cluster

- **Native Grid & Delivery**: `145x145` (`1:1`), `8x` nearest-neighbor -> `1160x1160`.
- **Palette & Dither**: `<= 37` flat colors, **zero dithering**, solid dusty gray-pink backdrop `#D5BAB3`, `1px` dark ochre-brown outline `#796039`.
- **Outline & Composition**: **8 tiny variations** (`13-18px` wide each) of one theme arranged in a centered staggered **3 / 3 / 2** cluster occupying ~`44%` width x `40%` height with wide uninterrupted margins; slightly top-down 3/4 angle showing top faces or cut cross-sections, with a short flat rose-taupe shadow down-right.
- **`omg gen image` (`--aspect-ratio 1:1`) Prompt Template**:

```text
Square low-resolution pixel-art icon cluster on a strict 145x145 logical pixel grid (8x nearest-neighbor to 1160x1160). Subject: 8 varied tiny sprites of {cluster_theme}, each 13-18 logical pixels wide, arranged in a centered staggered 3 / 3 / 2 layout occupying about 44% of canvas width and 40% of canvas height with wide uninterrupted margins on a flat solid dusty gray-pink background #D5BAB3.
Slightly top-down 3/4 viewpoint showing top surfaces or cross-sections, 1 logical pixel dark ochre-brown outline #796039, small flat rose-taupe cast shadow down and right, sparse highlights, maximum 37 flat colors total. Zero dithering, gradients, noise, borders, anti-aliasing, text, or watermarks.
```

## 3. Chibi Characters

> **Character Attire Rule**: Always dress human and female chibi characters in full-length trousers, overalls, coveralls, or ankle-length robes/skirts meeting their boots with modest necklines (never bare legs or short skirts).

### 3.1 `quad-chibi-grid` - 2x2 Handheld Quadrant Chibi Cast

- **Native Grid & Delivery**: `96x96` (`1:1`, four `48x48` quadrants), `11x` nearest-neighbor -> `1056x1056`.
- **Palette & Dither**: `<= 43` flat colors total including the four quadrant fills in reading order: medium gray `#929291` (top-left), pale lavender `#BAAFD9` (top-right), dusty mint `#AAC6BA` (bottom-left), dusty mauve `#BB9BB5` (bottom-right).
- **Outline & Composition**: Clean edge-to-edge 2x2 division at midlines with zero border strokes; 1 tiny full-body chibi (`24-27px` wide x `26-30px` tall including prop) centered per quadrant, oversized head, compact body in full-length workwear/robes/trousers, no ground shadows.
- **`omg gen image` (`--aspect-ratio 1:1`) Prompt Template**:

```text
Square 2x2 retro handheld pixel-art character sheet on a 96x96 logical pixel grid (four edge-to-edge 48x48 quadrants with clean midline division and no grid strokes, 11x nearest-neighbor to 1056x1056). Solid quadrant fills in reading order: top-left #929291, top-right #BAAFD9, bottom-left #AAC6BA, bottom-right #BB9BB5.
Place one tiny full-body chibi sprite (24-27 logical pixels wide, 26-30 logical pixels tall including prop) centered in each quadrant for theme {crew_theme}: 1) {char_1}; 2) {char_2}; 3) {char_3}; 4) {char_4}. Dress human figures in modest full-length trousers, overalls, or ankle-length robes meeting boots (no bare legs). Oversized head, compact body, sparse dark eye pixels, selective dark colored outlines, around 43 flat colors total, no ground shadows, no gradients, no dithering, no anti-aliasing, no text or watermarks.
```

### 3.2 `twin-chibi-vignette` - 3:2 Cream Twin-Chibi Vignette

- **Native Grid & Delivery**: `96x64` (`3:2`), `11x` nearest-neighbor -> `1056x704`.
- **Exact 19-Color Fixed Palette**: `#FFF6E4` (warm cream bg), `#595751` (`1px` warm charcoal outline), `#D3C9B4`, `#79756C`, `#F4E4D5`, `#BAAF98`, `#F2BBBB`, `#958E7E`, `#C5697F`, `#F597A5`, `#A3C2B4`, `#84A294`, `#944B5D`, `#B5D7C7`, `#C0C0C0`, `#DFDFDF`, `#EEF8F3`, `#E4D8C7`, `#6B877D`.
- **Outline & Composition**: Two standing/interacting chibi characters (`34-37px` tall) placed left and right across the middle `75%` width, separated by clean cream space, planted on thin dark-gray horizontal ground strokes at row `51` with flat taupe cast shadows offset to the **left**; `2-3` flat hair shades; full-length trousers, overalls, or ankle-length skirts/robes.
- **`omg gen image` (`--aspect-ratio 3:2`) Prompt Template**:

```text
Landscape 3:2 pixel-art two-character vignette on an exact 96x64 logical pixel grid (11x nearest-neighbor to 1056x704). Pure flat warm cream background #FFF6E4.
Two chibi characters (34-37 logical pixels tall, oversized heads, short bodies dressed in modest full-length overalls, trousers, or ankle-length robes/skirts with no bare legs), separated by cream space across the middle 75% width. Left character: {left_character}. Right character: {right_character}. Both stand on thin horizontal dark-gray ground strokes at row 51 with a simple flat taupe cast shadow offset to the left of each figure. 1 logical pixel warm charcoal outline #595751, 2-3 flat hair shades, locked to this 19-color dusty rose, muted mint, and charcoal palette: #FFF6E4 #595751 #D3C9B4 #79756C #F4E4D5 #BAAF98 #F2BBBB #958E7E #C5697F #F597A5 #A3C2B4 #84A294 #944B5D #B5D7C7 #C0C0C0 #DFDFDF #EEF8F3 #E4D8C7 #6B877D. Zero dithering, gradients, scenery, anti-aliasing, text, or watermarks.
```

## 4. Stickers & Prints

### 4.1 `round-animal-sticker` - 16-Color Round Pastel Animal Sticker

- **Native Grid & Delivery**: `96x96` (`1:1`), `10x` nearest-neighbor -> `960x960`.
- **Palette & Dither**: `<= 16` flat colors total, **zero dithering**. Anchor colors: one flat pastel backdrop (soft pink `#F2CFD8`, pale blue `#C4E4EC`, sage green `#D4E4C4`, or apricot `#F4DFBF`), `1px` warm-gray `#64574F` or slate `#455967` outline (lightened on upper-left lit edge, no white die-cut border), fills `#FFF5E5`, `#BD8765`, `#86A5B3`.
- **Outline & Composition**: Single round dumpling-proportioned animal (`30-45` logical pixels wide, head and torso merged into a horizontal oval with stubby limbs tucked in), centered with generous pastel margin and a thin flat darker-pastel contact shadow underneath.
- **`omg gen image` (`--aspect-ratio 1:1`) Prompt Template**:

```text
Square 1:1 round pastel pixel-art animal sticker on a 96x96 logical pixel grid (10x nearest-neighbor to 960x960). Subject: {round_animal_subject}, single creature centered, head and body forming a compact horizontal oval with stubby tucked limbs, 30-45 logical pixels wide with generous solid pastel margins.
Maximum 16 flat colors total. Pick one solid pastel background (#F2CFD8 pink, #C4E4EC sky, #D4E4C4 sage, or #F4DFBF apricot) with a slightly darker flat contact shadow beneath the belly; 1px warm-gray #64574F or blue-gray #455967 outline (lighter on upper-left lit edge, no white sticker border), 2-3 hard-edged cel tones per surface lit from upper-left, minimal pixel eyes/mouth. No fur hatching, long limbs, huge anime eyes, gradients, dithering, anti-aliasing, text, or watermarks.
```

### 4.2 `two-tone-print` - Strict 2-Color Linocut Still-Life Print

- **Native Grid & Delivery**: `144x144` (`1:1`), `7x` nearest-neighbor -> `1008x1008`.
- **Exact 2-Color Palette**: Cream paper `#FFF1BC` + **one** ink color (`--ink navy` `#11283F` or `--ink teal` `#14564F`). Strictly `2` unique RGB colors in the final PNG.
- **Outline & Composition**: Single still-life subject centered (~`50-55%` of canvas width) surrounded by wide open cream paper inside a closed inset `1-2px` rectangular ink border frame (subject never touches the frame); sculpted solely through solid ink blocks, carved cream paper cutouts, and short parallel hatching strokes.
- **`omg gen image` (`--aspect-ratio 1:1`) Prompt Template**:

```text
Square two-tone pixel-art woodblock/linocut still-life print on a 144x144 logical pixel grid (7x nearest-neighbor to 1008x1008), strictly 2 colors only with crisp square pixel steps and zero anti-aliasing.
Subject: {still_life_subject}, occupying roughly 50-55% of the canvas width in the center, surrounded by wide open cream paper #FFF1BC inside a complete closed 1-2px inset rectangular border drawn in {ink_name_and_hex} (choose deep navy #11283F or deep teal #14564F). Sculpt form and shadow solely through solid ink fills, negative-space cream paper cutouts, and sparse short pixel hatching strokes. Zero gray tones, zero third color, zero paper grain, zero dithering, zero gradients, no text, signatures, or watermarks.
```
