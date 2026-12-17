---
name: game-cover-studio
description: "Design high-converting game covers, project icons, and multi-platform store capsules (OhMyGame, Steam, itch.io, TapTap, Xiaohongshu): inherit or style-match the game's typography, generate text-free Key Art + cutouts with omg gen, verify specs via scripts/verify_capsule_specs.mjs, and bind omg project cover."
metadata:
  ohmygame-title: "Game Cover Studio"
  ohmygame-title-zh-CN: "游戏封面工坊"
  ohmygame-description: "Design game covers, icons, and store capsules for OhMyGame, Steam, itch.io, TapTap, and Xiaohongshu."
  ohmygame-description-zh-CN: "制作适配 OhMyGame、Steam、itch.io、TapTap 与小红书的游戏封面、图标与商店头图。"
---

# Game Cover & Store Capsule Studio

Projects without a dedicated cover fall back to the last `omg play` screenshot in `ohmygame.json`—often showing cluttered HUD bars, tiny characters, or low-contrast empty terrain. Conversely, asking an image generator to bake game titles directly into a single raster image mangles CJK/Latin lettering, while slapping default `system-ui` / `PingFang SC` sans-serif onto a pixel-art, hand-drawn, or dark-fantasy cover immediately clashes with the game's world.

This Skill separates **text-free Key Art generation** from **game-matched typography composition** so every cover stays faithful to the game's art direction, editable across aspect ratios, and safe-zone compliant across storefronts.

## Workflow

### Step 1: Audit Game Identity, Native Typography & Existing Assets

1. Inspect the project's actual protagonist, palette, genre, and hook (`omg project assets`, `index.html`, character sprites/models, or GDD) before writing any art prompt—never invent an unrelated hero or setting.
2. **Audit the game's typography stack before choosing any cover font**:
   - Search `css/*.css`, `index.html`, and `assets/` / `fonts/` for `@font-face` declarations, bundled `.ttf` / `.otf` / `.woff` / `.woff2` files, Google Fonts links, CSS font variables (such as `--hand-font` or `--pixel-font`), bitmap fonts, and SVG text filters (such as hand-drawn ink displacement or pixel shadows).
   - Inspect bundled `.ttf` / `.otf` files (for example via `fc-scan`) to check their exact internal family name and whether they cover CJK glyphs or Latin/digits only.
3. Consult [`references/game-store-specs.md`](references/game-store-specs.md) for target dimensions, UI obstruction zones, the 3 cover composition archetypes, and the **6-genre bilingual font fallback matrix**.

### Step 2: Capture Engine-Staged or Reference-Grounded Text-Free Key Art (Zero Fake Vector Stand-Ins)

**Hard Visual Fidelity Rule — Never Fake Game Art with Hand-Coded 2D SVG/CSS Shapes**:
- Never hand-draw flat 2D `<svg>` geometric primitives (`<circle>`, `<polygon>`, `<rect>`) or CSS mockups to "imitate" a game's 3D/WebGL/shader/textured world—doing so destroys textures, lighting, and depth-of-field and produces off-style flat vector clip-art.
- Choose the highest-fidelity real art source matching the project's engine:
  1. **Engine-Staged Key Art (Preferred for Three.js / WebGL / Pixi / Custom Canvas games)**: Drive the game's actual renderer from a **brand-new camera angle and staging** with HUD hidden (e.g., `?scene&size=3840x2160`), preserving 100% authentic shaders, lighting, and materials. Inside restricted sandboxes where `/Applications` Chrome or TCP `listen()` is blocked, install `chromium-headless-shell` into `$HOME/ms-playwright`, bundle with `vite build`, serve via Playwright `context.route()`, and launch with `--single-process --in-process-gpu --ignore-gpu-blocklist`.
  2. **Reference-Grounded AI Key Art (`omg gen image`)**: Check configured models once (`omg models image`), pass real in-game screenshots/sprites as visual reference when supported, and generate a **strictly text-free** background vista with deliberate breathing room in the title quadrant:
     ```bash
     omg gen image "<world & focal action matching real in-game materials/lighting, clear sky/negative-space zone for title, strictly zero text, letters, numbers, or HUD>" --aspect-ratio 3:2 --save-as assets/covers/key-art-bg.webp
     ```
- For multi-ratio capsule packs (horizontal + vertical capsules), render a dedicated vertical camera framing from the engine (or generate the foreground hero separately and run `omg image cutout assets/covers/hero-raw.png --trim`) so vertical covers never suffer awkward crops.
- If the project also needs a sidebar/card square icon (`512×512`), capture or generate a bold **zero-text** macro crest, item, or protagonist close-up (`assets/covers/ohmygame-icon.webp`).

### Step 3: Compose Game-Matched Title Typography & Multi-Store Capsules

Enforce the **Three-Tier Typography Consistency Rule**—cover lettering MUST at least match the game's visual style and ideally reuse its exact bundled fonts:

1. **Tier 1 — Reuse Bundled Game Fonts First**:
   - In HTML/CSS capsule artboards, load the project's actual font file via `@font-face` (`--font-file` and `--font-family`).
   - **Offline SVG / `sharp` (`librsvg` + `fontconfig`) Mounting Rule**: Unlike browsers, `librsvg` / `Pango` cannot read CSS `@font-face` URLs or uninstalled project `.ttf` files by default. Always generate a temporary `fonts.conf` pointing `<dir>` at the game's font directory and set `process.env.FONTCONFIG_FILE` **before** importing or invoking `sharp` / `rsvg-convert` so bundled `.ttf` / `.otf` fonts actually render instead of silently falling back to sans-serif.
2. **Tier 2 — Style-Matched Bilingual Pairing (Latin + CJK)**:
   - Many games bundle a Latin-only display font (e.g., handwritten, pixel, or medieval serif `.ttf`). Never let CJK titles fall back to generic corporate UI sans-serif (`PingFang SC`, `Microsoft YaHei`, `Inter`, `system-ui`) on non-minimalist games. Pair the bundled Latin font with a **style-matched CJK companion** from [`references/game-store-specs.md`](references/game-store-specs.md) and carry over any in-game stroke/shadow/filter treatment (e.g., `feDisplacementMap` marker-ink wobble for hand-drawn games, crisp `2px 2px 0` zero-blur hard shadows for pixel art, or high-contrast ink strokes for comic/sketchbook art).
3. **Tier 3 — Genre-Matched Style Preset (`--font-style`)**:
   - When the game has no custom font file, pick the closest `--font-style` preset (`hand-drawn`, `pixel`, `serif-fantasy`, `arcade-action`, `scifi-hud`, or `modern-clean`):
     ```bash
     node <SKILL_DIR>/scripts/verify_capsule_specs.mjs --scaffold assets/covers \
       --title "<GAME TITLE>" --subtitle "<SHORT HOOK>" \
       --font-style hand-drawn --font-file ../css/GameFont.ttf --font-family GameFont
     ```
4. Open with `?guides=1` during layout verification to confirm all title lettering, emblem crests, and protagonist focal points sit inside the inner **75–80% safe zone**, keep at most **2 font families** (`>= 4.5:1` contrast, `>= 7:1` preferred), omit tiny subtitles on small capsules, and render each `#cap-<preset>` at exact `1:1` target pixels.

### Step 4: Verify Pixel Specs, Audit Typography & Bind (`omg project cover`)

1. Audit the HTML artboard typography and run the binary dimension/aspect gate across all exported capsules:
   ```bash
   node <SKILL_DIR>/scripts/verify_capsule_specs.mjs --audit-html assets/covers/capsules-board.html
   node <SKILL_DIR>/scripts/verify_capsule_specs.mjs --dir assets/covers
   ```
2. Visually inspect at least 2–3 rendered covers (including both Latin/digits and CJK glyphs) to verify the rendered letterforms genuinely match the in-game aesthetic rather than a silent sans-serif fallback.
3. Register the primary `3:2` cover (and optional `1:1` icon) in `ohmygame.json`:
   ```bash
   omg project cover assets/covers/ohmygame.webp
   omg project icon assets/covers/ohmygame-icon.webp
   ```
