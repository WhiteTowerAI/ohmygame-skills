# Multi-Platform Game Cover & Store Capsule Specifications

Reference dimensions, aspect ratios, safe-zone margins, and composition archetypes for game covers across OhMyGame, PC/indie storefronts, mobile mini-games, and social discovery feeds.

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
- Instead, generate **strictly text-free Key Art** (`background.webp` + optional transparent foreground character `hero-cutout.png`), mount them in an exact-pixel HTML/CSS capsule artboard (`scripts/verify_capsule_specs.mjs --scaffold`), render crisp vector/web-font typography with layered `text-shadow` / SVG stroke / metallic CSS gradients, capture each artboard element at `1:1` device pixel ratio, and verify dimensions with `verify_capsule_specs.mjs`.
