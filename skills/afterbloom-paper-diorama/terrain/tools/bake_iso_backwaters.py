"""Derive winter data, tile coverage and plate references from the authored Aseprite channels.

Run after build_iso_continent_slabs.lua with --script-param wetland=1.
The sprite art is authored in Lua. This script only processes masks and metadata.
"""
from pathlib import Path
import json
import numpy as np
from PIL import Image
import bake_iso_snow_ice as winter

INPUT = winter.CONTINENT_DIR.parent / "floodplain"
OUTPUT = winter.WEATHER_OUT_DIR / "floodplain"
META = INPUT / "waterways.json"
KEYS = ("ground", "ground_n", "river_bed", "river_mask")
CELLS = 96


def read(path):
    with Image.open(path) as image:
        assert image.size == (768, 560), path
        return np.asarray(image.convert("RGBA"))


def coverage(mask, xoff, yoff, rot):
    """Vote from each native camera. World origin and tilt are the ones used by the baker."""
    y, x = np.nonzero(mask)
    px, py = x + xoff + .5, y + yoff + .5
    u, v = 48 + px/32 + py/16, 48 - px/32 + py/16
    for _ in range(rot):
        u, v = v, CELLS-u
    assert np.all((u > 2) & (u < 55) & (v > 14) & (v < 47))
    tile = np.floor(v).astype(int)*CELLS + np.floor(u).astype(int)
    return np.bincount(tile, minlength=CELLS*CELLS)


def bake_rotation(rot, meta, original):
    ox, oy = meta["world_origin"]
    cw, ch = meta["canvas_size"]
    mask = np.zeros((ch, cw), bool)
    bed = np.zeros((ch, cw, 4), np.uint8)
    votes = np.zeros(CELLS*CELLS, dtype=int)
    changed = {}
    for p in meta["rotations"][str(rot)]:
        x, y = p["world_x"]-ox, p["world_y"]-oy
        area = np.s_[y:y+p["h"], x:x+p["w"]]
        key = f"c{p['tx']}_{p['ty']}"
        stem = f"backwater_r{rot}_{key}"
        before = np.zeros((p["h"], p["w"]), bool)
        if p["has_water"]:
            before = read(winter.CONTINENT_DIR / p["river_mask"])[..., 3] > 0
            mask[area] = before
            bed[area] = read(winter.CONTINENT_DIR / p["river_bed"])
        if not (INPUT / (stem + "_ground.png")).is_file():
            continue
        orig = read(winter.CONTINENT_DIR / p["ground"])[..., 3] > 0
        new = {k: read(INPUT / f"{stem}_{k}.png") for k in KEYS}
        wet = new["river_mask"][..., 3] > 0
        ground = new["ground"][..., 3] > 0
        delta = wet & ~before
        assert not (before & ~wet).any()
        assert not (ground & wet).any() and np.array_equal(ground | wet, orig | before)
        assert np.array_equal(ground, new["ground_n"][..., 3] > 0)
        assert not (wet & (new["river_bed"][..., 3] == 0)).any()
        assert np.array_equal(new["river_bed"][before], bed[area][before])
        assert delta.sum() > 1000
        votes += coverage(delta, p["world_x"], p["world_y"], rot)
        mask[area] = wet
        bed[area] = new["river_bed"]
        changed[key] = (p, area, stem, delta)
    assert len(changed) == 2
    ice, info = winter.bake_ice_canvas(mask, bed, ox, oy, rot+1, 32, (44., 26., 14., 0.))
    assert abs(info["dist_scale"]-original["dist_scale"]) < .0001
    assert abs(info["max_dist"]-original["global_max_dist"]) < .0001
    assert winter.verify_edt_exact("backwater", mask, info["dist_field"], 250, 20261219+rot) == 0
    names = {}
    for key, (p, area, stem, delta) in changed.items():
        source = Path(p["ground"]).stem.removesuffix("_ground")
        snow = read(winter.CONTINENT_OUT_DIR / (source+"_snow_map.png")).copy()
        if p["has_water"]:
            frost = read(winter.CONTINENT_OUT_DIR / (source+"_ice_map.png")).copy()
            region = winter.box_sum(delta.astype(np.int32), 32) > 0
            frost[region] = ice[area][region]
        else:
            frost = ice[area].copy()
        snow[mask[area]] = 0
        assert np.array_equal(frost[..., 3] >= 200, mask[area])
        assert not np.any(snow[..., 0][mask[area]])
        Image.fromarray(frost).save(OUTPUT / (stem+"_ice_map.png"))
        Image.fromarray(snow).save(OUTPUT / (stem+"_snow_map.png"))
        names[key] = stem
        print(stem, int(delta.sum()), "new wet pixels, registered snow and ice", flush=True)
    return votes, names


def bake():
    OUTPUT.mkdir(exist_ok=True)
    meta = json.loads(winter.CONTINENT_MANIFEST_PATH.read_text())
    defaults = json.loads((winter.WEATHER_OUT_DIR / "weather_bake_manifest.json").read_text())["continent_rotations"]
    views = []
    names = {}
    for rot in range(4):
        vote, names[str(rot)] = bake_rotation(rot, meta, defaults[str(rot)])
        views.append(vote)
    # A cell spans 256 pixels. Partial cells are the marshy fringe, with
    # no extra plant pass. The map generator joins only connected channels.
    mean = np.mean(views, axis=0)
    deep = np.flatnonzero(mean >= 108).tolist()
    fringe = np.flatnonzero((mean >= 42) & (mean < 108)).tolist()
    assert not any(37 <= t % 96 < 45 and 39 <= t // 96 < 47 for t in deep+fringe)
    META.write_text(json.dumps({"channels": deep, "margins": fringe, "views": names}, indent=2)+"\n")
    print("COMPLETE", len(deep), "water centres and", len(fringe), "shallow margins")


if __name__ == "__main__":
    bake()
