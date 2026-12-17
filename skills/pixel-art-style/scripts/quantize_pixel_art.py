#!/usr/bin/env python3
"""
Deterministic Pixel-Art Grid Downscaler, Alpha Hardener & Hex Palette Quantizer.
Uses Pillow (PIL) when available, with a zero-dependency pure-Python 8-bit RGBA PNG fallback.
"""
import argparse
import json
from pathlib import Path
import struct
import sys
import zlib


def parse_hex(hex_str: str) -> tuple[int, int, int]:
    h = hex_str.strip().lstrip("#")
    if len(h) != 6:
        raise ValueError(f"Invalid hex color: {hex_str}")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def nearest_color(r: int, g: int, b: int, palette: list[tuple[int, int, int]]) -> tuple[int, int, int]:
    best = palette[0]
    best_dist = 10**12
    for pr, pg, pb in palette:
        # Perceptual redmean-weighted RGB distance
        rmean = (r + pr) // 2
        dr, dg, db = r - pr, g - pg, b - pb
        dist = (((512 + rmean) * dr * dr) >> 8) + 4 * dg * dg + (((767 - rmean) * db * db) >> 8)
        if dist < best_dist:
            best_dist = dist
            best = (pr, pg, pb)
    return best


def read_rgba_png_pure(path: Path) -> tuple[int, int, bytearray]:
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("Not a valid PNG file")
    pos = 8
    width = height = 0
    idat = bytearray()
    while pos < len(data):
        length, ctype = struct.unpack(">I4s", data[pos:pos + 8])
        chunk = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if ctype == b"IHDR":
            width, height, bit_depth, color_type, _, _, interlace = struct.unpack(">IIBBBBB", chunk)
            if bit_depth != 8 or color_type not in (2, 6) or interlace != 0:
                raise RuntimeError("Pure fallback supports non-interlaced 8-bit RGB/RGBA PNG; install Pillow for indexed/16-bit images.")
            channels = 4 if color_type == 6 else 3
        elif ctype == b"IDAT":
            idat.extend(chunk)
        elif ctype == b"IEND":
            break
    raw = zlib.decompress(bytes(idat))
    stride = width * channels
    pixels = bytearray(width * height * 4)
    prev_row = bytearray(stride)
    idx = 0
    for y in range(height):
        ftype = raw[idx]
        idx += 1
        row = bytearray(raw[idx:idx + stride])
        idx += stride
        if ftype == 1:
            for i in range(channels, stride):
                row[i] = (row[i] + row[i - channels]) & 0xFF
        elif ftype == 2:
            for i in range(stride):
                row[i] = (row[i] + prev_row[i]) & 0xFF
        elif ftype == 3:
            for i in range(stride):
                left = row[i - channels] if i >= channels else 0
                row[i] = (row[i] + ((left + prev_row[i]) >> 1)) & 0xFF
        elif ftype == 4:
            for i in range(stride):
                a = row[i - channels] if i >= channels else 0
                b = prev_row[i]
                c = prev_row[i - channels] if i >= channels else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                row[i] = (row[i] + pr) & 0xFF
        prev_row = row
        out_base = y * width * 4
        if channels == 4:
            pixels[out_base:out_base + width * 4] = row
        else:
            for x in range(width):
                pixels[out_base + x * 4:out_base + x * 4 + 4] = bytes((row[x * 3], row[x * 3 + 1], row[x * 3 + 2], 255))
    return width, height, pixels


def write_rgba_png_pure(path: Path, width: int, height: int, pixels: bytearray) -> None:
    def chunk(ctype: bytes, body: bytes) -> bytes:
        crc = zlib.crc32(ctype + body) & 0xFFFFFFFF
        return struct.pack(">I", len(body)) + ctype + body + struct.pack(">I", crc)

    raw_rows = bytearray()
    stride = width * 4
    for y in range(height):
        raw_rows.append(0)
        raw_rows.extend(pixels[y * stride:(y + 1) * stride])
    png = bytearray(b"\x89PNG\r\n\x1a\n")
    png.extend(chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)))
    png.extend(chunk(b"IDAT", zlib.compress(bytes(raw_rows), 9)))
    png.extend(chunk(b"IEND", b""))
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(bytes(png))


def process_pixels(src_w: int, src_h: int, src: bytearray, dst_w: int, dst_h: int,
                   alpha_cutoff: int, palette: list[tuple[int, int, int]] | None) -> bytearray:
    out = bytearray(dst_w * dst_h * 4)
    for y in range(dst_h):
        sy = min(src_h - 1, int((y + 0.5) * src_h / dst_h))
        for x in range(dst_w):
            sx = min(src_w - 1, int((x + 0.5) * src_w / dst_w))
            si = (sy * src_w + sx) * 4
            di = (y * dst_w + x) * 4
            r, g, b, a = src[si], src[si + 1], src[si + 2], src[si + 3]
            if a < alpha_cutoff:
                out[di:di + 4] = b"\x00\x00\x00\x00"
            else:
                if palette:
                    r, g, b = nearest_color(r, g, b, palette)
                out[di:di + 4] = bytes((r, g, b, 255))
    return out


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--width", type=int, help="Target pixel grid width (default: keep input width)")
    parser.add_argument("--height", type=int, help="Target pixel grid height (default: keep input height)")
    parser.add_argument("--alpha-threshold", type=int, default=128, help="Alpha cutoff for hard 1-bit pixel edges")
    parser.add_argument("--palette", help="Named palette in --palette-file or comma-separated hex list")
    parser.add_argument("--palette-file", type=Path, default=Path(__file__).resolve().parent.parent / "references" / "palettes.json")
    args = parser.parse_args()

    palette = None
    if args.palette:
        if args.palette_file.exists():
            presets = json.loads(args.palette_file.read_text("utf-8"))
            if args.palette in presets:
                palette = [parse_hex(c) for c in presets[args.palette]]
        if palette is None:
            palette = [parse_hex(c) for c in args.palette.split(",") if c.strip()]

    try:
        from PIL import Image  # type: ignore
        img = Image.open(args.input).convert("RGBA")
        src_w, src_h = img.size
        src_bytes = bytearray(img.tobytes())
        use_pil = True
    except ImportError:
        src_w, src_h, src_bytes = read_rgba_png_pure(args.input)
        use_pil = False

    dst_w = args.width or src_w
    dst_h = args.height or src_h
    out_bytes = process_pixels(src_w, src_h, src_bytes, dst_w, dst_h, args.alpha_threshold, palette)

    if use_pil:
        from PIL import Image  # type: ignore
        args.output.parent.mkdir(parents=True, exist_ok=True)
        Image.frombytes("RGBA", (dst_w, dst_h), bytes(out_bytes)).save(args.output, "PNG")
    else:
        write_rgba_png_pure(args.output, dst_w, dst_h, out_bytes)

    print(json.dumps({
        "input": str(args.input),
        "output": str(args.output),
        "source_size": [src_w, src_h],
        "target_size": [dst_w, dst_h],
        "palette_colors": len(palette) if palette else "unrestricted",
        "alpha_threshold": args.alpha_threshold,
    }))


if __name__ == "__main__":
    main()
