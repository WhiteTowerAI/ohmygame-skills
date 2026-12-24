#!/usr/bin/env python3
"""
Sprite Sheet Forge CLI (`sprite_forge.py`) — Pillow + NumPy only.
Deterministic post-generation sprite pipeline pairing with `omg gen image` / `omg gen video`:
1. `chroma-clean`: Removes green/magenta/solid-border chroma backgrounds with spill suppression
   while preserving 1px dark pixel outlines.
2. `slice`: Extracts frames from multi-row action sprite sheets (`--rows --cols`) or frame folders,
   registers every frame onto a uniform `(cell_w, cell_h)` canvas with pinned `bottom-center` foot
   baseline (zero foot-sliding / vertical bobbing jitter), and locks a shared palette.
3. `pack`: Packs frames/actions into a clean engine sprite sheet + Aseprite JSON (`frameTags`),
   Phaser/PixiJS Atlas JSON, Godot 4 `SpriteFrames` (`.tres`), animated `.gif`, and QA contact sheet.
"""

from __future__ import annotations
import argparse
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw


def chroma_clean_rgba(img: Image.Image, key_mode: str = "auto", tol: float = 36.0) -> Image.Image:
    arr = np.asarray(img.convert("RGBA"), dtype=np.uint8).copy()
    h, w, _ = arr.shape
    if key_mode == "green":
        bg = np.array([0.0, 255.0, 0.0], dtype=np.float32)
    elif key_mode == "magenta":
        bg = np.array([255.0, 0.0, 255.0], dtype=np.float32)
    else:
        border = np.concatenate([arr[0, :, :3], arr[h - 1, :, :3], arr[:, 0, :3], arr[:, w - 1, :3]], axis=0)
        bg = np.median(border.astype(np.float32), axis=0)

    rgb = arr[:, :, :3].astype(np.float32)
    lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    dist = np.linalg.norm(rgb - bg, axis=2)

    # Protect 1px dark outlines (luminance < 48) even near green/magenta backgrounds
    is_bg = (dist <= tol) & (lum >= 45.0)

    # Border-connected flood fill first; for green/magenta chroma also clear interior holes (between legs/arms)
    if key_mode in ("green", "magenta") or (bg[1] > bg[0] + 70 and bg[1] > bg[2] + 70) or (bg[0] > bg[1] + 70 and bg[2] > bg[1] + 70):
        clear_mask = is_bg
    else:
        visited = np.zeros((h, w), dtype=bool)
        stack = []
        for x in range(w):
            if is_bg[0, x]:
                stack.append((0, x))
            if is_bg[h - 1, x]:
                stack.append((h - 1, x))
        for y in range(h):
            if is_bg[y, 0]:
                stack.append((y, 0))
            if is_bg[y, w - 1]:
                stack.append((y, w - 1))
        while stack:
            cy, cx = stack.pop()
            if visited[cy, cx]:
                continue
            visited[cy, cx] = True
            for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg[ny, nx]:
                    stack.append((ny, nx))
        clear_mask = visited

    arr[clear_mask] = (0, 0, 0, 0)
    # Clamp semi-transparent pixels cleanly for pixel-art crispness
    arr[:, :, 3] = np.where(arr[:, :, 3] >= 128, 255, 0)
    arr[arr[:, :, 3] == 0, :3] = 0
    return Image.fromarray(arr, mode="RGBA")


def register_frame(frame: Image.Image, cell_w: int, cell_h: int, anchor: str = "bottom-center", pad_bottom: int = 2) -> Image.Image:
    rgba = frame.convert("RGBA")
    bbox = rgba.getbbox()
    canvas = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
    if not bbox:
        return canvas
    crop = rgba.crop(bbox)
    if crop.width > cell_w or crop.height > cell_h - pad_bottom:
        scale = min(cell_w / crop.width, (cell_h - pad_bottom) / crop.height)
        nw = max(1, int(round(crop.width * scale)))
        nh = max(1, int(round(crop.height * scale)))
        crop = crop.resize((nw, nh), Image.Resampling.NEAREST)
    if anchor == "center":
        ox = (cell_w - crop.width) // 2
        oy = (cell_h - crop.height) // 2
    else:  # bottom-center feet baseline
        ox = (cell_w - crop.width) // 2
        oy = cell_h - pad_bottom - crop.height
    canvas.paste(crop, (ox, oy), crop)
    return canvas


def unify_palette_frames(frames: list[Image.Image], max_colors: int) -> list[Image.Image]:
    if not frames:
        return frames
    w, h = frames[0].size
    strip = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        strip.paste(f, (i * w, 0))
    arr = np.asarray(strip, dtype=np.uint8)
    alpha = arr[:, :, 3] >= 128
    if not np.any(alpha):
        return frames
    q = Image.fromarray(arr[:, :, :3], "RGB").quantize(colors=max_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    q_arr = np.zeros_like(arr)
    q_arr[:, :, :3] = np.asarray(q, dtype=np.uint8)
    q_arr[:, :, 3] = np.where(alpha, 255, 0)
    q_arr[~alpha, :3] = 0
    full = Image.fromarray(q_arr, "RGBA")
    return [full.crop((i * w, 0, (i + 1) * w, h)) for i in range(len(frames))]


def export_bundle(
    rows_frames: list[tuple[str, list[Image.Image]]],
    out_dir: Path,
    name: str,
    fps: int = 10,
):
    out_dir.mkdir(parents=True, exist_ok=True)
    cell_w, cell_h = rows_frames[0][1][0].size
    max_cols = max(len(fs) for _, fs in rows_frames)
    n_rows = len(rows_frames)

    sheet = Image.new("RGBA", (max_cols * cell_w, n_rows * cell_h), (0, 0, 0, 0))
    duration_ms = int(round(1000 / max(1, fps)))
    ase_frames = []
    ase_tags = []
    phaser_frames = {}
    all_anim_frames = []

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
        ase_tags.append({
            "name": tag_name,
            "from": from_idx,
            "to": frame_counter - 1,
            "direction": "forward",
        })

    sheet_path = out_dir / f"{name}_sheet.png"
    sheet.save(sheet_path, "PNG")

    # 1. Aseprite JSON-array with frameTags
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

    # 2. Phaser 3/4 & PixiJS v8 hash atlas JSON
    phaser_json = {"frames": phaser_frames, "meta": ase_json["meta"]}
    (out_dir / f"{name}_atlas.json").write_text(json.dumps(phaser_json, indent=2), "utf-8")

    # 3. Godot 4 SpriteFrames .tres snippet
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
        anim_defs.append(
            f'{{"frames": [{", ".join(sub_refs)}], "loop": true, "name": &"{tag_name}", "speed": {float(fps):.1f}}}'
        )
    tres_lines += ["[resource]", f"animations = [{', '.join(anim_defs)}]", ""]
    (out_dir / f"{name}_godot.tres").write_text("\n".join(tres_lines), "utf-8")

    # 4. Preview GIF & QA Contact Sheet (with baseline ruler)
    gif_frames = [f.resize((cell_w * 2, cell_h * 2), Image.Resampling.NEAREST) for f in all_anim_frames]
    gif_frames[0].save(
        out_dir / f"{name}_preview.gif",
        save_all=True,
        append_images=gif_frames[1:],
        duration=duration_ms,
        loop=0,
        disposal=2,
    )

    qa = Image.new("RGBA", (sheet.width * 2, sheet.height * 2), (28, 32, 44, 255))
    qa_draw = ImageDraw.Draw(qa)
    sheet_2x = sheet.resize((sheet.width * 2, sheet.height * 2), Image.Resampling.NEAREST)
    qa.paste(sheet_2x, (0, 0), sheet_2x)
    for r_idx in range(n_rows):
        base_y = (r_idx + 1) * cell_h * 2 - 4
        qa_draw.line([(0, base_y), (qa.width, base_y)], fill=(255, 96, 112, 180), width=1)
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
    ap = argparse.ArgumentParser(description="Sprite Sheet Forge — Slice, Chroma-Clean, Register & Pack Game Atlases")
    sub = ap.add_subparsers(dest="cmd", required=True)

    p_clean = sub.add_parser("chroma-clean", help="Remove chroma/solid background while preserving 1px dark outlines")
    p_clean.add_argument("--in", dest="inp", required=True)
    p_clean.add_argument("--out", required=True)
    p_clean.add_argument("--key", choices=["auto", "green", "magenta"], default="auto")
    p_clean.add_argument("--tol", type=float, default=36.0)

    p_pack = sub.add_parser("slice-and-pack", help="Slice grid/row sprite sheet, chroma-clean, register feet baseline, unify palette, and export engine atlases")
    p_pack.add_argument("--in", dest="inp", required=True, help="Input multi-row sprite sheet PNG or folder of frame PNGs")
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
    if args.cmd == "chroma-clean":
        res = chroma_clean_rgba(Image.open(args.inp), args.key, args.tol)
        Path(args.out).parent.mkdir(parents=True, exist_ok=True)
        res.save(args.out, "PNG")
        print(json.dumps({"status": "ok", "out": args.out, "size": list(res.size)}))
    elif args.cmd == "slice-and-pack":
        inp = Path(args.inp)
        tag_list = [t.strip() for t in args.tags.split(",") if t.strip()]
        raw_rows: list[tuple[str, list[Image.Image]]] = []
        if inp.is_dir():
            files = sorted([p for p in inp.iterdir() if p.suffix.lower() in (".png", ".webp")])
            frames = [Image.open(p).convert("RGBA") for p in files]
            if args.key != "none":
                frames = [chroma_clean_rgba(f, args.key) for f in frames]
            frames = [register_frame(f, args.cell_w, args.cell_h, args.anchor) for f in frames]
            if args.colors > 0:
                frames = unify_palette_frames(frames, args.colors)
            raw_rows.append((tag_list[0] if tag_list else "anim", frames))
        else:
            sheet = Image.open(inp).convert("RGBA")
            if args.key != "none":
                sheet = chroma_clean_rgba(sheet, args.key)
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
