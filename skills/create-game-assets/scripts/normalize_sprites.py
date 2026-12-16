#!/usr/bin/env python3
"""
Deterministic 2D Sprite Family Normalizer.
Trims transparent margins, strips semi-transparent edge halos, scales subject proportionally
to --subject-height, and plants the bottom-center foot pixel at (canvas_w/2, canvas_h - bottom_pad).
Supports Pillow (PIL) with a pure-Python 8-bit RGBA PNG fallback.
"""
import argparse
import json
from pathlib import Path
import struct
import zlib


def read_rgba_png(path: Path) -> tuple[int, int, bytearray]:
    try:
        from PIL import Image  # type: ignore
        im = Image.open(path).convert("RGBA")
        return im.width, im.height, bytearray(im.tobytes())
    except ImportError:
        data = path.read_bytes()
        if data[:8] != b"\x89PNG\r\n\x1a\n":
            raise ValueError(f"{path} is not a PNG file")
        pos = 8
        w = h = channels = 0
        idat = bytearray()
        while pos < len(data):
            ln, ctype = struct.unpack(">I4s", data[pos:pos + 8])
            chunk = data[pos + 8:pos + 8 + ln]
            pos += 12 + ln
            if ctype == b"IHDR":
                w, h, bd, ct, _, _, il = struct.unpack(">IIBBBBB", chunk)
                if bd != 8 or ct not in (2, 6) or il != 0:
                    raise RuntimeError("Install Pillow for indexed/16-bit PNGs")
                channels = 4 if ct == 6 else 3
            elif ctype == b"IDAT":
                idat.extend(chunk)
            elif ctype == b"IEND":
                break
        raw = zlib.decompress(bytes(idat))
        stride = w * channels
        out = bytearray(w * h * 4)
        prev = bytearray(stride)
        idx = 0
        for y in range(h):
            ft = raw[idx]
            idx += 1
            row = bytearray(raw[idx:idx + stride])
            idx += stride
            if ft == 1:
                for i in range(channels, stride):
                    row[i] = (row[i] + row[i - channels]) & 0xFF
            elif ft == 2:
                for i in range(stride):
                    row[i] = (row[i] + prev[i]) & 0xFF
            elif ft == 3:
                for i in range(stride):
                    left = row[i - channels] if i >= channels else 0
                    row[i] = (row[i] + ((left + prev[i]) >> 1)) & 0xFF
            elif ft == 4:
                for i in range(stride):
                    a = row[i - channels] if i >= channels else 0
                    b = prev[i]
                    c = prev[i - channels] if i >= channels else 0
                    p = a + b - c
                    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                    pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                    row[i] = (row[i] + pr) & 0xFF
            prev = row
            base = y * w * 4
            if channels == 4:
                out[base:base + w * 4] = row
            else:
                for x in range(w):
                    out[base + x * 4:base + x * 4 + 4] = bytes((row[x * 3], row[x * 3 + 1], row[x * 3 + 2], 255))
        return w, h, out


def write_rgba_png(path: Path, w: int, h: int, buf: bytearray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    try:
        from PIL import Image  # type: ignore
        Image.frombytes("RGBA", (w, h), bytes(buf)).save(path, "PNG")
        return
    except ImportError:
        pass

    def chunk(ct: bytes, body: bytes) -> bytes:
        crc = zlib.crc32(ct + body) & 0xFFFFFFFF
        return struct.pack(">I", len(body)) + ct + body + struct.pack(">I", crc)

    rows = bytearray()
    for y in range(h):
        rows.append(0)
        rows.extend(buf[y * w * 4:(y + 1) * w * 4])
    png = bytearray(b"\x89PNG\r\n\x1a\n")
    png.extend(chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)))
    png.extend(chunk(b"IDAT", zlib.compress(bytes(rows), 9)))
    png.extend(chunk(b"IEND", b""))
    path.write_bytes(bytes(png))


def normalize_one(path: Path, out_path: Path, canvas_w: int, canvas_h: int, subject_h: int, bottom_pad: int, alpha_min: int) -> dict:
    w, h, px = read_rgba_png(path)
    min_x, min_y, max_x, max_y = w, h, -1, -1
    for y in range(h):
        for x in range(w):
            i = (y * w + x) * 4
            if px[i + 3] < alpha_min:
                px[i:i + 4] = b"\x00\x00\x00\x00"
            else:
                if x < min_x: min_x = x
                if x > max_x: max_x = x
                if y < min_y: min_y = y
                if y > max_y: max_y = y

    canvas = bytearray(canvas_w * canvas_h * 4)
    if max_x < min_x or max_y < min_y:
        write_rgba_png(out_path, canvas_w, canvas_h, canvas)
        return {"file": out_path.name, "empty": True}

    crop_w = max_x - min_x + 1
    crop_h = max_y - min_y + 1
    scale = min(subject_h / crop_h, (canvas_w - 4) / crop_w)
    dst_w = max(1, int(round(crop_w * scale)))
    dst_h = max(1, int(round(crop_h * scale)))

    offset_x = (canvas_w - dst_w) // 2
    offset_y = canvas_h - bottom_pad - dst_h

    for dy in range(dst_h):
        sy = min_y + min(crop_h - 1, int((dy + 0.5) * crop_h / dst_h))
        ty = offset_y + dy
        if ty < 0 or ty >= canvas_h:
            continue
        for dx in range(dst_w):
            sx = min_x + min(crop_w - 1, int((dx + 0.5) * crop_w / dst_w))
            tx = offset_x + dx
            if tx < 0 or tx >= canvas_w:
                continue
            si = (sy * w + sx) * 4
            ti = (ty * canvas_w + tx) * 4
            canvas[ti:ti + 4] = px[si:si + 4]

    write_rgba_png(out_path, canvas_w, canvas_h, canvas)
    return {
        "file": out_path.name,
        "canvas": [canvas_w, canvas_h],
        "subjectBox": [offset_x, offset_y, dst_w, dst_h],
        "feetAnchor": {"x": 0.5, "y": round((canvas_h - bottom_pad) / canvas_h, 4)},
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path, help="Input PNG file or directory of PNGs")
    parser.add_argument("output", type=Path, help="Output PNG file or directory")
    parser.add_argument("--canvas", default="128x128", help="Uniform output frame WxH, e.g. 128x128")
    parser.add_argument("--subject-height", type=int, default=96, help="Target rendered character/prop height in px")
    parser.add_argument("--bottom-pad", type=int, default=4, help="Pixels from bottom edge to planted feet")
    parser.add_argument("--alpha-cutoff", type=int, default=48, help="Strip faint cutout halo pixels below this alpha")
    args = parser.parse_args()

    cw, ch = (int(v) for v in args.canvas.lower().split("x"))
    files = [args.input] if args.input.is_file() else sorted(args.input.glob("*.png"))
    results = []
    for f in files:
        target = args.output if args.input.is_file() and args.output.suffix.lower() == ".png" else args.output / f.name
        results.append(normalize_one(f, target, cw, ch, args.subject_height, args.bottom_pad, args.alpha_cutoff))

    out_dir = args.output.parent if args.output.suffix.lower() == ".png" else args.output
    out_dir.mkdir(parents=True, exist_ok=True)
    manifest_path = out_dir / "manifest.json"
    manifest_path.write_text(json.dumps({"sprites": results}, indent=2), "utf-8")
    print(json.dumps({"processed": len(results), "manifest": str(manifest_path)}, indent=2))


if __name__ == "__main__":
    main()
