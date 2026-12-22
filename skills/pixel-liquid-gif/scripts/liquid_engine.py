#!/usr/bin/env python3
"""
Pixel Liquid GIF & Sprite-Strip Engine (64x64 -> nearest-neighbor crisp pixel animations)

Supports:
  - 10 vessel geometries: tumbler, beaker, round_flask, erlenmeyer, wine_glass,
                          coffee_mug, boba_cup, potion_bottle, teacup, test_tube
  - 6 liquid motion modes: pour, boil, fizz, layered, drip, swirl
  - 11 visual effects: none, bubbles, steam, foam, ice, boba, embers,
                       sparkles, vapor, petals, citrus
  - 100 curated presets in catalog.json + full custom CLI generation
  - Optional --transparent (1-bit transparent GIF / RGBA PNG) and --spritesheet
    (horizontal PNG frame strip ready for Phaser, PixiJS, Canvas 2D, or Godot)
"""

import argparse
import concurrent.futures
import json
import math
import os
import numpy as np
from PIL import Image

W, H = 64, 64
CX = 31.5

GLASS_DARK  = np.array([119, 159, 187], dtype=np.uint8)
GLASS_MID   = np.array([163, 195, 209], dtype=np.uint8)
GLASS_LIGHT = np.array([219, 236, 245], dtype=np.uint8)
WHITE       = np.array([248, 252, 255], dtype=np.uint8)
WOOD_DARK   = np.array([98,  62,  42],  dtype=np.uint8)
WOOD_MID    = np.array([148, 96,  60],  dtype=np.uint8)
CERAMIC_D   = np.array([112, 108, 118], dtype=np.uint8)
CERAMIC_M   = np.array([164, 158, 168], dtype=np.uint8)
CERAMIC_L   = np.array([222, 218, 224], dtype=np.uint8)
STRAW_D     = np.array([186, 178, 172], dtype=np.uint8)
STRAW_L     = np.array([244, 240, 236], dtype=np.uint8)


# ---------------------------------------------------------------------------
# Fast Drawing Helpers (RGBA-aware)
# ---------------------------------------------------------------------------
def put_px(c, x, y, col):
    ix, iy = int(round(x)), int(round(y))
    if 0 <= ix < W and 0 <= iy < H:
        c[iy, ix, :3] = col
        c[iy, ix, 3] = 255


def set_mask(c, mask, col):
    c[mask, :3] = col
    c[mask, 3] = 255


def draw_line(c, x0, y0, x1, y1, col):
    x0, y0, x1, y1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
    dx, dy = abs(x1 - x0), abs(y1 - y0)
    sx = 1 if x0 < x1 else -1
    sy = 1 if y0 < y1 else -1
    err = dx - dy
    while True:
        if 0 <= x0 < W and 0 <= y0 < H:
            c[y0, x0, :3] = col
            c[y0, x0, 3] = 255
        if x0 == x1 and y0 == y1:
            break
        e2 = 2 * err
        if e2 > -dy:
            err -= dy
            x0 += sx
        if e2 < dx:
            err += dx
            y0 += sy


def draw_ellipse(c, cx, cy, rx, ry, col, fill=True):
    if rx <= 0.2 or ry <= 0.2:
        return
    y0 = max(0, int(math.floor(cy - ry - 1)))
    y1 = min(H - 1, int(math.ceil(cy + ry + 1)))
    x0 = max(0, int(math.floor(cx - rx - 1)))
    x1 = min(W - 1, int(math.ceil(cx + rx + 1)))
    if x0 > x1 or y0 > y1:
        return
    yy, xx = np.mgrid[y0:y1 + 1, x0:x1 + 1]
    d = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2
    if fill:
        mask = d <= 1.0
    else:
        d_in = ((xx - cx) / max(0.2, rx - 1.1)) ** 2 + ((yy - cy) / max(0.2, ry - 1.1)) ** 2
        mask = (d <= 1.04) & (d_in >= 0.88)
    sub = c[y0:y1 + 1, x0:x1 + 1]
    sub[mask, :3] = col
    sub[mask, 3] = 255


def draw_rect(c, x0, y0, x1, y1, col):
    x0, y0 = max(0, int(x0)), max(0, int(y0))
    x1, y1 = min(W - 1, int(x1)), min(H - 1, int(y1))
    if x0 <= x1 and y0 <= y1:
        c[y0:y1 + 1, x0:x1 + 1, :3] = col
        if c.shape[2] == 4:
            c[y0:y1 + 1, x0:x1 + 1, 3] = 255


def draw_rgb_rect(rgb, x0, y0, x1, y1, col):
    x0, y0 = max(0, int(x0)), max(0, int(y0))
    x1, y1 = min(W - 1, int(x1)), min(H - 1, int(y1))
    if x0 <= x1 and y0 <= y1:
        rgb[y0:y1 + 1, x0:x1 + 1] = col


# ---------------------------------------------------------------------------
# Parametric Vessel Geometry System (10 Distinct Vessels)
# ---------------------------------------------------------------------------
class VesselSpec:
    """Defines exact interior liquid mask, back layer, and front glass/ceramic overlay."""

    def __init__(self, kind: str):
        self.kind = kind
        self.back_rgb  = np.zeros((H, W, 3), dtype=np.uint8)
        self.back_a    = np.zeros((H, W), dtype=bool)
        self.front_rgb = np.zeros((H, W, 3), dtype=np.uint8)
        self.front_a   = np.zeros((H, W), dtype=bool)
        self.interior  = np.zeros((H, W), dtype=bool)
        self.y_full    = 36.0
        self.y_empty   = 51.0
        self.y_mouth   = 32.0
        self.rx_arr    = np.zeros(H, dtype=np.float64)
        self.opaque    = False
        self._build()

    def rx_at(self, y: float) -> float:
        iy = int(np.clip(round(y), 0, H - 1))
        return float(self.rx_arr[iy])

    def _add_rim(self, cy, rx, ry, col_l=GLASS_LIGHT, col_m=GLASS_MID):
        yy, xx = np.mgrid[0:H, 0:W]
        d_out = ((xx - CX) / rx) ** 2 + ((yy - cy) / ry) ** 2
        d_in  = ((xx - CX) / max(1.0, rx - 1.15)) ** 2 + ((yy - cy) / max(0.8, ry - 0.85)) ** 2
        ring = (d_out <= 1.03) & (d_in >= 0.92)
        ys, xs = np.where(ring)
        for y, x in zip(ys, xs):
            col = col_m if (y < cy - ry * 0.65 or x > CX + rx * 0.78) else col_l
            if y <= cy:
                self.back_rgb[y, x] = col
                self.back_a[y, x] = True
            else:
                self.front_rgb[y, x] = col
                self.front_a[y, x] = True

    def _build(self):
        yy, xx = np.mgrid[0:H, 0:W]
        k = self.kind

        if k in ("tumbler", "beaker"):
            self.y_mouth, self.y_full, self.y_empty = 32.5, 36.0, 51.5
            for y in range(32, 56):
                t = np.clip((y - 33.0) / 19.0, 0.0, 1.0)
                rx = (9.5 if k == "tumbler" else 9.8) * (1.0 - 0.05 * t)
                self.rx_arr[y] = rx
                for x in range(18, 46):
                    dx = (x - CX) / rx
                    if abs(dx) <= 1.0:
                        y_bot = 51.3 + 4.2 * math.sqrt(max(0.0, 1.0 - dx * dx))
                        if y <= y_bot:
                            self.interior[y, x] = True

            self._add_rim(32.8, 11.4 if k == "tumbler" else 11.8, 5.4)
            d_base = ((xx - CX) / 10.0) ** 2 + ((yy - 53.3) / 5.1) ** 2
            d_flr  = ((xx - CX) / 9.2)  ** 2 + ((yy - 51.3) / 4.2) ** 2
            floor_m = d_flr <= 1.0
            self.back_rgb[floor_m] = GLASS_MID
            self.back_a[floor_m] = True
            spec_flr = floor_m & (((xx - 36.0) / 3.8) ** 2 + ((yy - 50.8) / 2.6) ** 2 <= 1.0)
            self.back_rgb[spec_flr] = GLASS_LIGHT
            base_m = (d_base <= 1.0) & (yy >= 51) & ((~floor_m) | (yy >= 55))
            self.front_rgb[base_m] = GLASS_DARK
            self.front_a[base_m] = True
            for y in range(39, 53):
                col = WHITE if y <= 49 else GLASS_LIGHT
                self.front_rgb[y, 22] = col
                self.front_a[y, 22] = True
                if y <= 43:
                    self.front_rgb[y, 21] = WHITE if y <= 41 else GLASS_LIGHT
                    self.front_a[y, 21] = True
            for y in (42, 43, 50, 51, 52):
                self.front_rgb[y, 41] = GLASS_DARK
                self.front_a[y, 41] = True

            if k == "beaker":
                for x, y in [(19, 31), (18, 32), (19, 33), (20, 34)]:
                    self.front_rgb[y, x] = GLASS_LIGHT
                    self.front_a[y, x] = True
                for ty, tw in [(41, 4), (44, 3), (47, 4), (50, 3)]:
                    for tx in range(34, 34 + tw):
                        self.front_rgb[ty, tx] = WHITE
                        self.front_a[ty, tx] = True

        elif k == "round_flask":
            self.y_mouth, self.y_full, self.y_empty = 18.0, 36.5, 53.5
            cy_b, rb = 42.5, 13.0
            r_b = np.sqrt((xx - CX) ** 2 + (yy - cy_b) ** 2)
            in_b = r_b <= rb
            in_n = (np.abs(xx - CX) <= 3.6) & (yy >= 18) & (yy <= 31)
            self.interior = in_b | in_n
            for y in range(18, 56):
                xs = np.where(self.interior[y])[0]
                if len(xs):
                    self.rx_arr[y] = (xs.max() - xs.min()) * 0.5
            out_b = (r_b <= rb + 1.35) & (~in_b)
            out_n = (np.abs(xx - CX) <= 4.7) & (yy >= 17) & (yy <= 31) & (~in_n)
            wall = (out_b | out_n) & (~self.interior)
            self.front_rgb[wall] = GLASS_MID
            self.front_a[wall] = True
            self._add_rim(17.5, 5.8, 2.2)
            for deg in range(138, 215, 5):
                a = math.radians(deg)
                hx, hy = int(round(CX + 10.8 * math.cos(a))), int(round(cy_b + 10.8 * math.sin(a)))
                self.front_rgb[hy, hx] = WHITE
                self.front_a[hy, hx] = True
            for y in range(19, 29):
                self.front_rgb[y, 28] = WHITE
                self.front_a[y, 28] = True

        elif k == "erlenmeyer":
            self.y_mouth, self.y_full, self.y_empty = 17.0, 37.0, 53.0
            for y in range(17, 56):
                if y <= 27:
                    hw = 3.5
                elif y <= 51:
                    t = (y - 27) / 24.0
                    hw = 3.5 + 11.2 * t
                else:
                    t = (y - 51) / 4.5
                    hw = 14.7 * math.sqrt(max(0.0, 1.0 - t * t * 0.85))
                self.rx_arr[y] = hw
                for x in range(14, 50):
                    d = abs(x - CX)
                    if d <= hw and y <= 54:
                        self.interior[y, x] = True
                    elif d <= hw + 1.35 and y <= 55:
                        self.front_rgb[y, x] = GLASS_MID if y < 53 else GLASS_DARK
                        self.front_a[y, x] = True
            self._add_rim(16.8, 5.2, 2.0)
            for y in range(29, 50):
                t = (y - 27) / 24.0
                hx = int(round(CX - (3.5 + 11.2 * t) + 1.8))
                self.front_rgb[y, hx] = WHITE
                self.front_a[y, hx] = True
            for ty in (40, 44, 48):
                for tx in range(34, 38):
                    self.front_rgb[ty, tx] = WHITE
                    self.front_a[ty, tx] = True

        elif k == "wine_glass":
            self.y_mouth, self.y_full, self.y_empty = 18.0, 25.0, 37.5
            for y in range(18, 41):
                t = (y - 18.0) / 21.5
                hw = 11.2 * (math.sin((1.0 - t * 0.88) * math.pi * 0.52) ** 0.72)
                self.rx_arr[y] = hw
                for x in range(18, 46):
                    d = abs(x - CX)
                    if d <= hw and y <= 39:
                        self.interior[y, x] = True
                    elif d <= hw + 1.25 and y <= 40:
                        self.front_rgb[y, x] = GLASS_MID
                        self.front_a[y, x] = True
            self._add_rim(18.0, 11.4, 4.2)
            for y in range(40, 55):
                self.front_rgb[y, 31] = GLASS_LIGHT
                self.front_a[y, 31] = True
                self.front_rgb[y, 32] = GLASS_MID
                self.front_a[y, 32] = True
            d_foot = ((xx - CX) / 9.2) ** 2 + ((yy - 55.2) / 3.0) ** 2
            foot_m = d_foot <= 1.0
            self.back_rgb[foot_m] = GLASS_DARK
            self.back_a[foot_m] = True
            self.back_rgb[d_foot <= 0.65] = GLASS_MID
            self.back_rgb[(d_foot <= 0.55) & (xx < CX)] = GLASS_LIGHT
            for y in range(23, 35):
                hx = int(round(CX - self.rx_arr[y] + 1.8))
                self.front_rgb[y, hx] = WHITE
                self.front_a[y, hx] = True

        elif k == "coffee_mug":
            self.opaque = True
            self.y_mouth, self.y_full, self.y_empty = 28.0, 30.8, 34.5
            rx_mug = 11.5
            for y in range(25, 36):
                dy = (y - 29.0) / 5.2
                if abs(dy) <= 1.0:
                    hw = 10.2 * math.sqrt(max(0.0, 1.0 - dy * dy))
                    self.rx_arr[y] = hw
                    for x in range(19, 45):
                        if abs(x - CX) <= hw:
                            self.interior[y, x] = True
            for y in range(33, 49):
                for x in range(42, 51):
                    d = ((x - 42.5) / 7.2) ** 2 + ((y - 40.5) / 6.8) ** 2
                    di = ((x - 42.5) / 4.2) ** 2 + ((y - 40.5) / 4.2) ** 2
                    if d <= 1.0 and di >= 1.0:
                        self.back_rgb[y, x] = CERAMIC_M if y < 44 else CERAMIC_D
                        self.back_a[y, x] = True
            for x in range(20, 44):
                dx = (x - CX) / rx_mug
                if abs(dx) > 1.0:
                    continue
                y_top = int(round(29.0 + 5.2 * math.sqrt(max(0.0, 1.0 - dx * dx))))
                y_bot = int(round(51.5 + 5.0 * math.sqrt(max(0.0, 1.0 - dx * dx))))
                for y in range(y_top, y_bot + 1):
                    if x <= 23:
                        col = CERAMIC_L
                    elif x <= 37:
                        col = CERAMIC_M
                    else:
                        col = CERAMIC_D
                    if x == 23 and y_top + 2 <= y <= y_bot - 3:
                        col = WHITE
                    self.front_rgb[y, x] = col
                    self.front_a[y, x] = True
            d_in = ((xx - CX) / 10.4) ** 2 + ((yy - 29.0) / 5.0) ** 2
            self.back_rgb[d_in <= 1.0] = (68, 64, 74)
            self.back_a[d_in <= 1.0] = True
            self._add_rim(29.0, 11.6, 5.4, CERAMIC_L, CERAMIC_M)

        elif k == "boba_cup":
            self.y_mouth, self.y_full, self.y_empty = 22.0, 27.0, 52.5
            for y in range(22, 56):
                t = np.clip((y - 22.0) / 31.0, 0.0, 1.0)
                hw = 10.6 * (1.0 - 0.24 * t)
                self.rx_arr[y] = hw
                for x in range(18, 46):
                    dx = (x - CX) / hw
                    if abs(dx) <= 1.0:
                        y_bot = 52.0 + 3.6 * math.sqrt(max(0.0, 1.0 - dx * dx))
                        if y <= y_bot:
                            self.interior[y, x] = True
            for y in range(6, 51):
                sx = 36.0 - (y - 6) * 0.08
                for ox in (-1, 0, 1):
                    col = STRAW_L if ox <= 0 else STRAW_D
                    ix = int(round(sx + ox))
                    if y < 25:
                        self.front_rgb[y, ix] = col
                        self.front_a[y, ix] = True
                    else:
                        self.back_rgb[y, ix] = col
                        self.back_a[y, ix] = True
            self._add_rim(22.2, 11.2, 4.4)
            for y in range(26, 54):
                hw = self.rx_arr[y]
                lx, rx = int(round(CX - hw)), int(round(CX + hw))
                self.front_rgb[y, lx] = WHITE if y < 48 else GLASS_LIGHT
                self.front_a[y, lx] = True
                self.front_rgb[y, rx] = GLASS_DARK
                self.front_a[y, rx] = True
            d_base = ((xx - CX) / 8.5) ** 2 + ((yy - 52.8) / 3.8) ** 2
            base_m = (d_base <= 1.0) & (yy >= 52)
            self.front_rgb[base_m] = GLASS_DARK
            self.front_a[base_m] = True

        elif k == "potion_bottle":
            self.y_mouth, self.y_full, self.y_empty = 18.0, 34.0, 53.0
            for y in range(18, 56):
                if y <= 25:
                    hw = 3.6
                elif y <= 33:
                    t = (y - 25) / 8.0
                    hw = 3.6 + 9.2 * t
                elif y <= 50:
                    hw = 12.8
                else:
                    t = (y - 50) / 5.0
                    hw = 12.8 - 4.2 * t
                self.rx_arr[y] = hw
                for x in range(16, 48):
                    d = abs(x - CX)
                    if d <= hw and y <= 54:
                        self.interior[y, x] = True
                    elif d <= hw + 1.4 and y <= 55:
                        self.front_rgb[y, x] = GLASS_LIGHT if (x < CX - 6 and y < 50) else GLASS_MID
                        self.front_a[y, x] = True
            self._add_rim(17.5, 5.4, 2.0)
            for y in range(34, 50):
                self.front_rgb[y, 20] = WHITE
                self.front_a[y, 20] = True
                self.front_rgb[y, 21] = GLASS_LIGHT
                self.front_a[y, 21] = True

        elif k == "teacup":
            self.opaque = True
            self.y_mouth, self.y_full, self.y_empty = 32.0, 35.0, 39.5
            for y in range(29, 41):
                dy = (y - 34.0) / 5.5
                if abs(dy) <= 1.0:
                    hw = 13.0 * math.sqrt(max(0.0, 1.0 - dy * dy))
                    self.rx_arr[y] = hw
                    for x in range(16, 48):
                        if abs(x - CX) <= hw:
                            self.interior[y, x] = True
            d_sauc = ((xx - CX) / 17.5) ** 2 + ((yy - 52.5) / 4.8) ** 2
            self.back_rgb[d_sauc <= 1.0] = WOOD_DARK
            self.back_a[d_sauc <= 1.0] = True
            self.back_rgb[d_sauc <= 0.78] = WOOD_MID
            for y in range(34, 54):
                t = (y - 34.0) / 19.0
                hw = 14.2 * (math.cos(t * math.pi * 0.42) ** 0.85)
                for x in range(16, 48):
                    dx = (x - CX) / max(1.0, hw)
                    if abs(dx) <= 1.0:
                        y_rim_front = 34.0 + 5.5 * math.sqrt(max(0.0, 1.0 - min(1.0, ((x - CX) / 14.2) ** 2)))
                        if y >= y_rim_front:
                            col = CERAMIC_L if dx < -0.55 else (CERAMIC_M if dx < 0.45 else CERAMIC_D)
                            if -0.68 <= dx <= -0.55 and y <= 49:
                                col = WHITE
                            self.front_rgb[y, x] = col
                            self.front_a[y, x] = True
            d_in = ((xx - CX) / 13.2) ** 2 + ((yy - 34.0) / 5.3) ** 2
            self.back_rgb[d_in <= 1.0] = (72, 68, 76)
            self.back_a[d_in <= 1.0] = True
            self._add_rim(34.0, 14.2, 5.8, CERAMIC_L, CERAMIC_M)

        elif k == "test_tube":
            self.y_mouth, self.y_full, self.y_empty = 14.0, 24.0, 51.0
            hw = 5.4
            for y in range(14, 54):
                if y <= 47:
                    r_here = hw
                else:
                    t = (y - 47.0) / 6.2
                    r_here = hw * math.sqrt(max(0.0, 1.0 - t * t))
                self.rx_arr[y] = r_here
                for x in range(23, 41):
                    d = abs(x - CX)
                    if d <= r_here and y <= 53:
                        self.interior[y, x] = True
                    elif d <= r_here + 1.25 and y <= 54:
                        self.front_rgb[y, x] = GLASS_MID
                        self.front_a[y, x] = True
            self._add_rim(14.0, 6.8, 2.3)
            draw_rgb_rect(self.back_rgb, 15, 29, 48, 31, WOOD_DARK)
            self.back_a[29:32, 15:49] = True
            draw_rgb_rect(self.back_rgb, 14, 54, 49, 57, WOOD_MID)
            self.back_a[54:58, 14:50] = True
            for px in (16, 46):
                draw_rgb_rect(self.back_rgb, px, 29, px + 1, 54, WOOD_DARK)
                self.back_a[29:55, px:px + 2] = True
            draw_rgb_rect(self.front_rgb, 15, 31, 25, 32, WOOD_MID)
            self.front_a[31:33, 15:26] = True
            draw_rgb_rect(self.front_rgb, 38, 31, 48, 32, WOOD_MID)
            self.front_a[31:33, 38:49] = True
            for y in range(17, 48):
                self.front_rgb[y, 27] = WHITE
                self.front_a[y, 27] = True
        else:
            raise ValueError(f"Unknown vessel '{k}'")


_VESSEL_CACHE = {}


def get_vessel(kind: str) -> VesselSpec:
    if kind not in _VESSEL_CACHE:
        _VESSEL_CACHE[kind] = VesselSpec(kind)
    return _VESSEL_CACHE[kind]


# ---------------------------------------------------------------------------
# Vectorized 64x64 Liquid Frame Renderer (RGBA-capable)
# ---------------------------------------------------------------------------
def render_frames(preset: dict, transparent: bool = False) -> tuple[list[np.ndarray], list[int] | int]:
    pal = preset["palette"]
    BG     = np.array(pal["bg"],     dtype=np.uint8)
    DEEP   = np.array(pal["deep"],   dtype=np.uint8)
    MID    = np.array(pal["mid"],    dtype=np.uint8)
    HI     = np.array(pal["hi"],     dtype=np.uint8)
    BRIGHT = np.array(pal["bright"], dtype=np.uint8)
    ACCENT = np.array(pal["accent"], dtype=np.uint8)
    LAYER2 = np.array(pal["layer2"], dtype=np.uint8) if pal.get("layer2") else None

    vessel = get_vessel(preset["vessel"])
    motion = preset["motion"]
    effect = preset["effect"]
    seed   = int(preset.get("id", "1")) * 37 + 13
    rng    = np.random.default_rng(seed)

    n_frames = 40 if motion in ("pour", "fizz", "layered") else 32
    yy, xx = np.mgrid[0:H, 0:W]

    bubbles = [(rng.uniform(-0.72, 0.72), rng.uniform(0.0, 1.0), rng.uniform(0.8, 1.6)) for _ in range(14)]
    air_pts = [(rng.uniform(-0.75, 0.75), rng.uniform(0.0, 1.0), rng.uniform(10.0, 19.0), rng.uniform(0.0, 6.28)) for _ in range(10)]
    ice_cubes = [(-0.34, -0.10, 0.0), (0.30, 0.14, 2.1)]
    boba_pearls = [(rng.uniform(-0.72, 0.72), rng.uniform(0.0, 4.2)) for _ in range(11)]

    frames = []

    for fi in range(n_frames):
        t = fi / n_frames
        ang = 2.0 * math.pi * t
        c = np.zeros((H, W, 4), dtype=np.uint8)
        c[:, :, :3] = BG
        c[:, :, 3] = 0 if transparent else 255

        # Layer 1: Back vessel
        c[vessel.back_a, :3] = vessel.back_rgb[vessel.back_a]
        c[vessel.back_a, 3] = 255

        has_liquid = True
        stream_top, stream_bot = None, None
        jet_h = 0.0
        drip_y = None
        ripple_age = -1
        level_y = vessel.y_full

        if motion in ("pour", "fizz", "layered"):
            if fi == 0:
                has_liquid = False
            elif fi == 1:
                has_liquid = False
                stream_top, stream_bot = 0, 5
            elif fi == 2:
                has_liquid = False
                stream_top, stream_bot = 0, int(vessel.y_mouth) + 2
            else:
                fill_t = min(1.0, (fi - 3) / 14.0)
                fill_e = 1.0 - (1.0 - fill_t) ** 1.35
                level_y = vessel.y_empty * (1.0 - fill_e) + vessel.y_full * fill_e
                if 3 <= fi <= 15:
                    stream_top, stream_bot = 0, int(round(level_y))
                elif fi == 16:
                    stream_top, stream_bot = 6, int(round(level_y))
                elif fi == 17:
                    stream_top, stream_bot = 15, int(round(level_y))
                elif fi == 18:
                    jet_h = 4.5
                elif fi == 19:
                    jet_h = 1.5
        elif motion == "drip":
            level_y = vessel.y_full + 1.0
            cyc = fi % 16
            if cyc < 5:
                drip_y = 2.0 + (cyc / 4.5) * (level_y - 3.0)
            else:
                ripple_age = cyc - 5
        elif motion == "boil":
            level_y = vessel.y_full + 0.5 * math.sin(ang * 2.0)

        # Layer 2: Liquid body & 3D cel-shaded wave surface
        if has_liquid:
            rx_s = max(3.0, vessel.rx_at(level_y))
            ry_s = max(1.8, rx_s * 0.44)
            dx_n = (xx - CX) / np.maximum(1.0, vessel.rx_arr[yy])
            surf_front = level_y + ry_s * np.sqrt(np.clip(1.0 - ((xx - CX) / rx_s) ** 2, 0.0, 1.0))
            surf_back  = level_y - ry_s * np.sqrt(np.clip(1.0 - ((xx - CX) / rx_s) ** 2, 0.0, 1.0))

            body_m = vessel.interior & (yy >= surf_back)
            if not vessel.opaque:
                set_mask(c, body_m, DEEP)
                spec_band = body_m & (dx_n >= -0.78) & (dx_n <= -0.52)
                set_mask(c, spec_band, MID)
                if motion == "layered" and LAYER2 is not None:
                    split_y = level_y + (vessel.y_empty - level_y) * 0.45 + 1.4 * np.sin(dx_n * 3.2 + ang)
                    set_mask(c, body_m & (yy >= split_y), LAYER2)
                    set_mask(c, body_m & (np.abs(yy - split_y) <= 1.2), MID)
                set_mask(c, body_m & (np.abs(yy - surf_front) <= 1.0), MID)

                if effect == "boba":
                    for bx_u, by_off in boba_pearls:
                        pbx = CX + bx_u * max(2.5, vessel.rx_at(vessel.y_empty - 2))
                        pby = vessel.y_empty - by_off + 0.4 * math.sin(ang + bx_u * 4.0)
                        if vessel.interior[int(np.clip(pby, 0, 63)), int(np.clip(pbx, 0, 63))]:
                            draw_ellipse(c, pbx, pby, 1.5, 1.3, ACCENT)
                            put_px(c, pbx - 0.5, pby - 0.5, MID)

                if effect == "bubbles" or motion in ("fizz", "boil"):
                    n_b = 12 if motion in ("fizz", "boil") else 8
                    for bu, ph, spd in bubbles[:n_b]:
                        u = (t * spd + ph) % 1.0
                        by = vessel.y_empty - u * max(4.0, (vessel.y_empty - level_y - 1.5))
                        bx = CX + bu * max(2.0, vessel.rx_at(by) - 1.2) + 0.7 * math.sin(ang * 2.0 + ph * 6.0)
                        ibx, iby = int(round(bx)), int(round(by))
                        if 0 <= ibx < W and 0 <= iby < H and body_m[iby, ibx]:
                            put_px(c, ibx, iby, ACCENT if (fi % 2 == 0) else BRIGHT)

            su = (xx - CX) / rx_s
            sv = (yy - level_y) / ry_s
            sr = np.sqrt(su * su + sv * sv)
            stheta = np.arctan2(sv, su)
            on_surf = (sr <= 1.02) & vessel.interior

            if motion in ("pour", "fizz", "layered"):
                if fi <= 17:
                    wave_h = (
                        0.45 * np.sin(sr * 10.5 - fi * 1.45) * np.exp(-sr * 0.4)
                        + 0.25 * np.cos(stheta * 2.0 + sr * 6.0 - fi * 1.1)
                    )
                    shimmer = 0.25 * wave_h
                else:
                    t_s = fi - 18
                    t_p = min(t_s, 18.0)
                    phase = (t_p - 2.0) * (2.0 * math.pi / 7.0)
                    osc = math.cos(phase)
                    dimple_r = 0.24 + 0.14 * min(1.0, t_s / 18.0)
                    ring = np.clip((sr - dimple_r) / 0.35, 0.0, 1.0)
                    env = 0.72 * math.exp(-t_s * 0.04) + 0.48
                    shimmer = (0.34 * osc * env) * (0.25 + 1.0 * ring)
            elif motion == "boil":
                wave_h = (
                    0.42 * np.sin(su * 5.2 + ang * 2.0) * np.cos(sv * 5.2 - ang * 3.0)
                    + 0.32 * np.sin(sr * 11.0 - ang * 3.0)
                )
                shimmer = 0.42 * wave_h + 0.14 * np.sin(ang * 2.0 + sr * 4.0)
            elif motion == "drip":
                if ripple_age >= 0:
                    r_front = (ripple_age / 11.0) * 1.25
                    wave_h = 0.65 * np.exp(-((sr - r_front) ** 2) / 0.035) * math.exp(-ripple_age * 0.14)
                    shimmer = 0.62 * wave_h - 0.05
                else:
                    shimmer = np.full_like(sr, -0.05)
            else:
                spiral = np.sin(stheta * 2.0 + sr * 7.5 - ang * 2.0)
                shimmer = 0.42 * spiral * np.clip(sr * 1.2, 0.0, 1.0) + 0.10 * (1.0 - sr)

            toon = 0.50 + shimmer - 0.10 * su - 0.08 * sv + 0.08 * np.clip((sr - 0.75) / 0.25, 0.0, 1.0)
            set_mask(c, on_surf, MID)
            set_mask(c, on_surf & (toon < 0.26), DEEP)
            set_mask(c, on_surf & (toon > 0.66), BRIGHT)
            if effect == "foam":
                set_mask(c, on_surf & (sr > 0.74), ACCENT)
                if motion in ("swirl", "pour", "layered") and (fi >= 20 or motion == "swirl"):
                    swirl_m = on_surf & (sr <= 0.68) & (np.abs(np.sin(stheta + sr * 6.0 - ang)) > 0.86)
                    set_mask(c, swirl_m, ACCENT)

            if effect == "ice":
                for iu, iv, iph in ice_cubes:
                    ix = CX + iu * rx_s
                    iy = level_y + iv * ry_s + 0.7 * math.sin(ang * 2.0 + iph)
                    draw_rect(c, ix - 2, iy - 2, ix + 2, iy + 2, BRIGHT)
                    draw_rect(c, ix - 2, iy - 2, ix + 1, iy, WHITE)
                    draw_line(c, ix - 2, iy + 2, ix + 2, iy + 2, MID)

            if effect == "petals":
                for p_i in range(3):
                    pa = ang + p_i * 2.1
                    px = CX + math.cos(pa) * rx_s * 0.45
                    py = level_y + math.sin(pa) * ry_s * 0.45
                    put_px(c, px, py, ACCENT)
                    put_px(c, px + 1, py, WHITE if p_i == 0 else ACCENT)
            elif effect == "citrus":
                cx_c = CX + rx_s * 0.72
                cy_c = vessel.y_mouth - 1.0
                draw_ellipse(c, cx_c, cy_c, 4.2, 4.2, ACCENT)
                draw_ellipse(c, cx_c, cy_c, 3.0, 3.0, WHITE)
                draw_ellipse(c, cx_c, cy_c, 2.2, 2.2, BRIGHT)
                put_px(c, cx_c, cy_c, WHITE)

            if motion == "drip" and ripple_age == 0:
                put_px(c, CX, level_y - 2, WHITE)
                put_px(c, CX - 2, level_y - 1, BRIGHT)
                put_px(c, CX + 2, level_y - 1, BRIGHT)

            if jet_h > 0.5:
                jh = int(round(jet_h))
                for dy in range(jh + 1):
                    py = int(round(level_y)) - dy
                    col_l = WHITE if dy >= jh - 1 else (BRIGHT if dy >= jh - 2 else MID)
                    put_px(c, 31, py, col_l)
                    put_px(c, 32, py, BRIGHT if dy == jh - 1 else MID)

        # Layer 3: Falling stream or droplet
        if stream_top is not None and stream_bot is not None:
            hi_split = stream_top + 12 + int(2 * math.sin(fi * 0.6))
            for y in range(max(0, stream_top), min(H, stream_bot + 1)):
                if fi in (16, 17) and y == stream_top:
                    put_px(c, 31, y, WHITE)
                    put_px(c, 32, y, BRIGHT)
                else:
                    put_px(c, 31, y, HI if y < hi_split else MID)
                    put_px(c, 32, y, MID)
        if drip_y is not None:
            put_px(c, 31, drip_y - 1, HI)
            put_px(c, 31, drip_y, WHITE)
            put_px(c, 32, drip_y, BRIGHT)
            put_px(c, 31, drip_y + 1, MID)
            put_px(c, 32, drip_y + 1, MID)

        # Layer 4: Foreground glass / ceramic vessel overlay
        c[vessel.front_a, :3] = vessel.front_rgb[vessel.front_a]
        c[vessel.front_a, 3] = 255

        # Layer 5: Above-vessel rising particle effects
        if has_liquid and effect in ("steam", "embers", "sparkles", "vapor"):
            base_rx = max(3.5, vessel.rx_at(vessel.y_mouth + 2) * 0.7)
            for au, ph, climb, sway_p in air_pts:
                u = (t + ph) % 1.0
                if u > 0.90:
                    continue
                py = vessel.y_mouth - 1.0 - u * climb
                px = CX + au * base_rx + 1.8 * math.sin(2.0 * math.pi * u * 1.5 + sway_p)
                if py < 2:
                    continue
                if effect == "steam":
                    col = WHITE if u < 0.35 else (GLASS_LIGHT if u < 0.7 else GLASS_DARK)
                    put_px(c, px, py, col)
                    if 0.25 < u < 0.75:
                        put_px(c, px + 1, py, GLASS_MID)
                elif effect == "embers":
                    col = WHITE if u < 0.25 else (BRIGHT if u < 0.60 else ACCENT)
                    put_px(c, px, py, col)
                elif effect == "sparkles":
                    tw = (fi + int(sway_p * 3)) % 3
                    col = WHITE if tw == 0 else (ACCENT if tw == 1 else BRIGHT)
                    put_px(c, px, py, col)
                    if tw == 0 and 0.18 < u < 0.68:
                        for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                            ix, iy = int(round(px + ox)), int(round(py + oy))
                            if 0 <= ix < W and 0 <= iy < H:
                                is_bg = (c[iy, ix, 3] == 0) if transparent else np.array_equal(c[iy, ix, :3], BG)
                                if is_bg:
                                    put_px(c, ix, iy, BRIGHT)
                elif effect == "vapor":
                    rad = 1.6 if u < 0.55 else 1.1
                    draw_ellipse(c, px, py, rad, rad, ACCENT if u < 0.55 else MID)
                    if u < 0.60:
                        put_px(c, px - 0.5, py - 0.5, WHITE)

        frames.append(c)

    durations = [80] * (n_frames - 3) + [220, 220, 80] if motion in ("pour", "fizz", "layered") else 80
    return frames, durations


def save_gif(frames: list[np.ndarray], durations, out_path: str, scale: int = 4, transparent: bool = False):
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    if not transparent:
        rgb_frames = [f[:, :, :3] for f in frames]
        stacked = np.stack(rgb_frames, axis=0).reshape(-1, 3)
        uniq = np.unique(stacked, axis=0)
        if len(uniq) <= 256:
            pal_img = Image.new("P", (1, 1))
            flat = uniq.flatten().tolist()
            flat.extend([0] * (768 - len(flat)))
            pal_img.putpalette(flat)
            p_frames = [
                Image.fromarray(arr, mode="RGB")
                .resize((W * scale, H * scale), Image.Resampling.NEAREST)
                .quantize(palette=pal_img, dither=Image.Dither.NONE)
                for arr in rgb_frames
            ]
        else:
            p_frames = [
                Image.fromarray(arr, mode="RGB")
                .resize((W * scale, H * scale), Image.Resampling.NEAREST)
                .quantize(colors=64, dither=Image.Dither.NONE)
                for arr in rgb_frames
            ]
        p_frames[0].save(
            out_path,
            save_all=True,
            append_images=p_frames[1:],
            duration=durations,
            loop=0,
            optimize=True,
        )
        return out_path, os.path.getsize(out_path)

    opaque_pixels = np.concatenate([f[f[:, :, 3] > 0, :3] for f in frames if np.any(f[:, :, 3] > 0)], axis=0)
    uniq = np.unique(opaque_pixels, axis=0)
    if len(uniq) > 255:
        q = Image.fromarray(opaque_pixels.reshape(-1, 1, 3), mode="RGB").quantize(colors=255, dither=Image.Dither.NONE)
        raw_pal = np.array(q.getpalette()[:255 * 3], dtype=np.uint8).reshape(-1, 3)
        uniq = raw_pal[:max(1, len(np.unique(np.asarray(q))))]

    palette = [0, 0, 0] + uniq.flatten().tolist()
    palette.extend([0] * (768 - len(palette)))
    color_to_idx = {tuple(col.tolist()): idx + 1 for idx, col in enumerate(uniq)}

    p_frames = []
    for arr in frames:
        idx_grid = np.zeros((H, W), dtype=np.uint8)
        ys, xs = np.where(arr[:, :, 3] > 0)
        for y, x in zip(ys, xs):
            rgb_t = (int(arr[y, x, 0]), int(arr[y, x, 1]), int(arr[y, x, 2]))
            if rgb_t in color_to_idx:
                idx_grid[y, x] = color_to_idx[rgb_t]
            else:
                diffs = np.sum((uniq.astype(np.int32) - arr[y, x, :3].astype(np.int32)) ** 2, axis=1)
                best = int(np.argmin(diffs)) + 1
                color_to_idx[rgb_t] = best
                idx_grid[y, x] = best
        im = Image.fromarray(idx_grid, mode="P")
        im.putpalette(palette)
        if scale != 1:
            im = im.resize((W * scale, H * scale), Image.Resampling.NEAREST)
        p_frames.append(im)

    p_frames[0].save(
        out_path,
        save_all=True,
        append_images=p_frames[1:],
        duration=durations,
        loop=0,
        transparency=0,
        disposal=2,
    )
    return out_path, os.path.getsize(out_path)


def save_spritesheet(frames: list[np.ndarray], out_path: str, scale: int = 4, transparent: bool = False):
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    fw, fh = W * scale, H * scale
    mode = "RGBA" if transparent else "RGB"
    strip = Image.new(mode, (fw * len(frames), fh), (0, 0, 0, 0) if transparent else (0, 0, 0))
    for i, arr in enumerate(frames):
        src = arr if transparent else arr[:, :, :3]
        frame_im = Image.fromarray(src, mode=mode)
        if scale != 1:
            frame_im = frame_im.resize((fw, fh), Image.Resampling.NEAREST)
        strip.paste(frame_im, (i * fw, 0))
    strip.save(out_path, optimize=True)
    return out_path, os.path.getsize(out_path), fw, fh, len(frames)


def render_preset(preset: dict, out_path: str, scale: int = 4, transparent: bool = False, spritesheet: bool = False):
    frames, durations = render_frames(preset, transparent=transparent)
    total_bytes = 0
    if out_path.lower().endswith(".png"):
        _, sz, _, _, _ = save_spritesheet(frames, out_path, scale=scale, transparent=transparent)
        return out_path, sz

    _, gif_sz = save_gif(frames, durations, out_path, scale=scale, transparent=transparent)
    total_bytes += gif_sz
    if spritesheet:
        stem = out_path[:-4] if out_path.lower().endswith(".gif") else out_path
        strip_path = f"{stem}_strip.png"
        _, strip_sz, _, _, _ = save_spritesheet(frames, strip_path, scale=scale, transparent=transparent)
        total_bytes += strip_sz
    return out_path, total_bytes


def _worker(args):
    preset, out_dir, scale, transparent, spritesheet = args
    fn = f"{preset['id']}_{preset['slug']}.gif"
    out_path = os.path.join(out_dir, fn)
    _, size = render_preset(preset, out_path, scale=scale, transparent=transparent, spritesheet=spritesheet)
    return fn, size


def load_catalog():
    cat_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "catalog.json")
    with open(cat_path, "r", encoding="utf-8") as f:
        return json.load(f)


def hex2rgb(s):
    s = s.strip().lstrip("#")
    return [int(s[i:i + 2], 16) for i in (0, 2, 4)]


def main():
    parser = argparse.ArgumentParser(description="Pixel Liquid GIF & Sprite-Strip Generator (100 Presets + Custom)")
    parser.add_argument("--list", action="store_true", help="List all 100 liquid presets")
    parser.add_argument("--all", action="store_true", help="Generate all 100 presets")
    parser.add_argument("--id", nargs="+", help="Generate specific preset IDs (e.g. 001 022 055)")
    parser.add_argument("--category", help="Generate all presets in a category (nature, coffee, tea, soda, cocktail, potion, lab, element, sweet, cyber)")
    parser.add_argument("--custom", action="store_true", help="Generate a custom liquid animation")
    parser.add_argument("--vessel", default="tumbler")
    parser.add_argument("--motion", default="pour")
    parser.add_argument("--effect", default="none")
    parser.add_argument("--colors", help="Comma-separated 6 hex colors: bg,deep,mid,hi,bright,accent[,layer2]")
    parser.add_argument("--scale", type=int, default=4, help="Integer upscale factor from 64x64 (default 4 -> 256x256; use 1 for native 64x64 game sprites)")
    parser.add_argument("--transparent", action="store_true", help="Export with transparent background (RGBA PNG strip and 1-bit transparent GIF)")
    parser.add_argument("--spritesheet", action="store_true", help="Also export horizontal PNG sprite strip (<name>_strip.png) for game engines")
    parser.add_argument("--out", default="./output", help="Output directory (or .gif/.png file path for --custom)")
    parser.add_argument("--workers", type=int, default=os.cpu_count() or 4)
    args = parser.parse_args()

    catalog = load_catalog()

    if args.list:
        for p in catalog:
            print(f"{p['id']} | {p['category']:8s} | {p['vessel']:13s} | {p['motion']:7s} | {p['effect']:8s} | {p['name_zh']} ({p['slug']})")
        return

    if args.custom:
        if not args.colors:
            parser.error("--custom requires --colors bg,deep,mid,hi,bright,accent[,layer2]")
        cols = [hex2rgb(x) for x in args.colors.split(",")]
        preset = {
            "id": "999",
            "slug": "custom",
            "name_zh": "Custom",
            "category": "custom",
            "vessel": args.vessel,
            "motion": args.motion,
            "effect": args.effect,
            "palette": {
                "bg": cols[0], "deep": cols[1], "mid": cols[2],
                "hi": cols[3], "bright": cols[4], "accent": cols[5],
                "layer2": cols[6] if len(cols) > 6 else None,
            },
        }
        ext = ".png" if (args.spritesheet and not args.out.lower().endswith((".gif", ".png"))) else ".gif"
        out_path = args.out if args.out.lower().endswith((".gif", ".png")) else os.path.join(args.out, f"custom_liquid{ext}")
        path, sz = render_preset(preset, out_path, scale=args.scale, transparent=args.transparent, spritesheet=args.spritesheet)
        n_f = 40 if args.motion in ("pour", "fizz", "layered") else 32
        print(f"Generated {path} ({sz:,} bytes, frame={64 * args.scale}x{64 * args.scale}, frames={n_f})")
        return

    targets = []
    if args.all:
        targets = catalog
    elif args.category:
        targets = [p for p in catalog if p["category"] == args.category]
    elif args.id:
        id_set = {i.zfill(3) for i in args.id}
        targets = [p for p in catalog if p["id"] in id_set]
    else:
        parser.print_help()
        return

    os.makedirs(args.out, exist_ok=True)
    tasks = [(p, args.out, args.scale, args.transparent, args.spritesheet) for p in targets]
    total_bytes = 0
    if len(tasks) > 1 and args.workers > 1:
        with concurrent.futures.ProcessPoolExecutor(max_workers=min(args.workers, len(tasks))) as ex:
            for _, sz in ex.map(_worker, tasks):
                total_bytes += sz
    else:
        for task in tasks:
            _, sz = _worker(task)
            total_bytes += sz

    extra = " (+ PNG sprite strips)" if args.spritesheet else ""
    print(f"Generated {len(tasks)} liquid animations{extra} in {args.out} (total {total_bytes / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
