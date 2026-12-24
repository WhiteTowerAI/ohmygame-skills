#!/usr/bin/env python3
"""
Unified True-Pixel Grid Tool (`proper_pixel_tool.py`) — Zero external Python dependencies!
Runs on any standard Python 3.9+ out of the box (auto-accelerates with Pillow if installed).
Combines:
1. `prep-canvas`: Exact N×N (8..512) checkerboard reference canvas generator (inspired by pixelbanana, MIT)
   so `omg gen image --ref` draws onto a locked pixel lattice.
2. `read-canvas`: Exact cell-by-cell readback from a redrawn checkerboard image into a 1x N×N RGBA PNG.
3. `restore`: Auto-detects latent pixel grid step & phase on noisy/anti-aliased AI pseudo-pixel images or GIFs
   (inspired by Proper Pixel Art & Pixel Detector, MIT), snaps cells via center-weighted medoid voting,
   strips background halos, quantizes palette, and writes crisp 1x + integer-scaled PNG/GIF outputs.
4. `audit`: Verifies true pixel lattice alignment, semi-transparent halo pixels, and exact unique color count.
"""
from __future__ import annotations
import argparse
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import _pxcore as px

CELL_A = (216, 220, 230)
CELL_B = (186, 192, 206)
BORDER_RGB = (42, 48, 64)


def _median_list(vals: list[float]) -> float:
    s = sorted(vals)
    n = len(s)
    if n == 0:
        return 0.0
    return s[n // 2] if (n % 2 == 1) else 0.5 * (s[n // 2 - 1] + s[n // 2])


def make_checkerboard(n_w: int, n_h: int, cell_px: int = 8, margin_cells: int = 2) -> tuple[int, int, bytearray, dict]:
    total_w = (n_w + margin_cells * 2) * cell_px
    total_h = (n_h + margin_cells * 2) * cell_px
    border_px = bytes((*BORDER_RGB, 255))
    ca_px = bytes((*CELL_A, 255))
    cb_px = bytes((*CELL_B, 255))

    buf = bytearray(border_px * (total_w * total_h))
    row_stride = total_w * 4
    for cy in range(n_h):
        y0 = (cy + margin_cells) * cell_px
        row_bytes = bytearray(cell_px * 4 * n_w)
        for cx in range(n_w):
            c = ca_px if ((cx + cy) % 2 == 0) else cb_px
            row_bytes[cx * cell_px * 4 : (cx + 1) * cell_px * 4] = c * cell_px
        x_start = margin_cells * cell_px * 4
        x_end = x_start + len(row_bytes)
        for dy in range(cell_px):
            ro = (y0 + dy) * row_stride
            buf[ro + x_start : ro + x_end] = row_bytes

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
    return total_w, total_h, buf, meta


def read_checkerboard(w: int, h: int, rgba: bytearray, n_w: int, n_h: int, margin_cells: int = 2, bg_tol: float = 22.0) -> tuple[int, int, bytearray]:
    target_w = (n_w + margin_cells * 2) * 8
    target_h = (n_h + margin_cells * 2) * 8
    if (w, h) != (target_w, target_h):
        rgba = px.resize_bilinear(w, h, rgba, target_w, target_h)
        w, h = target_w, target_h

    out = bytearray(n_w * n_h * 4)
    tol2 = bg_tol * bg_tol
    stride = w * 4

    for cy in range(n_h):
        y0 = (cy + margin_cells) * 8 + 2
        for cx in range(n_w):
            x0 = (cx + margin_cells) * 8 + 2
            rs, gs, bs = [], [], []
            samples = []
            for py in range(y0, y0 + 4):
                ro = py * stride
                for p_x in range(x0, x0 + 4):
                    o = ro + p_x * 4
                    r, g, b = rgba[o], rgba[o + 1], rgba[o + 2]
                    rs.append(r)
                    gs.append(g)
                    bs.append(b)
                    samples.append((r, g, b))
            mr, mg, mb = _median_list(rs), _median_list(gs), _median_list(bs)
            da2 = (mr - CELL_A[0]) ** 2 + (mg - CELL_A[1]) ** 2 + (mb - CELL_A[2]) ** 2
            db2 = (mr - CELL_B[0]) ** 2 + (mg - CELL_B[1]) ** 2 + (mb - CELL_B[2]) ** 2
            do = (cy * n_w + cx) * 4
            if min(da2, db2) <= tol2:
                out[do : do + 4] = b"\x00\x00\x00\x00"
            else:
                best = min(samples, key=lambda c: (c[0] - mr) ** 2 + (c[1] - mg) ** 2 + (c[2] - mb) ** 2)
                out[do : do + 4] = bytes((best[0], best[1], best[2], 255))
    return n_w, n_h, out


def detect_step_and_offset(w: int, h: int, rgba: bytes | bytearray, min_step: int = 2, max_step: int = 32) -> tuple[int, int, int, int]:
    gx = [0.0] * max(1, w - 1)
    gy = [0.0] * max(1, h - 1)
    stride = w * 4
    y_step = max(1, h // 256)
    x_step = max(1, w // 256)

    for y in range(0, h, y_step):
        ro = y * stride
        for x in range(w - 1):
            o = ro + x * 4
            gx[x] += abs(rgba[o + 4] - rgba[o]) + abs(rgba[o + 5] - rgba[o + 1]) + abs(rgba[o + 6] - rgba[o + 2])

    for y in range(h - 1):
        ro = y * stride
        rn = (y + 1) * stride
        s = 0
        for x in range(0, w, x_step):
            o0 = ro + x * 4
            o1 = rn + x * 4
            s += abs(rgba[o1] - rgba[o0]) + abs(rgba[o1 + 1] - rgba[o0 + 1]) + abs(rgba[o1 + 2] - rgba[o0 + 2])
        gy[y] = float(s)

    def best_period(profile: list[float]) -> tuple[int, int]:
        n = len(profile)
        if n < 6:
            return 1, 0
        mean_p = sum(profile) / n
        if mean_p <= 1e-6:
            return 1, 0
        p = [v - mean_p for v in profile]
        denom_ac = sum(v * v for v in p) + 1e-5
        scores: dict[int, tuple[float, int]] = {}
        upper = min(max_step, max(min_step + 1, n // 6))
        for s in range(min_step, upper + 1):
            phases = []
            for ph in range(s):
                sl = profile[ph::s]
                phases.append(sum(sl) / max(1, len(sl)))
            max_ph = max(phases)
            med_ph = _median_list(phases)
            contrast = (max_ph - med_ph) / (mean_p + 1e-5)
            ac = sum(p[i] * p[i + s] for i in range(n - s)) / denom_ac if n > 2 * s else 0.0
            coverage = (max_ph * (len(profile[phases.index(max_ph)::s]))) / (sum(profile) + 1e-5)
            score = contrast * (0.6 + 1.5 * coverage) + ac
            scores[s] = (score, (phases.index(max_ph) + 1) % s)
        best_s = max(scores, key=lambda k: scores[k][0])
        best_score, best_off = scores[best_s]
        # Prefer fundamental period s0 when best_s is a harmonic multiple (best_s % s0 == 0)
        for s0 in range(min_step, best_s):
            if best_s % s0 == 0 and scores[s0][0] >= best_score * 0.85:
                best_s = s0
                best_score, best_off = scores[s0]
                break
        if best_score < 0.35:
            return 1, 0
        return best_s, best_off

    sx, ox = best_period(gx)
    sy, oy = best_period(gy)
    if abs(sx - sy) <= 1:
        s = min(sx, sy)
        sx = sy = s
        ox %= max(1, s)
        oy %= max(1, s)
    return sx, sy, ox, oy


def sample_lattice_medoid(
    w: int, h: int, rgba: bytes | bytearray,
    sx: int, sy: int, ox: int, oy: int,
    target_w: int | None = None, target_h: int | None = None,
) -> tuple[int, int, bytearray]:
    if target_w and target_h:
        xs = [int(round(i * w / target_w)) for i in range(target_w + 1)]
        ys = [int(round(i * h / target_h)) for i in range(target_h + 1)]
    elif sx <= 1 and sy <= 1:
        return w, h, bytearray(rgba)
    else:
        xs = list(range(ox, w - sx // 2, max(1, sx)))
        if not xs or xs[0] > sx // 2:
            xs = [0] + xs
        xs.append(w)
        ys = list(range(oy, h - sy // 2, max(1, sy)))
        if not ys or ys[0] > sy // 2:
            ys = [0] + ys
        ys.append(h)

    out_w = len(xs) - 1
    out_h = len(ys) - 1
    out = bytearray(out_w * out_h * 4)
    stride = w * 4

    for iy in range(out_h):
        y0, y1 = ys[iy], ys[iy + 1]
        if y1 <= y0:
            continue
        my = (y1 - y0) // 5 if (y1 - y0) >= 5 else 0
        cy0, cy1 = y0 + my, max(y0 + my + 1, y1 - my)
        for ix in range(out_w):
            x0, x1 = xs[ix], xs[ix + 1]
            if x1 <= x0:
                continue
            mx = (x1 - x0) // 5 if (x1 - x0) >= 5 else 0
            cx0, cx1 = x0 + mx, max(x0 + mx + 1, x1 - mx)
            opaque = []
            total = (cy1 - cy0) * (cx1 - cx0)
            for py in range(cy0, cy1):
                ro = py * stride
                for p_x in range(cx0, cx1):
                    o = ro + p_x * 4
                    if rgba[o + 3] >= 128:
                        opaque.append((rgba[o], rgba[o + 1], rgba[o + 2]))
            do = (iy * out_w + ix) * 4
            if len(opaque) * 2 < total:
                out[do : do + 4] = b"\x00\x00\x00\x00"
            else:
                mr = _median_list([c[0] for c in opaque])
                mg = _median_list([c[1] for c in opaque])
                mb = _median_list([c[2] for c in opaque])
                best = min(opaque, key=lambda c: (c[0] - mr) ** 2 + (c[1] - mg) ** 2 + (c[2] - mb) ** 2)
                out[do : do + 4] = bytes((best[0], best[1], best[2], 255))
    return out_w, out_h, out


def strip_border_bg(w: int, h: int, rgba: bytearray, tol: float = 18.0) -> bytearray:
    out = bytearray(rgba)
    corners = [0, (w - 1) * 4, (h - 1) * w * 4, ((h - 1) * w + (w - 1)) * 4]
    op_c = [(out[o], out[o + 1], out[o + 2]) for o in corners if out[o + 3] >= 200]
    if len(op_c) < 3:
        return out
    bgr = _median_list([c[0] for c in op_c])
    bgg = _median_list([c[1] for c in op_c])
    bgb = _median_list([c[2] for c in op_c])
    tol2 = tol * tol

    def matches(idx: int) -> bool:
        o = idx * 4
        if out[o + 3] < 128:
            return False
        return (out[o] - bgr) ** 2 + (out[o + 1] - bgg) ** 2 + (out[o + 2] - bgb) ** 2 <= tol2

    visited = bytearray(w * h)
    stack = []
    for x in range(w):
        if matches(x): stack.append((x, 0))
        if matches((h - 1) * w + x): stack.append((x, h - 1))
    for y in range(h):
        if matches(y * w): stack.append((0, y))
        if matches(y * w + w - 1): stack.append((w - 1, y))

    while stack:
        cx, cy = stack.pop()
        idx = cy * w + cx
        if visited[idx]:
            continue
        visited[idx] = 1
        out[idx * 4 : idx * 4 + 4] = b"\x00\x00\x00\x00"
        if cx > 0 and not visited[idx - 1] and matches(idx - 1): stack.append((cx - 1, cy))
        if cx + 1 < w and not visited[idx + 1] and matches(idx + 1): stack.append((cx + 1, cy))
        if cy > 0 and not visited[idx - w] and matches(idx - w): stack.append((cx, cy - 1))
        if cy + 1 < h and not visited[idx + w] and matches(idx + w): stack.append((cx, cy + 1))
    return out


def _resolve_inp(args) -> str:
    inp = getattr(args, "inp", None) or getattr(args, "pos_inp", None)
    if not inp:
        raise SystemExit("Error: provide an input file via positional argument or --in <file>")
    return inp


def cmd_prep(args):
    cell_px = args.scale if getattr(args, "scale", None) else args.cell_px
    cw, ch, buf, meta = make_checkerboard(args.width, args.height or args.width, cell_px, args.margin)
    out = Path(args.out)
    px.write_png_rgba(out, cw, ch, buf)
    if args.meta:
        Path(args.meta).write_text(json.dumps(meta, indent=2), "utf-8")
    print(json.dumps({"status": "ok", "canvas": str(out), **meta}))


def cmd_read(args):
    inp = _resolve_inp(args)
    w, h, buf = px.load_rgba(inp)
    rw, rh, rbuf = read_checkerboard(w, h, buf, args.width, args.height or args.width, args.margin, args.bg_tol)
    if args.max_colors:
        rbuf = px.quantize_rgba_buf(rw, rh, rbuf, args.max_colors)
    if args.native_out:
        px.write_png_rgba(args.native_out, rw, rh, rbuf)
    if args.scale > 1:
        sb = px.resize_nearest(rw, rh, rbuf, rw * args.scale, rh * args.scale)
        px.write_png_rgba(args.out, rw * args.scale, rh * args.scale, sb)
    else:
        px.write_png_rgba(args.out, rw, rh, rbuf)
    print(json.dumps({"status": "ok", "out": str(args.out), "native_size": [rw, rh]}))


def cmd_restore(args):
    inp = Path(_resolve_inp(args))
    frames, durs = px.load_frames_rgba(inp)
    w0, h0, buf0 = frames[0]
    if args.target_width and args.target_height:
        sx = sy = ox = oy = 0
    elif args.step:
        sx = sy = args.step
        ox = oy = 0
    else:
        sx, sy, ox, oy = detect_step_and_offset(w0, h0, buf0)

    def proc(fw: int, fh: int, fbuf: bytearray) -> tuple[int, int, bytearray]:
        rw, rh, rbuf = sample_lattice_medoid(fw, fh, fbuf, sx, sy, ox, oy, args.target_width, args.target_height)
        if args.transparent_bg:
            rbuf = strip_border_bg(rw, rh, rbuf, tol=args.bg_tol)
        if args.max_colors:
            rbuf = px.quantize_rgba_buf(rw, rh, rbuf, args.max_colors)
        return rw, rh, rbuf

    out = Path(args.out)
    if len(frames) > 1 and out.suffix.lower() == ".gif":
        out_frames = []
        native_sz = [0, 0]
        for fw, fh, fbuf in frames:
            rw, rh, rbuf = proc(fw, fh, fbuf)
            native_sz = [rw, rh]
            if args.scale > 1:
                rbuf = px.resize_nearest(rw, rh, rbuf, rw * args.scale, rh * args.scale)
                rw, rh = rw * args.scale, rh * args.scale
            out_frames.append((rw, rh, rbuf))
        px.write_gif_rgba(out, out_frames, durs)
    else:
        rw, rh, rbuf = proc(w0, h0, buf0)
        native_sz = [rw, rh]
        if args.native_out:
            px.write_png_rgba(args.native_out, rw, rh, rbuf)
        if args.scale > 1:
            sb = px.resize_nearest(rw, rh, rbuf, rw * args.scale, rh * args.scale)
            px.write_png_rgba(out, rw * args.scale, rh * args.scale, sb)
        else:
            px.write_png_rgba(out, rw, rh, rbuf)

    print(json.dumps({
        "status": "ok",
        "out": str(out),
        "detected_step": [sx, sy],
        "detected_offset": [ox, oy],
        "native_size": native_sz,
        "scale": args.scale,
    }))


def cmd_audit(args):
    inp = _resolve_inp(args)
    w, h, buf = px.load_rgba(inp)
    colors: set[int] = set()
    semi = 0
    for i in range(0, w * h * 4, 4):
        a = buf[i + 3]
        if a > 0:
            colors.add((buf[i] << 24) | (buf[i + 1] << 16) | (buf[i + 2] << 8) | a)
            if a < 255:
                semi += 1
    sx, sy, ox, oy = detect_step_and_offset(w, h, buf)
    print(json.dumps({
        "file": inp,
        "size": [w, h],
        "unique_opaque_colors": len(colors),
        "semi_transparent_pixels": semi,
        "estimated_cell_step": [sx, sy],
    }))


def main():
    ap = argparse.ArgumentParser(description="Proper Pixel Art & Checkerboard Grid Tool (Zero-Dependency Python 3)")
    sub = ap.add_subparsers(dest="cmd", required=True)

    p_prep = sub.add_parser("prep-canvas", help="Generate N×N checkerboard reference canvas for exact-size pixel generation")
    p_prep.add_argument("--width", type=int, required=True, help="Logical pixel width N (8..512)")
    p_prep.add_argument("--height", type=int, default=None, help="Logical pixel height M (defaults to width)")
    p_prep.add_argument("--cell-px", type=int, default=8, help="Pixels per logical cell (default 8)")
    p_prep.add_argument("--scale", type=int, default=None, help="Alias for --cell-px")
    p_prep.add_argument("--margin", type=int, default=2)
    p_prep.add_argument("--out", required=True)
    p_prep.add_argument("--meta", default=None)
    p_prep.set_defaults(func=cmd_prep)

    p_read = sub.add_parser("read-canvas", help="Read redrawn checkerboard image back into exact 1x pixel PNG")
    p_read.add_argument("pos_inp", nargs="?", default=None)
    p_read.add_argument("--in", dest="inp", default=None)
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
    p_res.add_argument("pos_inp", nargs="?", default=None)
    p_res.add_argument("--in", dest="inp", default=None)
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
    p_aud.add_argument("pos_inp", nargs="?", default=None)
    p_aud.add_argument("--in", dest="inp", default=None)
    p_aud.set_defaults(func=cmd_audit)

    args = ap.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
