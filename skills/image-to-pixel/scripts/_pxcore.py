#!/usr/bin/env python3
"""
Zero-dependency pure-Python 3 stdlib RGBA pixel image & GIF89a codec (`zlib`, `struct`, `math`).
Automatically uses `PIL` (`Pillow`) for multi-format I/O if available, and falls back cleanly
to native pure-Python PNG decode/encode, GIF89a LZW encode, and macOS `/usr/bin/sips` (or `ffmpeg`)
format conversion when `Pillow` / `numpy` are not installed.
"""
from __future__ import annotations
import math
import os
import shutil
import struct
import subprocess
import tempfile
import zlib
from pathlib import Path

try:
    from PIL import Image as _PILImage, ImageSequence as _PILSeq  # type: ignore
    HAS_PIL = True
except Exception:
    _PILImage = None
    _PILSeq = None
    HAS_PIL = False


# ---------------------------------------------------------------------------
# Low-level Pure-Python PNG Reader & Writer (8-bit RGB/RGBA/Palette/Gray)
# ---------------------------------------------------------------------------

def _paeth(a: int, b: int, c: int) -> int:
    p = a + b - c
    pa = abs(p - a)
    pb = abs(p - b)
    pc = abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    if pb <= pc:
        return b
    return c


def read_png_pure(data: bytes) -> tuple[int, int, bytearray]:
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("Not a PNG file")
    pos = 8
    w = h = bit_depth = color_type = interlace = 0
    plte: bytes = b""
    trns: bytes = b""
    idat = bytearray()
    while pos < len(data):
        length = struct.unpack(">I", data[pos : pos + 4])[0]
        ctype = data[pos + 4 : pos + 8]
        chunk = data[pos + 8 : pos + 8 + length]
        pos += 12 + length
        if ctype == b"IHDR":
            w, h, bit_depth, color_type, _, _, interlace = struct.unpack(">IIBBBBB", chunk)
        elif ctype == b"PLTE":
            plte = chunk
        elif ctype == b"tRNS":
            trns = chunk
        elif ctype == b"IDAT":
            idat.extend(chunk)
        elif ctype == b"IEND":
            break

    if interlace != 0 or bit_depth != 8:
        raise ValueError(f"Unsupported PNG mode (bit_depth={bit_depth}, interlace={interlace})")

    channels = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[color_type]
    bpp = channels
    stride = w * bpp
    raw = zlib.decompress(bytes(idat))

    recon = bytearray(h * stride)
    src = 0
    for y in range(h):
        ftype = raw[src]
        src += 1
        row_out = y * stride
        prev_out = (y - 1) * stride
        if ftype == 0:
            recon[row_out : row_out + stride] = raw[src : src + stride]
        elif ftype == 1:
            for i in range(stride):
                left = recon[row_out + i - bpp] if i >= bpp else 0
                recon[row_out + i] = (raw[src + i] + left) & 0xFF
        elif ftype == 2:
            if y == 0:
                recon[row_out : row_out + stride] = raw[src : src + stride]
            else:
                for i in range(stride):
                    recon[row_out + i] = (raw[src + i] + recon[prev_out + i]) & 0xFF
        elif ftype == 3:
            for i in range(stride):
                left = recon[row_out + i - bpp] if i >= bpp else 0
                up = recon[prev_out + i] if y > 0 else 0
                recon[row_out + i] = (raw[src + i] + ((left + up) >> 1)) & 0xFF
        elif ftype == 4:
            for i in range(stride):
                left = recon[row_out + i - bpp] if i >= bpp else 0
                up = recon[prev_out + i] if y > 0 else 0
                upleft = recon[prev_out + i - bpp] if (y > 0 and i >= bpp) else 0
                recon[row_out + i] = (raw[src + i] + _paeth(left, up, upleft)) & 0xFF
        else:
            raise ValueError(f"Unknown PNG filter {ftype}")
        src += stride

    if color_type == 6:
        return w, h, recon

    rgba = bytearray(w * h * 4)
    if color_type == 2:
        for i in range(w * h):
            rgba[i * 4 : i * 4 + 3] = recon[i * 3 : i * 3 + 3]
            rgba[i * 4 + 3] = 255
    elif color_type == 3:
        pal_lut = []
        n_pal = len(plte) // 3
        for idx in range(256):
            if idx < n_pal:
                r, g, b = plte[idx * 3], plte[idx * 3 + 1], plte[idx * 3 + 2]
                a = trns[idx] if idx < len(trns) else 255
                pal_lut.append(bytes((r, g, b, a)))
            else:
                pal_lut.append(b"\x00\x00\x00\xff")
        for i in range(w * h):
            rgba[i * 4 : i * 4 + 4] = pal_lut[recon[i]]
    elif color_type == 0:
        trns_val = struct.unpack(">H", trns[:2])[0] & 0xFF if len(trns) >= 2 else -1
        for i in range(w * h):
            v = recon[i]
            rgba[i * 4] = rgba[i * 4 + 1] = rgba[i * 4 + 2] = v
            rgba[i * 4 + 3] = 0 if v == trns_val else 255
    elif color_type == 4:
        for i in range(w * h):
            v = recon[i * 2]
            rgba[i * 4] = rgba[i * 4 + 1] = rgba[i * 4 + 2] = v
            rgba[i * 4 + 3] = recon[i * 2 + 1]
    return w, h, rgba


def write_png_rgba(path: str | Path, w: int, h: int, rgba: bytes | bytearray) -> None:
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    if HAS_PIL:
        _PILImage.frombytes("RGBA", (w, h), bytes(rgba)).save(path, "PNG")
        return

    def _chunk(tag: bytes, body: bytes) -> bytes:
        crc = zlib.crc32(tag + body) & 0xFFFFFFFF
        return struct.pack(">I", len(body)) + tag + body + struct.pack(">I", crc)

    stride = w * 4
    raw = bytearray((stride + 1) * h)
    for y in range(h):
        dst = y * (stride + 1)
        raw[dst] = 0
        raw[dst + 1 : dst + 1 + stride] = rgba[y * stride : (y + 1) * stride]

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), 6)
    png = b"\x89PNG\r\n\x1a\n" + _chunk(b"IHDR", ihdr) + _chunk(b"IDAT", idat) + _chunk(b"IEND", b"")
    path.write_bytes(png)


def _convert_via_system_tool(src: Path) -> tuple[int, int, bytearray]:
    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
        tmp_png = Path(tf.name)
    try:
        sips = shutil.which("sips") or ("/usr/bin/sips" if os.path.exists("/usr/bin/sips") else None)
        if sips:
            subprocess.run([sips, "-s", "format", "png", str(src), "--out", str(tmp_png)],
                           check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            return read_png_pure(tmp_png.read_bytes())
        ffmpeg = shutil.which("ffmpeg")
        if ffmpeg:
            subprocess.run([ffmpeg, "-y", "-i", str(src), "-frames:v", "1", str(tmp_png)],
                           check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            return read_png_pure(tmp_png.read_bytes())
        raise RuntimeError(f"Cannot decode {src.suffix} without Pillow, sips, or ffmpeg")
    finally:
        tmp_png.unlink(missing_ok=True)


def load_rgba(path: str | Path) -> tuple[int, int, bytearray]:
    p = Path(path)
    if HAS_PIL:
        im = _PILImage.open(p).convert("RGBA")
        return im.width, im.height, bytearray(im.tobytes())
    data = p.read_bytes()
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        try:
            return read_png_pure(data)
        except ValueError:
            return _convert_via_system_tool(p)
    return _convert_via_system_tool(p)


def load_frames_rgba(path: str | Path) -> tuple[list[tuple[int, int, bytearray]], list[int]]:
    p = Path(path)
    if HAS_PIL:
        im = _PILImage.open(p)
        if getattr(im, "is_animated", False) and p.suffix.lower() == ".gif":
            frames, durs = [], []
            for f in _PILSeq.Iterator(im):
                durs.append(int(f.info.get("duration", 100)))
                c = f.convert("RGBA")
                frames.append((c.width, c.height, bytearray(c.tobytes())))
            return frames, durs
        c = im.convert("RGBA")
        return [(c.width, c.height, bytearray(c.tobytes()))], [100]
    w, h, buf = load_rgba(p)
    return [(w, h, buf)], [100]


# ---------------------------------------------------------------------------
# Pure-Python GIF89a Animated Writer (LZW + Global Color Table + Transparency)
# ---------------------------------------------------------------------------

def _lzw_encode(indices: bytes | bytearray, min_code_size: int = 8) -> bytes:
    clear_code = 1 << min_code_size
    end_code = clear_code + 1
    next_code = end_code + 1
    code_size = min_code_size + 1

    out_bytes = bytearray()
    bit_buf = 0
    bit_cnt = 0

    def emit(code: int, width: int) -> None:
        nonlocal bit_buf, bit_cnt
        bit_buf |= code << bit_cnt
        bit_cnt += width
        while bit_cnt >= 8:
            out_bytes.append(bit_buf & 0xFF)
            bit_buf >>= 8
            bit_cnt -= 8

    emit(clear_code, code_size)
    table: dict[tuple[int, int], int] = {}
    if not indices:
        emit(end_code, code_size)
    else:
        prefix = indices[0]
        for k in indices[1:]:
            pair = (prefix, k)
            if pair in table:
                prefix = table[pair]
            else:
                emit(prefix, code_size)
                if next_code < 4096:
                    table[pair] = next_code
                    next_code += 1
                    if next_code > (1 << code_size) and code_size < 12:
                        code_size += 1
                else:
                    emit(clear_code, code_size)
                    table.clear()
                    next_code = end_code + 1
                    code_size = min_code_size + 1
                prefix = k
        emit(prefix, code_size)
        emit(end_code, code_size)

    if bit_cnt > 0:
        out_bytes.append(bit_buf & 0xFF)

    blocks = bytearray([min_code_size])
    for i in range(0, len(out_bytes), 255):
        chunk = out_bytes[i : i + 255]
        blocks.append(len(chunk))
        blocks.extend(chunk)
    blocks.append(0)
    return bytes(blocks)


def write_gif_rgba(
    path: str | Path,
    frames: list[tuple[int, int, bytes | bytearray]],
    durations_ms: int | list[int] = 100,
) -> None:
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    if not frames:
        return
    if isinstance(durations_ms, int):
        durs = [durations_ms] * len(frames)
    else:
        durs = list(durations_ms)

    if HAS_PIL:
        pil_frames = [_PILImage.frombytes("RGBA", (w, h), bytes(buf)) for w, h, buf in frames]
        pil_frames[0].save(
            path,
            save_all=True,
            append_images=pil_frames[1:],
            duration=durs if len(durs) > 1 else durs[0],
            loop=0,
            disposal=2,
        )
        return

    w0, h0, _ = frames[0]
    # Build shared palette of <= 255 opaque colors (slot 255 = transparent)
    sampled: list[tuple[int, int, int]] = []
    seen_exact: set[tuple[int, int, int]] = set()
    for fw, fh, buf in frames:
        step = max(1, (fw * fh) // 4096)
        for i in range(0, fw * fh, step):
            if buf[i * 4 + 3] >= 128:
                c = (buf[i * 4], buf[i * 4 + 1], buf[i * 4 + 2])
                if len(seen_exact) <= 255:
                    seen_exact.add(c)
                sampled.append(c)

    if not sampled:
        pal = [(0, 0, 0)]
    elif len(seen_exact) <= 255:
        pal = sorted(seen_exact)
    else:
        pal = median_cut_rgb(sampled, 255)

    gct = bytearray(256 * 3)
    for idx, (r, g, b) in enumerate(pal[:255]):
        gct[idx * 3] = r
        gct[idx * 3 + 1] = g
        gct[idx * 3 + 2] = b
    trans_idx = 255

    gif = bytearray()
    gif.extend(b"GIF89a")
    gif.extend(struct.pack("<HHBBB", w0, h0, 0xF7, trans_idx, 0))
    gif.extend(gct)
    # NETSCAPE2.0 infinite loop
    gif.extend(b"\x21\xFF\x0BNETSCAPE2.0\x03\x01\x00\x00\x00")

    cache: dict[int, int] = {}
    n_pal = len(pal[:255])

    for (fw, fh, buf), dur in zip(frames, durs):
        cs = max(2, int(round(dur / 10.0)))
        # Graphic Control Extension: disposal=2 (restore to bg), transparent=1
        gif.extend(struct.pack("<BBBBHB", 0x21, 0xF9, 4, 0x09, cs, trans_idx) + b"\x00")
        gif.extend(struct.pack("<BHHHHB", 0x2C, 0, 0, fw, fh, 0))
        idx_buf = bytearray(fw * fh)
        for p in range(fw * fh):
            o = p * 4
            if buf[o + 3] < 128:
                idx_buf[p] = trans_idx
            else:
                r, g, b = buf[o], buf[o + 1], buf[o + 2]
                key = (r << 16) | (g << 8) | b
                hit = cache.get(key)
                if hit is None:
                    best_i = 0
                    best_d = 1 << 30
                    for pi in range(n_pal):
                        pr, pg, pb = pal[pi]
                        d = (r - pr) ** 2 + (g - pg) ** 2 + (b - pb) ** 2
                        if d < best_d:
                            best_d = d
                            best_i = pi
                            if d == 0:
                                break
                    cache[key] = best_i
                    hit = best_i
                idx_buf[p] = hit
        gif.extend(_lzw_encode(idx_buf, 8))

    gif.append(0x3B)
    path.write_bytes(bytes(gif))


# ---------------------------------------------------------------------------
# Pure-Python Resize, Median-Cut Quantizer & Pixel Ops
# ---------------------------------------------------------------------------

def resize_nearest(w: int, h: int, rgba: bytes | bytearray, nw: int, nh: int) -> bytearray:
    if nw == w and nh == h:
        return bytearray(rgba)
    out = bytearray(nw * nh * 4)
    x_map = [min(w - 1, (x * w) // nw) * 4 for x in range(nw)]
    for ny in range(nh):
        sy = min(h - 1, (ny * h) // nh)
        row_src = sy * w * 4
        row_dst = ny * nw * 4
        for nx in range(nw):
            s = row_src + x_map[nx]
            d = row_dst + nx * 4
            out[d : d + 4] = rgba[s : s + 4]
    return out


def resize_bilinear(w: int, h: int, rgba: bytes | bytearray, nw: int, nh: int) -> bytearray:
    if nw == w and nh == h:
        return bytearray(rgba)
    if HAS_PIL:
        im = _PILImage.frombytes("RGBA", (w, h), bytes(rgba))
        res = im.resize((nw, nh), _PILImage.Resampling.BILINEAR)
        return bytearray(res.tobytes())
    out = bytearray(nw * nh * 4)
    sx_ratio = w / nw
    sy_ratio = h / nh
    x_coords = []
    for nx in range(nw):
        fx = (nx + 0.5) * sx_ratio - 0.5
        x0 = max(0, min(w - 1, int(math.floor(fx))))
        x1 = min(w - 1, x0 + 1)
        wx = max(0.0, min(1.0, fx - x0))
        x_coords.append((x0 * 4, x1 * 4, 1.0 - wx, wx))
    stride = w * 4
    for ny in range(nh):
        fy = (ny + 0.5) * sy_ratio - 0.5
        y0 = max(0, min(h - 1, int(math.floor(fy))))
        y1 = min(h - 1, y0 + 1)
        wy = max(0.0, min(1.0, fy - y0))
        wy0 = 1.0 - wy
        r0 = y0 * stride
        r1 = y1 * stride
        dst_row = ny * nw * 4
        for nx, (ox0, ox1, wx0, wx1) in enumerate(x_coords):
            w00 = wx0 * wy0
            w10 = wx1 * wy0
            w01 = wx0 * wy
            w11 = wx1 * wy
            p00 = r0 + ox0
            p10 = r0 + ox1
            p01 = r1 + ox0
            p11 = r1 + ox1
            d = dst_row + nx * 4
            for c in range(4):
                v = rgba[p00 + c] * w00 + rgba[p10 + c] * w10 + rgba[p01 + c] * w01 + rgba[p11 + c] * w11
                out[d + c] = max(0, min(255, int(v + 0.5)))
    return out


def median_cut_rgb(pixels: list[tuple[int, int, int]], max_colors: int) -> list[tuple[int, int, int]]:
    if not pixels:
        return [(0, 0, 0)]
    if len(pixels) > 24000:
        step = len(pixels) // 24000
        pixels = pixels[::step]
    uniq = list(set(pixels))
    if len(uniq) <= max_colors:
        return uniq

    boxes: list[list[tuple[int, int, int]]] = [pixels]
    while len(boxes) < max_colors:
        best_idx = -1
        best_span = -1
        best_ch = 0
        for idx, b in enumerate(boxes):
            if len(b) <= 1:
                continue
            r_vals = [p[0] for p in b]
            g_vals = [p[1] for p in b]
            b_vals = [p[2] for p in b]
            spans = (max(r_vals) - min(r_vals), max(g_vals) - min(g_vals), max(b_vals) - min(b_vals))
            mspan = max(spans)
            if mspan > best_span:
                best_span = mspan
                best_idx = idx
                best_ch = spans.index(mspan)
        if best_idx < 0 or best_span <= 0:
            break
        target = boxes.pop(best_idx)
        target.sort(key=lambda p: p[best_ch])
        mid = len(target) // 2
        boxes.append(target[:mid])
        boxes.append(target[mid:])

    palette: list[tuple[int, int, int]] = []
    for b in boxes:
        if not b:
            continue
        n = len(b)
        sr = sum(p[0] for p in b)
        sg = sum(p[1] for p in b)
        sb = sum(p[2] for p in b)
        palette.append((int(round(sr / n)), int(round(sg / n)), int(round(sb / n))))
    return palette or [(0, 0, 0)]


def quantize_rgba_buf(w: int, h: int, rgba: bytes | bytearray, max_colors: int) -> bytearray:
    opaque: list[tuple[int, int, int]] = []
    for i in range(0, w * h * 4, 4):
        if rgba[i + 3] >= 128:
            opaque.append((rgba[i], rgba[i + 1], rgba[i + 2]))
    if not opaque:
        return bytearray(w * h * 4)
    pal = median_cut_rgb(opaque, max_colors)
    out = bytearray(w * h * 4)
    cache: dict[int, tuple[int, int, int]] = {}
    for i in range(0, w * h * 4, 4):
        if rgba[i + 3] < 128:
            continue
        r, g, b = rgba[i], rgba[i + 1], rgba[i + 2]
        key = (r << 16) | (g << 8) | b
        hit = cache.get(key)
        if hit is None:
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
            hit = best
        out[i], out[i + 1], out[i + 2], out[i + 3] = hit[0], hit[1], hit[2], 255
    return out


# ---------------------------------------------------------------------------
# Lightweight PIL Fallback Shim for `pixel-art-studio` when Pillow is absent
# ---------------------------------------------------------------------------

_FONT_5X7: dict[str, tuple[int, ...]] = {
    " ": (0, 0, 0, 0, 0),
    "!": (0, 0, 95, 0, 0),
    "-": (8, 8, 8, 8, 8),
    ".": (0, 96, 96, 0, 0),
    ":": (0, 54, 54, 0, 0),
    "/": (32, 16, 8, 4, 2),
    "_": (64, 64, 64, 64, 64),
    "(": (0, 28, 34, 65, 0),
    ")": (0, 65, 34, 28, 0),
    "x": (68, 40, 16, 40, 68),
    "@": (62, 65, 93, 85, 30),
    "#": (20, 127, 20, 127, 20),
    "%": (35, 19, 8, 100, 98),
}
for _i, _cols in enumerate([
    (62, 81, 73, 69, 62), (0, 66, 127, 64, 0), (66, 97, 81, 73, 70), (33, 65, 69, 75, 49),
    (24, 20, 18, 127, 16), (39, 69, 69, 69, 57), (60, 74, 73, 73, 48), (1, 113, 9, 5, 3),
    (54, 73, 73, 73, 54), (6, 73, 73, 41, 30),
]):
    _FONT_5X7[str(_i)] = _cols
for _ch, _cols in zip("ABCDEFGHIJKLMNOPQRSTUVWXYZ", [
    (126,17,17,17,126),(127,73,73,73,54),(62,65,65,65,34),(127,65,65,34,28),(127,73,73,73,65),
    (127,9,9,9,1),(62,65,73,73,122),(127,8,8,8,127),(0,65,127,65,0),(32,64,65,63,1),
    (127,8,20,34,65),(127,64,64,64,64),(127,2,12,2,127),(127,4,8,16,127),(62,65,65,65,62),
    (127,9,9,9,6),(62,65,81,33,94),(127,9,25,41,70),(70,73,73,73,49),(1,1,127,1,1),
    (63,64,64,64,63),(31,32,64,32,31),(63,64,56,64,63),(99,20,8,20,99),(7,8,112,8,7),(97,81,73,69,67),
]):
    _FONT_5X7[_ch] = _cols


class _PixelAccess:
    def __init__(self, img: "ShimImage"):
        self._img = img

    def __getitem__(self, xy: tuple[int, int]) -> tuple[int, ...]:
        return self._img.getpixel(xy)

    def __setitem__(self, xy: tuple[int, int], val: tuple[int, ...]) -> None:
        self._img.putpixel(xy, val)


class ShimImage:
    NEAREST = 0
    BILINEAR = 2
    FLOYDSTEINBERG = 3
    NONE = 0
    FLIP_LEFT_RIGHT = 0
    FLIP_TOP_BOTTOM = 1

    class Resampling:
        NEAREST = 0
        BILINEAR = 2

    class Dither:
        NONE = 0
        FLOYDSTEINBERG = 3

    class Transpose:
        FLIP_LEFT_RIGHT = 0
        FLIP_TOP_BOTTOM = 1

    class Quantize:
        MEDIANCUT = 0

    def __init__(self, mode: str, size: tuple[int, int], buf: bytearray | None = None):
        self.mode = "RGBA" if mode not in ("RGB", "RGBA", "P") else mode
        self.width, self.height = int(size[0]), int(size[1])
        self.size = (self.width, self.height)
        self.info: dict = {}
        self._buf = buf if buf is not None else bytearray(self.width * self.height * 4)

    @staticmethod
    def _norm_color(color, mode: str = "RGBA") -> tuple[int, int, int, int]:
        if color is None:
            return (0, 0, 0, 0)
        if isinstance(color, int):
            return (color & 255, color & 255, color & 255, 255)
        if isinstance(color, str):
            s = color.strip().lstrip("#")
            if len(s) == 3:
                s = "".join(c * 2 for c in s)
            if len(s) == 6:
                s += "ff"
            return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), int(s[6:8], 16))
        t = tuple(int(v) for v in color)
        if len(t) == 3:
            return (t[0], t[1], t[2], 255)
        return (t[0], t[1], t[2], t[3])

    @classmethod
    def new(cls, mode: str, size: tuple[int, int], color=(0, 0, 0, 0)) -> "ShimImage":
        w, h = int(size[0]), int(size[1])
        rgba = cls._norm_color(color, mode)
        buf = bytearray(bytes(rgba) * (w * h))
        return cls(mode, (w, h), buf)

    @classmethod
    def open(cls, fp) -> "ShimImage":
        w, h, buf = load_rgba(fp)
        return cls("RGBA", (w, h), buf)

    def tobytes(self) -> bytes:
        return bytes(self._buf)

    def getdata(self):
        b = self._buf
        if self.mode == "RGB":
            return [(b[i], b[i + 1], b[i + 2]) for i in range(0, len(b), 4)]
        return [(b[i], b[i + 1], b[i + 2], b[i + 3]) for i in range(0, len(b), 4)]

    def putpalette(self, data) -> None:
        self._palette = list(data)

    def getpalette(self) -> list[int]:
        return list(getattr(self, "_palette", [0] * 768))

    def putdata(self, data) -> None:
        pal = getattr(self, "_palette", None)
        idx = 0
        if self.mode == "P" and pal:
            self._p_indices = list(data)
            for pi in data:
                p3 = int(pi) * 3
                self._buf[idx] = pal[p3] if p3 < len(pal) else 0
                self._buf[idx + 1] = pal[p3 + 1] if p3 + 1 < len(pal) else 0
                self._buf[idx + 2] = pal[p3 + 2] if p3 + 2 < len(pal) else 0
                self._buf[idx + 3] = 255
                idx += 4
            return
        for c in data:
            r, g, b, a = self._norm_color(c, self.mode)
            self._buf[idx] = r
            self._buf[idx + 1] = g
            self._buf[idx + 2] = b
            self._buf[idx + 3] = a
            idx += 4

    def copy(self) -> "ShimImage":
        return ShimImage(self.mode, self.size, bytearray(self._buf))

    def convert(self, mode: str) -> "ShimImage":
        cp = self.copy()
        cp.mode = mode
        if mode == "RGB":
            for i in range(3, len(cp._buf), 4):
                cp._buf[i] = 255
        return cp

    def load(self) -> _PixelAccess:
        return _PixelAccess(self)

    def getpixel(self, xy: tuple[int, int]) -> tuple[int, ...]:
        x, y = int(xy[0]), int(xy[1])
        if not (0 <= x < self.width and 0 <= y < self.height):
            return (0, 0, 0, 0)
        o = (y * self.width + x) * 4
        if self.mode == "RGB":
            return (self._buf[o], self._buf[o + 1], self._buf[o + 2])
        return (self._buf[o], self._buf[o + 1], self._buf[o + 2], self._buf[o + 3])

    def putpixel(self, xy: tuple[int, int], color) -> None:
        x, y = int(xy[0]), int(xy[1])
        if 0 <= x < self.width and 0 <= y < self.height:
            o = (y * self.width + x) * 4
            r, g, b, a = self._norm_color(color)
            self._buf[o] = r
            self._buf[o + 1] = g
            self._buf[o + 2] = b
            self._buf[o + 3] = a

    def getbbox(self) -> tuple[int, int, int, int] | None:
        min_x, min_y = self.width, self.height
        max_x, max_y = -1, -1
        w = self.width
        buf = self._buf
        for y in range(self.height):
            row = y * w * 4
            for x in range(w):
                if buf[row + x * 4 + 3] > 0:
                    if x < min_x: min_x = x
                    if x > max_x: max_x = x
                    if y < min_y: min_y = y
                    if y > max_y: max_y = y
        if max_x < min_x:
            return None
        return (min_x, min_y, max_x + 1, max_y + 1)

    def crop(self, box: tuple[int, int, int, int]) -> "ShimImage":
        x0, y0, x1, y1 = [int(v) for v in box]
        cw, ch = max(0, x1 - x0), max(0, y1 - y0)
        out = bytearray(cw * ch * 4)
        for dy in range(ch):
            sy = y0 + dy
            if not (0 <= sy < self.height):
                continue
            for dx in range(cw):
                sx = x0 + dx
                if 0 <= sx < self.width:
                    s = (sy * self.width + sx) * 4
                    d = (dy * cw + dx) * 4
                    out[d : d + 4] = self._buf[s : s + 4]
        return ShimImage(self.mode, (cw, ch), out)

    def resize(self, size: tuple[int, int], resample: int = 0) -> "ShimImage":
        nw, nh = max(1, int(size[0])), max(1, int(size[1]))
        if resample == self.BILINEAR:
            buf = resize_bilinear(self.width, self.height, self._buf, nw, nh)
        else:
            buf = resize_nearest(self.width, self.height, self._buf, nw, nh)
        return ShimImage(self.mode, (nw, nh), buf)

    def transpose(self, method: int) -> "ShimImage":
        w, h = self.width, self.height
        out = bytearray(w * h * 4)
        if method == self.FLIP_LEFT_RIGHT:
            for y in range(h):
                for x in range(w):
                    s = (y * w + x) * 4
                    d = (y * w + (w - 1 - x)) * 4
                    out[d : d + 4] = self._buf[s : s + 4]
        else:
            for y in range(h):
                out[y * w * 4 : (y + 1) * w * 4] = self._buf[(h - 1 - y) * w * 4 : (h - y) * w * 4]
        return ShimImage(self.mode, (w, h), out)

    def paste(self, im, box=(0, 0), mask: "ShimImage | None" = None) -> None:
        if isinstance(im, (tuple, list, int, str)):
            rgba = self._norm_color(im)
            if len(box) == 4:
                x0, y0, x1, y1 = [int(v) for v in box]
            else:
                x0, y0, x1, y1 = int(box[0]), int(box[1]), self.width, self.height
            for y in range(max(0, y0), min(self.height, y1)):
                for x in range(max(0, x0), min(self.width, x1)):
                    o = (y * self.width + x) * 4
                    self._buf[o : o + 4] = bytes(rgba)
            return
        ox, oy = int(box[0]), int(box[1])
        for sy in range(im.height):
            dy = oy + sy
            if not (0 <= dy < self.height):
                continue
            for sx in range(im.width):
                dx = ox + sx
                if not (0 <= dx < self.width):
                    continue
                so = (sy * im.width + sx) * 4
                sr, sg, sb, sa = im._buf[so], im._buf[so + 1], im._buf[so + 2], im._buf[so + 3]
                if mask is not None:
                    ma = mask._buf[so + 3]
                    if ma == 0:
                        continue
                    do = (dy * self.width + dx) * 4
                    if ma == 255:
                        self._buf[do : do + 4] = bytes((sr, sg, sb, sa))
                    else:
                        dr, dg, db, da = self._buf[do : do + 4]
                        t = ma / 255.0
                        self._buf[do] = int(sr * t + dr * (1 - t))
                        self._buf[do + 1] = int(sg * t + dg * (1 - t))
                        self._buf[do + 2] = int(sb * t + db * (1 - t))
                        self._buf[do + 3] = min(255, int(sa * t + da * (1 - t)))
                else:
                    do = (dy * self.width + dx) * 4
                    self._buf[do : do + 4] = bytes((sr, sg, sb, sa))

    def _alpha_comp_inplace(self, im2: "ShimImage", dest=(0, 0), source=(0, 0)) -> None:
        dx0, dy0 = int(dest[0]), int(dest[1])
        sx0, sy0 = int(source[0]), int(source[1])
        b1, b2 = self._buf, im2._buf
        for sy in range(sy0, im2.height):
            dy = dy0 + (sy - sy0)
            if not (0 <= dy < self.height):
                continue
            for sx in range(sx0, im2.width):
                dx = dx0 + (sx - sx0)
                if not (0 <= dx < self.width):
                    continue
                i1 = (dy * self.width + dx) * 4
                i2 = (sy * im2.width + sx) * 4
                sa = b2[i2 + 3]
                if sa == 0:
                    continue
                if sa == 255 or b1[i1 + 3] == 0:
                    b1[i1 : i1 + 4] = b2[i2 : i2 + 4]
                    continue
                a_s = sa / 255.0
                a_d = b1[i1 + 3] / 255.0
                a_o = a_s + a_d * (1.0 - a_s)
                if a_o <= 1e-6:
                    b1[i1 : i1 + 4] = b"\x00\x00\x00\x00"
                else:
                    b1[i1] = int((b2[i2] * a_s + b1[i1] * a_d * (1.0 - a_s)) / a_o + 0.5)
                    b1[i1 + 1] = int((b2[i2 + 1] * a_s + b1[i1 + 1] * a_d * (1.0 - a_s)) / a_o + 0.5)
                    b1[i1 + 2] = int((b2[i2 + 2] * a_s + b1[i1 + 2] * a_d * (1.0 - a_s)) / a_o + 0.5)
                    b1[i1 + 3] = min(255, int(a_o * 255.0 + 0.5))

    class _AlphaCompDual:
        def __get__(self, obj, cls=None):
            if obj is None:
                def _cls_fn(im1: "ShimImage", im2: "ShimImage") -> "ShimImage":
                    out = im1.copy()
                    out._alpha_comp_inplace(im2)
                    return out
                return _cls_fn
            return obj._alpha_comp_inplace

    alpha_composite = _AlphaCompDual()

    def quantize(self, colors: int = 32, method: int = 0, dither: int = 0, palette=None) -> "ShimImage":
        qbuf = quantize_rgba_buf(self.width, self.height, self._buf, colors)
        return ShimImage("RGBA", self.size, qbuf)

    def save(self, fp, format: str | None = None, **kwargs) -> None:
        is_bytes_io = hasattr(fp, "write")
        ext = (format or ("" if is_bytes_io else Path(fp).suffix.lstrip(".")) or "PNG").upper()
        if ext == "GIF":
            extra = kwargs.get("append_images", [])
            t_idx = kwargs.get("transparency", None)
            def _prep_f(f: "ShimImage"):
                if t_idx is not None and hasattr(f, "_p_indices"):
                    b = bytearray(f._buf)
                    for i, pi in enumerate(f._p_indices):
                        if pi == t_idx:
                            b[i * 4 + 3] = 0
                    return (f.width, f.height, b)
                return (f.width, f.height, f._buf)
            all_f = [_prep_f(self)] + [_prep_f(f) for f in extra]
            dur = kwargs.get("duration", 100)
            if is_bytes_io:
                with tempfile.NamedTemporaryFile(suffix=".gif", delete=False) as tf:
                    tp = Path(tf.name)
                try:
                    write_gif_rgba(tp, all_f, dur)
                    fp.write(tp.read_bytes())
                finally:
                    tp.unlink(missing_ok=True)
            else:
                write_gif_rgba(fp, all_f, dur)
        else:
            if is_bytes_io:
                with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
                    tp = Path(tf.name)
                try:
                    write_png_rgba(tp, self.width, self.height, self._buf)
                    fp.write(tp.read_bytes())
                finally:
                    tp.unlink(missing_ok=True)
            else:
                write_png_rgba(fp, self.width, self.height, self._buf)


class _ShimDrawObj:
    def __init__(self, img: ShimImage):
        self.img = img

    def point(self, xy, fill=None) -> None:
        if not xy:
            return
        pts = [xy] if isinstance(xy[0], (int, float)) else xy
        for x, y in pts:
            self.img.putpixel((int(x), int(y)), fill)

    def line(self, xy, fill=None, width: int = 1) -> None:
        pts = list(xy)
        if len(pts) == 4 and isinstance(pts[0], (int, float)):
            pts = [(pts[0], pts[1]), (pts[2], pts[3])]
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            ix0, iy0, ix1, iy1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
            dx = abs(ix1 - ix0)
            dy = -abs(iy1 - iy0)
            sx = 1 if ix0 < ix1 else -1
            sy = 1 if iy0 < iy1 else -1
            err = dx + dy
            while True:
                for wy in range(-(width // 2), (width + 1) // 2):
                    for wx in range(-(width // 2), (width + 1) // 2):
                        self.img.putpixel((ix0 + wx, iy0 + wy), fill)
                if ix0 == ix1 and iy0 == iy1:
                    break
                e2 = 2 * err
                if e2 >= dy:
                    err += dy
                    ix0 += sx
                if e2 <= dx:
                    err += dx
                    iy0 += sy

    def rectangle(self, xy, fill=None, outline=None, width: int = 1) -> None:
        if len(xy) == 2 and isinstance(xy[0], (tuple, list)):
            (x0, y0), (x1, y1) = xy
        else:
            x0, y0, x1, y1 = xy
        ix0, iy0, ix1, iy1 = int(round(min(x0, x1))), int(round(min(y0, y1))), int(round(max(x0, x1))), int(round(max(y0, y1)))
        if fill is not None:
            for y in range(iy0, iy1 + 1):
                for x in range(ix0, ix1 + 1):
                    self.img.putpixel((x, y), fill)
        if outline is not None:
            for w in range(max(1, width)):
                for x in range(ix0 + w, ix1 - w + 1):
                    self.img.putpixel((x, iy0 + w), outline)
                    self.img.putpixel((x, iy1 - w), outline)
                for y in range(iy0 + w, iy1 - w + 1):
                    self.img.putpixel((ix0 + w, y), outline)
                    self.img.putpixel((ix1 - w, y), outline)

    def ellipse(self, xy, fill=None, outline=None, width: int = 1) -> None:
        if len(xy) == 2 and isinstance(xy[0], (tuple, list)):
            (x0, y0), (x1, y1) = xy
        else:
            x0, y0, x1, y1 = xy
        cx = (x0 + x1) / 2.0
        cy = (y0 + y1) / 2.0
        rx = max(0.5, abs(x1 - x0) / 2.0 + 0.35)
        ry = max(0.5, abs(y1 - y0) / 2.0 + 0.35)
        ix0, iy0, ix1, iy1 = int(math.floor(min(x0, x1))), int(math.floor(min(y0, y1))), int(math.ceil(max(x0, x1))), int(math.ceil(max(y0, y1)))
        for y in range(iy0, iy1 + 1):
            for x in range(ix0, ix1 + 1):
                d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
                if d <= 1.0:
                    if fill is not None:
                        self.img.putpixel((x, y), fill)
                    if outline is not None:
                        irx = max(0.1, rx - width)
                        iry = max(0.1, ry - width)
                        if ((x - cx) / irx) ** 2 + ((y - cy) / iry) ** 2 > 1.0:
                            self.img.putpixel((x, y), outline)

    def polygon(self, xy, fill=None, outline=None) -> None:
        pts = [(float(p[0]), float(p[1])) if isinstance(p, (tuple, list)) else (float(xy[i]), float(xy[i + 1]))
               for i, p in (enumerate(xy) if isinstance(xy[0], (tuple, list)) else [(j, None) for j in range(0, len(xy), 2)])]
        if not pts:
            return
        if fill is not None:
            min_y = int(math.floor(min(p[1] for p in pts)))
            max_y = int(math.ceil(max(p[1] for p in pts)))
            n = len(pts)
            for y in range(min_y, max_y + 1):
                fy = y + 0.01
                nodes = []
                j = n - 1
                for i in range(n):
                    yi, yj = pts[i][1], pts[j][1]
                    if (yi < fy <= yj) or (yj < fy <= yi):
                        nodes.append(pts[i][0] + (fy - yi) / (yj - yi) * (pts[j][0] - pts[i][0]))
                    j = i
                nodes.sort()
                for k in range(0, len(nodes) - 1, 2):
                    for x in range(int(round(nodes[k])), int(round(nodes[k + 1])) + 1):
                        self.img.putpixel((x, y), fill)
        if outline is not None:
            self.line(pts + [pts[0]], fill=outline, width=1)

    def text(self, xy, text: str, fill=(255, 255, 255, 255), font=None) -> None:
        ox, oy = int(xy[0]), int(xy[1])
        for line_s in str(text).splitlines():
            cx = ox
            for ch in line_s:
                cols = _FONT_5X7.get(ch) or _FONT_5X7.get(ch.upper()) or (62, 65, 65, 65, 62)
                for dx, col in enumerate(cols):
                    for dy in range(7):
                        if (col >> dy) & 1:
                            self.img.putpixel((cx + dx, oy + dy), fill)
                cx += 6
            oy += 9


class ShimImageDraw:
    @staticmethod
    def Draw(img: ShimImage) -> _ShimDrawObj:
        return _ShimDrawObj(img)

    @staticmethod
    def floodfill(image: ShimImage, xy: tuple[int, int], value, thresh: float = 0) -> None:
        sx, sy = int(xy[0]), int(xy[1])
        if not (0 <= sx < image.width and 0 <= sy < image.height):
            return
        target = image.getpixel((sx, sy))
        rep = image._norm_color(value)
        if target[:4] == rep[:4]:
            return
        w, h = image.width, image.height
        visited = bytearray(w * h)
        stack = [(sx, sy)]
        while stack:
            cx, cy = stack.pop()
            idx = cy * w + cx
            if visited[idx]:
                continue
            cur = image.getpixel((cx, cy))
            if thresh <= 0:
                ok = cur == target
            else:
                ok = sum((a - b) ** 2 for a, b in zip(cur, target)) <= thresh * thresh
            if not ok:
                continue
            visited[idx] = 1
            image.putpixel((cx, cy), rep)
            if cx > 0: stack.append((cx - 1, cy))
            if cx + 1 < w: stack.append((cx + 1, cy))
            if cy > 0: stack.append((cx, cy - 1))
            if cy + 1 < h: stack.append((cx, cy + 1))


class ShimImageChops:
    @staticmethod
    def offset(image: ShimImage, xoffset: int, yoffset: int | None = None) -> ShimImage:
        if yoffset is None:
            yoffset = xoffset
        w, h = image.width, image.height
        out = bytearray(w * h * 4)
        for y in range(h):
            sy = (y - yoffset) % h
            for x in range(w):
                sx = (x - xoffset) % w
                out[(y * w + x) * 4 : (y * w + x) * 4 + 4] = image._buf[(sy * w + sx) * 4 : (sy * w + sx) * 4 + 4]
        return ShimImage(image.mode, image.size, out)


class ShimImageFont:
    @staticmethod
    def load_default():
        return None
