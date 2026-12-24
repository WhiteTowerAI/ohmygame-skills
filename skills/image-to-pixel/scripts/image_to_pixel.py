#!/usr/bin/env python3
"""
Image & Video/GIF to Pixel Art CLI (`image_to_pixel.py`) — Pillow + NumPy only.
Inspired by `Tezumie/Image-to-Pixel` (MIT):
- 16 dithering algorithms:
  1. none
  2. bayer2 (2x2 Bayer ordered)
  3. bayer4 (4x4 Bayer ordered)
  4. bayer8 (8x8 Bayer ordered)
  5. clustered4 (4x4 printer halftone cluster)
  6. halftone (angled circular halftone matrix)
  7. ign (Interleaved Gradient Noise / pseudo-blue-noise)
  8. floyd-steinberg
  9. false-floyd-steinberg
  10. atkinson (classic Macintosh crisp high-contrast dither)
  11. sierra
  12. sierra-two-row
  13. sierra-lite
  14. stucki
  15. burkes
  16. jjn (Jarvis-Judice-Ninke)
- 24 built-in classic retro & Lospec game palettes + custom `.hex` / comma-hex input
- Supports still images, batch directories, AND animated GIFs / frame folders!
"""

from __future__ import annotations
import argparse
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageSequence

PALETTES: dict[str, list[str]] = {
    "pico-8": ["000000","1d2b53","7e2553","008751","ab5236","5f574f","c2c3c7","fff1e8","ff004d","ffa300","ffec27","00e436","29adff","83769c","ff77a8","ffccaa"],
    "gameboy": ["0f380f","306230","8bac0f","9bbc0f"],
    "gameboy-pocket": ["1f1f1f","4d533c","8b956d","c4cfa1"],
    "cga-4": ["000000","55ffff","ff55ff","ffffff"],
    "cga-warm": ["000000","55ff55","ff5555","ffff55"],
    "1bit-monitor-glow": ["222323","f0f6f0"],
    "1bit-amber": ["1a1105","ffb000"],
    "oil-6": ["fbf5ef","f2d3ab","c69fa5","8b6d9c","494d7e","272744"],
    "nyx8": ["08141e","0f2a3f","20394f","4e495f","816271","997577","c3a38a","f6d6bd"],
    "slso8": ["0d2b45","203c56","544e68","8d697a","d08159","ffaa5e","ffd4a3","ffecd6"],
    "arq4": ["ffffff","6772a9","3a3277","000000"],
    "blessing-5": ["74569b","96fbc7","f7ffae","ffb3cb","d8bfd8"],
    "sweetie-16": ["1a1c2c","5d275d","b13e53","ef7d57","ffcd75","a7f070","38b764","257179","29366f","3b5dc9","41a6f6","73eff7","f4f4f4","94b0c2","566c86","333c57"],
    "dawnbringer-16": ["140c1c","442434","30346d","4e4a4e","854c30","346524","d04648","757161","597dce","d27d2c","8595a1","6daa2c","d2aa99","6dc2ca","dad45e","deeed6"],
    "na16": ["8c8fae","584563","3e2137","9a6348","d79b7d","f5edba","c0c741","647d34","e4943a","9d303b","d26471","70377f","7ec4c1","34859d","17434b","1f0e1c"],
    "island-joy-16": ["ffffff","6df7c1","11adc1","606c81","393457","1e8875","5bb361","a1e55a","f7e476","f99252","cb4d68","6a3771","c92464","f48cb6","f7b69e","9b9c82"],
    "endesga-32": ["be4a2f","d77643","ead4aa","e4a672","b86f50","733e39","3e2731","a22633","e43b44","f77622","feae34","fee761","63c74d","3e8948","265c42","193c3e","124e89","0099db","2ce8f5","ffffff","c0cbdc","8b9bb4","5a6988","3a4466","262b44","181425","ff0044","68386c","b55088","f6757a","e8b796","c28569"],
    "dawnbringer-32": ["000000","222034","45283c","663931","8f563b","df7126","d9a066","eec39a","fbf236","99e550","6abe30","37946e","4b692f","524b24","323c39","3f3f74","306082","5b6ee1","639bff","5fcde4","cbdbfc","ffffff","9badb7","847e87","696a6a","595652","76428a","ac3232","d95763","d77bba","8f974a","8a6f30"],
    "vinik24": ["000000","6f6776","9a9a97","c5ccb8","8b5580","c38890","a593a5","666092","9a4f50","c28d75","7ca1c0","416aa3","8d6268","be955c","68aca9","387080","6e6962","93a167","6eaa78","557064","9d9f7f","7e9e99","5d6872","433455"],
    "pear36": ["5e315b","8c3f5d","ba6156","f2a65e","ffe478","cfff70","8fde5d","3ca370","3d6e70","323e4f","322947","473b78","4b5bab","4da6ff","66ffe3","ffffeb","c2c2d1","7e7e8f","606070","43434f","272736","1e0f1c","381d2a","612c38","8f4343","bf624c","e38b52","f5b86e","ebede9","b8c2b9","86948a","596960","36423d","1f2626","7a4841","ad7757"],
    "nes-classic": ["000000","fcfcfc","f8f8f8","bcbcbc","7c7c7c","a4e4fc","3cbcfc","0078f8","0000fc","b8b8f8","6888fc","0058f8","0000bc","d8b8f8","9878f8","6844fc","4428bc","f8b8f8","f878f8","d800cc","940084","f8a4c0","f85898","e40058","a80020","f0d0b0","f87858","f83800","a81000","fce0a8","fca044","e45c10","881400","f8d878","f8b800","ac7c00","503000","d8f878","b8f818","00b800","007800","b8f8b8","58d854","00a800","006800","b8f8d8","58f898","00a844","005800","00fcfc","00e8d8","008888","004058"],
    "cyberpunk-neon": ["090814","1a1438","351d5c","6b237a","b82983","ff3877","ff815e","ffd166","00f5d4","00bbf9","3a86ff","f8f9fa"],
    "autumn-12": ["1c1417","3b2322","633329","944a2f","c76b34","eb9c46","f7d179","8c9e5e","4e6b48","2a4038","596e79","c7cfcc"],
    "nordic-12": ["161925","23395b","406e8e","8ea8c3","cbf7ed","e8eef2","b8926a","7d5a44","4a3525","5c7457","8fa989","d4e09b"],
}

BAYER2 = np.array([[0, 2], [3, 1]], dtype=np.float32) / 4.0 - 0.5
BAYER4 = np.array([
    [0, 8, 2, 10],
    [12, 4, 14, 6],
    [3, 11, 1, 9],
    [15, 7, 13, 5],
], dtype=np.float32) / 16.0 - 0.5
BAYER8 = np.zeros((8, 8), dtype=np.float32)
for _y in range(8):
    for _x in range(8):
        _b4 = int((BAYER4[_y % 4, _x % 4] + 0.5) * 16)
        _b2 = int((BAYER2[_y // 4, _x // 4] + 0.5) * 4)
        BAYER8[_y, _x] = (_b4 * 4 + _b2) / 64.0 - 0.5

CLUSTERED4 = np.array([
    [12, 5, 6, 13],
    [4, 0, 1, 7],
    [11, 3, 2, 8],
    [15, 10, 9, 14],
], dtype=np.float32) / 16.0 - 0.5

HALFTONE6 = np.array([
    [34, 25, 17, 21, 30, 35],
    [28, 13,  5,  9, 22, 31],
    [19,  7,  0,  2, 14, 24],
    [18,  6,  1,  3, 15, 23],
    [27, 12,  4,  8, 16, 29],
    [33, 26, 20, 11, 20, 32],
], dtype=np.float32) / 36.0 - 0.5

DIFFUSION_KERNELS: dict[str, tuple[int, list[tuple[int, int, int]]]] = {
    "floyd-steinberg": (16, [(1, 0, 7), (-1, 1, 3), (0, 1, 5), (1, 1, 1)]),
    "false-floyd-steinberg": (8, [(1, 0, 3), (0, 1, 3), (1, 1, 2)]),
    "atkinson": (8, [(1, 0, 1), (2, 0, 1), (-1, 1, 1), (0, 1, 1), (1, 1, 1), (0, 2, 1)]),
    "sierra": (32, [(1, 0, 5), (2, 0, 3), (-2, 1, 2), (-1, 1, 4), (0, 1, 5), (1, 1, 4), (2, 1, 2), (-1, 2, 2), (0, 2, 3), (1, 2, 2)]),
    "sierra-two-row": (16, [(1, 0, 4), (2, 0, 3), (-2, 1, 1), (-1, 1, 2), (0, 1, 3), (1, 1, 2), (2, 1, 1)]),
    "sierra-lite": (4, [(1, 0, 2), (-1, 1, 1), (0, 1, 1)]),
    "stucki": (42, [(1, 0, 8), (2, 0, 4), (-2, 1, 2), (-1, 1, 4), (0, 1, 8), (1, 1, 4), (2, 1, 2), (-2, 2, 1), (-1, 2, 2), (0, 2, 4), (1, 2, 2), (2, 2, 1)]),
    "burkes": (32, [(1, 0, 8), (2, 0, 4), (-2, 1, 2), (-1, 1, 4), (0, 1, 8), (1, 1, 4), (2, 1, 2)]),
    "jjn": (48, [(1, 0, 7), (2, 0, 5), (-2, 1, 3), (-1, 1, 5), (0, 1, 7), (1, 1, 5), (2, 1, 3), (-2, 2, 1), (-1, 2, 3), (0, 2, 5), (1, 2, 3), (2, 2, 1)]),
}

ALL_DITHERS = [
    "none", "bayer2", "bayer4", "bayer8", "clustered4", "halftone", "ign",
    *DIFFUSION_KERNELS.keys(),
]


def load_palette(spec: str | None, fallback_img: Image.Image, auto_colors: int = 16) -> np.ndarray:
    if not spec or spec == "auto":
        q = fallback_img.convert("RGB").quantize(colors=auto_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
        raw = q.getpalette()[: auto_colors * 3]
        return np.array(raw, dtype=np.float32).reshape(-1, 3)
    low = spec.lower()
    if low in PALETTES:
        hexes = PALETTES[low]
    elif Path(spec).is_file():
        lines = Path(spec).read_text("utf-8").splitlines()
        hexes = [re.sub(r"[^0-9a-fA-F]", "", l)[:6] for l in lines if re.search(r"[0-9a-fA-F]{6}", l)]
    else:
        hexes = [h.strip().lstrip("#") for h in spec.split(",") if len(h.strip().lstrip("#")) == 6]
    if not hexes:
        raise ValueError(f"Unknown or empty palette: {spec}")
    return np.array([[int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)] for h in hexes], dtype=np.float32)


def nearest_palette_vec(rgb_arr: np.ndarray, pal: np.ndarray) -> np.ndarray:
    h, w, _ = rgb_arr.shape
    flat = rgb_arr.reshape(-1, 1, 3)
    d2 = np.sum((flat - pal[None, :, :]) ** 2, axis=2)
    idx = np.argmin(d2, axis=1)
    return pal[idx].reshape(h, w, 3).astype(np.uint8)


def convert_frame(img: Image.Image, width: int, dither: str, strength: float, pal: np.ndarray) -> Image.Image:
    rgba = img.convert("RGBA")
    height = max(1, int(round(width * rgba.height / rgba.width)))
    small = rgba.resize((width, height), Image.Resampling.BILINEAR)
    arr = np.asarray(small, dtype=np.float32).copy()
    alpha = arr[:, :, 3] >= 128
    rgb = arr[:, :, :3]
    amp = (strength / 100.0) * 64.0

    if dither == "none" or strength <= 0:
        out_rgb = nearest_palette_vec(rgb, pal)
    elif dither in ("bayer2", "bayer4", "bayer8", "clustered4", "halftone", "ign"):
        if dither == "ign":
            yy, xx = np.mgrid[0:height, 0:width]
            mat = np.mod(52.9829189 * np.mod(0.06711056 * xx + 0.00583715 * yy, 1.0), 1.0) - 0.5
        else:
            base = {"bayer2": BAYER2, "bayer4": BAYER4, "bayer8": BAYER8, "clustered4": CLUSTERED4, "halftone": HALFTONE6}[dither]
            mh, mw = base.shape
            mat = np.tile(base, ((height + mh - 1) // mh, (width + mw - 1) // mw))[:height, :width]
        perturbed = np.clip(rgb + mat[:, :, None] * amp, 0.0, 255.0)
        out_rgb = nearest_palette_vec(perturbed, pal)
    else:
        denom, taps = DIFFUSION_KERNELS[dither]
        scale_err = min(1.0, strength / 100.0)
        work = rgb.copy()
        out_rgb = np.zeros((height, width, 3), dtype=np.uint8)
        for y in range(height):
            for x in range(width):
                if not alpha[y, x]:
                    continue
                old = np.clip(work[y, x], 0.0, 255.0)
                idx = int(np.argmin(np.sum((pal - old) ** 2, axis=1)))
                chosen = pal[idx]
                out_rgb[y, x] = chosen.astype(np.uint8)
                err = (old - chosen) * scale_err / denom
                for dx, dy, wgt in taps:
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < width and 0 <= ny < height and alpha[ny, nx]:
                        work[ny, nx] += err * wgt

    out = np.zeros((height, width, 4), dtype=np.uint8)
    out[:, :, :3] = out_rgb
    out[:, :, 3] = np.where(alpha, 255, 0)
    out[~alpha, :3] = 0
    return Image.fromarray(out, mode="RGBA")


def main():
    ap = argparse.ArgumentParser(description="Image & GIF to Pixel Art Converter (16 Dithers + 24 Retro Palettes)")
    ap.add_argument("--in", dest="inp", default=None, help="Input image, animated GIF, or folder of PNG frames")
    ap.add_argument("--out", default=None, help="Output PNG/GIF file or directory")
    ap.add_argument("--native-out", default=None, help="Optional 1x pixel output path when --scale > 1")
    ap.add_argument("--width", type=int, default=128, help="Target logical pixel width")
    ap.add_argument("--dither", choices=ALL_DITHERS, default="bayer4")
    ap.add_argument("--strength", type=float, default=65.0, help="Dither strength 0..100")
    ap.add_argument("--palette", default="endesga-32", help="Built-in palette name, 'auto', .hex file, or comma hexes")
    ap.add_argument("--auto-colors", type=int, default=16, help="Color count when --palette auto")
    ap.add_argument("--scale", type=int, default=1, help="Integer Nearest-Neighbor upscale factor")
    ap.add_argument("--list", action="store_true", help="List all 16 dithering modes and 24 built-in palettes")
    args = ap.parse_args()

    if args.list:
        print(json.dumps({"dithers": ALL_DITHERS, "palettes": sorted(PALETTES.keys())}, indent=2))
        return
    if not args.inp or not args.out:
        ap.error("--in and --out are required unless --list is passed")

    inp = Path(args.inp)
    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)

    if inp.is_dir():
        files = sorted([p for p in inp.iterdir() if p.suffix.lower() in (".png", ".jpg", ".jpeg", ".webp")])
        first = Image.open(files[0])
        pal = load_palette(args.palette, first, args.auto_colors)
        frames = []
        for p in files:
            r = convert_frame(Image.open(p), args.width, args.dither, args.strength, pal)
            if args.scale > 1:
                r = r.resize((r.width * args.scale, r.height * args.scale), Image.Resampling.NEAREST)
            frames.append(r)
        if out.suffix.lower() == ".gif":
            frames[0].save(out, save_all=True, append_images=frames[1:], duration=83, loop=0, disposal=2)
        else:
            out.mkdir(parents=True, exist_ok=True)
            for p, f in zip(files, frames):
                f.save(out / f"{p.stem}.png", "PNG")
        print(json.dumps({"status": "ok", "frames": len(frames), "out": str(out)}))
        return

    im = Image.open(inp)
    pal = load_palette(args.palette, im, args.auto_colors)
    is_anim = getattr(im, "is_animated", False) and inp.suffix.lower() == ".gif"
    if is_anim:
        frames, durs = [], []
        for f in ImageSequence.Iterator(im):
            durs.append(f.info.get("duration", 100))
            r = convert_frame(f.convert("RGBA"), args.width, args.dither, args.strength, pal)
            if args.scale > 1:
                r = r.resize((r.width * args.scale, r.height * args.scale), Image.Resampling.NEAREST)
            frames.append(r)
        frames[0].save(out, save_all=True, append_images=frames[1:], duration=durs, loop=0, disposal=2)
        print(json.dumps({"status": "ok", "animated_frames": len(frames), "out": str(out)}))
    else:
        r = convert_frame(im, args.width, args.dither, args.strength, pal)
        native_sz = [r.width, r.height]
        if args.native_out:
            Path(args.native_out).parent.mkdir(parents=True, exist_ok=True)
            r.save(args.native_out, "PNG")
        if args.scale > 1:
            r = r.resize((r.width * args.scale, r.height * args.scale), Image.Resampling.NEAREST)
        r.save(out, "PNG")
        print(json.dumps({"status": "ok", "native_size": native_sz, "out_size": [r.width, r.height], "palette_colors": len(pal), "dither": args.dither, "out": str(out)}))


if __name__ == "__main__":
    main()
