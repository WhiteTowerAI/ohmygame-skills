---
name: google-fonts
description: "Google Fonts game & UI typography system generator (sliday/google-fonts-skill, MIT): search 1,923 enriched fonts and 73 pairings by genre/mood, pair Latin display/body fonts with CJK companions, and generate modular type-scale CSS variables, Tailwind configs, and preconnected css2 embed links."
metadata:
  ohmygame-title: "Google Fonts"
  ohmygame-title-zh-CN: "Google 字体搭配"
  ohmygame-description: "Search 1,923 Google Fonts and 73 pairings by genre/mood, match Latin with CJK fonts, and generate type scales."
  ohmygame-description-zh-CN: "按游戏题材与氛围检索 1,923 款字体与 73 套搭配，协调中英文字体并生成字阶 CSS 变量。"
---

# Google Fonts Game & UI Typography System

Generate cohesive, world-grounded web typography systems for non-pixel HTML5, Canvas 2D, and Three.js games (storybooks, card games, visual novels, tactical UIs, and game landing pages) across **1,923 enriched Google Fonts** and **73 proven pairings** (`sliday/google-fonts-skill`, MIT License; see [`LICENSE`](LICENSE)).

> For crisp integer-grid pixel-art games (`10px` / `12px` CJK + Latin), use `ark-pixel-font` instead of anti-aliased vector web fonts.

## Bundled Data, References & Zero-Dependency CLI

All catalogs, pairing guides, and zero-dependency Python 3 CLI scripts live inside this Skill's directory (`<SKILL_DIR>`):

- [`data/fonts.csv`](data/fonts.csv) — 1,923 Google Fonts enriched with `Family`, `Category`, `Stroke`, `Personality`, `Expressive`, `Contrast`, `Width`, `Styles`, `Weight_Range`, `Variable`, `Body_Suitable`, `Quality_Tier` (`A`/`B`/`C`), `Mood`, `Best_For`, and `Subsets`.
- [`data/pairings.csv`](data/pairings.csv) — 73 curated heading + body font pairings with contrast type and recommended modular scale.
- [`data/scales.csv`](data/scales.csv) — 8 modular type scales (`minor-second` `1.067` through `golden-ratio` `1.618`) with line-heights, tracking, and margins.
- [`references/typographic-rhythm.md`](references/typographic-rhythm.md) — Scale math, optical line-height tiers, and UI rhythm rules.
- [`references/pairing-principles.md`](references/pairing-principles.md) — Era/structure contrast theory, decision trees, and superfamilies.
- [`showcase/showcase.json`](showcase/showcase.json) — 100 ready-made typography systems indexed by genre and mood.

## Commands

Run the bundled zero-dependency Python 3 scripts from `<SKILL_DIR>/scripts`:

### 1. Search Single Fonts or Proven Pairings

```bash
# Contrast mode (recommended for games: expressive display heading + high-legibility body)
python3 "<SKILL_DIR>/scripts/search.py" "storybook editorial warm crafted" --mode pair
python3 "<SKILL_DIR>/scripts/search.py" "dark fantasy medieval serif" --mode pair
python3 "<SKILL_DIR>/scripts/search.py" "arcade sci-fi tactical hud" --mode pair

# Strict single-font mode (dense strategy HUDs, minimal puzzle UIs)
python3 "<SKILL_DIR>/scripts/search.py" "clean geometric hud" --mode single --tier A

# Inspect exact weights, variable axes, and language subsets for a specific family
python3 "<SKILL_DIR>/scripts/search.py" "Cormorant Garamond" --mode lookup
```

### 2. Generate Modular Type Scale CSS, Tailwind Config & Embed Links

```bash
# Font pair + modular scale
python3 "<SKILL_DIR>/scripts/generate-css.py" \
  --heading "Cormorant Garamond" \
  --body "Libre Baskerville" \
  --scale major-third \
  --base 16 \
  --format all

# Single font + custom weights
python3 "<SKILL_DIR>/scripts/generate-css.py" \
  --font "Space Grotesk" \
  --heading-weights "500;700" \
  --body-weights "400;500;700" \
  --scale minor-third \
  --format css
```

## Game Typography Workflow

1. **Match the game's world material**: Audit existing palettes, shaders, and languages (`zh-CN`, `en`, `ja`) before searching. Never slap default `Inter` / `Roboto` / `system-ui` onto fantasy, papercraft, wuxia, or retro worlds.
2. **Pair Latin + CJK intentionally**:
   - Most Latin Google Fonts lack CJK glyphs. For bilingual (`zh-CN` + `en`) games, explicitly pair your Latin display/body faces with a distinct CJK Google Font (`ZCOOL XiaoWei`, `Ma Shan Zheng`, `ZCOOL KuaiLe`, `Noto Serif SC`, `Noto Sans SC`) so Chinese titles and HUD tabs don't silently fall back to plain system sans-serif or indistinguishable default Songti.
   - Verify `Subsets` contains `chinese-simplified` before applying a CJK Google Font to Mainland Simplified Chinese games; `chinese-traditional`-only subsets omit Mainland-only simplified codepoints and cause ransom-note fallback.
3. **Cap at 3 font roles**: `--font-heading` (titles, chapter banners, HUD tabs, buttons), `--font-body` (dialogue, lore, tooltips — must have `Body_Suitable == "Yes"`), and optional `--font-mono` (room codes, `tabular-nums` timers, damage counters).
4. **Pre-warm fonts before Canvas 2D / WebGL texture baking**:
   - DOM text updates automatically when `display=swap` finishes, but Three.js `CanvasTexture` and Canvas 2D prints freeze whatever fallback font was active at draw time. Always await a bounded `document.fonts.load(...)` (`Promise.race` with a `~900ms` timeout for offline safety) before baking text into WebGL textures.

## Gotchas & Quality Rules

- **Single-weight static fonts in Google Fonts `css2`**: Single-weight non-variable fonts (such as `ZCOOL XiaoWei` or `Ma Shan Zheng`, `Styles == "400"`, `Variable == "No"`) must be requested without a `:wght@400` axis (`family=ZCOOL+XiaoWei&display=swap`); appending `:wght@400` causes Google Fonts `css2` to reject the request with HTTP 400.
- **Prevent CJK faux-bold & faux-italic distortion**: Single-weight CJK display faces (`400` only) get smeared by browser synthetic bold (`font-weight: 700`), and CJK scripts lack true italics. Scope `html[lang^="zh"]` rules to keep single-weight CJK display headings at `font-weight: 400` and `font-style: normal` while preserving `600`/`700` and `italic` for English (`html[lang^="en"]`).
- **Preconnect & variable axes**: Always include `<link rel="preconnect" href="https://fonts.googleapis.com">` and `<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>` with `display=swap`.
