---
name: pixel-art-assets
description: Make consistent pixel-art game assets with an image model - character sheets, portraits, top-down and side-view sprites, 12-frame action sheets turned into GIFs, monsters and animals, scenes, map terrain and tilesets, buildings, items, UI icons, outfit swaps and effect sprite sheets - in one pixel style, laid out as a linked workflow on the canvas. Use when the person asks for pixel art or sprites, or for a set of game assets that must match.
---

# Pixel Art Assets

Make pixel-art assets that look like one game: one pixel style, one reference
that every asset reads, and prompts that state the grid, sizes and palette.
Each prompt in [references/prompts](references/prompts) is complete; copy it,
fill in its placeholder, and send it as it is.

## Before generating

1. **Pick an image model that takes references.** GPT Image and Nano Banana
   (Gemini image) follow these prompts best. Call `inspect_media_models` to
   see what the project has. For a transparent background, as effects need,
   prefer GPT Image; other models may paint a background instead.
2. **Get one reference.** Use the picture the person gives, or generate the
   character sheet (or the item, creature or place) first and have the person
   approve it. Every later asset passes that file in `imagePaths`, so they all
   keep its design. Without a picture, the prompts work from the description.
3. **Say what you'll make and what it costs.** Each image is a paid
   generation. List the assets, then generate each once; don't try
   variations unless asked.

## Workflows

Generate with `generate_image`: the prompt from the file, its aspect ratio,
and the reference in `imagePaths`. In a project with a canvas, every result
lands on the board; keep one workflow together and give the nodes titles
that say what each is for. To redo one, call again with its `boardId` and
`nodeId`.

| Workflow | Generate, from `references/prompts/` |
| --- | --- |
| Characters | `character-sheet` (16:9) first; then `rpg-character`, `side-view-character`, `multi-angle`, `portrait` |
| Animation | `action-idle`, `action-walk`, `action-run`, `action-attack`, `action-hurt`, `action-down`, or `continuous-sequence` for any other move; then split and compose (below) |
| Creatures | `monster`, `animal` |
| Scenes and stories | `scene`; `consistent-sequence` for nine storyboard panels |
| Maps | `terrain` to plan the ground, `tileset` for tiles that repeat, `building` |
| Items | `prop` (4:3), `icon` |
| Outfits | `quick-reskin` with two references: the person first, then the clothing |
| Effects | `effect-starter`, describing the effect; then split and compose |

Action and effect sheets are 12 frames in 4 columns × 3 rows. A
`continuous-sequence` prompt can't be sent until `{ACTION}` names the move.

## From a sheet to an animation

1. `image_grid_split` the sheet with its real grid, usually 4 columns × 3
   rows. Don't use a square grid unless the sheet is one.
2. Look at every frame: nothing cut off, nothing crossing into the next cell,
   the feet or the effect's centre in the same place. Crop a frame that is
   off with `crop_image`.
3. `compose_gif` the frames in reading order, left to right and top to
   bottom, and look at the GIF. Idle, walk and run loop; attack, hurt and down
   play once.
4. For effects, check that the background is transparent, not black, green or
   checkered, and that the effect builds, peaks and fades without jumping.

Without these tools, as through OhMyGame's MCP server, ask the person to do
it on the canvas: select the sheet, **Grid split** → **Other** → 4 × 3, then
select the frames in order and **Frame Animation** → **Compose GIF**.

## Keeping the style

- Every prompt asks for the same grid: classic 16-bit pixels, 64×64 logical
  sprites, 160×160 scene panels, 32×32 tiles, at most 16 colours. Keep it
  across a game; if the person wants another density, change it the same way
  in every prompt you send.
- A reference gives the design and colours, not the pixel density, even when
  it is already pixel art.
- Generation doesn't enforce the palette or the logical size. Look over
  finished sprites for extra colours, soft edges and uneven pixels, and
  regenerate the ones that drift.
