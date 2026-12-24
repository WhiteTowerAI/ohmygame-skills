# Proper Pixel Art & Exact Grid Snapper

![Proper Pixel Art](cover.webp)

Restore noisy, anti-aliased or misaligned AI pseudo-pixel images and GIFs back to crisp `1x` true-resolution pixel assets, or generate exact `N×N` (`8`–`512`) pixel sprites using checkerboard reference canvases.

![Pixel walk cycle](preview/walk.gif)

## What it needs

Python 3.10+ with `Pillow` and `numpy`.

## Try it

> Clean up the AI-generated `assets/raw/monster.png` into a true `1x` pixel-art sprite with transparent background, zero anti-aliased fringe, and at most 20 palette colors.
