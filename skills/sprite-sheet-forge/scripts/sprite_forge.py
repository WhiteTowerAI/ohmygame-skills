#!/usr/bin/env python3
"""
Sprite Sheet Forge CLI (`sprite_forge.py`) — Zero external Python dependencies!
Runs on any standard Python 3.9+ out of the box (auto-accelerates with Pillow if installed).
1. `chroma-clean`: Removes green/magenta/solid-border chroma backgrounds with spill suppression
   while preserving 1px dark pixel outlines.
2. `slice-and-pack`: Slices multi-row action sprite sheets (`--rows --cols`) or frame folders,
   registers every frame onto a uniform `(cell_w, cell_h)` canvas with pinned `bottom-center` foot
   baseline, locks a shared palette, and exports Engine Sheet PNG + Aseprite JSON (`frameTags`) +
   Phaser/PixiJS Atlas JSON + Godot 4 `.tres` + animated `.gif` + baseline `_qa.png`.
"""
from __future__ import annotations
import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import _pxcore as px


def _median(vals: list[int | float]) -> float:
    s = sorted(vals)
    n = len(s)
    return float(s[n // 2]) if (n % 2 == 1) else 0.5 * (s[n // 2 - 1] + s[n // 2])


def chroma_clean_buf(w: int, h: int, rgba: bytearray, key_mode: str = "auto", tol: float = 36.0) -> bytearray:
    out = bytearray(rgba)
    if key_mode == "green":
        bgr, bgg, bgb = 0.0, 255.0, 0.0
    elif key_mode == "magenta":
        bgr, bgg, bgb = 255.0, 0.0, 255.0
    else:
        rs, gs, bs = [], [], []
        for x in range(w):
            for y in (0, h - 1):
                o = (y * w + x) * 4
                rs.append(out[o]); gs.append(out[o + 1]); bs.append(out[o + 2])
        for y in range(h):
            for x in (0, w - 1):
                o = (y * w + x) * 4
                rs.append(out[o]); gs.append(out[o + 1]); bs.append(out[o + 2])
        bgr, bgg, bgb = _median(rs), _median(gs), _median(bs)

    tol2 = tol * tol
    is_bg = bytearray(w * h)
    for idx in range(w * h):
        o = idx * 4
        r, g, b = out[o], out[o + 1], out[o + 2]
        lum = 0.299 * r + 0.587 * g + 0.114 * b
        if lum >= 45.0:
            d2 = (r - bgr) ** 2 + (g - bgg) ** 2 + (b - bgb) ** 2
            if d2 <= tol2:
                is_bg[idx] = 1

    is_chroma = key_mode in ("green", "magenta") or (bgg > bgr + 70 and bgg > bgb + 70) or (bgr > bgg + 70 and bgb > bgg + 70)
    if is_chroma:
        clear_mask = is_bg
    else:
        clear_mask = bytearray(w * h)
        stack = []
        for x in range(w):
            if is_bg[x]: stack.append((x, 0))
            if is_bg[(h - 1) * w + x]: stack.append((x, h - 1))
        for y in range(h):
            if is_bg[y * w]: stack.append((0, y))
            if is_bg[y * w + w - 1]: stack.append((w - 1, y))
        while stack:
            cx, cy = stack.pop()
            idx = cy * w + cx
            if clear_mask[idx]:
                continue
            clear_mask[idx] = 1
            if cx > 0 and not clear_mask[idx - 1] and is_bg[idx - 1]: stack.append((cx - 1, cy))
            if cx + 1 < w and not clear_mask[idx + 1] and is_bg[idx + 1]: stack.append((cx + 1, cy))
            if cy > 0 and not clear_mask[idx - w] and is_bg[idx - w]: stack.append((cx, cy - 1))
            if cy + 1 < h and not clear_mask[idx + w] and is_bg[idx + w]: stack.append((cx, cy + 1))

    for idx in range(w * h):
        o = idx * 4
        if clear_mask[idx] or out[o + 3] < 128:
            out[o : o + 4] = b"\x00\x00\x00\x00"
        else:
            out[o + 3] = 255
    return out


def register_frame(im: px.ShimImage, cell_w: int, cell_h: int, anchor: str = "bottom-center", pad_bottom: int = 2) -> px.ShimImage:
    bbox = im.getbbox()
    canvas = px.ShimImage.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
    if not bbox:
        return canvas
    crop = im.crop(bbox)
    if crop.width > cell_w or crop.height > cell_h - pad_bottom:
        scale = min(cell_w / crop.width, (cell_h - pad_bottom) / crop.height)
        nw = max(1, int(round(crop.width * scale)))
        nh = max(1, int(round(crop.height * scale)))
        crop = crop.resize((nw, nh), px.ShimImage.NEAREST)
    ox = (cell_w - crop.width) // 2
    oy = (cell_h - crop.height) // 2 if anchor == "center" else (cell_h - pad_bottom - crop.height)
    canvas.paste(crop, (ox, oy), crop)
    return canvas


def unify_palette_frames(frames: list[px.ShimImage], max_colors: int) -> list[px.ShimImage]:
    if not frames:
        return frames
    w, h = frames[0].size
    strip = px.ShimImage.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        strip.paste(f, (i * w, 0))
    q = strip.quantize(colors=max_colors)
    return [q.crop((i * w, 0, (i + 1) * w, h)) for i in range(len(frames))]


def export_bundle(rows_frames: list[tuple[str, list[px.ShimImage]]], out_dir: Path, name: str, fps: int = 10) -> dict:
    out_dir.mkdir(parents=True, exist_ok=True)
    cell_w, cell_h = rows_frames[0][1][0].size
    max_cols = max(len(fs) for _, fs in rows_frames)
    n_rows = len(rows_frames)

    sheet = px.ShimImage.new("RGBA", (max_cols * cell_w, n_rows * cell_h), (0, 0, 0, 0))
    duration_ms = int(round(1000 / max(1, fps)))
    ase_frames = []
    ase_tags = []
    phaser_frames = {}
    all_anim_frames: list[px.ShimImage] = []

    frame_counter = 0
    for r_idx, (tag_name, fs) in enumerate(rows_frames):
        from_idx = frame_counter
        for c_idx, f in enumerate(fs):
            x, y = c_idx * cell_w, r_idx * cell_h
            sheet.paste(f, (x, y))
            fname = f"{name}_{tag_name}_{c_idx:02d}"
            rect = {"x": x, "y": y, "w": cell_w, "h": cell_h}
            ase_frames.append({
                "filename": fname,
                "frame": rect,
                "rotated": False,
                "trimmed": False,
                "spriteSourceSize": {"x": 0, "y": 0, "w": cell_w, "h": cell_h},
                "sourceSize": {"w": cell_w, "h": cell_h},
                "duration": duration_ms,
            })
            phaser_frames[fname] = {
                "frame": rect,
                "rotated": False,
                "trimmed": False,
                "spriteSourceSize": {"x": 0, "y": 0, "w": cell_w, "h": cell_h},
                "sourceSize": {"w": cell_w, "h": cell_h},
                "anchor": {"x": 0.5, "y": 1.0},
            }
            all_anim_frames.append(f)
            frame_counter += 1
        ase_tags.append({"name": tag_name, "from": from_idx, "to": frame_counter - 1, "direction": "forward"})

    sheet_path = out_dir / f"{name}_sheet.png"
    sheet.save(sheet_path, "PNG")

    ase_json = {
        "frames": ase_frames,
        "meta": {
            "app": "OhMyGame Sprite Sheet Forge",
            "version": "1.0",
            "image": sheet_path.name,
            "format": "RGBA8888",
            "size": {"w": sheet.width, "h": sheet.height},
            "scale": "1",
            "frameTags": ase_tags,
        },
    }
    (out_dir / f"{name}_aseprite.json").write_text(json.dumps(ase_json, indent=2), "utf-8")
    (out_dir / f"{name}_atlas.json").write_text(json.dumps({"frames": phaser_frames, "meta": ase_json["meta"]}, indent=2), "utf-8")

    tres_lines = [
        '[gd_resource type="SpriteFrames" format=3]',
        "",
        f'[ext_resource type="Texture2D" path="res://assets/sprites/{sheet_path.name}" id="1_sheet"]',
        "",
    ]
    sub_id = 1
    anim_defs = []
    for r_idx, (tag_name, fs) in enumerate(rows_frames):
        sub_refs = []
        for c_idx in range(len(fs)):
            sid = f"AtlasTexture_{sub_id}"
            sub_id += 1
            x, y = c_idx * cell_w, r_idx * cell_h
            tres_lines += [
                f'[sub_resource type="AtlasTexture" id="{sid}"]',
                'atlas = ExtResource("1_sheet")',
                f"region = Rect2({x}, {y}, {cell_w}, {cell_h})",
                "",
            ]
            sub_refs.append(f'{{"duration": 1.0, "texture": SubResource("{sid}")}}')
        anim_defs.append(f'{{"frames": [{", ".join(sub_refs)}], "loop": true, "name": &"{tag_name}", "speed": {float(fps):.1f}}}')
    tres_lines += ["[resource]", f"animations = [{', '.join(anim_defs)}]", ""]
    (out_dir / f"{name}_godot.tres").write_text("\n".join(tres_lines), "utf-8")

    gif_frames = []
    for f in all_anim_frames:
        f2 = f.resize((cell_w * 2, cell_h * 2), px.ShimImage.NEAREST)
        gif_frames.append((f2.width, f2.height, f2._buf))
    px.write_gif_rgba(out_dir / f"{name}_preview.gif", gif_frames, duration_ms)

    qa = px.ShimImage.new("RGBA", (sheet.width * 2, sheet.height * 2), (28, 32, 44, 255))
    qa_draw = px.ShimImageDraw.Draw(qa)
    sheet_2x = sheet.resize((sheet.width * 2, sheet.height * 2), px.ShimImage.NEAREST)
    qa.paste(sheet_2x, (0, 0), sheet_2x)
    for r_idx in range(n_rows):
        base_y = (r_idx + 1) * cell_h * 2 - 4
        qa_draw.line([(0, base_y), (qa.width - 1, base_y)], fill=(255, 96, 112, 255), width=1)
        for c_idx in range(max_cols):
            qa_draw.rectangle(
                [c_idx * cell_w * 2, r_idx * cell_h * 2, (c_idx + 1) * cell_w * 2 - 1, (r_idx + 1) * cell_h * 2 - 1],
                outline=(72, 86, 116, 255),
                width=1,
            )
    qa.save(out_dir / f"{name}_qa.png", "PNG")
    return {
        "sheet": str(sheet_path),
        "aseprite_json": str(out_dir / f"{name}_aseprite.json"),
        "phaser_pixi_atlas": str(out_dir / f"{name}_atlas.json"),
        "godot_tres": str(out_dir / f"{name}_godot.tres"),
        "preview_gif": str(out_dir / f"{name}_preview.gif"),
        "qa_sheet": str(out_dir / f"{name}_qa.png"),
        "total_frames": frame_counter,
    }


def main():
    ap = argparse.ArgumentParser(description="Sprite Sheet Forge — Slice, Chroma-Clean, Register & Pack Game Atlases (Zero-Dependency Python 3)")
    sub = ap.add_subparsers(dest="cmd", required=True)

    p_clean = sub.add_parser("chroma-clean", help="Remove chroma/solid background while preserving 1px dark outlines")
    p_clean.add_argument("pos_inp", nargs="?", default=None)
    p_clean.add_argument("--in", dest="inp", default=None)
    p_clean.add_argument("--out", required=True)
    p_clean.add_argument("--key", choices=["auto", "green", "magenta"], default="auto")
    p_clean.add_argument("--tol", type=float, default=36.0)

    p_pack = sub.add_parser("slice-and-pack", help="Slice grid/row sprite sheet, chroma-clean, register feet baseline, unify palette, and export engine atlases")
    p_pack.add_argument("pos_inp", nargs="?", default=None)
    p_pack.add_argument("--in", dest="inp", default=None, help="Input multi-row sprite sheet PNG or folder of frame PNGs")
    p_pack.add_argument("--out-dir", required=True)
    p_pack.add_argument("--name", default="hero")
    p_pack.add_argument("--rows", type=int, default=1)
    p_pack.add_argument("--cols", type=int, default=4)
    p_pack.add_argument("--tags", default="idle", help="Comma-separated row action names (e.g. idle,walk,attack,hit)")
    p_pack.add_argument("--cell-w", type=int, default=64)
    p_pack.add_argument("--cell-h", type=int, default=64)
    p_pack.add_argument("--anchor", choices=["bottom-center", "center"], default="bottom-center")
    p_pack.add_argument("--key", choices=["auto", "green", "magenta", "none"], default="auto")
    p_pack.add_argument("--colors", type=int, default=32, help="Max unified palette colors (0 = skip)")
    p_pack.add_argument("--fps", type=int, default=10)

    args = ap.parse_args()
    inp_val = getattr(args, "inp", None) or getattr(args, "pos_inp", None)
    if not inp_val:
        ap.error("Provide input file/directory via positional argument or --in <path>")

    if args.cmd == "chroma-clean":
        w, h, buf = px.load_rgba(inp_val)
        cleaned = chroma_clean_buf(w, h, buf, args.key, args.tol)
        px.write_png_rgba(args.out, w, h, cleaned)
        print(json.dumps({"status": "ok", "out": args.out, "size": [w, h]}))
    elif args.cmd == "slice-and-pack":
        inp = Path(inp_val)
        tag_list = [t.strip() for t in args.tags.split(",") if t.strip()]
        raw_rows: list[tuple[str, list[px.ShimImage]]] = []
        if inp.is_dir():
            files = sorted([p for p in inp.iterdir() if p.suffix.lower() in (".png", ".webp", ".jpg", ".jpeg")])
            frames = []
            for p in files:
                fw, fh, fbuf = px.load_rgba(p)
                if args.key != "none":
                    fbuf = chroma_clean_buf(fw, fh, fbuf, args.key)
                frames.append(register_frame(px.ShimImage("RGBA", (fw, fh), fbuf), args.cell_w, args.cell_h, args.anchor))
            if args.colors > 0:
                frames = unify_palette_frames(frames, args.colors)
            raw_rows.append((tag_list[0] if tag_list else "anim", frames))
        else:
            sw, sh, sbuf = px.load_rgba(inp)
            if args.key != "none":
                sbuf = chroma_clean_buf(sw, sh, sbuf, args.key)
            sheet = px.ShimImage("RGBA", (sw, sh), sbuf)
            cw = sheet.width // args.cols
            ch = sheet.height // args.rows
            flat_frames = []
            for r in range(args.rows):
                for c in range(args.cols):
                    cell = sheet.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
                    flat_frames.append(register_frame(cell, args.cell_w, args.cell_h, args.anchor))
            if args.colors > 0:
                flat_frames = unify_palette_frames(flat_frames, args.colors)
            for r in range(args.rows):
                tname = tag_list[r] if r < len(tag_list) else f"row_{r}"
                raw_rows.append((tname, flat_frames[r * args.cols : (r + 1) * args.cols]))

        summary = export_bundle(raw_rows, Path(args.out_dir), args.name, fps=args.fps)
        print(json.dumps({"status": "ok", **summary}))


if __name__ == "__main__":
    main()
