#!/usr/bin/env python3
"""
Deterministic grid-snapper, palette quantizer, and true-pixel verifier for all
10 curated pixel-art presets in pixel-style-presets.
"""

from __future__ import annotations

import argparse
from collections import deque
import json
from pathlib import Path
import sys
import numpy as np
from PIL import Image


def load_presets() -> dict[str, dict]:
    p = Path(__file__).resolve().parent / "presets.json"
    data = json.loads(p.read_text(encoding="utf-8"))
    return {item["id"]: item for item in data["presets"]}


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    s = h.strip().lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))


def center_crop_to_aspect(im: Image.Image, target_w: int, target_h: int) -> Image.Image:
    w, h = im.size
    target_ratio = target_w / target_h
    cur_ratio = w / h
    if abs(cur_ratio - target_ratio) < 1e-4:
        return im
    if cur_ratio > target_ratio:
        new_w = max(1, int(round(h * target_ratio)))
        left = (w - new_w) // 2
        return im.crop((left, 0, left + new_w, h))
    new_h = max(1, int(round(w / target_ratio)))
    top = (h - new_h) // 2
    return im.crop((0, top, w, top + new_h))


def flood_flatten_border_bg(arr: np.ndarray, target_rgb: tuple[int, int, int] | None, tol: int = 20) -> np.ndarray:
    """Flattens slight AI color drift across border-connected background pixels."""
    out = arr.copy()
    h, w, _ = out.shape
    corners = np.array([out[0, 0], out[0, w - 1], out[h - 1, 0], out[h - 1, w - 1]], dtype=np.int32)
    seed_col = np.median(corners, axis=0).astype(np.int32)
    fill_col = np.array(target_rgb if target_rgb is not None else tuple(int(v) for v in seed_col), dtype=np.uint8)

    visited = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()

    def close_enough(y: int, x: int) -> bool:
        diff = np.abs(out[y, x].astype(np.int32) - seed_col)
        if int(np.max(diff)) <= tol:
            return True
        if target_rgb is not None:
            diff_t = np.abs(out[y, x].astype(np.int32) - np.array(target_rgb, dtype=np.int32))
            return int(np.max(diff_t)) <= tol
        return False

    for x in range(w):
        for y in (0, h - 1):
            if not visited[y, x] and close_enough(y, x):
                visited[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y, x] and close_enough(y, x):
                visited[y, x] = True
                q.append((y, x))

    while q:
        cy, cx = q.popleft()
        out[cy, cx] = fill_col
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and close_enough(ny, nx):
                visited[ny, nx] = True
                q.append((ny, nx))
    return out


def flatten_quadrant_bgs(arr: np.ndarray, quad_hexes: list[str], tol: int = 22) -> np.ndarray:
    """Flattens outer corner-connected quadrant background fills on 2x2 sheets."""
    out = arr.copy()
    h, w, _ = out.shape
    mh, mw = h // 2, w // 2
    boxes = [
        (0, mh, 0, mw, hex_to_rgb(quad_hexes[0])),
        (0, mh, mw, w, hex_to_rgb(quad_hexes[1])),
        (mh, h, 0, mw, hex_to_rgb(quad_hexes[2])),
        (mh, h, mw, w, hex_to_rgb(quad_hexes[3])),
    ]
    for y0, y1, x0, x1, rgb in boxes:
        sub = out[y0:y1, x0:x1]
        out[y0:y1, x0:x1] = flood_flatten_border_bg(sub, rgb, tol=tol)
    return out


def snap_to_fixed_palette(arr: np.ndarray, hex_list: list[str]) -> np.ndarray:
    pal = np.array([hex_to_rgb(h) for h in hex_list], dtype=np.int32)
    flat = arr.reshape(-1, 3).astype(np.int32)
    # Weighted perceptual squared RGB distance
    dr = flat[:, None, 0] - pal[None, :, 0]
    dg = flat[:, None, 1] - pal[None, :, 1]
    db = flat[:, None, 2] - pal[None, :, 2]
    dist = 2 * dr * dr + 4 * dg * dg + 3 * db * db
    idx = np.argmin(dist, axis=1)
    return pal[idx].astype(np.uint8).reshape(arr.shape)


def quantize_two_tone(arr: np.ndarray, paper_hex: str, ink_options: dict[str, str], ink_choice: str = "auto") -> np.ndarray:
    paper = np.array(hex_to_rgb(paper_hex), dtype=np.uint8)
    inks = {k: np.array(hex_to_rgb(v), dtype=np.uint8) for k, v in ink_options.items()}

    lum = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
    paper_lum = 0.299 * paper[0] + 0.587 * paper[1] + 0.114 * paper[2]
    dark_px = arr[lum < paper_lum * 0.72]

    if ink_choice == "auto":
        if len(dark_px) > 0:
            mean_dark = np.mean(dark_px.astype(np.float64), axis=0)
            best_key = min(inks.keys(), key=lambda k: float(np.sum((inks[k].astype(np.float64) - mean_dark) ** 2)))
            ink = inks[best_key]
        else:
            ink = next(iter(inks.values()))
    else:
        ink = inks[ink_choice]

    ink_lum = 0.299 * ink[0] + 0.587 * ink[1] + 0.114 * ink[2]
    thresh = 0.5 * (paper_lum + ink_lum)
    mask_ink = lum < thresh
    if not np.any(mask_ink):
        mask_ink = lum <= np.percentile(lum, 15)
    if np.all(mask_ink):
        mask_ink = lum < np.median(lum)

    out = np.empty_like(arr)
    out[:, :] = paper
    out[mask_ink] = ink
    return out


def quantize_image(im: Image.Image, preset: dict, scale: int | None = None, ink: str = "auto", flatten_bg: bool | None = None) -> tuple[Image.Image, Image.Image]:
    gw, gh = preset["grid"]
    out_scale = preset["scale"] if scale is None else scale
    if out_scale < 1:
        raise ValueError("--scale must be an integer >= 1")

    rgb = center_crop_to_aspect(im.convert("RGB"), gw, gh)
    native = rgb.resize((gw, gh), Image.Resampling.NEAREST)
    arr = np.asarray(native, dtype=np.uint8)

    do_flatten = preset.get("flatten_bg", False) if flatten_bg is None else flatten_bg
    if do_flatten:
        bg_rgb = hex_to_rgb(preset["bg_hex"]) if preset.get("bg_hex") else None
        arr = flood_flatten_border_bg(arr, bg_rgb, tol=20)
    elif preset.get("quadrant_bgs") and flatten_bg is not False:
        arr = flatten_quadrant_bgs(arr, preset["quadrant_bgs"], tol=22)

    if preset["id"] == "two-tone-print":
        q_arr = quantize_two_tone(arr, preset["paper_hex"], preset["ink_options"], ink_choice=ink)
        native_q = Image.fromarray(q_arr, mode="RGB")
    elif preset.get("fixed_palette"):
        q_arr = snap_to_fixed_palette(arr, preset["fixed_palette"])
        native_q = Image.fromarray(q_arr, mode="RGB")
    else:
        dither_mode = Image.Dither.FLOYDSTEINBERG if preset.get("dither") else Image.Dither.NONE
        p_im = Image.fromarray(arr, mode="RGB").quantize(
            colors=preset["max_colors"],
            method=Image.Quantize.MEDIANCUT,
            dither=dither_mode,
        )
        native_q = p_im.convert("RGB")

    final_im = (
        native_q
        if out_scale == 1
        else native_q.resize((gw * out_scale, gh * out_scale), Image.Resampling.NEAREST)
    )
    return native_q, final_im


def verify_image(path: Path, preset: dict) -> tuple[list[str], tuple[int, int], int | None, int]:
    errors: list[str] = []
    gw, gh = preset["grid"]
    with Image.open(path) as im:
        rgb = im.convert("RGB")
        w, h = rgb.size
        factor: int | None = None
        if w % gw == 0 and h % gh == 0 and (w // gw) == (h // gh) and (w // gw) >= 1:
            factor = w // gw
        else:
            errors.append(f"size {w}x{h} is not an integer multiple of native grid {gw}x{gh}")

        if factor is not None:
            low = rgb.resize((gw, gh), Image.Resampling.NEAREST)
            back = low.resize((w, h), Image.Resampling.NEAREST)
            if back.tobytes() != rgb.tobytes():
                errors.append(f"not aligned to {gw}x{gh} nearest-neighbor lattice at x{factor} (mixels or antialiasing detected)")

        raw_colors = rgb.getcolors(1_000_000)
        n_colors = 1_000_001 if raw_colors is None else len(raw_colors)
        if n_colors > preset["max_colors"]:
            errors.append(f"unique RGB colors {n_colors} exceeds max_colors {preset['max_colors']}")
        if preset.get("exact_colors") and n_colors != preset["exact_colors"]:
            errors.append(f"unique RGB colors {n_colors} != exact_colors {preset['exact_colors']}")

        if preset.get("fixed_palette") and raw_colors is not None:
            allowed = {hex_to_rgb(hx) for hx in preset["fixed_palette"]}
            extra = [col for _, col in raw_colors if col not in allowed]
            if extra:
                errors.append(f"{len(extra)} color(s) fall outside preset fixed_palette")
        if preset["id"] == "two-tone-print" and raw_colors is not None:
            allowed_2 = {hex_to_rgb(preset["paper_hex"])} | {hex_to_rgb(v) for v in preset["ink_options"].values()}
            extra = [col for _, col in raw_colors if col not in allowed_2]
            if extra:
                errors.append(f"colors {extra} do not match paper {preset['paper_hex']} + ink options")

    return errors, (w, h), factor, n_colors


def cmd_list(presets: dict[str, dict]) -> int:
    print(f"{'PRESET ID':<22} {'GRID':<10} {'SCALE':<7} {'DEFAULT OUT':<12} {'COLORS':<8} {'DITHER':<7} CATEGORY")
    for pid, p in presets.items():
        gw, gh = p["grid"]
        sc = p["scale"]
        out_s = f"{gw * sc}x{gh * sc}"
        col_s = f"=={p['exact_colors']}" if p.get("exact_colors") else f"<={p['max_colors']}"
        d_s = "yes" if p.get("dither") else "no"
        print(f"{pid:<22} {f'{gw}x{gh}':<10} {f'x{sc}':<7} {out_s:<12} {col_s:<8} {d_s:<7} {p['category']}")
    return 0


def cmd_quantize(args: argparse.Namespace, presets: dict[str, dict]) -> int:
    preset = presets[args.preset]
    in_path = Path(args.input)
    out_path = Path(args.output)
    if not in_path.is_file():
        print(f"Input file not found: {in_path}", file=sys.stderr)
        return 2

    flatten_flag = False if args.no_flatten_bg else (True if args.flatten_bg else None)
    with Image.open(in_path) as im:
        native_im, final_im = quantize_image(im, preset, scale=args.scale, ink=args.ink, flatten_bg=flatten_flag)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    final_im.save(out_path, format="PNG", optimize=True)
    if args.native_out:
        nat_path = Path(args.native_out)
        nat_path.parent.mkdir(parents=True, exist_ok=True)
        native_im.save(nat_path, format="PNG", optimize=True)

    errors, size, factor, n_colors = verify_image(out_path, preset)
    if errors:
        print(f"FAIL {out_path}: " + "; ".join(errors), file=sys.stderr)
        return 1
    print(f"OK   {out_path} ({size[0]}x{size[1]}, x{factor}, {n_colors} colors, preset={args.preset})")
    return 0


def cmd_verify(args: argparse.Namespace, presets: dict[str, dict]) -> int:
    preset = presets[args.preset]
    failed = 0
    print(f"{'FILE':<28} {'SIZE':<13} {'SCALE':<7} {'COLORS':<8} STATUS")
    for raw_p in args.files:
        path = Path(raw_p)
        if not path.is_file():
            print(f"{str(path):<28} {'-':<13} {'-':<7} {'-':<8} MISSING", file=sys.stderr)
            failed += 1
            continue
        errors, size, factor, n_colors = verify_image(path, preset)
        sc_s = f"x{factor}" if factor else "-"
        st_s = "PASS" if not errors else "FAIL"
        print(f"{path.name:<28} {f'{size[0]}x{size[1]}':<13} {sc_s:<7} {n_colors:<8} {st_s}")
        for err in errors:
            print(f"  - {err}")
            failed += 1
    return 1 if failed else 0


def main() -> int:
    presets = load_presets()
    parser = argparse.ArgumentParser(description="Quantize and verify curated pixel-art style presets")
    parser.add_argument("--list", action="store_true", help="List all 10 curated pixel presets")
    sub = parser.add_subparsers(dest="cmd")

    sub.add_parser("list", help="List all 10 curated pixel presets")

    p_q = sub.add_parser("quantize", help="Snap raw image onto preset grid, quantize palette, and verify")
    p_q.add_argument("--preset", required=True, choices=list(presets.keys()))
    p_q.add_argument("--in", dest="input", required=True, help="Input raw image path")
    p_q.add_argument("--out", dest="output", required=True, help="Output quantized PNG path")
    p_q.add_argument("--native-out", help="Optional path to also save 1x native-grid PNG")
    p_q.add_argument("--scale", type=int, help="Override integer upscale factor (use 1 for 1x native game sprites)")
    p_q.add_argument("--ink", choices=["auto", "navy", "teal"], default="auto", help="Ink choice for two-tone-print")
    p_q.add_argument("--flatten-bg", action="store_true", help="Force border background drift flattening")
    p_q.add_argument("--no-flatten-bg", action="store_true", help="Disable border background drift flattening")

    p_v = sub.add_parser("verify", help="Verify PNG files against a preset's exact grid and color limits")
    p_v.add_argument("--preset", required=True, choices=list(presets.keys()))
    p_v.add_argument("files", nargs="+", help="PNG file paths to check")

    args = parser.parse_args()
    if args.list or args.cmd == "list":
        return cmd_list(presets)
    if args.cmd == "quantize":
        return cmd_quantize(args, presets)
    if args.cmd == "verify":
        return cmd_verify(args, presets)
    parser.print_help()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
