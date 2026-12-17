---
name: game-promo-trailer
description: "Produce high-retention 15-30s gameplay promo trailers in 16:9 store landscape and 9:16 vertical short-video formats: capture peak gameplay via omg play, inherit or style-match the game's typography on deterministic timelines, audit via scripts/verify_trailer_timeline.mjs, and mux H.264 MP4 with FFmpeg."
metadata:
  ohmygame-title: "Game Promo Trailer"
  ohmygame-title-zh-CN: "游戏宣传片制作"
  ohmygame-description: "Produce 15-30s 16:9 storefront and 9:16 vertical gameplay trailers from real peak-action captures."
  ohmygame-description-zh-CN: "基于实机高光录屏制作 15-30 秒 16:9 横屏与 9:16 竖屏游戏宣传片，输出成片 MP4。"
---

# Game Promo Trailer & Deterministic Video Studio

Pure AI-generated game trailers fail players because they show hallucinated CGI instead of actual gameplay, raw uncut screen recordings lose 70%+ of viewers during slow title-screen intros, and generic `system-ui` / `PingFang SC` caption banners slapped onto pixel-art, hand-drawn, or fantasy gameplay instantly break visual immersion.

This Skill combines **authentic high-action gameplay capture** (`omg play`), **game-matched kinetic typography**, and a **cleanroom deterministic HTML-to-MP4 timeline** (zero telemetry, zero external sign-in gates, zero desktop upsells) to produce crisp `16:9` storefront trailers and `9:16` short-video promos.

## Workflow

### Step 1: Audit Gameplay Hooks, Art Style & Native Typography (`omg play`)

**Hard Visual Fidelity Rule — Zero Fake Gameplay (100% Real Engine Capture)**:
- Every gameplay shot (`data-role="gameplay-hook"`, `data-role="gameplay"`, `data-role="gameplay-climax"`) **MUST** show genuine frames rendered by the running game engine (`omg play` or Playwright Chromium WebGL capture of the real game).
- **Strictly Forbidden**:
  1. Never hand-code 2D `<svg>`, CSS/DOM, or mock Canvas geometric animations to "simulate" or impersonate gameplay when a browser or CLI hits a sandbox limit—synthetic vector stand-ins destroy the game's visual identity (shaders, textures, lighting, depth-of-field).
  2. Never slice or recycle pre-existing promo videos that contain burned-in developer-diary captions or third-party watermarks; capture **fresh, clean, HUD-controlled scenes** directly from the game.
  3. **Sandboxed WebGL Capture Fallback**: When `/Applications` Chrome (`spawn EPERM`) or localhost TCP ports (`listen EPERM`) are blocked in a sandbox, install Playwright's `chromium-headless-shell` into `$HOME/ms-playwright`, bundle the game with `vite build`, serve files in-memory via `context.route('**/*', ...)`, and launch Chromium with `--single-process --in-process-gpu --ignore-gpu-blocklist` to capture 100% authentic WebGL2 gameplay frames offline.

1. Read the game's controls, progression hooks, and `window.__OHMYGAME_PLAYTEST__` (or in-engine playtest/clock hooks) before recording.
2. **Audit the game's typography stack before building any trailer title card or callout**:
   - Inspect `css/*.css`, `index.html`, and `assets/` / `fonts/` for `@font-face` rules, bundled `.ttf` / `.otf` / `.woff` / `.woff2` files, CSS custom font variables (e.g., `--hand-font`, `--pixel-font`), bitmap fonts, and SVG text filters (such as hand-ink `feDisplacementMap` wobble or stepped pixel shadows).
   - Check any bundled `.ttf` / `.otf` file (for example via `fc-scan`) to confirm its exact internal family name and whether it includes CJK glyphs or Latin/digits only.
3. Script 3–5 purposeful real-engine action sequences that jump straight into peak moments—skip main menus, tutorials, and empty walking corridors:
   - **Shot 1 (Cold-Open Hook)**: Highest-impact combat parry, betrayal twist, explosion chain, or world pop-up cascade (`0.0s–2.4s`).
   - **Shot 2 (Core Mechanic)**: Input-to-reaction loop with clean camera framing across fresh levels.
   - **Shot 3–4 (Escalation & Build Depth)**: Upgraded weapons, co-op / multiplayer interaction, dense wave defense, or combo synergy.
   - **Shot 5 (Climax)**: Boss ultimate, festival fireworks, or high-stakes turning point cut right before resolution.
4. Optional world-establishing shot: ONLY when a narrative/fantasy game benefits from a `2s` atmospheric intro or transition, call `omg gen video` once (`omg models video` first) and pair it immediately with real gameplay.

### Step 2: Build a Deterministic, Typography-Matched HTML Trailer Timeline

Consult [`references/trailer-pacing-and-safezones.md`](references/trailer-pacing-and-safezones.md) for the **15–18s Vertical Hook** vs. **30s Storefront Trailer** blueprints, platform UI obstruction zones, and the **6-genre bilingual font matrix**, then scaffold with the matching `--font-style` (and `--font-file` when the game ships a font):

```bash
node <SKILL_DIR>/scripts/verify_trailer_timeline.mjs --scaffold trailer-16x9 --aspect 16:9 --duration 18 --title "<GAME TITLE>" --font-style hand-drawn --font-file ../../css/GameFont.ttf --font-family GameFont
node <SKILL_DIR>/scripts/verify_trailer_timeline.mjs --scaffold trailer-9x16 --aspect 9:16 --duration 18 --title "<GAME TITLE>" --font-style hand-drawn --font-file ../../css/GameFont.ttf --font-family GameFont
```

Enforce the **Deterministic Frame & Typography Contract**:
1. **Cold-Open Rule (`0.0s`)**: First clip MUST start at `data-start="0"` with real gameplay action—never a fade-from-black or studio logo card.
2. **Pure Function of `timeSec`**: Drive every `.clip` opacity, punch-in camera zoom (`scale`), kinetic callout card entrance, and seeded micro-shake strictly inside `window.__seekTrailer(timeSec)`—never use `Date.now()`, `performance.now()`, unseeded `Math.random()`, or `setInterval`.
3. **Typography Style Parity (Mandatory)**:
   - Reuse the game's own `@font-face` / `.ttf` / `.otf` font first; when a bundled font is Latin/digits-only, pair CJK captions and endslate titles with a **style-matched CJK companion** (`hand-drawn`, `pixel`, `serif-fantasy`, `arcade-action`, `scifi-hud`, or `modern-clean`) and mirror in-game ink filters, card borders, or hard pixel shadows.
   - Never leave generic `system-ui`, `-apple-system`, or `PingFang SC` on kinetic callouts or endslates unless the game itself uses a clean modern UI aesthetic (`modern-clean`).
4. **Platform UI Safe Zones** (preview with `?guides=1`):
   - `16:9` (`1920×1080`): Keep kinetic captions above `y = 940` (Steam/TapTap/Bilibili scrub bar covers bottom `96px`).
   - `9:16` (`1080×1920`): Keep all captions and key action inside `x: 84..900, y: 220..1440` (Douyin/Xiaohongshu/Shorts cover the right `156px` action column and bottom `420px` caption area).

### Step 3: Beat-Synced Audio & SFX (`omg gen audio`)

1. Mix the project's authentic BGM and gameplay SFX assets (or generate an energetic track via `omg gen audio` when the game has none).
2. Align shot `data-start` cut points to musical downbeats/transients, insert a `100–150ms` micro-pause right before the Title Endslate impact, and duck BGM by `-12 dB` whenever voiceover is present.

### Step 4: Lint Timeline, Mount Local Fonts, Render Frames & Encode MP4

1. Run the deterministic timeline, pacing, and typography gate before rendering frames:
   ```bash
   node <SKILL_DIR>/scripts/verify_trailer_timeline.mjs --file trailer-16x9/index.html
   ```
2. **Font Mounting in Frame Renderers**:
   - In headless Chromium/WebKit, wait for `await document.fonts.ready` before stepping `window.__seekTrailer(frame / 30)` so `@font-face` fonts never flash unstyled fallback glyphs on early frames.
   - In offline Node `sharp` / `librsvg` SVG-to-frame pipelines, write a temporary `fonts.conf` pointing `<dir>` at the game's font folder and set `process.env.FONTCONFIG_FILE` **before** loading `sharp` so bundled `.ttf` / `.otf` files actually resolve.
3. Mux with the normalized `-14 LUFS` FFmpeg H.264 `yuv420p` command printed by `verify_trailer_timeline.mjs`, then visually inspect 4–5 decoded frames (verifying zero caption overlap and authentic game-matched letterforms across both Latin/digits and CJK) before handing off.
