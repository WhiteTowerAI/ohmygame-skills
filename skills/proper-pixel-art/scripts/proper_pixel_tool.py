#!/usr/bin/env python3
"""
Unified True-Pixel Grid Tool (`proper_pixel_tool.py`) — Pillow + NumPy only.
Combines:
1. `prep-canvas`: Exact N×N (8..512) checkerboard reference canvas generator (inspired by pixelbanana, MIT)
   so `omg gen image --ref` draws onto a locked pixel lattice.
2. `read-canvas`: Exact cell-by-cell readback from a redrawn checkerboard image into a 1x N×N RGBA PNG.
3. `restore`: Auto-detects latent pixel grid step & phase on noisy/anti-aliased AI pseudo-pixel images or GIFs
   (inspired by Proper Pixel Art & Pixel Detector, MIT), snaps cells via center-weighted medoid voting,
   strips background halos, quantizes palette, and writes crisp 1x + integer-scaled PNG/GIF outputs.
4. `audit`: Verifies true pixel lattice alignment and exact unique color count.
"""

from __future__ import annotations
import argparse
import json
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageSequence

CELL_A = (216, 220, 230)
CELL_B = (186, 192, 206)
BORDER_RGB = (42, 48, 64)


def make_checkerboard(n_w: int, n_h: int, cell_px: int = 8, margin_cells: int = 2) -> tuple[Image.Image, dict]:
    total_w = (n_w + margin_cells * 2) * cell_px
    total_h = (n_h + margin_cells * 2) * cell_px
    arr = np.zeros((total_h, total_w, 3), dtype=np.uint8)
    arr[:, :] = BORDER_RGB
    for cy in range(n_h):
        y0 = (cy + margin_cells) * cell_px
        y1 = y0 + cell_px
        for cx in range(n_w):
            x0 = (cx + margin_cells) * cell_px
            x1 = x0 + cell_px
            arr[y0:y1, x0:x1] = CELL_A if ((cx + cy) % 2 == 0) else CELL_B
    meta = {
        "grid_w": n_w,
        "grid_h": n_h,
        "cell_px": cell_px,
        "margin_cells": margin_cells,
        "canvas_w": total_w,
        "canvas_h": total_h,
        "cell_a": list(CELL_A),
        "cell_b": list(CELL_B),
    }
    return Image.fromarray(arr, mode="RGB"), meta


def read_checkerboard(img: Image.Image, n_w: int, n_h: int, margin_cells: int = 2, bg_tol: float = 22.0) -> Image.Image:
    rgb = img.convert("RGB")
    total_cells_x = n_w + margin_cells * 2
    total_cells_y = n_h + margin_cells * 2
    # Resize cleanly to exact high-multiple lattice if model returned slightly different aspect dimensions
    target_w = total_cells_x * 8
    target_h = total_cells_y * 8
    if rgb.size != (target_w, target_h):
        rgb = rgb.resize((target_w, target_h), Image.Resampling.BILINEAR)
    arr = np.asarray(rgb, dtype=np.float32)

    # Measure actual checkerboard colors from the four corner margin cells inside the active border if needed
    out = np.zeros((n_h, n_w, 4), dtype=np.uint8)
    ca = np.array(CELL_A, dtype=np.float32)
    cb = np.array(CELL_B, dtype=np.float32)

    for cy in range(n_h):
        y0 = (cy + margin_cells) * 8 + 2
        y1 = y0 + 4  # inner 4x4 core avoids cell-boundary bleed
        for cx in range(n_w):
            x0 = (cx + margin_cells) * 8 + 2
            x1 = x0 + 4
            patch = arr[y0:y1, x0:x1].reshape(-1, 3)
            med = np.median(patch, axis=0)
            expected = ca if ((cx + cy) % 2 == 0) else cb
            other = cb if ((cx + cy) % 2 == 0) else ca
            dist_exp = float(np.linalg.norm(med - expected))
            dist_oth = float(np.linalg.norm(med - other))
            if min(dist_exp, dist_oth) <= bg_tol:
                out[cy, cx] = (0, 0, 0, 0)
            else:
                # Pick pixel in patch closest to median (sharp medoid, no averaging blur!)
                d = np.linalg.norm(patch - med, axis=1)
                best = patch[int(np.argmin(d))]
                out[cy, cx] = (int(round(best[0])), int(round(best[1])), int(round(best[2])), 255)
    return Image.fromarray(out, mode="RGBA")


def detect_step_and_offset(arr_rgb: np.ndarray, min_step: int = 2, max_step: int = 32) -> tuple[int, int, int, int]:
    """Autocorrelation / periodic peak detector on 1D horizontal & vertical color-difference profiles."""
    f = arr_rgb.astype(np.float32)
    gx = np.abs(np.diff(f, axis=1)).sum(axis=(0, 2))  # len W-1, boundary at x+1
    gy = np.abs(np.diff(f, axis=0)).sum(axis=(1, 2))  # len H-1, boundary at y+1

    def best_period(profile: np.ndarray) -> tuple[int, int]:
        n = len(profile)
        p = profile - np.mean(profile)
        best_s = 4
        best_score = -1e18
        best_off = 0
        upper = min(max_step, max(min_step + 1, n // 6))
        for s in range(min_step, upper + 1):
            # Evaluate comb energy at period s across phases 0..s-1
            phases = np.array([profile[ph::s].mean() for ph in range(s)], dtype=np.float64)
            contrast = float(phases.max() - np.median(phases)) / (float(profile.mean()) + 1e-5)
            # Autocorrelation at lag s
            if n > 2 * s:
                ac = float(np.dot(p[:-s], p[s:])) / (float(np.dot(p, p)) + 1e-5)
            else:
                ac = 0.0
            score = contrast * 1.6 + ac
            # Penalize sub-harmonics when fundamental s0 divides s with nearly identical contrast
            if score > best_score:
                best_score = score
                best_s = s
                best_off = int((np.argmax(phases) + 1) % s)
        return best_s, best_off

    sx, ox = best_period(gx)
    sy, oy = best_period(gy)
    # Pixel art almost always uses square pixels; reconcile if close
    if abs(sx - sy) <= 1:
        s = min(sx, sy)
        sx = sy = s
        ox %= s
        oy %= s
    return sx, sy, ox, oy


def sample_lattice_medoid(rgba_img: Image.Image, sx: int, sy: int, ox: int, oy: int, target_w: int | None = None, target_h: int | None = None) -> Image.Image:
    arr = np.asarray(rgba_img.convert("RGBA"), dtype=np.uint8)
    h, w, _ = arr.shape
    if target_w and target_h:
        xs = np.linspace(0, w, target_w + 1, dtype=int)
        ys = np.linspace(0, h, target_h + 1, dtype=int)
    else:
        xs = list(range(ox, w - sx // 2, sx))
        if not xs or xs[0] > sx // 2:
            xs = [0] + xs
        xs.append(w)
        ys = list(range(oy, h - sy // 2, sy))
        if not ys or ys[0] > sy // 2:
            ys = [0] + ys
        ys.append(h)

    out_h = len(ys) - 1
    out_w = len(xs) - 1
    out = np.zeros((out_h, out_w, 4), dtype=np.uint8)

    for iy in range(out_h):
        y0, y1 = ys[iy], ys[iy + 1]
        if y1 <= y0:
            continue
        # Trim 20% border of each cell when cell >= 4px to reject AA edge blur!
        my = max(0, (y1 - y0) // 5) if (y1 - y0) >= 5 else 0
        cy0, cy1 = y0 + my, max(y0 + my + 1, y1 - my)
        for ix in range(out_w):
            x0, x1 = xs[ix], xs[ix + 1]
            if x1 <= x0:
                continue
            mx = max(0, (x1 - x0) // 5) if (x1 - x0) >= 5 else 0
            cx0, cx1 = x0 + mx, max(x0 + mx + 1, x1 - mx)
            patch = arr[cy0:cy1, cx0:cx1].reshape(-1, 4)
            opaque = patch[patch[:, 3] >= 128]
            if len(opaque) * 2 < len(patch):
                out[iy, ix] = (0, 0, 0, 0)
            else:
                rgb_f = opaque[:, :3].astype(np.float32)
                med = np.median(rgb_f, axis=0)
                idx = int(np.argmin(np.sum((rgb_f - med) ** 2, axis=1)))
                out[iy, ix, :3] = opaque[idx, :3]
                out[iy, ix, 3] = 255
    return Image.fromarray(out, mode="RGBA")


def quantize_rgba(img: Image.Image, max_colors: int) -> Image.Image:
    rgba = np.asarray(img.convert("RGBA"), dtype=np.uint8)
    alpha = rgba[:, :, 3] >= 128
    if not np.any(alpha):
        return img
    rgb_img = Image.fromarray(rgba[:, :, :3], mode="RGB")
    q = rgb_img.quantize(colors=max_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    out = np.zeros_like(rgba)
    out[:, :, :3] = np.asarray(q, dtype=np.uint8)
    out[:, :, 3] = np.where(alpha, 255, 0)
    out[~alpha, :3] = 0
    return Image.fromarray(out, mode="RGBA")


def strip_border_bg(img: Image.Image, tol: float = 18.0) -> Image.Image:
    arr = np.asarray(img.convert("RGBA"), dtype=np.uint8).copy()
    h, w, _ = arr.shape
    corners = [arr[0, 0], arr[0, w - 1], arr[h - 1, 0], arr[h - 1, w - 1]]
    opaque_corners = [c[:3].astype(np.float32) for c in corners if c[3] >= 200]
    if len(opaque_corners) < 3:
        return Image.fromarray(arr, mode="RGBA")
    bg = np.median(np.stack(opaque_corners), axis=0)
    # Flood-fill from border cells matching bg within tol
    diff = np.linalg.norm(arr[:, :, :3].astype(np.float32) - bg, axis=2)
    match = (arr[:, :, 3] >= 128) & (diff <= tol)
    visited = np.zeros((h, w), dtype=bool)
    stack = []
    for x in range(w):
        if match[0, x]:
            stack.append((0, x))
        if match[h - 1, x]:
            stack.append((h - 1, x))
    for y in range(h):
        if match[y, 0]:
            stack.append((y, 0))
        if match[y, w - 1]:
            stack.append((y, w - 1))
    while stack:
        cy, cx = stack.pop()
        if visited[cy, cx]:
            continue
        visited[cy, cx] = True
        arr[cy, cx] = (0, 0, 0, 0)
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and match[ny, nx]:
                stack.append((ny, nx))
    return Image.fromarray(arr, mode="RGBA")


def cmd_prep(args):
    canvas, meta = make_checkerboard(args.width, args.height or args.width, args.cell_px, args.margin)
    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out, "PNG")
    if args.meta:
        Path(args.meta).write_text(json.dumps(meta, indent=2), "utf-8")
    print(json.dumps({"status": "ok", "canvas": str(out), **meta}))


def cmd_read(args):
    im = Image.open(args.inp)
    res = read_checkerboard(im, args.width, args.height or args.width, args.margin, args.bg_tol)
    if args.max_colors:
        res = quantize_rgba(res, args.max_colors)
    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    if args.scale > 1:
        res_scaled = res.resize((res.width * args.scale, res.height * args.scale), Image.Resampling.NEAREST)
        res_scaled.save(out, "PNG")
    else:
        res.save(out, "PNG")
    if args.native_out:
        Path(args.native_out).parent.mkdir(parents=True, exist_ok=True)
        res.save(args.native_out, "PNG")
    print(json.dumps({"status": "ok", "out": str(out), "native_size": [res.width, res.height]}))


def cmd_restore(args):
    inp = Path(args.inp)
    im = Image.open(inp)
    is_anim = getattr(im, "is_animated", False) and inp.suffix.lower() == ".gif"

    first_rgba = im.convert("RGBA")
    if args.target_width and args.target_height:
        sx = sy = ox = oy = 0
    elif args.step:
        sx = sy = args.step
        ox = oy = 0
    else:
        sx, sy, ox, oy = detect_step_and_offset(np.asarray(first_rgba.convert("RGB")))

    def process_one(frame_img: Image.Image) -> Image.Image:
        r = sample_lattice_medoid(frame_img, sx, sy, ox, oy, args.target_width, args.target_height)
        if args.transparent_bg:
            r = strip_border_bg(r, tol=args.bg_tol)
        if args.max_colors:
            r = quantize_rgba(r, args.max_colors)
        return r

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    if is_anim:
        frames = []
        durations = []
        for f in ImageSequence.Iterator(im):
            durations.append(f.info.get("duration", 100))
            r = process_one(f.convert("RGBA"))
            if args.scale > 1:
                r = r.resize((r.width * args.scale, r.height * args.scale), Image.Resampling.NEAREST)
            frames.append(r)
        frames[0].save(out, save_all=True, append_images=frames[1:], duration=durations, loop=0, disposal=2)
        native_sz = [frames[0].width // args.scale, frames[0].height // args.scale]
    else:
        r = process_one(first_rgba)
        native_sz = [r.width, r.height]
        if args.native_out:
            Path(args.native_out).parent.mkdir(parents=True, exist_ok=True)
            r.save(args.native_out, "PNG")
        if args.scale > 1:
            r = r.resize((r.width * args.scale, r.height * args.scale), Image.Resampling.NEAREST)
        r.save(out, "PNG")

    print(json.dumps({
        "status": "ok",
        "out": str(out),
        "detected_step": [sx, sy],
        "detected_offset": [ox, oy],
        "native_size": native_sz,
        "scale": args.scale,
    }))


def cmd_audit(args):
    im = Image.open(args.inp).convert("RGBA")
    arr = np.asarray(im, dtype=np.uint8)
    opaque = arr[arr[:, :, 3] > 0]
    unique_colors = int(len(np.unique(opaque.view(np.uint32)))) if len(opaque) else 0
    semi = int(np.sum((arr[:, :, 3] > 0) & (arr[:, :, 3] < 255)))
    sx, sy, ox, oy = detect_step_and_offset(arr[:, :, :3])
    print(json.dumps({
        "file": args.inp,
        "size": [im.width, im.height],
        "unique_opaque_colors": unique_colors,
        "semi_transparent_pixels": semi,
        "estimated_cell_step": [sx, sy],
    }))


def main():
    ap = argparse.ArgumentParser(description="Proper Pixel Art & Checkerboard Grid Tool")
    sub = ap.add_subparsers(dest="cmd", required=True)

    p_prep = sub.add_parser("prep-canvas", help="Generate N×N checkerboard reference canvas for exact-size pixel generation")
    p_prep.add_argument("--width", type=int, required=True, help="Logical pixel width N (8..512)")
    p_prep.add_argument("--height", type=int, default=None, help="Logical pixel height M (defaults to width)")
    p_prep.add_argument("--cell-px", type=int, default=8)
    p_prep.add_argument("--margin", type=int, default=2)
    p_prep.add_argument("--out", required=True)
    p_prep.add_argument("--meta", default=None)
    p_prep.set_defaults(func=cmd_prep)

    p_read = sub.add_parser("read-canvas", help="Read redrawn checkerboard image back into exact 1x pixel PNG")
    p_read.add_argument("--in", dest="inp", required=True)
    p_read.add_argument("--out", required=True)
    p_read.add_argument("--native-out", default=None)
    p_read.add_argument("--width", type=int, required=True)
    p_read.add_argument("--height", type=int, default=None)
    p_read.add_argument("--margin", type=int, default=2)
    p_read.add_argument("--bg-tol", type=float, default=22.0)
    p_read.add_argument("--max-colors", type=int, default=None)
    p_read.add_argument("--scale", type=int, default=1)
    p_read.set_defaults(func=cmd_read)

    p_res = sub.add_parser("restore", help="Restore noisy/anti-aliased AI pseudo-pixel image or GIF to true 1x pixel art")
    p_res.add_argument("--in", dest="inp", required=True)
    p_res.add_argument("--out", required=True)
    p_res.add_argument("--native-out", default=None)
    p_res.add_argument("--step", type=int, default=None, help="Known pixel step factor (auto-detected if omitted)")
    p_res.add_argument("--target-width", type=int, default=None)
    p_res.add_argument("--target-height", type=int, default=None)
    p_res.add_argument("--max-colors", type=int, default=32)
    p_res.add_argument("--scale", type=int, default=1)
    p_res.add_argument("--transparent-bg", action="store_true")
    p_res.add_argument("--bg-tol", type=float, default=18.0)
    p_res.set_defaults(func=cmd_restore)

    p_aud = sub.add_parser("audit", help="Audit pixel lattice, semi-transparent halo pixels, and color count")
    p_aud.add_argument("--in", dest="inp", required=True)
    p_aud.set_defaults(func=cmd_audit)

    args = ap.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
