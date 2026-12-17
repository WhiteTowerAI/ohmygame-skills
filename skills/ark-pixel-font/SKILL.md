---
name: ark-pixel-font
description: "Bundle offline TakWolf Ark Pixel Font (10px & 12px proportional and monospaced Pan-CJK + Latin WOFF2, SIL OFL-1.1 / MIT) into pixel-art HTML5, Canvas 2D, PixiJS, Phaser, and WebGL2 games with crisp integer-multiple sizing, extruded arcade title classes, and automated CSS/HTML subpixel auditing."
metadata:
  ohmygame-title: "Ark Pixel Font"
  ohmygame-title-zh-CN: "方舟像素字体"
  ohmygame-description: "Bundle offline 10px & 12px Pan-CJK and Latin pixel fonts with crisp integer sizing and arcade title styles."
  ohmygame-description-zh-CN: "为像素风网页游戏内置离线 10px/12px 全中英文像素字体，支持整数倍锐利缩放与街机立体标题。"
---

# Ark Pixel Font (`10px` & `12px` CJK + Latin Pixel Typography)

Integrate **Ark Pixel Font** (`TakWolf/ark-pixel-font` v2026.11.10, SIL Open Font License 1.1 for fonts in [`LICENSE-OFL`](LICENSE-OFL), MIT License for scripts in [`LICENSE-MIT`](LICENSE-MIT)) into HTML5, Canvas 2D, PixiJS, Phaser, and `pixelcore` WebGL2 games with zero external CDN dependency and razor-sharp integer pixel alignment across Simplified Chinese (`zh_hans`) and Latin scripts.

## When to Use

- Building or polishing any pixel-art, 8-bit, 16-bit, arcade, or retro roguelite game—especially games with Chinese or bilingual CJK + English UI.
- Replacing blurry anti-aliased system fonts (`PingFang SC`, `Microsoft YaHei`, `Arial`, `system-ui`) in pixel HUDs, dialogue boxes, deckbuilder cards, and title screens.
- Creating extruded arcade pixel title wordmarks (`.px-title-extruded`) or non-jittering `tabular-nums` scoreboards, timers, and floating damage numbers.
- Auditing an existing pixel game for non-integer font sizes (`14px`, `16px`, `18px`) and browser synthetic bold smearing.

## Bundled Offline Fonts, CSS & CLI

All prebuilt WOFF2 fonts, starter CSS, reference docs, and the zero-dependency Node.js installer/auditor live inside `<SKILL_DIR>`:

- `assets/fonts/` — 8 prebuilt official WOFF2 files (`ark-pixel-{10px,12px}-{proportional,monospaced}-{zh_hans,latin}.otf.woff2`) plus `ark-pixel-12px-supplement.ttf` (`1200` UPM / `11×11` pixel-grid supplement covering common unmapped gameplay Hanzi).
- [`assets/ark-pixel.css`](assets/ark-pixel.css) — Ready-to-import `@font-face` declarations, `--font-pixel-ui` / `--font-pixel-hud` / `--font-pixel-micro` variables, `.px-text-ui`, `.px-text-hud`, and `.px-title-extruded` 8-way hard pixel outline + extrusion utility classes.
- [`scripts/install_ark_pixel.mjs`](scripts/install_ark_pixel.mjs) — Zero-dependency Node.js CLI that copies selected offline font variants + `ark-pixel.css` + `LICENSE-OFL.txt` into a target game project and audits CSS/HTML for subpixel sizing bugs.
- [`references/pixel-typography-rules.md`](references/pixel-typography-rules.md) — Canvas 2D `document.fonts.load` synchronization, integer coordinate rounding (`Math.round`), and PixiJS `BitmapFont` pooling guide.

## Workflow

1. **Install offline WOFF2 fonts and starter CSS into the game project**:

   ```bash
   node "<SKILL_DIR>/scripts/install_ark_pixel.mjs" \
     --target <game-dir> \
     --dest assets/fonts \
     --variants 12px-proportional,12px-monospaced
   ```

2. **Split proportional vs. monospaced pixel faces by UI role**:
   - **`Ark Pixel 12px Proportional`** (`--font-pixel-ui`): Default for game titles, dialogue boxes, skill cards, buttons, and menus—proportional Latin kerning paired with full-width CJK glyphs reads naturally without wide ASCII gaps.
   - **`Ark Pixel 12px Monospaced`** (`--font-pixel-hud`) + `font-variant-numeric: tabular-nums`: Live timers, combo meters, coin/ammo counters, HP bars, and floating combat numbers so digits never jitter horizontally.
   - **`Ark Pixel 10px Monospaced`** (`--font-pixel-micro`): Dense micro-badges or native low-resolution pixel buffers (`320×180`, `480×270`).

3. **Enforce strict integer-multiple pixel sizes**:
   - Size `12px` faces **strictly** at integer multiples of `12px`: `12px`, `24px`, `36px`, `48px`, `60px`, `72px`, `96px` (with `line-height` snapped to `12px` multiples such as `18px`, `24px`, `36px`, `60px`).
   - Size `10px` faces **strictly** at integer multiples of `10px`: `10px`, `20px`, `30px`, `40px`, `50px`.
   - Disable browser faux-bold and greyscale anti-aliasing on every pixel text rule:
     ```css
     font-weight: 400;
     font-synthesis: none;
     -webkit-font-smoothing: none;
     ```

4. **Style arcade titles & Canvas/WebGL text cleanly**:
   - Build title hierarchy via hard integer-offset 8-direction `text-shadow` outlines and vertical extrusion (`.px-title-extruded` in [`assets/ark-pixel.css`](assets/ark-pixel.css)) rather than `font-weight: bold` or soft Gaussian shadows.
   - Before drawing onto Canvas 2D or uploading WebGL text textures, await `document.fonts.load('24px "Ark Pixel 12px Proportional"')` and wrap `fillText` coordinates in `Math.round(x)`, `Math.round(y)`.

5. **Run the deterministic pixel typography audit**:

   ```bash
   node "<SKILL_DIR>/scripts/install_ark_pixel.mjs" --audit <game-dir>
   ```

   Resolve every non-multiple `font-size` or missing `font-synthesis: none` finding before finishing.

## Gotchas

- **Never use non-multiple sizes (`14px`, `16px`, `18px`, `28px`) on a `12px` pixel face**: Non-integer scaling creates uneven `1px`/`2px` stroke staircases that ruin pixel fidelity. Upstream retired the standalone `16px` face—use `24px` (`2×` of `12px`) or `20px` (`2×` of `10px`) instead.
- **Never apply `font-weight: 700` / `bold`**: Ark Pixel has a single `1px`-stem weight (`400`); browser synthetic bold fills enclosed CJK counters into solid blobs.
