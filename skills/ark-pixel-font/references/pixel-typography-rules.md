# Ark Pixel Font Game Integration Reference

## 1. Variant Selection Matrix (v2026.11.10)

| Variant File | Grid Base | Width Mode | Primary Game Use Case |
| :--- | :--- | :--- | :--- |
| `ark-pixel-12px-proportional-zh_hans.otf.woff2` | `12px` | Proportional | Default choice for dialogue boxes, card descriptions, menus, tooltips, quest logs, and extruded game title logos |
| `ark-pixel-12px-monospaced-zh_hans.otf.woff2` | `12px` | Monospaced | Live HUD timers, coin counters, leaderboard columns, floating damage numbers, and strict tile-aligned grids |
| `ark-pixel-10px-proportional-zh_hans.otf.woff2` | `10px` | Proportional | Compact sub-labels, item rarity tags, and low-resolution (`320x180` or `480x270`) internal pixel viewports |
| `ark-pixel-10px-monospaced-zh_hans.otf.woff2` | `10px` | Monospaced | Micro ammo counters, coordinate readouts, and mini-map overlays |

Note: Upstream `TakWolf/ark-pixel-font` deprecated and removed the `16px` size after release `2026.09.01`. For larger headings on `1080p` canvases, render the `12px` face at exact integer multiples (`24px`, `36px`, `48px`, `60px`, `72px`, `96px`).

## 2. Canvas 2D and PixiJS Crisp Rendering Rules

### HTML5 Canvas 2D

1. Wait for `await document.fonts.load('24px "Ark Pixel 12px Proportional"')` before drawing your first frame so Canvas never caches a blurry system fallback.
2. Snap `x` and `y` coordinates with `Math.round(x)` and `Math.round(y)`. Fractional coordinates (`102.4, 58.7`) force subpixel resampling even on bitmap-aligned outlines.
3. Draw hard pixel outlines using 4-way or 8-way integer pixel offsets (`dx, dy` in `[-2, 0, 2]`) rather than `ctx.lineWidth` stroke joins, which introduce miter spikes on CJK strokes.

### PixiJS v7 / v8

- For static or infrequent UI labels, use `new Text({ text, style: { fontFamily: "Ark Pixel 12px Proportional", fontSize: 24 } })` with `roundPixels: true`.
- For high-frequency combat floating numbers (`60fps` crits, gold pickups, combo counters), pre-bake an ASCII + symbol `BitmapFont.install({ name: "ArkHud12", style: { fontFamily: "Ark Pixel 12px Monospaced", fontSize: 24 }, chars: [["0", "9"], "+-x%!CRIT"] })` at boot so spawns allocate zero Canvas textures per frame.

## 3. Missing-Glyph Fallback Strategy

Upstream Ark Pixel Font is actively expanding toward full GB2312/通用规范汉字表 coverage (`12px` has the highest coverage). When a game renders arbitrary user-entered chat or rare literary characters, append a matching CJK pixel fallback or monospace font in the stack (`"Ark Pixel 12px Proportional", "Fusion Pixel 12px Proportional zh_hans", monospace`) so unmapped glyphs stay visually coherent.
