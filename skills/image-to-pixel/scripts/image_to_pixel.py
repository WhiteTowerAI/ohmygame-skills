#!/usr/bin/env python3
"""
Image & Video/GIF to Pixel Art CLI (`image_to_pixel.py`) — Zero external Python dependencies!
Runs on any standard Python 3.9+ out of the box (auto-accelerates with Pillow if installed).
Inspired by `Tezumie/Image-to-Pixel` (MIT):
- 16 dithering algorithms (none, bayer2, bayer4, bayer8, clustered4, halftone, ign,
  floyd-steinberg, false-floyd-steinberg, atkinson, sierra, sierra-two-row, sierra-lite,
  stucki, burkes, jjn)
- 24 built-in classic retro & Lospec game palettes + `auto` median-cut + `.hex` / comma-hex
- Supports still images (PNG/WebP/JPEG), batch directories, AND animated GIFs / frame folders!
"""
from __future__ import annotations
import argparse
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import _pxcore as px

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

_B2_RAW = [[0, 2], [3, 1]]
_B4_RAW = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
BAYER2 = [[v / 4.0 - 0.5 for v in row] for row in _B2_RAW]
BAYER4 = [[v / 16.0 - 0.5 for v in row] for row in _B4_RAW]
BAYER8 = [[(_B4_RAW[y % 4][x % 4] * 4 + _B2_RAW[y // 4][x // 4]) / 64.0 - 0.5 for x in range(8)] for y in range(8)]
CLUSTERED4 = [[v / 16.0 - 0.5 for v in row] for row in [[12, 5, 6, 13], [4, 0, 1, 7], [11, 3, 2, 8], [15, 10, 9, 14]]]
HALFTONE6 = [[v / 36.0 - 0.5 for v in row] for row in [
    [34, 25, 17, 21, 30, 35],
    [28, 13,  5,  9, 22, 31],
    [19,  7,  0,  2, 14, 24],
    [18,  6,  1,  3, 15, 23],
    [27, 12,  4,  8, 16, 29],
    [33, 26, 20, 11, 20, 32],
]]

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

ALL_DITHERS = ["none", "bayer2", "bayer4", "bayer8", "clustered4", "halftone", "ign", *DIFFUSION_KERNELS.keys()]


def load_palette(spec: str | None, w: int, h: int, rgba: bytes | bytearray, auto_colors: int = 16) -> list[tuple[int, int, int]]:
    if not spec or spec == "auto":
        opaque = [(rgba[i], rgba[i + 1], rgba[i + 2]) for i in range(0, w * h * 4, 4) if rgba[i + 3] >= 128]
        return px.median_cut_rgb(opaque, auto_colors)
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
    return [(int(hx[0:2], 16), int(hx[2:4], 16), int(hx[4:6], 16)) for hx in hexes]


def convert_frame(
    sw: int, sh: int, rgba: bytes | bytearray,
    width: int, dither: str, strength: float,
    pal: list[tuple[int, int, int]],
) -> tuple[int, int, bytearray]:
    height = max(1, int(round(width * sh / max(1, sw))))
    small = px.resize_bilinear(sw, sh, rgba, width, height)
    out = bytearray(width * height * 4)
    amp = (strength / 100.0) * 64.0
    cache: dict[int, tuple[int, int, int]] = {}

    def nearest_rgb(r: int, g: int, b: int) -> tuple[int, int, int]:
        key = (r << 16) | (g << 8) | b
        hit = cache.get(key)
        if hit is not None:
            return hit
        best = pal[0]
        best_d = 1 << 30
        for pr, pg, pb in pal:
            d = (r - pr) ** 2 + (g - pg) ** 2 + (b - pb) ** 2
            if d < best_d:
                best_d = d
                best = (pr, pg, pb)
                if d == 0:
                    break
        cache[key] = best
        return best

    if dither == "none" or strength <= 0:
        for i in range(0, width * height * 4, 4):
            if small[i + 3] < 128:
                continue
            cr, cg, cb = nearest_rgb(small[i], small[i + 1], small[i + 2])
            out[i], out[i + 1], out[i + 2], out[i + 3] = cr, cg, cb, 255
    elif dither in ("bayer2", "bayer4", "bayer8", "clustered4", "halftone", "ign"):
        matrices = {"bayer2": BAYER2, "bayer4": BAYER4, "bayer8": BAYER8, "clustered4": CLUSTERED4, "halftone": HALFTONE6}
        mat = matrices.get(dither)
        mh = len(mat) if mat else 0
        mw = len(mat[0]) if mat else 0
        for y in range(height):
            ro = y * width * 4
            for x in range(width):
                o = ro + x * 4
                if small[o + 3] < 128:
                    continue
                if dither == "ign":
                    frac = (0.06711056 * x + 0.00583715 * y) % 1.0
                    m = ((52.9829189 * frac) % 1.0) - 0.5
                else:
                    m = mat[y % mh][x % mw]  # type: ignore[index]
                delta = m * amp
                r = max(0, min(255, int(small[o] + delta + 0.5)))
                g = max(0, min(255, int(small[o + 1] + delta + 0.5)))
                b = max(0, min(255, int(small[o + 2] + delta + 0.5)))
                cr, cg, cb = nearest_rgb(r, g, b)
                out[o], out[o + 1], out[o + 2], out[o + 3] = cr, cg, cb, 255
    else:
        denom, taps = DIFFUSION_KERNELS[dither]
        scale_err = min(1.0, strength / 100.0) / denom
        n_px = width * height
        wr = [float(small[i * 4]) for i in range(n_px)]
        wg = [float(small[i * 4 + 1]) for i in range(n_px)]
        wb = [float(small[i * 4 + 2]) for i in range(n_px)]
        alpha = [small[i * 4 + 3] >= 128 for i in range(n_px)]
        for y in range(height):
            row_i = y * width
            for x in range(width):
                idx = row_i + x
                if not alpha[idx]:
                    continue
                or_v = max(0, min(255, int(wr[idx] + 0.5)))
                og_v = max(0, min(255, int(wg[idx] + 0.5)))
                ob_v = max(0, min(255, int(wb[idx] + 0.5)))
                cr, cg, cb = nearest_rgb(or_v, og_v, ob_v)
                o = idx * 4
                out[o], out[o + 1], out[o + 2], out[o + 3] = cr, cg, cb, 255
                er = (or_v - cr) * scale_err
                eg = (og_v - cg) * scale_err
                eb = (ob_v - cb) * scale_err
                for dx, dy, wgt in taps:
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < width and 0 <= ny < height:
                        nidx = ny * width + nx
                        if alpha[nidx]:
                            wr[nidx] += er * wgt
                            wg[nidx] += eg * wgt
                            wb[nidx] += eb * wgt
    return width, height, out


def main():
    ap = argparse.ArgumentParser(description="Image & GIF to Pixel Art Converter (16 Dithers + 24 Retro Palettes, Zero-Dependency Python 3)")
    ap.add_argument("pos_inp", nargs="?", default=None, help="Input image, animated GIF, or folder of PNG frames")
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

    inp_val = args.inp or args.pos_inp
    if not inp_val or not args.out:
        ap.error("Provide input (positional or --in) and --out (or pass --list)")

    inp = Path(inp_val)
    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)

    if inp.is_dir():
        files = sorted([p for p in inp.iterdir() if p.suffix.lower() in (".png", ".jpg", ".jpeg", ".webp")])
        w0, h0, b0 = px.load_rgba(files[0])
        pal = load_palette(args.palette, w0, h0, b0, args.auto_colors)
        frames = []
        for p in files:
            fw, fh, fb = px.load_rgba(p)
            rw, rh, rb = convert_frame(fw, fh, fb, args.width, args.dither, args.strength, pal)
            if args.scale > 1:
                rb = px.resize_nearest(rw, rh, rb, rw * args.scale, rh * args.scale)
                rw, rh = rw * args.scale, rh * args.scale
            frames.append((rw, rh, rb))
        if out.suffix.lower() == ".gif":
            px.write_gif_rgba(out, frames, 83)
        else:
            out.mkdir(parents=True, exist_ok=True)
            for p, (rw, rh, rb) in zip(files, frames):
                px.write_png_rgba(out / f"{p.stem}.png", rw, rh, rb)
        print(json.dumps({"status": "ok", "frames": len(frames), "out": str(out)}))
        return

    src_frames, durs = px.load_frames_rgba(inp)
    w0, h0, b0 = src_frames[0]
    pal = load_palette(args.palette, w0, h0, b0, args.auto_colors)
    if len(src_frames) > 1 and out.suffix.lower() == ".gif":
        out_frames = []
        for fw, fh, fb in src_frames:
            rw, rh, rb = convert_frame(fw, fh, fb, args.width, args.dither, args.strength, pal)
            if args.scale > 1:
                rb = px.resize_nearest(rw, rh, rb, rw * args.scale, rh * args.scale)
                rw, rh = rw * args.scale, rh * args.scale
            out_frames.append((rw, rh, rb))
        px.write_gif_rgba(out, out_frames, durs)
        print(json.dumps({"status": "ok", "animated_frames": len(out_frames), "out": str(out)}))
    else:
        rw, rh, rb = convert_frame(w0, h0, b0, args.width, args.dither, args.strength, pal)
        native_sz = [rw, rh]
        if args.native_out:
            px.write_png_rgba(args.native_out, rw, rh, rb)
        if args.scale > 1:
            rb = px.resize_nearest(rw, rh, rb, rw * args.scale, rh * args.scale)
            rw, rh = rw * args.scale, rh * args.scale
        px.write_png_rgba(out, rw, rh, rb)
        print(json.dumps({"status": "ok", "native_size": native_sz, "out_size": [rw, rh], "palette_colors": len(pal), "dither": args.dither, "out": str(out)}))


if __name__ == "__main__":
    main()
