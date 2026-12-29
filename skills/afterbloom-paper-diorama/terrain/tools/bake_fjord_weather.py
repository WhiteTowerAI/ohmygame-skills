"""Rebuild numeric snow and ice data for the four approved fjord views."""
import json
import math

import numpy as np
from PIL import Image

import bake_iso_snow_ice as weather

ATLANTIC = weather.ISO_DIR / "tiles" / "atlantic"
FJORD = ATLANTIC.parent / "fjord"
OUTPUT = weather.WEATHER_OUT_DIR / "fjord"


def read(path):
    with Image.open(path) as image:
        return np.asarray(image.convert("RGBA"))


def bake(rotation, keys, manifest, climate, *, district=FJORD, output=OUTPUT, adjacent=(), previous=None):
    tiles = {f"c{p['tx']}_{p['ty']}": p for p in manifest["rotations"][rotation]}
    left = min(tiles[k]["world_x"] for k in keys)
    top = min(tiles[k]["world_y"] for k in keys)
    pw, ph = manifest["plate_size"]
    width = max(tiles[k]["world_x"] for k in keys) - left + pw
    height = max(tiles[k]["world_y"] for k in keys) - top + ph
    assert len(set(keys)) == len(keys)
    size = (height, width, 4)
    ground, normal, bed = (np.zeros(size, dtype=np.uint8) for _ in range(3))
    # Keep every shore within the original basin's maximum distance so
    # the four ice maps share the ocean's scale, even at plate edges.
    maximum = climate["global_max_dist"]
    margin = math.ceil(maximum) + 2
    mask = np.zeros((height + 2 * margin, width + 2 * margin), dtype=bool)
    changes = np.zeros(size[:2], dtype=bool)
    regions = {}
    for key, tile in tiles.items():
        x, y = tile["world_x"] - left, tile["world_y"] - top
        x1, y1 = max(x, -margin), max(y, -margin)
        x2, y2 = min(x + pw, width + margin), min(y + ph, height + margin)
        if x1 >= x2 or y1 >= y2 or (not tile["has_water"] and key not in keys and key not in adjacent and not (previous and key in previous)):
            continue
        wet = (read(ATLANTIC / tile["river_mask"])[..., 3] > 0 if tile["has_water"]
               else np.zeros((ph, pw), dtype=bool))
        if previous and key in previous and key not in keys:
            wet = read(previous[key] / "plates" / f"r{rotation}_{key}_river_mask.png")[..., 3] > 0
        if key in adjacent and key not in keys:
            wet = read(district / "plates" / f"r{rotation}_{key}_river_mask.png")[...,3] > 0
        if key in keys:
            area = np.s_[y:y+ph, x:x+pw]
            stem = f"r{rotation}_{key}"
            regions[key] = area, stem

            def layer(suffix):
                return read(district / "plates" / f"{stem}_{suffix}.png")

            before = wet
            wet = layer("river_mask")[..., 3] > 0
            bed[area] = layer("river_bed")
            ground[area] = layer("ground")
            normal[area] = layer("ground_n")
            land = ground[area][..., 3] > 0
            assert not (wet & land).any()
            assert np.array_equal(land, normal[area][..., 3] > 0)
            assert not (wet & (bed[area][..., 3] == 0)).any()
            changes[area] = (wet != before) | (ground[area] != read(ATLANTIC / tile["ground"])).any(2) | (
                normal[area] != read(ATLANTIC / tile["ground_n"])).any(2)
        mask[y1+margin:y2+margin, x1+margin:x2+margin] = wet[y1-y:y2-y, x1-x:x2-x]

    assert len(regions) == len(keys)
    core = np.s_[margin:margin+height, margin:margin+width]
    water = mask[core]
    distance = weather.edt_2d_exact(mask)[core]
    assert distance.max() <= maximum + 0.01
    ice, info = weather.bake_ice_canvas(water, bed, left, top, int(rotation)+1,
                                         distance_field=distance, basin_maximum=maximum)
    snow, _ = weather.bake_ground_canvas(ground, normal, water, left, top, shared_lum_bounds=(70., 215.))
    assert info["dist_scale"] == climate["dist_scale"]
    # Preserve the original rank distribution away from the revised shoreline.
    local = weather.box_sum(changes.astype(np.int32), 40) > 0
    for key, (area, stem) in regions.items():
        for kind, data in (("ice", ice), ("snow", snow)):
            original = weather.WEATHER_OUT_DIR / "atlantic" / f"{stem}_{kind}.png"
            # A lake replacing an ocean cell can change depth hundreds of
            # pixels from the new bank, even where both masks are wet.
            if kind == "ice" and (adjacent or not tiles[key]["has_water"]):
                new = data[area]
            else:
                new = np.where(local[area][..., None], data[area], read(original))
            if kind == "ice":
                assert np.array_equal(new[..., 3] >= 200, water[area])
            else:
                assert not new[..., 0][water[area]].any()
            Image.fromarray(new).save(output / f"{stem}_{kind}.png")
        print(stem, int(water[area].sum()), "water pixels", flush=True)


if __name__ == "__main__":
    OUTPUT.mkdir(exist_ok=True)
    terrain = json.loads((ATLANTIC / "continent_slab_manifest.json").read_text())
    seasons = json.loads((weather.WEATHER_OUT_DIR / "atlantic/weather_bake_manifest.json").read_text())
    for angle, plates in json.loads((FJORD / "profile.json").read_text())["plates"].items():
        bake(angle, plates, terrain, seasons["continent_rotations"][angle])
        rock = FJORD / f"rock{angle}.png"
        cap, _ = weather.bake_cap_sprite(rock, "tiles/fjord/" + rock.name, 3.0, 0, 0, 0)
        Image.fromarray(cap).save(OUTPUT / f"rock{angle}_cap.png")
