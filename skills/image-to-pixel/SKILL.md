---
name: image-to-pixel
description: "Convert photographs, 3D renders, paintings, animated GIFs, or video frame sequences into authentic dithered retro pixel art using 16 dithering algorithms (Bayer 2x2/4x4/8x8, Atkinson, Floyd-Steinberg, Sierra, Stucki, Burkes, JJN, halftone, IGN) and 24 built-in or Lospec palettes via scripts/image_to_pixel.py."
license: MIT
metadata:
  version: "1.0.0"
  ohmygame-categories: pixel-art art-style assets
  ohmygame-title: "Image & Video to Pixel Art"
  ohmygame-title-zh-CN: "图片与视频抖动转像素风"
  ohmygame-description: "Turn images, 3D renders, GIFs, or video frame folders into retro pixel art with 16 dithering algorithms and 24 classic/Lospec palettes."
  ohmygame-description-zh-CN: "内置 16 种经典有序/误差扩散抖动算法与 24 套复古/Lospec 调色板，一键将图片、3D 渲染图、GIF 或视频帧序列转为纯正像素风。"
---

# Image & Video to Dithered Pixel Art (`image-to-pixel`)

Turn high-resolution illustrations, 3D renders, photographs, animated GIFs, or extracted video frame sequences (`ffmpeg`) into authentic console-era or indie pixel art with controlled dithering and locked palettes.

## Bundled Files

- [`scripts/image_to_pixel.py`](scripts/image_to_pixel.py) — Zero-extra-dependency `Zero-dependency Python 3 stdlib (optional Pillow fast-path)` CLI implementing **16 dithering algorithms** and **24 built-in retro palettes** (plus custom `.hex` files, comma-separated hexes, or `--palette auto`).
- [`vendor_image_to_pixel.js`](vendor_image_to_pixel.js) & `vendor/lib/` — Upstream `Tezumie/Image-to-Pixel` JavaScript browser runtime for live in-game canvas pixelation filters.

## Dithering & Palette Selection Guide

| Aesthetic Goal | Recommended `--dither` | Recommended `--palette` | `--strength` |
| :--- | :--- | :--- | :--- |
| **Crisp 16-bit SNES / Indie Game Backdrop** | `bayer4` or `bayer8` | `endesga-32`, `dawnbringer-32`, `pear36` | `45`–`65` |
| **1-Bit Macintosh / Obra Dinn High-Contrast** | `atkinson` | `1bit-monitor-glow` or `1bit-amber` | `80`–`100` |
| **Classic Handheld / 4-Color Retro** | `bayer4` | `gameboy`, `gameboy-pocket`, `arq4`, `cga-4` | `55`–`75` |
| **8-Bit Fantasy Console** | `bayer2` or `sierra-lite` | `pico-8`, `sweetie-16`, `dawnbringer-16`, `na16` | `40`–`60` |
| **Rich Portrait / Cutscene Illustration** | `floyd-steinberg` or `sierra` | `vinik24`, `nyx8`, `slso8`, `oil-6`, or `auto` | `60`–`85` |
| **Clean Flat-Cluster Sprite / Icon** | `none` | `sweetie-16`, `island-joy-16`, or `auto` | `0` |

Run `python3 "<SKILL_DIR>/scripts/image_to_pixel.py" --list` to print all 16 dither modes and 24 built-in palette IDs.

## Workflow Examples

```bash
# 1. Convert a 16:9 cutscene painting or 3D render into a 320px-wide Bayer-dithered backdrop (saving both 1x and 4x):
python3 "<SKILL_DIR>/scripts/image_to_pixel.py"   --in assets/raw/castle_render.png   --native-out public/assets/bg/castle_320.png   --out assets/previews/castle_1280.png   --width 320 --dither bayer4 --strength 55 --palette endesga-32 --scale 4

# 2. Convert an animated GIF (or folder of video frames extracted via ffmpeg) into a locked-palette pixel GIF:
#    (Tip: for MP4 -> pixel GIF, extract frames at 12 fps with `ffmpeg -i clip.mp4 -vf fps=12 /tmp/frames/f_%04d.png` first)
python3 "<SKILL_DIR>/scripts/image_to_pixel.py"   --in /tmp/frames   --out public/assets/cutscenes/intro_pixel.gif   --width 240 --dither bayer4 --strength 50 --palette sweetie-16 --scale 3
```

## Temporal Stability Rule for Video & Animated GIFs

- **Always prefer ordered matrix dithers (`bayer4`, `bayer8`, `bayer2`, `ign`) over error-diffusion (`floyd-steinberg`, `jjn`) on video/GIF animations**: Error-diffusion propagates single-pixel changes across entire scanlines, causing background pixels to "boil" from frame to frame, whereas ordered Bayer matrices lock thresholds in screen coordinates for rock-solid temporal stability.
