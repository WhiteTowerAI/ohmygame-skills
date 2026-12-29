#!/usr/bin/env python3
"""
Step 14C Offline Snow, Normal-Guided Roof/Prop Cap, and Exact O(N)
Felzenszwalb-Huttenlocher 2D EDT Ice Baker for Afterbloom (`afterbloom-ghibli/`).

Pure NumPy + Pillow (zero scipy / skimage dependencies).
All generated RGBA8 data textures are isolated under `godot/assets/iso/weather_maps/`
so albedo sprite PNGs stay 100% pure against the 96-color master palette.

Outputs under `godot/assets/iso/weather_maps/`:
  - continent/continent_slab_c{x}_{y}_{snow_map,ice_map}.png         (rot 0: 12 snow, 5 ice)
  - continent/continent_slab_r{1,2,3}_c{x}_{y}_{snow_map,ice_map}.png (rot 1..3 seamless stitched)
  - valley/valley_slab_{18,24,28}_{snow_map,ice_map}.png             (rot 0 legacy valley slabs)
  - valley/valley_slab_{18,24,28}_r{1,2,3}_{snow_map,ice_map}.png    (rot 1..3 legacy valley slabs)
  - caps/<stem>_cap_map.png                                          (all bldg_*.png w/ _n.png excl *_sails* / *_wheel* + flora/props)
  - weather_bake_manifest.json (backward-compatible + continent_rotations & valley_rotations)
"""
from __future__ import annotations

import argparse
import json
import math
import time
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parent.parent
ISO_DIR = REPO_ROOT / "godot" / "assets" / "iso"
CONTINENT_DIR = ISO_DIR / "tiles" / "continent_chunks"
CONTINENT_MANIFEST_PATH = CONTINENT_DIR / "continent_slab_manifest.json"
TILES_DIR = ISO_DIR / "tiles"
BLDG_DIR = ISO_DIR / "buildings"
SPRITES_DIR = ISO_DIR / "sprites"

WEATHER_OUT_DIR = ISO_DIR / "weather_maps"
CONTINENT_OUT_DIR = WEATHER_OUT_DIR / "continent"
VALLEY_OUT_DIR = WEATHER_OUT_DIR / "valley"
CAPS_OUT_DIR = WEATHER_OUT_DIR / "caps"

VALLEY_SIZES: tuple[int, ...] = (18, 24, 28)
LANDMARK_CAP_STEMS: tuple[str, ...] = (
    "bldg_landmark_plains_dormant",
    "bldg_landmark_plains_bloomed",
    "bldg_landmark_canyon_dormant",
    "bldg_landmark_canyon_bloomed",
    "bldg_landmark_jungle_dormant",
    "bldg_landmark_jungle_bloomed",
    "bldg_landmark_delta_dormant",
    "bldg_landmark_delta_bloomed",
)
AIR_MONITOR_CAP_STEMS: tuple[str, ...] = (
    "bldg_air_monitor",
    "bldg_air_monitor_era4",
)

NEVER = 9

# Sprite sheets to bake normal-guided snow caps for (in addition to all bldg_*.png).
# Tuple: (rel_path_from_iso_dir, max_depth, cell_w, cell_h, exclude_bottom_rows)
SPRITE_CAP_SPECS: list[tuple[str, float, int, int, int]] = [
    *[(f"sprites/{name}_r{r}.png", 4.8, 0, 0, 0)
      for name in ("dune_cut", "drift") for r in range(4)],
    ("sprites/flora_trees.png", 4.2, 64, 64, 9),
    ("sprites/flora_biomes.png", 4.2, 48, 64, 9),
    ("sprites/props_decor_era.png", 3.8, 32, 32, 0),
    ("sprites/props_decor.png", 3.8, 32, 32, 0),
    ("sprites/props_village.png", 3.8, 32, 32, 0),
    ("sprites/flora_trees_winter.png", 3.4, 64, 64, 9),
    ("sprites/flora_biomes_winter.png", 3.4, 48, 64, 9),
]


# ---------------------------------------------------------------------------
# Deterministic world-coordinate hashing & pure-NumPy spatial filters
# ---------------------------------------------------------------------------
def hash_u_scalar(x: int, y: int, salt: int) -> float:
    """Bit-for-bit deterministic world-coordinate hash in (0, 1)."""
    n = (
        ((x & 0xFFFFFFFF) * 73856093)
        ^ ((y & 0xFFFFFFFF) * 19349663)
        ^ ((salt & 0xFFFFFFFF) * 83492791)
    ) & 0xFFFFFFFF
    n = ((n ^ (n >> 16)) * 0x45D9F3B) & 0xFFFFFFFF
    n = ((n ^ (n >> 16)) * 0x45D9F3B) & 0xFFFFFFFF
    n = (n ^ (n >> 16)) & 0xFFFFFFFF
    return (n + 0.5) / 4294967296.0


def hash_u_grid(w: int, h: int, salt: int, ox: int = 0, oy: int = 0) -> np.ndarray:
    """Vectorized 2D deterministic world-coordinate hash in (0, 1)."""
    xs = ((np.arange(w, dtype=np.int64) + ox) & 0xFFFFFFFF).astype(np.uint64)
    ys = ((np.arange(h, dtype=np.int64) + oy) & 0xFFFFFFFF).astype(np.uint64)
    s_term = np.uint64(((salt & 0xFFFFFFFF) * 83492791) & 0xFFFFFFFF)
    n = (
        (xs[None, :] * np.uint64(73856093))
        ^ (ys[:, None] * np.uint64(19349663))
        ^ s_term
    ) & np.uint64(0xFFFFFFFF)
    n = ((n ^ (n >> np.uint64(16))) * np.uint64(0x45D9F3B)) & np.uint64(0xFFFFFFFF)
    n = ((n ^ (n >> np.uint64(16))) * np.uint64(0x45D9F3B)) & np.uint64(0xFFFFFFFF)
    n = (n ^ (n >> np.uint64(16))) & np.uint64(0xFFFFFFFF)
    return (n.astype(np.float64) + 0.5) / 4294967296.0


def box_sum(a: np.ndarray, r: int) -> np.ndarray:
    """Exact O(W*H) separable (2r+1)x(2r+1) box sum with edge clamping."""
    arr = np.asarray(a, dtype=np.float64)
    if r == 1:
        p = np.pad(arr, ((0, 0), (1, 1)), mode="edge")
        h_sum = p[:, :-2] + p[:, 1:-1] + p[:, 2:]
        p2 = np.pad(h_sum, ((1, 1), (0, 0)), mode="edge")
        return p2[:-2, :] + p2[1:-1, :] + p2[2:, :]
    h, w = arr.shape
    px = np.pad(arr, ((0, 0), (r, r)), mode="edge")
    csx = np.empty((h, w + 2 * r + 1), dtype=np.float64)
    csx[:, 0] = 0.0
    np.cumsum(px, axis=1, out=csx[:, 1:])
    h_sum = csx[:, 2 * r + 1 :] - csx[:, :w]

    py = np.pad(h_sum, ((r, r), (0, 0)), mode="edge")
    csy = np.empty((h + 2 * r + 1, w), dtype=np.float64)
    csy[0, :] = 0.0
    np.cumsum(py, axis=0, out=csy[1:, :])
    return csy[2 * r + 1 :, :] - csy[:h, :]


def jitter_grid(w: int, h: int, salt: int, r: int, ox: int = 0, oy: int = 0) -> np.ndarray:
    """Smooth zero-mean unit-spread box-blurred hash noise."""
    n = float((2 * r + 1) * (2 * r + 1))
    sd = 0.0962250448649376 if r == 1 else 0.0577350269189626
    s = box_sum(hash_u_grid(w, h, salt, ox, oy), r)
    return (s / n - 0.5) / sd


def rgb_to_hsv_np(rgb: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Pure NumPy RGB (uint8 HxWx3) -> H [0..360), S [0..1], V [0..255]."""
    rf = rgb[..., 0].astype(np.float64)
    gf = rgb[..., 1].astype(np.float64)
    bf = rgb[..., 2].astype(np.float64)
    mx = np.maximum(np.maximum(rf, gf), bf)
    mn = np.minimum(np.minimum(rf, gf), bf)
    df = mx - mn
    h = np.zeros_like(mx)
    nz = df > 1e-6
    r_max = nz & (mx == rf)
    g_max = nz & (~r_max) & (mx == gf)
    b_max = nz & (~r_max) & (~g_max)
    h[r_max] = (60.0 * ((gf[r_max] - bf[r_max]) / df[r_max]) + 360.0) % 360.0
    h[g_max] = (60.0 * ((bf[g_max] - rf[g_max]) / df[g_max]) + 120.0) % 360.0
    h[b_max] = (60.0 * ((rf[b_max] - gf[b_max]) / df[b_max]) + 240.0) % 360.0
    s = np.where(mx > 1e-6, df / np.maximum(mx, 1e-6), 0.0)
    return h, s, mx


def tone_index_arr(lum: np.ndarray, lo: float, hi: float) -> np.ndarray:
    denom = max(hi - lo, 1.0)
    return np.clip((lum - lo) / denom * 5.0, 0.0, 4.999).astype(np.uint8)


# ---------------------------------------------------------------------------
# Exact O(W*H) Felzenszwalb-Huttenlocher 2D Euclidean Distance Transform
# ---------------------------------------------------------------------------
def edt_2d_exact(mask: np.ndarray) -> np.ndarray:
    """
    Exact O(W*H) Felzenszwalb-Huttenlocher 2D Euclidean Distance Transform.
    Returns Euclidean distance from every True pixel in `mask` to the nearest
    in-bounds False pixel (0.0 for False pixels).
    """
    h, w = mask.shape
    inf_val = 1e20

    # Pass 1: exact 1D distance along columns
    dy = np.zeros((h, w), dtype=np.float64)
    cur = np.full(w, inf_val, dtype=np.float64)
    for y in range(h):
        cur = np.where(mask[y], cur + 1.0, 0.0)
        dy[y] = cur
    cur = np.full(w, inf_val, dtype=np.float64)
    for y in range(h - 1, -1, -1):
        cur = np.where(mask[y], cur + 1.0, 0.0)
        np.minimum(dy[y], cur, out=dy[y])
    g = dy * dy

    # Active candidate columns per row (any finite non-zero g OR boundary of zero run)
    nz_g = g > 0.0
    has_left = np.zeros_like(nz_g)
    has_right = np.zeros_like(nz_g)
    has_left[:, 1:] = nz_g[:, :-1]
    has_right[:, :-1] = nz_g[:, 1:]
    active = (nz_g | has_left | has_right) & (g < 1e19)
    row_has = mask.any(axis=1)

    out_sq = np.zeros((h, w), dtype=np.float64)
    v = [0] * w
    z = [0.0] * (w + 1)

    for y in range(h):
        if not row_has[y]:
            continue
        f_row = g[y].tolist()
        cand_xs = np.nonzero(active[y])[0].tolist()
        if not cand_xs:
            continue

        q0 = cand_xs[0]
        k = 0
        v[0] = q0
        z[0] = -inf_val
        z[1] = inf_val
        for idx in range(1, len(cand_xs)):
            q = cand_xs[idx]
            fq = f_row[q]
            qq = q * q
            while True:
                vk = v[k]
                s = ((fq + qq) - (f_row[vk] + vk * vk)) / (2.0 * (q - vk))
                if k > 0 and s <= z[k]:
                    k -= 1
                else:
                    break
            k += 1
            v[k] = q
            z[k] = s
            z[k + 1] = inf_val

        water_xs = np.nonzero(mask[y])[0].tolist()
        k = 0
        res_row = out_sq[y]
        for x in water_xs:
            while z[k + 1] < x:
                k += 1
            vk = v[k]
            dx = x - vk
            res_row[x] = dx * dx + f_row[vk]

    return np.sqrt(out_sq)


# ---------------------------------------------------------------------------
# 1. Ground Snow Stage Baker (Stitched Full Continent & Individual Valley Slabs)
# ---------------------------------------------------------------------------
def derive_ground_masks(
    ground: np.ndarray,
    ground_n: np.ndarray,
    water: np.ndarray,
) -> dict[str, np.ndarray]:
    """
    Derive shelter and never-snow masks from ground albedo, ground normal (+Y UP),
    and binary water mask.
      - Water pixels (`river_mask >= 128`) are strictly NEVER snow.
      - Transparent paper margins outside the floating island are strictly NEVER snow.
      - Cutaway cliff walls (`ny < 0.45`), steep dark riverbank soil, dark ink cliff rims,
        and blue waterfall edges are strictly NEVER snow.
    """
    transparent = ground[..., 3] < 128
    ny = (ground_n[..., 1].astype(np.float64) / 255.0) * 2.0 - 1.0
    hue, _sat, val = rgb_to_hsv_np(ground[..., :3])

    cliff = (
        (ny < 0.45)
        | ((hue < 36.0) & (val < 72.0))
        | ((hue < 36.0) & (val < 125.0) & (ny < 0.68))
        | ((hue >= 175.0) & (hue <= 235.0))
    )
    never = water | transparent | cliff

    # Natural canopy shelter: dense emerald jungle/forest + slight shelter along cliffs
    jungle = (~never) & (hue >= 100.0) & (hue <= 175.0)
    shelter_forest = box_sum(jungle.astype(np.float64), 4) / 81.0
    near_cliff = box_sum(cliff.astype(np.float64), 3) / 49.0
    shelter = np.clip(0.05 + 0.50 * shelter_forest + 0.25 * near_cliff, 0.0, 0.88)
    shelter[never] = 1.0

    return {
        "water": water,
        "cliff": cliff,
        "never": never,
        "shelter": shelter,
    }


def pick_seeds_fast(weight: np.ndarray, n: int, salt: int, ox: int, oy: int) -> np.ndarray:
    """Weighted random pixel selection without replacement via largest log(u) / weight."""
    if n <= 0:
        return np.zeros((0, 2), dtype=np.int32)
    h, w = weight.shape
    ys, xs = np.nonzero(weight > 0.0)
    if len(ys) == 0:
        return np.zeros((0, 2), dtype=np.int32)
    u = hash_u_grid(w, h, salt, ox, oy)
    keys = np.log(u[ys, xs]) / weight[ys, xs]
    k = min(n, len(keys))
    if k < len(keys):
        top_idx = np.argpartition(-keys, k - 1)[:k]
        order = np.lexsort((ys[top_idx] * w + xs[top_idx], -keys[top_idx]))
        sel = top_idx[order]
    else:
        order = np.lexsort((ys * w + xs, -keys))
        sel = order
    return np.stack([xs[sel], ys[sel]], axis=1).astype(np.int32)


def seed_distance_fast(
    seeds: np.ndarray,
    w: int,
    h: int,
    rmin: float,
    rmax: float,
    salt: int,
    reach: float,
    ox: int,
    oy: int,
) -> np.ndarray:
    """Vectorized bounded-window anisotropic distance to nearest cluster seed (world-seeded)."""
    d = np.full((h, w), 99.0, dtype=np.float64)
    if len(seeds) == 0:
        return d
    for i in range(len(seeds)):
        sx_i = int(seeds[i, 0])
        sy_i = int(seeds[i, 1])
        wx_i = sx_i + ox
        wy_i = sy_i + oy
        r = rmin + (rmax - rmin) * hash_u_scalar(wx_i, wy_i, salt)
        sx = 0.55 + 0.45 * hash_u_scalar(wx_i, wy_i, salt + 17)
        sy = 0.85 + 0.40 * hash_u_scalar(wx_i, wy_i, salt + 31)
        k = int(math.ceil(reach * r / min(sx, sy))) + 1
        y0 = max(sy_i - k, 0)
        y1 = min(sy_i + k + 1, h)
        x0 = max(sx_i - k, 0)
        x1 = min(sx_i + k + 1, w)
        dy_vec = (np.arange(y0, y1, dtype=np.float64) - sy_i) * sy
        dx_vec = (np.arange(x0, x1, dtype=np.float64) - sx_i) * sx
        dd = np.sqrt(dy_vec[:, None] ** 2 + dx_vec[None, :] ** 2) / r
        sub = d[y0:y1, x0:x1]
        np.minimum(sub, dd, out=sub)
    return d


def bake_ground_canvas(
    ground: np.ndarray,
    ground_n: np.ndarray,
    water: np.ndarray,
    ox: int,
    oy: int,
    shared_lum_bounds: tuple[float, float] | None = None,
) -> tuple[np.ndarray, dict[str, Any]]:
    """
    Bake RGBA8 Ground Snow Stage Map on an entire canvas (stitched continent or valley slab):
      R = stage 1..4 (0 = never)
      G = snow tone 0..4
      B = shelter 0..254 (255 = water/cliff/transparent never-snow)
      A = 255
    """
    t0 = time.perf_counter()
    h, w = ground.shape[:2]
    masks = derive_ground_masks(ground, ground_n, water)
    shelter = masks["shelter"]
    never = masks["never"]
    dry = ~never

    L = (
        30.0 * ground[..., 0].astype(np.float64)
        + 59.0 * ground[..., 1].astype(np.float64)
        + 11.0 * ground[..., 2].astype(np.float64)
    )
    s3 = box_sum(L, 1)

    s3_xp = np.empty_like(s3)
    s3_xp[:, :-1] = s3[:, 1:]
    s3_xp[:, -1] = s3[:, -1]
    s3_xm = np.empty_like(s3)
    s3_xm[:, 1:] = s3[:, :-1]
    s3_xm[:, 0] = s3[:, 0]

    s3_yp = np.empty_like(s3)
    s3_yp[:-1, :] = s3[1:, :]
    s3_yp[-1, :] = s3[-1, :]
    s3_ym = np.empty_like(s3)
    s3_ym[1:, :] = s3[:-1, :]
    s3_ym[0, :] = s3[0, :]

    gx = s3_xp - s3_xm
    gy = s3_yp - s3_ym
    edge = np.clip(np.hypot(gx, gy) / 1800.0 / 20.0, 0.0, 1.0)
    tex = np.clip((9.0 * L - s3) / 22500.0 + 0.5, 0.0, 1.0) * (1.0 - 0.8 * edge)

    opn = dry & (edge < 0.7)
    w_open = np.where(opn, (1.0 - 0.75 * shelter) ** 2 + 0.08, 0.0)
    w_wood = np.where(dry & (shelter >= 0.45), 1.0, 0.0)

    dry_px = int(dry.sum())
    open_px = int(opn.sum())
    wood_px = int((w_wood > 0.0).sum())
    open_scale = open_px / 57600.0
    wood_scale = wood_px / 24000.0

    n_d1 = max(1, int(round(56.0 * open_scale)))
    n_d2 = max(1, int(round(92.0 * open_scale)))
    n_d2w = int(round(26.0 * wood_scale)) if wood_px > 256 else 0
    n_d3w = int(round(72.0 * wood_scale)) if wood_px > 256 else 0

    j3 = jitter_grid(w, h, 31, 1, ox, oy)
    j5 = jitter_grid(w, h, 32, 2, ox, oy)
    jj = 0.28 * j3 + 0.12 * j5

    d1 = seed_distance_fast(pick_seeds_fast(w_open, n_d1, 11, ox, oy), w, h, 0.7, 2.6, 21, 7.5, ox, oy)
    d2 = seed_distance_fast(pick_seeds_fast(w_open, n_d2, 12, ox, oy), w, h, 0.8, 2.8, 22, 6.1, ox, oy)
    d2w = seed_distance_fast(pick_seeds_fast(w_wood, n_d2w, 13, ox, oy), w, h, 0.6, 1.8, 23, 4.4, ox, oy)
    d3w = seed_distance_fast(pick_seeds_fast(w_wood, n_d3w, 14, ox, oy), w, h, 1.0, 3.2, 24, 4.4, ox, oy)

    st = np.full((h, w), NEVER, dtype=np.int32)
    holes = [np.zeros((h, w), dtype=bool) for _ in range(3)]
    lone = hash_u_grid(w, h, 33, ox, oy)

    a1 = d1 + jj
    a2 = d2 + jj
    top = 1.9

    # Stage 3, then 2, then 1: earlier stage overwrites later stage
    for stage in (3, 2, 1):
        ring_u = hash_u_grid(w, h, (41, 42, 43)[stage - 1], ox, oy)
        hole_u = hash_u_grid(w, h, (51, 52, 53)[stage - 1], ox, oy)
        loose = 0.38 if stage == 1 else 0.32
        hole_prob = 0.15 if stage == 3 else 0.22

        if stage == 3:
            dn = np.minimum(np.minimum(a1 / 2.6, a2 / 1.9), d3w + jj)
        elif stage == 2:
            dn = np.minimum(np.minimum(a1 / 1.8, a2), d2w + jj)
        else:
            dn = a1

        core = dn <= 1.0
        is_hole = core & (tex < 0.45) & (hole_u < hole_prob)
        snow = (core & (~is_hole)) | ((dn > 1.0) & (dn < top) & (ring_u < loose * (top - dn) / 0.9))

        if stage == 3:
            snow = snow | (
                dry
                & (shelter < 0.45)
                & (~is_hole)
                & (~((tex < 0.4) & (lone < 0.06)))
            )
        elif stage == 2:
            snow = snow | (opn & (lone < 0.012))
        else:
            snow = snow | (opn & (lone > 0.996))

        holes[stage - 1] = is_hole
        st[snow & dry] = stage

    # Holes fill at the next stage
    for k in range(3):
        fill_mask = holes[k] & dry & (st < (k + 2))
        st[fill_mask] = k + 2

    # Stage 4: all remaining eligible dry land
    st[(st == NEVER) & dry] = 4

    lum = L / 100.0
    if shared_lum_bounds is not None:
        lo, hi = shared_lum_bounds
    else:
        lo, hi = np.percentile(lum[dry], [5.0, 97.0])
    tone = tone_index_arr(lum, float(lo), float(hi))

    r_ch = np.where(st == NEVER, 0, st).astype(np.uint8)
    b_ch = np.where(never, 255, np.clip(np.rint(shelter * 254.0), 0, 254)).astype(np.uint8)

    out = np.empty((h, w, 4), dtype=np.uint8)
    out[..., 0] = r_ch
    out[..., 1] = tone
    out[..., 2] = b_ch
    out[..., 3] = 255

    ms = (time.perf_counter() - t0) * 1000.0
    stage_counts = {str(s): int((r_ch == s).sum()) for s in range(5)}
    stage_shares_dry = {str(s): round(stage_counts[str(s)] / max(dry_px, 1), 6) for s in range(1, 5)}

    meta = {
        "ground_bake_ms": round(ms, 2),
        "dry_px": dry_px,
        "open_px": open_px,
        "wood_px": wood_px,
        "lum_bounds": [round(float(lo), 4), round(float(hi), 4)],
        "seeds": {"d1": n_d1, "d2": n_d2, "d2w": n_d2w, "d3w": n_d3w},
        "stage_counts": stage_counts,
        "stage_shares_dry": stage_shares_dry,
        "masks": masks,
    }
    return out, meta


# ---------------------------------------------------------------------------
# 2. Exact O(N) FH 2D EDT Ice Map Baker (Stitched Continent & Valley Slabs)
# ---------------------------------------------------------------------------
def _trace_cracks(
    water: np.ndarray,
    dist: np.ndarray,
    ox: int,
    oy: int,
    salt_seed: int,
    num_cracks: int = 12,
    min_seps: tuple[float, ...] = (36.0, 20.0, 0.0),
) -> dict[tuple[int, int], float]:
    """
    Generate `num_cracks` well-spaced branching hairline crack paths across wide water (dist > 5).
    Returns {(y, x): u in (0..1]} representing progressive reveal fraction along each crack.
    """
    h, w = water.shape
    deep = water & (dist > 5.0)
    ys, xs = np.nonzero(deep)
    if len(ys) == 0:
        return {}

    u_grid = hash_u_grid(w, h, 74, ox, oy)
    scores = u_grid[ys, xs]
    pool_k = min(len(scores), 4000)
    if pool_k < len(scores):
        top_idx = np.argpartition(-scores, pool_k - 1)[:pool_k]
    else:
        top_idx = np.arange(len(scores))
    order = np.lexsort((ys[top_idx] * w + xs[top_idx], -scores[top_idx]))
    cand = top_idx[order]

    chosen: list[tuple[int, int]] = []
    for min_sep in min_seps:
        min_sep2 = min_sep * min_sep
        for ci in cand:
            cy, cx = int(ys[ci]), int(xs[ci])
            if any((cx - px) ** 2 + (cy - py) ** 2 < min_sep2 for py, px in chosen):
                continue
            chosen.append((cy, cx))
            if len(chosen) >= num_cracks:
                break
        if len(chosen) >= num_cracks:
            break

    found: dict[tuple[int, int], float] = {}
    for c, (sy, sx) in enumerate(chosen):
        fx = float(sx)
        fy = float(sy)
        salt = 75 + salt_seed * 13
        ang = (hash_u_scalar(c, 0, salt) - 0.5) + (0.0 if hash_u_scalar(c, 1, salt) < 0.5 else math.pi)
        steps = 20 + int(hash_u_scalar(c, 2, salt) * 24)
        path: list[tuple[int, int]] = []
        j = 3
        for _ in range(steps):
            path.append((int(math.floor(fy + 0.5)), int(math.floor(fx + 0.5))))
            ang += (hash_u_scalar(c, j, salt) - 0.5) * 1.15
            j += 1
            fx += math.cos(ang)
            fy += 0.5 * math.sin(ang)  # 2:1 isometric projection bias
            if hash_u_scalar(c, j, salt) < 0.14:
                bx, by = fx, fy
                ba = ang + (-1.05 if hash_u_scalar(c, j + 1, salt) < 0.5 else 1.05)
                b_steps = 4 + int(hash_u_scalar(c, j + 2, salt) * 6)
                for _ in range(b_steps):
                    bx += math.cos(ba)
                    by += 0.5 * math.sin(ba)
                    path.append((int(math.floor(by + 0.5)), int(math.floor(bx + 0.5))))
            j += 3

        plen = max(len(path), 1)
        for k_idx, (py, px) in enumerate(path):
            if 0 <= py < h and 0 <= px < w and water[py, px]:
                u_val = float(k_idx + 1) / float(plen)
                prev = found.get((py, px), 9.0)
                if u_val < prev:
                    found[(py, px)] = u_val
    return found


def bake_ice_canvas(
    water: np.ndarray,
    river_bed: np.ndarray,
    ox: int,
    oy: int,
    salt_seed: int,
    num_cracks: int = 12,
    min_seps: tuple[float, ...] = (36.0, 20.0, 0.0),
    distance_field: np.ndarray | None = None,
    basin_maximum: float | None = None,
) -> tuple[np.ndarray, dict[str, Any]]:
    """
    Bake RGBA8 Exact FH 2D EDT Ice Map on an entire canvas:
      R = clamp(round((dist + 1.2 * j5) * dist_scale), 0, 254)
      G = ice tone 0..4 from river_bed brightness (one step lighter than water depth)
      B = (128 if 2:1 diagonal glare else 0) + ice_snow_stage(0..3)
      A = 255 solid ice, 200..250 branching hairline crack, 0 non-water
    """
    t0 = time.perf_counter()
    h, w = water.shape
    water_px = int(water.sum())

    t_edt0 = time.perf_counter()
    dist = edt_2d_exact(water) if distance_field is None else distance_field
    edt_ms = (time.perf_counter() - t_edt0) * 1000.0

    max_dist = float(dist[water].max()) if water_px > 0 else 0.0
    if basin_maximum is not None:
        max_dist = basin_maximum
    dist_scale = min(8.0, 240.0 / max(max_dist + 4.0, 24.0))

    j5 = jitter_grid(w, h, 71, 2, ox, oy)
    big = box_sum(hash_u_grid(w, h, 72, ox, oy), 3)
    rnd = hash_u_grid(w, h, 73, ox, oy)

    # 3-stage ice snowdrift ranking (shore-first, world-continuous)
    ice_snow = np.zeros((h, w), dtype=np.uint8)
    if water_px > 0:
        wy_idx, wx_idx = np.nonzero(water)
        big_w = big[wy_idx, wx_idx]
        bmin = float(big_w.min())
        bmax = float(big_w.max())
        bb = (big_w - bmin) / max(bmax - bmin, 1e-6)
        scores = 0.55 * (dist[wy_idx, wx_idx] / max(max_dist, 1e-6)) + 0.40 * bb + 0.10 * rnd[wy_idx, wx_idx]
        lin = wy_idx * w + wx_idx
        order = np.lexsort((lin, scores))
        frac = np.empty(water_px, dtype=np.float64)
        frac[order] = np.arange(water_px, dtype=np.float64) / max(water_px - 1, 1)
        s_vals = np.where(frac < 0.15, 1, np.where(frac < 0.42, 2, np.where(frac < 0.68, 3, 0))).astype(np.uint8)
        ice_snow[wy_idx, wx_idx] = s_vals

    # Branching hairline cracks across wide water (dist > 5)
    cracks = _trace_cracks(water, dist, ox, oy, salt_seed, num_cracks=num_cracks, min_seps=min_seps)

    # Ice tone 0..4 from river_bed brightness (one step lighter than water depth)
    bed_lum = (
        30.0 * river_bed[..., 0].astype(np.float64)
        + 59.0 * river_bed[..., 1].astype(np.float64)
        + 11.0 * river_bed[..., 2].astype(np.float64)
    ) / 100.0
    if water_px > 0:
        b_lo, b_hi = np.percentile(bed_lum[water], [5.0, 95.0])
        b_lo = min(float(b_lo), 100.0)
        b_hi = max(float(b_hi), 195.0)
    else:
        b_lo, b_hi = 95.0, 200.0
    base_tone = np.clip(np.floor((bed_lum - b_lo) / max(b_hi - b_lo, 1.0) * 4.0), -1.0, 3.0).astype(np.int32)
    ice_tone = np.clip(base_tone + 1, 0, 4).astype(np.uint8)

    # 2:1 isometric diagonal glare streaks in continuous world space (sl = world_x - 2.0 * world_y)
    wx_coord = (np.arange(w, dtype=np.float64) + ox)[None, :]
    wy_coord = (np.arange(h, dtype=np.float64) + oy)[:, None]
    sl = wx_coord - 2.0 * wy_coord
    glare = ((np.mod(sl, 48.0) < 1.8) | (np.mod(sl + 6.0, 48.0) < 0.9)) & (dist > 3.0) & water

    dj = dist + 1.2 * j5
    r_ch = np.clip(np.floor(dj * dist_scale + 0.5), 0.0, 254.0).astype(np.uint8)
    b_ch = (np.where(glare, 128, 0) + ice_snow).astype(np.uint8)
    a_ch = np.where(water, 255, 0).astype(np.uint8)
    for (py, px), u_val in cracks.items():
        a_ch[py, px] = np.uint8(200 + int(math.floor(u_val * 50.0 + 0.5)))

    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[water, 0] = r_ch[water]
    out[water, 1] = ice_tone[water]
    out[water, 2] = b_ch[water]
    out[water, 3] = a_ch[water]

    ms = (time.perf_counter() - t0) * 1000.0
    meta = {
        "max_dist": round(max_dist, 4),
        "dist_scale": round(dist_scale, 4),
        "water_px": water_px,
        "edt_ms": round(edt_ms, 2),
        "ice_bake_ms": round(ms, 2),
        "max_encoded_r": int(out[water, 0].max()) if water_px > 0 else 0,
        "crack_px": len(cracks),
        "glare_px": int(glare.sum()),
        "dist_field": dist,
    }
    return out, meta


# ---------------------------------------------------------------------------
# 3. Normal-Guided Roof, Bridge, Flora & Prop Snow Cap Baker
# ---------------------------------------------------------------------------
def _bake_cap_cell(
    sprite: np.ndarray,
    normal: np.ndarray,
    emit: np.ndarray | None,
    max_depth: float,
    salt_offset: int,
    exclude_bottom_rows: int = 0,
) -> tuple[np.ndarray, dict[str, int]]:
    """Bake normal-guided top-edge snow cap stages (1..3) for a single sprite/cell."""
    h, w = sprite.shape[:2]
    solid = sprite[..., 3] > 0
    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[..., 3] = 255

    if not solid.any():
        return out, {"stage1": 0, "stage2": 0, "stage3": 0, "total": 0}

    lum = (
        30.0 * sprite[..., 0].astype(np.float64)
        + 59.0 * sprite[..., 1].astype(np.float64)
        + 11.0 * sprite[..., 2].astype(np.float64)
    ) / 100.0
    lo, hi = np.percentile(lum[solid], [10.0, 95.0])

    # Afterbloom normal maps use +Y UP: N.y > 0.42 strictly isolates roofs, awnings & canopy tops
    ny = (normal[..., 1].astype(np.float64) / 255.0) * 2.0 - 1.0

    # Strictly exclude glowing windows / lanterns where emit alpha > 0 and max(r,g,b) > 10
    is_emit = np.zeros((h, w), dtype=bool)
    if emit is not None:
        is_emit = (emit[..., 3] > 0) & (emit[..., :3].max(axis=-1) > 10)

    up_surface = solid & (ny > 0.42) & (~is_emit)
    if exclude_bottom_rows > 0 and h > exclude_bottom_rows:
        up_surface[h - exclude_bottom_rows :, :] = False

    # SpriteCook top-down column surface & shingle/clump step-edge scan
    rows = np.full((h, w), 99, dtype=np.int32)
    for x in range(w):
        run = 99
        for y in range(h):
            if not up_surface[y, x]:
                run = 99
                continue
            top = (y == 0) or (not up_surface[y - 1, x])
            if (not top) and y >= 2 and up_surface[y - 2, x] and (lum[y, x] - lum[y - 2, x] > 24.0):
                top = True
            run = 0 if top else run + 1
            rows[y, x] = run

    j = jitter_grid(w, h, 61 + salt_offset, 1)
    nz = box_sum(hash_u_grid(w, h, 62 + salt_offset), 1) / 9.0
    nz_max = max(float(nz.max()), 1e-6)

    dj = rows.astype(np.float64) + 0.6 * j
    rel = (lum - lo) / max(float(hi - lo), 1.0)
    cand_mask = up_surface & (dj < max_depth) & (rel > 0.10) & (~((dj < 0.5) & (rel < 0.15)))

    stages = np.zeros((h, w), dtype=np.uint8)
    c_ys, c_xs = np.nonzero(cand_mask)
    n_cand = len(c_ys)
    if n_cand > 0:
        ny_bonus = np.clip((ny[c_ys, c_xs] - 0.42) / 0.58, 0.0, 1.0)
        scores = (
            0.35 * (dj[c_ys, c_xs] / max_depth)
            + 0.25 * (1.0 - np.clip(rel[c_ys, c_xs], 0.0, 1.0))
            + 0.40 * (nz[c_ys, c_xs] / nz_max)
            - 0.14 * ny_bonus
        )
        lin = c_ys * w + c_xs
        order = np.lexsort((lin, scores))
        ranks = np.empty(n_cand, dtype=np.float64)
        ranks[order] = np.arange(n_cand, dtype=np.float64) / max(n_cand - 1, 1)
        st_vals = np.where(ranks < 0.22, 1, np.where(ranks < 0.58, 2, 3)).astype(np.uint8)
        stages[c_ys, c_xs] = st_vals

    tones = tone_index_arr(lum, float(lo), float(hi))
    out[..., 0] = stages
    out[..., 1] = tones
    out[..., 2] = 0
    out[..., 3] = 255

    counts = {
        "stage1": int((stages == 1).sum()),
        "stage2": int((stages == 2).sum()),
        "stage3": int((stages == 3).sum()),
        "total": n_cand,
    }
    return out, counts


def discover_cap_targets() -> list[tuple[Path, str, float, int, int, int]]:
    """
    Discover every building/bridge PNG in buildings/bldg_*.png and Step 15B modular
    rooftop crowns in buildings/tower_roof_*.png (with paired *_n.png, skipping
    *_sails*, *_wheel*, and strictly excluding mid-tower tower_floor_* slices so
    snow never floats mid-tower!) plus required flora/prop sheets.
    Returns list of (src_path, rel_iso_path, max_depth, cell_w, cell_h, excl_bot).
    """
    targets: list[tuple[Path, str, float, int, int, int]] = []
    if BLDG_DIR.is_dir():
        for p in sorted(BLDG_DIR.glob("bldg_*.png")):
            stem = p.stem
            if stem.endswith("_n") or stem.endswith("_emit") or "_sails" in stem or "_wheel" in stem:
                continue
            if stem.startswith("tower_floor_"):
                continue
            if not (p.parent / f"{stem}_n.png").is_file():
                continue
            rel = f"buildings/{p.name}"
            if stem in ("bldg_cliff_driller", "bldg_cliff_driller_era5"):
                # 320x68 = 4 animation frames of 80x68
                targets.append((p, rel, 4.6, 80, 68, 0))
            elif "windmill" in stem:
                targets.append((p, rel, 4.8, 0, 0, 0))
            elif "bridge_tile" in stem:
                targets.append((p, rel, 4.0, 0, 0, 0))
            elif stem in LANDMARK_CAP_STEMS:
                targets.append((p, rel, 4.6, 0, 0, 0))
            elif stem in AIR_MONITOR_CAP_STEMS:
                targets.append((p, rel, 4.2, 0, 0, 0))
            else:
                targets.append((p, rel, 5.0, 0, 0, 0))

        # Step 15B Modular Mixed-Use High-Rise Rooftop Crowns ONLY (tower_floor_* strictly excluded!)
        for p in sorted(BLDG_DIR.glob("tower_roof_*.png")):
            stem = p.stem
            if stem.endswith("_n") or stem.endswith("_emit"):
                continue
            if not (p.parent / f"{stem}_n.png").is_file():
                continue
            rel = f"buildings/{p.name}"
            targets.append((p, rel, 4.6, 0, 0, 0))

    for rel, max_depth, cw, ch, excl_bot in SPRITE_CAP_SPECS:
        p = ISO_DIR / rel
        if p.is_file() and (p.parent / f"{p.stem}_n.png").is_file():
            targets.append((p, rel, max_depth, cw, ch, excl_bot))

    return targets


def bake_cap_sprite(
    src_path: Path,
    rel_iso: str,
    max_depth: float,
    cell_w: int,
    cell_h: int,
    exclude_bottom_rows: int,
) -> tuple[np.ndarray, dict[str, Any]]:
    t0 = time.perf_counter()
    sp = np.asarray(Image.open(src_path).convert("RGBA"))
    nm = np.asarray(Image.open(src_path.parent / f"{src_path.stem}_n.png").convert("RGBA"))
    em_path = src_path.parent / f"{src_path.stem}_emit.png"
    em = np.asarray(Image.open(em_path).convert("RGBA")) if em_path.is_file() else None

    h, w = sp.shape[:2]
    if src_path.stem.startswith("bldg_atl_"):
        # Each water atlas shares one roof. Bake it once, keeping the mask
        # for the entire moving jet and its receiving pool clear of snow.
        name = src_path.stem.removeprefix("bldg_atl_")
        art = REPO_ROOT / "aseprite/atlantic"
        with Image.open(art / "art" / (name + ".png")) as source:
            cell_w, cell_h = source.size
        if h != cell_h or w % cell_w:
            raise ValueError(f"Misaligned regional sheet {name}")
        nm_cell = nm[:, :cell_w].copy()
        if w > cell_w:
            with Image.open(art / "water/masks" / (name + ".png")) as mask:
                nm_cell[np.asarray(mask.convert("RGBA"))[..., 3] > 0, 1] = 128
        one, counts = _bake_cap_cell(
            sp[:, :cell_w], nm_cell, em[:, :cell_w] if em is not None else None, max_depth, 0
        )
        out = np.tile(one, (1, w // cell_w, 1))
        counts = {k: v * (w // cell_w) for k, v in counts.items()}
    elif cell_w <= 0 or cell_h <= 0:
        out, counts = _bake_cap_cell(sp, nm, em, max_depth, salt_offset=0, exclude_bottom_rows=exclude_bottom_rows)
    else:
        out = np.zeros((h, w, 4), dtype=np.uint8)
        out[..., 3] = 255
        counts = {"stage1": 0, "stage2": 0, "stage3": 0, "total": 0}
        cell_idx = 0
        for cy in range(0, h, cell_h):
            for cx in range(0, w, cell_w):
                sub_sp = sp[cy : cy + cell_h, cx : cx + cell_w]
                sub_nm = nm[cy : cy + cell_h, cx : cx + cell_w]
                sub_em = em[cy : cy + cell_h, cx : cx + cell_w] if em is not None else None
                sub_out, sub_cnt = _bake_cap_cell(
                    sub_sp,
                    normal=sub_nm,
                    emit=sub_em,
                    max_depth=max_depth,
                    salt_offset=cell_idx * 7,
                    exclude_bottom_rows=exclude_bottom_rows,
                )
                out[cy : cy + cell_h, cx : cx + cell_w] = sub_out
                for k in counts:
                    counts[k] += sub_cnt[k]
                cell_idx += 1

    ms = (time.perf_counter() - t0) * 1000.0
    stem = src_path.stem
    cap_res = f"res://assets/iso/weather_maps/caps/{stem}_cap_map.png"
    src_res = f"res://assets/iso/{rel_iso}"
    return out, {
        "source": src_res,
        "cap_map": cap_res,
        "w": w,
        "h": h,
        "cell_w": cell_w,
        "cell_h": cell_h,
        "max_depth": max_depth,
        "stage1": counts["stage1"],
        "stage2": counts["stage2"],
        "stage3": counts["stage3"],
        "total_cap_px": counts["total"],
        "bake_ms": round(ms, 2),
    }


# ---------------------------------------------------------------------------
# Verification Helpers (--verify)
# ---------------------------------------------------------------------------
def verify_edt_exact(
    label: str,
    water: np.ndarray,
    dist: np.ndarray,
    sample_count: int = 250,
    seed: int = 20261208,
) -> float:
    """Compare exact FH 2D EDT against brute-force shore Euclidean distance on `sample_count` random water pixels."""
    pad = np.pad(water, 1, mode="constant", constant_values=False)
    adj = (
        pad[:-2, :-2]
        | pad[:-2, 1:-1]
        | pad[:-2, 2:]
        | pad[1:-1, :-2]
        | pad[1:-1, 2:]
        | pad[2:, :-2]
        | pad[2:, 1:-1]
        | pad[2:, 2:]
    )
    shore = (~water) & adj
    sy, sx = np.nonzero(shore)
    wy, wx = np.nonzero(water)
    if len(wy) == 0:
        return 0.0
    rng = np.random.default_rng(seed)
    n = min(sample_count, len(wy))
    idx = rng.choice(len(wy), size=n, replace=False)
    max_err = 0.0
    for i in idx:
        py, px = int(wy[i]), int(wx[i])
        bf = float(np.sqrt(((sy - py) ** 2 + (sx - px) ** 2).min()))
        err = abs(float(dist[py, px]) - bf)
        if err > max_err:
            max_err = err
    return max_err


# ---------------------------------------------------------------------------
# Main Bake Pipeline
# ---------------------------------------------------------------------------
def run_bake(do_verify: bool) -> dict[str, Any]:
    CONTINENT_OUT_DIR.mkdir(parents=True, exist_ok=True)
    VALLEY_OUT_DIR.mkdir(parents=True, exist_ok=True)
    CAPS_OUT_DIR.mkdir(parents=True, exist_ok=True)

    t_all0 = time.perf_counter()
    verify_errors: list[str] = []

    # -----------------------------------------------------------------------
    # A. Full 96x96 Continent Stitched Seam-Free Snow & Exact FH 2D EDT Ice
    #    Across ALL Available Rotations (rot 0 backward-compatible + rot 1..3)
    # -----------------------------------------------------------------------
    c_manifest = json.loads(CONTINENT_MANIFEST_PATH.read_text(encoding="utf-8"))
    ox0, oy0 = int(c_manifest["world_origin"][0]), int(c_manifest["world_origin"][1])
    cw, ch = int(c_manifest["canvas_size"][0]), int(c_manifest["canvas_size"][1])
    pw, ph = int(c_manifest["plate_size"][0]), int(c_manifest["plate_size"][1])

    rot_map_raw = c_manifest.get("rotations")
    if isinstance(rot_map_raw, dict) and rot_map_raw:
        rot_entries = sorted(((int(k), str(k), v) for k, v in rot_map_raw.items() if isinstance(v, list) and v), key=lambda x: x[0])
    else:
        rot_entries = [(0, "0", c_manifest["plates"])]

    continent_rotations: dict[str, Any] = {}
    plates_manifest: dict[str, Any] = {}
    cont_global_max_dist = 0.0
    cont_dist_scale = 0.0
    cont_snow_meta_r0: dict[str, Any] = {}
    cont_ice_meta_r0: dict[str, Any] = {}
    total_cont_ground_ms = 0.0
    total_cont_edt_ms = 0.0
    total_cont_ice_ms = 0.0

    for rot_idx, rot_key, c_plates in rot_entries:
        full_ground = np.zeros((ch, cw, 4), dtype=np.uint8)
        full_ground_n = np.zeros((ch, cw, 4), dtype=np.uint8)
        full_water = np.zeros((ch, cw), dtype=bool)
        full_river_bed = np.zeros((ch, cw, 4), dtype=np.uint8)

        for p in c_plates:
            x0 = int(p["world_x"]) - ox0
            y0 = int(p["world_y"]) - oy0
            w_p, h_p = int(p["w"]), int(p["h"])
            g_img = np.asarray(Image.open(CONTINENT_DIR / p["ground"]).convert("RGBA"))
            gn_img = np.asarray(Image.open(CONTINENT_DIR / p["ground_n"]).convert("RGBA"))
            full_ground[y0 : y0 + h_p, x0 : x0 + w_p] = g_img
            full_ground_n[y0 : y0 + h_p, x0 : x0 + w_p] = gn_img
            if p.get("has_water"):
                rm_img = np.asarray(Image.open(CONTINENT_DIR / p["river_mask"]).convert("RGBA"))
                rb_img = np.asarray(Image.open(CONTINENT_DIR / p["river_bed"]).convert("RGBA"))
                full_water[y0 : y0 + h_p, x0 : x0 + w_p] = rm_img[..., 3] >= 128
                full_river_bed[y0 : y0 + h_p, x0 : x0 + w_p] = rb_img

        # 1. Bake stitched full-continent ground snow map ONCE -> slice into 12 seamless plates
        full_snow, cont_snow_meta = bake_ground_canvas(
            full_ground,
            full_ground_n,
            full_water,
            ox=ox0,
            oy=oy0,
        )

        # 2. Bake stitched full-continent exact FH 2D EDT ice map ONCE -> slice into water plates
        full_ice, cont_ice_meta = bake_ice_canvas(
            full_water,
            full_river_bed,
            ox=ox0,
            oy=oy0,
            salt_seed=1 + rot_idx,
            num_cracks=32,
            min_seps=(44.0, 26.0, 14.0, 0.0),
        )

        rot_max_dist = cont_ice_meta["max_dist"]
        rot_dist_scale = cont_ice_meta["dist_scale"]
        rot_dist_field = cont_ice_meta["dist_field"]
        rot_never = cont_snow_meta["masks"]["never"]
        total_cont_ground_ms += cont_snow_meta["ground_bake_ms"]
        total_cont_edt_ms += cont_ice_meta["edt_ms"]
        total_cont_ice_ms += cont_ice_meta["ice_bake_ms"]

        if do_verify:
            cont_edt_err = verify_edt_exact(
                f"continent_r{rot_idx}_stitched",
                full_water,
                rot_dist_field,
                sample_count=250,
                seed=20261208 + rot_idx,
            )
            if cont_edt_err != 0.0:
                verify_errors.append(f"continent rot={rot_idx} stitched EDT max_err={cont_edt_err} != 0.0")
            cont_s1_dry = cont_snow_meta["stage_shares_dry"]["1"]
            if not (0.010 <= cont_s1_dry <= 0.035):
                verify_errors.append(f"continent rot={rot_idx} Stage 1 dry share {cont_s1_dry:.4f} not in [0.010, 0.035]")
            cont_water_snow = int((full_snow[full_water, 0] > 0).sum())
            cont_never_snow = int((full_snow[rot_never, 0] > 0).sum())
            if cont_water_snow != 0:
                verify_errors.append(f"continent rot={rot_idx} water_snow={cont_water_snow} != 0")
            if cont_never_snow != 0:
                verify_errors.append(f"continent rot={rot_idx} never_snow={cont_never_snow} != 0")
            if cont_ice_meta["max_encoded_r"] >= 255:
                verify_errors.append(f"continent rot={rot_idx} ice R clipped at {cont_ice_meta['max_encoded_r']}")
            print(
                f"[VERIFY] continent rot={rot_idx} 3072x1680 stitched: EDT max_err={cont_edt_err:.1f} | "
                f"ground={cont_snow_meta['ground_bake_ms']:.1f}ms ice={cont_ice_meta['ice_bake_ms']:.1f}ms "
                f"(edt={cont_ice_meta['edt_ms']:.1f}ms) | "
                f"stage1_dry={cont_s1_dry*100:.2f}% water_snow={cont_water_snow} never_snow={cont_never_snow} | "
                f"max_dist={rot_max_dist:.2f} dist_scale={rot_dist_scale:.4f} max_R={cont_ice_meta['max_encoded_r']}"
            )

        rot_plates_manifest: dict[str, Any] = {}
        for p in c_plates:
            tx, ty = int(p["tx"]), int(p["ty"])
            cid = f"c{tx}_{ty}"
            stem = f"continent_slab_{cid}" if rot_idx == 0 else f"continent_slab_r{rot_idx}_{cid}"
            wx, wy = int(p["world_x"]), int(p["world_y"])
            w_p, h_p = int(p["w"]), int(p["h"])
            x0 = wx - ox0
            y0 = wy - oy0
            has_water = bool(p.get("has_water"))

            sub_snow = full_snow[y0 : y0 + h_p, x0 : x0 + w_p]
            sub_water = full_water[y0 : y0 + h_p, x0 : x0 + w_p]
            sub_never = rot_never[y0 : y0 + h_p, x0 : x0 + w_p]
            sub_dry = ~sub_never

            snow_filename = f"{stem}_snow_map.png"
            snow_path = CONTINENT_OUT_DIR / snow_filename
            Image.fromarray(sub_snow, "RGBA").save(snow_path)

            dry_px = int(sub_dry.sum())
            w_px = int(sub_water.sum())
            stage_counts = {str(s): int((sub_snow[..., 0] == s).sum()) for s in range(5)}
            stage_shares_dry = {str(s): round(stage_counts[str(s)] / max(dry_px, 1), 6) for s in range(1, 5)}

            ice_res_path = ""
            plate_max_dist = 0.0
            plate_max_r = 0
            plate_crack_px = 0
            plate_glare_px = 0

            ice_filename = f"{stem}_ice_map.png"
            ice_path = CONTINENT_OUT_DIR / ice_filename
            if has_water:
                sub_ice = full_ice[y0 : y0 + h_p, x0 : x0 + w_p]
                sub_dist = rot_dist_field[y0 : y0 + h_p, x0 : x0 + w_p]
                Image.fromarray(sub_ice, "RGBA").save(ice_path)
                ice_res_path = f"res://assets/iso/weather_maps/continent/{ice_filename}"
                plate_max_dist = round(float(sub_dist[sub_water].max()), 4) if w_px > 0 else 0.0
                plate_max_r = int(sub_ice[sub_water, 0].max()) if w_px > 0 else 0
                plate_crack_px = int(((sub_ice[..., 3] >= 200) & (sub_ice[..., 3] < 255)).sum())
                plate_glare_px = int(((sub_ice[..., 2] >= 128) & sub_water).sum())

                if do_verify:
                    if int((sub_ice[~sub_water, 3] != 0).sum()) != 0:
                        verify_errors.append(f"r{rot_idx}_{cid}: non-water ice alpha != 0")
                    if int((sub_ice[sub_water, 3] < 200).sum()) != 0:
                        verify_errors.append(f"r{rot_idx}_{cid}: water ice alpha < 200")
                    if plate_max_r >= 255:
                        verify_errors.append(f"r{rot_idx}_{cid}: ice R clipped at 255")
            elif ice_path.is_file():
                ice_path.unlink()

            if do_verify:
                if w_px > 0 and int((sub_snow[sub_water, 0] > 0).sum()) != 0:
                    verify_errors.append(f"r{rot_idx}_{cid}: snow leaked onto water")
                if int((sub_snow[sub_never, 0] > 0).sum()) != 0:
                    verify_errors.append(f"r{rot_idx}_{cid}: snow leaked onto cutaway cliff/transparent margin")

            rot_plates_manifest[cid] = {
                "id": cid,
                "tx": tx,
                "ty": ty,
                "world_x": wx,
                "world_y": wy,
                "w": w_p,
                "h": h_p,
                "has_water": has_water,
                "snow_map": f"res://assets/iso/weather_maps/continent/{snow_filename}",
                "ice_map": ice_res_path,
                "max_dist": plate_max_dist,
                "global_max_dist": rot_max_dist if has_water else 0.0,
                "dist_scale": rot_dist_scale if has_water else 0.0,
                "water_px": w_px,
                "dry_px": dry_px,
                "max_encoded_r": plate_max_r,
                "crack_px": plate_crack_px,
                "glare_px": plate_glare_px,
                "stage_counts": stage_counts,
                "stage_shares_dry": stage_shares_dry,
            }

        continent_rotations[rot_key] = {
            "global_max_dist": rot_max_dist,
            "dist_scale": rot_dist_scale,
            "water_px": cont_ice_meta["water_px"],
            "dry_px": cont_snow_meta["dry_px"],
            "stage_shares_dry": cont_snow_meta["stage_shares_dry"],
            "plates": rot_plates_manifest,
        }

        if rot_idx == 0:
            plates_manifest = rot_plates_manifest
            cont_global_max_dist = rot_max_dist
            cont_dist_scale = rot_dist_scale
            cont_snow_meta_r0 = cont_snow_meta
            cont_ice_meta_r0 = cont_ice_meta

    # -----------------------------------------------------------------------
    # B. Legacy Valley Slabs (18, 24, 28) Snow & Exact FH 2D EDT Ice Maps
    #    Across rot 0 (backward-compatible) + rot 1..3 whenever exported
    # -----------------------------------------------------------------------
    t_val0 = time.perf_counter()
    valley_manifest: dict[str, Any] = {}
    valley_rotations: dict[str, Any] = {}
    for rot_idx in range(4):
        rot_key = str(rot_idx)
        rot_valley: dict[str, Any] = {}
        for v_idx, sz in enumerate(VALLEY_SIZES):
            tag = f"{sz}" if rot_idx == 0 else f"{sz}_r{rot_idx}"
            g_path = TILES_DIR / f"valley_slab_{tag}_ground.png"
            gn_path = TILES_DIR / f"valley_slab_{tag}_ground_n.png"
            rb_path = TILES_DIR / f"valley_slab_{tag}_river_bed.png"
            rm_path = TILES_DIR / f"valley_slab_{tag}_river_mask.png"
            if rot_idx > 0 and not (g_path.is_file() and gn_path.is_file() and rb_path.is_file() and rm_path.is_file()):
                continue

            vg = np.asarray(Image.open(g_path).convert("RGBA"))
            vgn = np.asarray(Image.open(gn_path).convert("RGBA"))
            vrb = np.asarray(Image.open(rb_path).convert("RGBA"))
            vrm = np.asarray(Image.open(rm_path).convert("RGBA"))
            vh, vw = vg.shape[:2]
            v_water = vrm[..., 3] >= 128

            v_snow, v_snow_meta = bake_ground_canvas(vg, vgn, v_water, ox=sz * 100, oy=sz * 50)
            v_ice, v_ice_meta = bake_ice_canvas(
                v_water,
                vrb,
                ox=sz * 100,
                oy=sz * 50,
                salt_seed=10 + v_idx + rot_idx * 10,
                num_cracks=8,
                min_seps=(28.0, 16.0, 0.0),
            )

            vs_file = f"valley_slab_{tag}_snow_map.png"
            vi_file = f"valley_slab_{tag}_ice_map.png"
            Image.fromarray(v_snow, "RGBA").save(VALLEY_OUT_DIR / vs_file)
            Image.fromarray(v_ice, "RGBA").save(VALLEY_OUT_DIR / vi_file)

            if do_verify:
                v_err = verify_edt_exact(
                    f"valley_{tag}",
                    v_water,
                    v_ice_meta["dist_field"],
                    sample_count=250,
                    seed=20261210 + sz + rot_idx * 100,
                )
                if v_err != 0.0:
                    verify_errors.append(f"valley_{tag}: EDT max_err={v_err} != 0.0")
                vs1 = v_snow_meta["stage_shares_dry"]["1"]
                if not (0.010 <= vs1 <= 0.035):
                    verify_errors.append(f"valley_{tag}: Stage 1 dry share {vs1:.4f} not in [0.010, 0.035]")
                vw_snow = int((v_snow[v_water, 0] > 0).sum())
                vn_snow = int((v_snow[v_snow_meta["masks"]["never"], 0] > 0).sum())
                if vw_snow != 0 or vn_snow != 0:
                    verify_errors.append(f"valley_{tag}: water_snow={vw_snow}, never_snow={vn_snow}")
                if v_ice_meta["max_encoded_r"] >= 255:
                    verify_errors.append(f"valley_{tag}: ice R clipped at 255")
                if int((v_ice[~v_water, 3] != 0).sum()) != 0 or int((v_ice[v_water, 3] < 200).sum()) != 0:
                    verify_errors.append(f"valley_{tag}: ice alpha integrity violation")
                print(
                    f"[VERIFY] valley_slab_{tag} ({vw}x{vh}): EDT max_err={v_err:.1f} | "
                    f"ground={v_snow_meta['ground_bake_ms']:.1f}ms ice={v_ice_meta['ice_bake_ms']:.1f}ms | "
                    f"stage1_dry={vs1*100:.2f}% water_snow={vw_snow} | "
                    f"max_dist={v_ice_meta['max_dist']:.2f} dist_scale={v_ice_meta['dist_scale']:.4f} max_R={v_ice_meta['max_encoded_r']}"
                )

            rot_valley[str(sz)] = {
                "size": sz,
                "w": vw,
                "h": vh,
                "snow_map": f"res://assets/iso/weather_maps/valley/{vs_file}",
                "ice_map": f"res://assets/iso/weather_maps/valley/{vi_file}",
                "max_dist": v_ice_meta["max_dist"],
                "dist_scale": v_ice_meta["dist_scale"],
                "water_px": v_ice_meta["water_px"],
                "dry_px": v_snow_meta["dry_px"],
                "max_encoded_r": v_ice_meta["max_encoded_r"],
                "crack_px": v_ice_meta["crack_px"],
                "glare_px": v_ice_meta["glare_px"],
                "ground_bake_ms": v_snow_meta["ground_bake_ms"],
                "ice_bake_ms": v_ice_meta["ice_bake_ms"],
                "edt_ms": v_ice_meta["edt_ms"],
                "stage_counts": v_snow_meta["stage_counts"],
                "stage_shares_dry": v_snow_meta["stage_shares_dry"],
            }
        if rot_valley:
            valley_rotations[rot_key] = rot_valley
            if rot_idx == 0:
                valley_manifest = rot_valley
    valley_ms = round((time.perf_counter() - t_val0) * 1000.0, 2)

    # -----------------------------------------------------------------------
    # C. Normal-Guided Roof, Bridge, Flora & Prop Snow Cap Maps
    # -----------------------------------------------------------------------
    t_caps0 = time.perf_counter()
    cap_targets = discover_cap_targets()
    caps_lookup: dict[str, str] = {}
    caps_meta: dict[str, Any] = {}
    total_wall_bleed = 0
    total_emit_bleed = 0

    for src_path, rel_iso, max_depth, cw_c, ch_c, excl_bot in cap_targets:
        cap_img, cap_info = bake_cap_sprite(src_path, rel_iso, max_depth, cw_c, ch_c, excl_bot)
        out_path = CAPS_OUT_DIR / f"{src_path.stem}_cap_map.png"
        Image.fromarray(cap_img, "RGBA").save(out_path)
        caps_lookup[cap_info["source"]] = cap_info["cap_map"]
        caps_meta[src_path.stem] = cap_info

        if do_verify:
            sp = np.asarray(Image.open(src_path).convert("RGBA"))
            nm = np.asarray(Image.open(src_path.parent / f"{src_path.stem}_n.png").convert("RGBA"))
            ny = (nm[..., 1].astype(np.float64) / 255.0) * 2.0 - 1.0
            has_cap = cap_img[..., 0] > 0
            wall_bleed = int((has_cap & ((ny <= 0.42) | (sp[..., 3] == 0))).sum())
            total_wall_bleed += wall_bleed
            if wall_bleed != 0:
                verify_errors.append(f"cap {rel_iso}: wall/transparent bleed = {wall_bleed}")

            em_path = src_path.parent / f"{src_path.stem}_emit.png"
            emit_bleed = 0
            if em_path.is_file():
                em = np.asarray(Image.open(em_path).convert("RGBA"))
                is_emit = (em[..., 3] > 0) & (em[..., :3].max(axis=-1) > 10)
                emit_bleed = int((has_cap & is_emit).sum())
                total_emit_bleed += emit_bleed
                if emit_bleed != 0:
                    verify_errors.append(f"cap {rel_iso}: emissive bleed = {emit_bleed}")

            if cap_info["total_cap_px"] <= 0:
                verify_errors.append(f"cap {rel_iso}: 0 cap pixels generated")

    caps_ms = round((time.perf_counter() - t_caps0) * 1000.0, 2)
    if do_verify:
        for lm_stem in LANDMARK_CAP_STEMS:
            if lm_stem not in caps_meta:
                verify_errors.append(f"cap buildings/{lm_stem}.png: missing Step 15C landmark snow cap")
        for am_stem in AIR_MONITOR_CAP_STEMS:
            if am_stem not in caps_meta:
                verify_errors.append(f"cap buildings/{am_stem}.png: missing Step 15C air_monitor snow cap")
        print(
            f"[VERIFY] caps ({len(cap_targets)} sprites baked in {caps_ms:.1f}ms): "
            f"wall_bleed={total_wall_bleed} emit_bleed={total_emit_bleed} "
            f"min_cap_px={min(c['total_cap_px'] for c in caps_meta.values())}"
        )

    total_ms = round((time.perf_counter() - t_all0) * 1000.0, 2)

    manifest: dict[str, Any] = {
        "version": 1,
        "continent_canvas_size": [cw, ch],
        "continent_world_origin": [ox0, oy0],
        "continent_plate_size": [pw, ph],
        "continent_global_max_dist": cont_global_max_dist,
        "continent_dist_scale": cont_dist_scale,
        "continent_water_px": cont_ice_meta_r0.get("water_px", 0),
        "continent_dry_px": cont_snow_meta_r0.get("dry_px", 0),
        "continent_stage_shares_dry": cont_snow_meta_r0.get("stage_shares_dry", {}),
        "plates": plates_manifest,
        "continent_rotations": continent_rotations,
        "valley": valley_manifest,
        "valley_rotations": valley_rotations,
        "caps": caps_lookup,
        "caps_meta": caps_meta,
        "timings_ms": {
            "continent_ground_ms": round(total_cont_ground_ms, 2),
            "continent_edt_ms": round(total_cont_edt_ms, 2),
            "continent_ice_ms": round(total_cont_ice_ms, 2),
            "valley_ms": valley_ms,
            "caps_ms": caps_ms,
            "total_offline_ms": total_ms,
        },
    }

    manifest_path = WEATHER_OUT_DIR / "weather_bake_manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(
        f"Wrote {manifest_path} "
        f"(plates={len(plates_manifest)}, continent_rotations={len(continent_rotations)}, "
        f"valley={len(valley_manifest)}, valley_rotations={len(valley_rotations)}, "
        f"caps={len(caps_lookup)}, total_offline_ms={total_ms:.2f}ms)"
    )

    if do_verify:
        if verify_errors:
            print("VERIFICATION FAILED:")
            for err in verify_errors:
                print(f"  - {err}")
            raise SystemExit(1)
        print("ALL BAKE_ISO_SNOW_ICE VERIFICATION CHECKS PASSED (0 errors).")

    return manifest


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Bake Step 14C offline snow, normal-guided cap, and stitched exact FH 2D EDT ice maps."
    )
    parser.add_argument("--verify", action="store_true", help="Run full verification assertions after baking.")
    args = parser.parse_args()
    run_bake(do_verify=args.verify)


if __name__ == "__main__":
    main()
