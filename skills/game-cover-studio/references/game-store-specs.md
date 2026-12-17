# Multi-Platform Game Cover & Store Capsule Specifications

Reference dimensions, aspect ratios, safe-zone margins, composition archetypes, and game-matched typography stacks for covers across OhMyGame, PC/indie storefronts, mobile mini-games, and social discovery feeds.

## 1. Storefront & Platform Dimension Matrix

| Preset ID | Platform & Slot | Exact Pixels | Aspect | Title & Hero Safe Zone (Inner Box) | Critical Obstruction / Crop Rule |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `ohmygame` | OhMyGame Project Card & Discover Cover | `1200 × 800` (min `900 × 600`) | `3:2` | Central `80% × 80%` (`960 × 640`) | Rendered at small card sizes (`240–320px` wide): hero silhouette + title must occupy `>= 55%` of frame; avoid tiny subtitle text under `28px`. |
| `ohmygame-icon` | OhMyGame Sidebar & Card Icon (`omg project icon`) | `512 × 512` | `1:1` | Central `78% × 78%` (`400 × 400`) | Strictly **zero text**; single bold emblem, protagonist head/crest, or high-contrast item silhouette readable at `32 × 32` px. |
| `steam-header` | Steam Store Header Capsule | `920 × 430` | `~2.14:1` | Central `760 × 350` | Displayed next to trailer on store page; game logo + focal character only (zero review quotes, award badges, or store UI buttons). |
| `steam-main` | Steam Main Featured Capsule | `1232 × 706` | `~1.75:1` | Central `1020 × 580` | Bottom-left/right corners can be overlaid by discount/price tags during seasonal sales; keep bottom `12%` free of title lettering. |
| `steam-vertical` | Steam Library & Sale Vertical Capsule | `748 × 896` | `~5:6` | Central `620 × 740` | Recompose vertically (stack logo in upper `28%` or lower `26%`, hero full-body center); never letterbox a `16:9` horizontal cover. |
| `steam-small` | Steam Search & List Small Capsule | `462 × 174` | `~2.66:1` | Central `400 × 140` | Logo must fill `>= 50%` of width with high-contrast stroke/backdrop; remove all secondary taglines. |
| `itch` | itch.io Browse Grid Cover | `630 × 500` (or `1260 × 1000` @2x) | `1.26:1` | Central `530 × 420` | Almost square `5:4` browse grid; top-right corner often carries price/jam badge—place title centered or bottom-third. |
| `taptap` | TapTap Store Banner (Landscape) | `1920 × 1080` | `16:9` | Central `1540 × 860` | Keep outer `10%` clear of essential logos so rounded store containers and mobile crop modes never clip lettering. |
| `minigame-card` | WeChat / Douyin Mini-Game Share & Promo Card | `1000 × 800` (`5:4`) & `1080 × 1920` (`9:16`) | `5:4` / `9:16` | Central `76% × 76%` | `5:4` chat share cards crop top/bottom aggressively in feed previews; keep title + hero tightly grouped near center. |
| `xiaohongshu` | Xiaohongshu Feed Cover (`3:4` Portrait) | `1242 × 1660` | `3:4` | `x: 90..1152`, `y: 120..1420` | Top-right has video/carousel badge; bottom `180px` transitions into post title card. High-key bright covers earn markedly higher tap-through than dark covers. |

## 2. Three Proven Game Cover Composition Archetypes

Always propose or generate **2–3 distinct art directions** rather than minor color tweaks of the same layout:

1. **Hero Silhouette & Action Focal (Character-Driven)**
   - *Best for*: Action platformers, roguelikes, RPGs, shooters, fighting games.
   - *Structure*: Foreground protagonist cutout (`omg image cutout <file> --trim`) occupying `45–60%` of frame height on a dynamic diagonal, backlit against a simplified depth-blurred world vista; bold title anchored in the opposite clear sky/shadow quadrant.
2. **World & Core Loop Diorama (System / Strategy-Driven)**
   - *Best for*: Tower defense, survival crafting, city builders, isometric 2.5D, puzzle games.
   - *Structure*: Clean elevated `30–45°` isometric or cross-section slice showing the unmistakable core gameplay tension (e.g., turret line firing on an incoming wave, or glowing laser-prism puzzle board at the moment of solution); title centered top-third over a clean atmospheric sky gradient.
3. **Diegetic Artifact & Emblem (Atmospheric / Card / Narrative-Driven)**
   - *Best for*: Deckbuilders, mystery/puzzle adventures, visual novels, horror/tactical games.
   - *Structure*: Tight macro focal emblem, ornate relic, or fanned card hand framing the game title integrated directly into a metallic/stone/parchment crest plate with `>= 7:1` luminance contrast.

## 3. Why Layered HTML/CSS Beats Single-Pass AI Text Rendering

Never ask an image model to bake small subtitles, CJK characters, or multi-size logos directly into the raster pixels:
- Raster-baked letters warp at smaller capsule crops (`462 × 174` or `320 × 213`) and cannot be repositioned when switching from `16:9` horizontal to `3:4` or `748 × 896` vertical capsules.
- Instead, generate **strictly text-free Key Art** (`background.webp` + optional transparent foreground character `hero-cutout.png`), mount them in an exact-pixel HTML/CSS or SVG capsule artboard (`scripts/verify_capsule_specs.mjs --scaffold`), render crisp typography aligned with the game's own font style, capture each artboard element at `1:1` device pixel ratio, and verify dimensions with `verify_capsule_specs.mjs`.

## 4. Game-Style Typography Inheritance & Bilingual Font Matrix

Cover typography MUST match the game's internal typography or art style. Never leave `system-ui` / `PingFang SC` / `Arial` on a hand-drawn, pixel-art, fantasy, or arcade cover.

### A. Priority Order

1. **Exact Bundled Font (`@font-face` + `FONTCONFIG_FILE`)**: Search the game repo for `.ttf`, `.otf`, `.woff`, `.woff2`, and `@font-face` rules first. If the bundled font covers only Latin/digits (common in indie games), prepend it as the first family and pair it immediately with the **style-matched CJK stack** below.
2. **In-Game Text Filters & Stroke Treatments**: Mirror any in-game CSS/SVG treatment (e.g., SVG `feTurbulence` + `feDisplacementMap` hand-ink filter for sketchbook games, stepped `2px 2px 0` hard pixel outlines with zero blur for pixel art, or engraved serif strokes for RPGs).
3. **Genre-Matched Bilingual Preset (`--font-style`)**:

| `--font-style` | Game Aesthetic / Genre | Bilingual Font Stack (Prepend Game's Native `@font-face` Family First) | Signature Lettering Treatment |
| :--- | :--- | :--- | :--- |
| `hand-drawn` | Sketchbook, cozy indie, papercraft, hand-inked 2D | `'Long Cang', 'ZCOOL KuaiLe', 'Patrick Hand', 'HanziPen SC', 'Hannotate SC', 'Wawati SC', 'Bradley Hand', 'Noteworthy', 'Kaiti SC', 'STKaiti', cursive` | Warm ink color (`#262220`), organic marker wobble (`feDisplacementMap` `scale="1.1"`), offset solid-ink card shadows (`4px 4px 0 #262220`), zero neon blur. |
| `pixel` | 8-bit / 16-bit pixel art, sprite-stacking, retro arcade | `'Fusion Pixel', 'Zpix', 'Ark Pixel', 'Press Start 2P', 'Silkscreen', 'BoutiqueBitmap9x9', 'Menlo', 'Monaco', 'Consolas', monospace` | Integer font sizes, crisp 1–2px solid outline + hard pixel drop shadow (`3px 3px 0 #000`), zero soft Gaussian blur. |
| `serif-fantasy` | RPG, wuxia/xianxia, dark fantasy, deckbuilder, visual novel | `'Cinzel', 'Playfair Display', 'Noto Serif SC', 'Songti SC', 'STSong', 'Kaiti SC', 'STKaiti', 'Georgia', serif` | High-contrast serif strokes, subtle gold/parchment gradient fill or crest rule lines, generous letter-spacing (`0.06em–0.12em`). |
| `arcade-action` | Action roguelite, platformer, shooter, tower defense, party | `'Impact', 'Avenir Next Condensed', 'Arial Black', 'ZCOOL QingKe HuangYou', 'Hiragino Sans GB', 'Heiti SC', 'STHeiti', sans-serif` | Heavy `800–900` weight, slight energetic tilt (`-2deg`) or thick outer stroke + deep drop shadow for instant `240px` thumbnail readability. |
| `scifi-hud` | Sci-fi, mecha, cyberpunk, tactical telemetry, space sim | `'Orbitron', 'Rajdhani', 'JetBrains Mono', 'SF Mono', 'Menlo', 'PingFang SC', 'Hiragino Sans GB', monospace` | Geometric uppercase Latin + crisp technical CJK, subtle cyan/amber rim accent, bracketed HUD callout tags. |
| `modern-clean` | Minimalist puzzle, abstract strategy, clean simulation | `'Futura', 'Avenir Next', 'Plus Jakarta Sans', 'PingFang SC', 'Hiragino Sans GB', sans-serif` | Balanced geometric proportions, high negative space, clean tonal contrast (`>= 7:1`). |

### B. Mounting Project `.ttf` / `.otf` Files in Offline `sharp` / `librsvg` Pipelines

When rendering SVG compositions via `sharp` (which uses `librsvg` + `Pango` + `fontconfig` rather than a browser DOM), project-local `.ttf` / `.otf` files will **not** load unless registered with `fontconfig` before `sharp` initializes:

```js
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

// MUST run BEFORE importing/requiring `sharp`!
// Setting PANGOCAIRO_BACKEND="fc" + 05-macos.conf ensures BOTH project-local .ttf/.otf files
// AND macOS MobileAsset CJK fonts (HanziPen SC, Hannotate SC, Wawati SC, Kaiti SC) resolve cleanly.
const fontConfPath = path.join(os.tmpdir(), `omg-fonts-${process.pid}.conf`);
fs.writeFileSync(
  fontConfPath,
  `<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
  <include ignore_missing="yes">/opt/homebrew/etc/fonts/fonts.conf</include>
  <include ignore_missing="yes">/opt/homebrew/etc/fonts/conf.d/05-macos.conf</include>
  <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
  <dir>${path.resolve(projectFontDir)}</dir>
</fontconfig>\n`,
  "utf8"
);
process.env.PANGOCAIRO_BACKEND = "fc";
process.env.FONTCONFIG_FILE = fontConfPath;
```

Always check the font file's internal family name (`fc-scan --format "%{family}\n" path/to/Font.ttf`) so `font-family` in SVG/CSS matches the exact registered family string.

## 5. Zero Fake Gameplay & Sandboxed Headless WebGL2 Capture Recipe

Never substitute hand-coded 2D SVG/CSS scene drawings (`<polygon>`/`<path>` buildings, trees, or characters) for a 3D WebGL, textured Canvas, or custom-shader game's Key Art or gameplay Polaroids:

1. **Always Capture Real Engine Visuals First**: Boot the game's actual renderer (Three.js, PixiJS, Phaser, Babylon, Canvas2D, Godot Web) in headless Chromium with WebGL enabled (`--use-gl=angle --use-angle=swiftshader --enable-webgl --ignore-gpu-blocklist`) and capture text-free high-resolution renders at fresh camera angles.
2. **Offline / Sandboxed macOS Headless WebGL Workaround** (when `MachPortRendezvousServer` blocks multi-process Chromium or `listen EPERM` blocks localhost HTTP servers):
   - Bundle the game statically with Vite (`build({ define: { "import.meta.env.DEV": "true" } })`) to `/tmp/<game>-dist`.
   - Serve the bundle in-memory via Playwright `context.route("**/*", ...)` on a virtual local origin without opening any TCP socket.
   - Launch `chromium-headless-shell` with `args: ["--single-process", "--in-process-gpu", "--ignore-gpu-blocklist"]` (one isolated browser instance per capture shot) to run full WebGL 2.0 cleanly inside restricted sandboxes.
3. **Overlay Layer Separation**: Keep `<svg>` strictly limited to typography bookplates, vector font glyph runs (`fontkit` / `opentype.js` for WOFF2 display fonts), crest frames, and perforated stamps composited over the real raster `.webp`/`.png` engine render.

