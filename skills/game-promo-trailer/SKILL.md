---
name: game-promo-trailer
description: "Produce high-retention 15-30s gameplay promo trailers in 16:9 store landscape and 9:16 vertical short-video formats: capture real peak gameplay via omg play, compose deterministic frame-locked HTML/CSS kinetic title cards and beat-synced audio, audit via scripts/verify_trailer_timeline.mjs, and mux H.264 MP4 with FFmpeg."
---

# Game Promo Trailer & Deterministic Video Studio

Pure AI-generated game trailers fail players because they show hallucinated CGI instead of actual gameplay, while raw uncut screen recordings lose 70%+ of viewers during slow title-screen intros. This Skill combines **authentic high-action gameplay capture** (`omg play`) with a **cleanroom deterministic HTML-to-MP4 timeline** (zero telemetry, zero external sign-in gates, zero desktop upsells) to produce crisp `16:9` storefront trailers and `9:16` short-video promos.

## Workflow

### Step 1: Capture Authentic Peak Gameplay Moments (`omg play`)

1. Read the game's controls, progression hooks, and `window.__OHMYGAME_PLAYTEST__` state before recording.
2. Script 3–5 purposeful `omg play` action sequences that jump straight into peak moments—skip main menus, tutorials, and empty walking corridors:
   - **Shot 1 (Cold-Open Hook)**: Highest-impact combat parry, explosion chain, or puzzle cascade (`0.0s–2.4s`).
   - **Shot 2 (Core Mechanic)**: Input-to-reaction loop with clean camera framing.
   - **Shot 3–4 (Escalation & Build Depth)**: Upgraded weapons, dense wave defense, second biome, or combo synergy.
   - **Shot 5 (Climax)**: Boss ultimate or high-stakes turning point cut right before resolution.
3. Optional world-establishing shot: ONLY when a narrative/fantasy game benefits from a `2s` atmospheric intro or transition, call `omg gen video` once (`omg models video` first) and pair it immediately with real gameplay so viewers trust what they see.

### Step 2: Build a Deterministic HTML Trailer Timeline

Consult [`references/trailer-pacing-and-safezones.md`](references/trailer-pacing-and-safezones.md) for the **15–18s Vertical Hook** vs. **30s Storefront Trailer** blueprints and exact platform UI obstruction zones, then scaffold the composition:

```bash
node <SKILL_DIR>/scripts/verify_trailer_timeline.mjs --scaffold trailer-16x9 --aspect 16:9 --duration 18 --title "<GAME TITLE>"
node <SKILL_DIR>/scripts/verify_trailer_timeline.mjs --scaffold trailer-9x16 --aspect 9:16 --duration 18 --title "<GAME TITLE>"
```

Enforce the **Deterministic Frame Contract**:
1. **Cold-Open Rule (`0.0s`)**: First clip MUST start at `data-start="0"` with real gameplay action—never a fade-from-black or studio logo card.
2. **Pure Function of `timeSec`**: Drive every `.clip` opacity, punch-in camera zoom (`scale`), kinetic callout card entrance, and seeded micro-shake strictly inside `window.__seekTrailer(timeSec)`.
3. **Zero Non-Determinism**: Never use `Date.now()`, `performance.now()`, unseeded `Math.random()`, or `setInterval`—every frame `k` (`timeSec = k / fps`) must render bit-identically regardless of capture speed.
4. **Platform UI Safe Zones** (preview with `?guides=1`):
   - `16:9` (`1920×1080`): Keep kinetic captions above `y = 940` (Steam/TapTap/Bilibili scrub bar covers bottom `96px`).
   - `9:16` (`1080×1920`): Keep all captions and key action inside `x: 84..900, y: 220..1440` (Douyin/Xiaohongshu/Shorts cover the right `156px` action column and bottom `420px` caption area).

### Step 3: Beat-Synced Audio & SFX (`omg gen audio`)

1. Generate or mix an energetic BGM track plus crisp transition/impact hits (`omg gen audio` or project SFX assets).
2. Align shot `data-start` cut points to musical downbeats/transients, insert a `100–150ms` micro-pause right before the Title Endslate impact, and duck BGM by `-12 dB` whenever voiceover is present.

### Step 4: Lint Timeline, Step-Capture Frames & Encode MP4 via FFmpeg

1. Run the deterministic timeline & pacing gate before rendering frames:
   ```bash
   node <SKILL_DIR>/scripts/verify_trailer_timeline.mjs --file trailer-16x9/index.html
   ```
2. Step `window.__seekTrailer(frame / 30)` frame-by-frame in headless Chromium/WebKit (`0 <= frame < duration * 30`) into `frames/frame_%05d.png` (or record synchronized video clips), then mux with the normalized `-14 LUFS` FFmpeg H.264 `yuv420p` command printed by `verify_trailer_timeline.mjs`.
3. Inspect 4–5 decoded frames across the exported `.mp4` (hook at `0.5s`, mid-cut kinetic card, climax, and endslate) with `ffprobe` / frame extraction before handing off or sharing via `xiaohongshu`, `douyin-minigame`, `bilibili-minigame`, or `taptap-maker`.
