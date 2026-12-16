---
name: game-cover-studio
description: "Design high-converting game covers, project icons, and multi-platform store capsules (OhMyGame, Steam, itch.io, TapTap, Xiaohongshu): generate text-free Key Art + protagonist cutouts with omg gen, compose editable HTML/CSS title logos inside safe zones, verify pixel specs via scripts/verify_capsule_specs.mjs, and bind omg project cover."
---

# Game Cover & Store Capsule Studio

Projects without a dedicated cover fall back to the last `omg play` screenshot in `ohmygame.json`—often showing cluttered HUD bars, tiny characters, or low-contrast empty terrain. Conversely, asking an image generator to bake game titles directly into a single raster image causes mangled CJK/Latin lettering and breaks whenever you resize from horizontal (`3:2` / `16:9`) to vertical (`748×896` / `3:4`) store capsules.

This Skill separates **text-free Key Art generation** from **HTML/CSS typography composition** so every cover stays crisp, editable, and safe-zone compliant across storefronts.

## Workflow

### Step 1: Audit Game Identity & Existing Assets

1. Inspect the project's actual protagonist, palette, genre, and hook (`omg project assets`, `index.html`, character sprites/models, or GDD) before writing any art prompt—never invent an unrelated hero or setting.
2. Consult [`references/game-store-specs.md`](references/game-store-specs.md) for target dimensions, aspect ratios, UI obstruction zones, and the 3 proven game cover archetypes:
   - **Hero Silhouette & Action Focal** (character-driven action, roguelite, platformer, RPG, FPS)
   - **World & Core Loop Diorama** (tower defense, survival crafting, puzzle, 2.5D strategy)
   - **Diegetic Artifact & Emblem** (card deckbuilder, mystery, narrative visual novel)
3. Propose 2–3 distinct art directions when the user hasn't picked one, or execute the best-fitting archetype directly when they asked to make the cover right away.

### Step 2: Generate Text-Free Key Art Layers (`omg gen image` + `omg image cutout`)

1. Check configured models once (`omg models image`), then generate a **strictly text-free** background vista or composition base with deliberate breathing room in the title quadrant:
   ```bash
   omg gen image "<world & focal action, high-contrast lighting, clear sky/negative-space zone for title, strictly zero text, letters, numbers, or HUD>" --aspect-ratio 3:2 --save-as assets/covers/key-art-bg.webp
   ```
2. For multi-ratio capsule packs (horizontal + vertical capsules), generate the foreground hero or focal relic separately on a clean plain backdrop and run local free cutout extraction so the hero can re-anchor cleanly in any aspect ratio:
   ```bash
   omg image cutout assets/covers/hero-raw.png --trim
   ```
3. If the project also needs a sidebar/card square icon (`512×512`), generate a bold **zero-text** crest, item, or portrait silhouette (`--aspect-ratio 1:1 --save-as assets/covers/project-icon.webp`).

### Step 3: Compose Crisp Title Typography & Multi-Store Capsules in HTML/CSS

1. Scaffold a multi-store HTML/CSS capsule artboard (or craft a bespoke artboard matching the game's genre typography):
   ```bash
   node <SKILL_DIR>/scripts/verify_capsule_specs.mjs --scaffold assets/covers --title "<GAME TITLE>" --subtitle "<SHORT HOOK>"
   ```
2. Open with `?guides=1` during layout verification to confirm all title lettering, emblem crests, and protagonist focal points sit cleanly inside the inner **75–80% safe zone** (clear of Steam bottom discount tags, itch.io top-right badges, and Xiaohongshu bottom feed overlays).
3. Enforce typography discipline:
   - Maximum **2 font families** and `>= 4.5:1` (`>= 7:1` preferred) luminance contrast over a directional scrim or emblem plate.
   - Omit secondary subtitles on small capsules (`ohmygame` thumbnail preview and `steam-small` `462×174`); the hero + title alone must read in `0.5` seconds at `240px` card width.
4. Capture each `#cap-<preset>` element at exact `1:1` target pixel resolution (`assets/covers/ohmygame.webp`, `steam-header.webp`, `steam-vertical.webp`, etc.).

### Step 4: Verify Pixel Specs & Bind Project Cover (`omg project cover`)

1. Run the deterministic header and aspect-ratio gate across all exported capsules:
   ```bash
   node <SKILL_DIR>/scripts/verify_capsule_specs.mjs --dir assets/covers
   ```
2. Register the primary `3:2` cover (and optional `1:1` icon) in `ohmygame.json` so OhMyGame's project card, sidebar, and `omg share` page pick them up immediately:
   ```bash
   omg project cover assets/covers/ohmygame.webp
   omg project icon assets/covers/project-icon.webp
   ```
