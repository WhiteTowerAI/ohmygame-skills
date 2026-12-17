# Game Trailer Pacing, Deterministic Timeline & Safe-Zone Reference

Concrete shot blueprints, deterministic HTML-to-video timing rules, dual `16:9` / `9:16` safe-zone coordinates, game-matched typography stacks, and FFmpeg delivery settings for game promo trailers.

## 1. Two Proven Game Trailer Structures

### Blueprint A: 15–18s Short-Form Gameplay Hook (Douyin / Xiaohongshu / Bilibili / Shorts)

| Time Window | Shot Role | Visual Content | Audio & Motion Cue |
| :--- | :--- | :--- | :--- |
| `0.0s – 2.0s` | **Instant Hook** | Zero black screen, zero studio logo. Open directly on the single most readable, high-impact gameplay moment (boss parry impact, betrayal twist, chain explosion, puzzle cascade). | Sharp impact SFX at `0.05s` + BGM drop right on frame 1. |
| `2.0s – 6.0s` | **Core Mechanic** | Clean 2-shot sequence showing player input -> immediate satisfying world reaction (`1.8–2.2s` per shot). Short 3–5 word kinetic callout card. | Beat-locked hard cut on snare/kick; `1.06×` subtle punch-in zoom on hit. |
| `6.0s – 11.5s` | **Escalation & Build Synergy** | Rapid 3-shot montage (`1.5–1.8s` each) showing progression: upgraded weapons, multiplayer bluffing, chaotic wave defense, or clever combo chain. | Rising synth/percussion energy; rhythmic cut every 2 or 4 beats. |
| `11.5s – 15.0s` | **Climax Peak** | Highest spectacle gameplay shot (screen-filling boss ultimate or final tournament showdown), cutting at peak tension right before resolution. | Riser whoosh -> `120ms` micro-silence right before endslate hit. |
| `15.0s – 18.0s` | **Title Endslate & CTA** | Layered Key Art cover + game-font title logo + clear call to action (*Play Now on OhMyGame* / *Wishlist Now*) held steady for `>= 2.5s`. | Resonant tail chord + signature game chime. |

### Blueprint B: 30s Storefront Gameplay Trailer (OhMyGame / Steam / TapTap / itch.io)

1. **`0.0s – 2.5s` Cold-Open Hook**: Immediate action or intriguing world anomaly in real gameplay (never waste `0–4s` on fade-from-black logos; Steam players scrub past slow intros in under 3 seconds).
2. **`2.5s – 9.0s` Establish Core Loop**: Show what the player actually does minute-to-minute (aim/jump/place/draft) with clean, unobstructed camera framing.
3. **`9.0s – 14.0s` Twist / Depth Pillar 1**: Kinetic feature title card (`0.9–1.2s` game-matched typography) -> 2 gameplay shots proving build variety, crafting, or world exploration.
4. **`14.0s – 21.0s` Escalating Set-Pieces**: Faster cuts (`1.2–1.6s`) across 3–4 distinct environments, enemies, or late-game synergies synced to BGM percussion peaks.
5. **`21.0s – 26.0s` Climax Boss / High-Stakes Moment**: Full-intensity combat or dramatic narrative turning point.
6. **`26.0s – 30.0s` Key Art Endslate**: Game logo, genre/platform badges, and playable link / CTA held steady for at least `3.0s` so viewers can read it cleanly.

## 2. Deterministic HTML Timeline Contract (Zero Dropped Frames)

When rendering HTML overlays, kinetic typography, and `<video>` / frame sequences into video:
1. **Pure Function of Time `t`**: Expose `window.__seekTrailer = (timeSec) => { ... }` that sets every `.clip` visibility, transform, caption state, and frame index strictly from `timeSec` (`0 <= timeSec <= duration`).
2. **Ban Non-Deterministic APIs**: Never call `Date.now()`, `performance.now()`, unseeded `Math.random()`, `setInterval`, or free-running CSS `@keyframes` that ignore `timeSec`. Use a deterministic seeded PRNG (`mulberry32(seed)`) for any particle or screen-shake offset.
3. **Transform-Only Motion**: Animate `transform: translate3d(...) scale(...)` and `opacity` rather than `top`, `left`, `width`, or `height` to prevent sub-pixel layout jitter between frames.
4. **Clip Declaration**: Tag every timed element with `class="clip" id="shot-..." data-start="2.0" data-duration="4.0"` and declare total runtime + typography style on `#trailer-root[data-duration="18"][data-font-style="..."]`.

## 3. Dual `16:9` & `9:16` Platform Safe-Zone Coordinates

| Format | Canvas Pixels | Action-Safe (`90%`) | Title & Caption Safe Box (Unobstructed) | Platform UI Obstruction Zones to Avoid |
| :--- | :--- | :--- | :--- | :--- |
| **Store Landscape (`16:9`)** | `1920 × 1080` | `x: 96..1824`, `y: 54..1026` | `x: 192..1728`, `y: 108..940` | Bottom `96px` (`y: 984..1080`) is covered by player scrub bar & mute/fullscreen icons on Steam, TapTap, and Bilibili. |
| **Vertical Short (`9:16`)** | `1080 × 1920` | `x: 54..1026`, `y: 140..1520` | `x: 84..900`, `y: 220..1440` | **Right `156px`** (`x: 924..1080`, `y: 760..1620`): avatar/like/comment/share column on Douyin, TikTok, Shorts. **Bottom `420px`** (`y: 1500..1920`): author handle, caption lines, music ticker. **Top `160px`**: status bar & search/tab header. |

## 4. Production FFmpeg Encoding & Loudness Normalization

- **Image Sequence + Mixed Audio -> Store-Ready H.264 MP4 (`30` or `60` fps, universal browser/mobile compatibility)**:
  ```bash
  ffmpeg -y -framerate 30 -i frames/frame_%05d.png -i audio/mix.wav \
    -c:v libx264 -preset slow -crf 18 -pix_fmt yuv420p -movflags +faststart \
    -af "loudnorm=I=-14:TP=-1.0:LRA=11" -c:a aac -b:a 192k -shortest trailer-16x9.mp4
  ```
- **Audio Ducking (Voiceover + BGM)**: Keep BGM at `-12 dB` to `-15 dB` under voiceover using FFmpeg `sidechaincompress` (`threshold=0.03:ratio=4:attack=20:release=250`) and align hard cuts within `<= 40ms` of kick/snare transients.

## 5. Game-Matched Kinetic Typography & Offline Font Mounting

Kinetic callouts, speech bubbles, score counters, and the Endslate title MUST feel native to the game's UI rather than generic video-editor subtitles:

1. **Inherit Bundled Project Fonts First**: Inspect `css/*.css` and `fonts/` for `@font-face` and `.ttf` / `.otf` / `.woff2` files. Prepend the game's bundled font family first, followed by a style-matched bilingual fallback stack below so CJK glyphs match Latin/digit glyphs seamlessly.
2. **Six Game-Style Bilingual Font Presets (`--font-style`)**:
   - `hand-drawn` (Sketchbook / Cozy / Paper): `'Long Cang', 'ZCOOL KuaiLe', 'Patrick Hand', 'HanziPen SC', 'Hannotate SC', 'Wawati SC', 'Bradley Hand', 'Noteworthy', 'Kaiti SC', 'STKaiti', cursive` — pair with warm paper cards (`#FFFDF8`), hand-ink borders (`#262220`), and optional SVG `feDisplacementMap` ink wobble (`scale="1.1"`).
   - `pixel` (8-bit / 16-bit / Retro): `'Fusion Pixel', 'Zpix', 'Ark Pixel', 'Press Start 2P', 'Silkscreen', 'BoutiqueBitmap9x9', 'Menlo', 'Monaco', 'Consolas', monospace` — pair with square pixel dialogue boxes and zero-blur hard shadows (`3px 3px 0 #000`).
   - `serif-fantasy` (RPG / Wuxia / Deckbuilder / Visual Novel): `'Cinzel', 'Playfair Display', 'Noto Serif SC', 'Songti SC', 'STSong', 'Kaiti SC', 'STKaiti', 'Georgia', serif` — pair with parchment/obsidian framing and `0.06em` letter-spacing.
   - `arcade-action` (Action / Platformer / Tower Defense / Shooter): `'Impact', 'Avenir Next Condensed', 'Arial Black', 'ZCOOL QingKe HuangYou', 'Hiragino Sans GB', 'Heiti SC', 'STHeiti', sans-serif` — pair with high-impact slanted callout banners.
   - `scifi-hud` (Cyberpunk / Mecha / Space / Tactical): `'Orbitron', 'Rajdhani', 'JetBrains Mono', 'SF Mono', 'Menlo', 'PingFang SC', 'Hiragino Sans GB', monospace` — pair with monospace telemetry tags and corner reticles.
   - `modern-clean` (Minimalist Puzzle / Abstract Sim): `'Futura', 'Avenir Next', 'Plus Jakarta Sans', 'PingFang SC', 'Hiragino Sans GB', sans-serif`.
3. **Font Readiness Before Frame Capture**:
   - **Browser capture**: `await document.fonts.ready` before frame `0` so `@font-face` never pops mid-video.
   - **Offline `sharp` / `librsvg` SVG frame renderer**: Set `process.env.PANGOCAIRO_BACKEND = "fc"` and `process.env.FONTCONFIG_FILE` to a temporary `fonts.conf` XML (including `/opt/homebrew/etc/fonts/fonts.conf`, `/opt/homebrew/etc/fonts/conf.d/05-macos.conf`, `/etc/fonts/fonts.conf`, and `<dir>/abs/path/to/game/fonts</dir>`) **before** importing `sharp`, and verify the exact internal family name via `fc-scan --format "%{family}\n" Font.ttf`.

## 6. Zero Fake Gameplay & Sandboxed Headless WebGL2 Capture Recipe

Gameplay shots in a promo trailer (`[data-role^="gameplay"]`) MUST be filmed from the game's actual running engine—never mocked up with synthetic 2D SVG/CSS scene illustrations:

1. **Real Engine Frame Capture**: Drive the real game in headless Chromium with deterministic virtual time (`await page.clock.install({ time })`, warm up shaders/assets, pause virtual clock safely ahead of `Date.now()`, then loop `await page.clock.runFor(1000 / captureFps)` + `await page.screenshot(...)`).
2. **Offline / Sandboxed macOS Headless WebGL Workaround**:
   - When sandbox restrictions block localhost TCP ports (`listen EPERM`) or multi-process Chromium IPC (`MachPortRendezvousServer Permission denied`), build a static dev bundle with Vite (`define: { "import.meta.env.DEV": "true" }`), serve it in-memory via Playwright `context.route("**/*", ...)`, and launch `chromium-headless-shell` per clip with `args: ["--single-process", "--in-process-gpu", "--ignore-gpu-blocklist"]`.
3. **Automated Validator Enforcement**: `verify_trailer_timeline.mjs` fails any trailer HTML where a gameplay `.clip` lacks real raster/video media (`<video>`, `<img>`, `<canvas>`, or raster `background-image`) or embeds a synthetic multi-shape inline `<svg>` scene (`> 12` primitives).

