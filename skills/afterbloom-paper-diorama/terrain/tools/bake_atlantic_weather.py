"""Bake numeric weather masks with a shared ocean distance field and bounded working memory."""
import json
import numpy as np
from PIL import Image

from bake_iso_snow_ice import (ISO_DIR, WEATHER_OUT_DIR, bake_ground_canvas, bake_ice_canvas,
                               edt_2d_exact, verify_edt_exact)

SRC = ISO_DIR / "tiles" / "atlantic"
DEST = WEATHER_OUT_DIR / "atlantic"


def rgba(name: str) -> np.ndarray:
    with Image.open(SRC / name) as img:
        return np.asarray(img.convert("RGBA"))


def bake(spec: dict, rotation: str) -> dict:
    width, height = spec["canvas_size"]
    ox, oy = spec["world_origin"]
    pw, ph = spec["plate_size"]
    plates = spec["rotations"][rotation]
    ground = np.zeros((height, width, 4), dtype=np.uint8)
    normals = np.zeros_like(ground)
    bed = np.zeros_like(ground)
    water = np.zeros(ground.shape[:2], dtype=bool)
    for tile in plates:
        x, y = tile["world_x"] - ox, tile["world_y"] - oy
        region = np.s_[y:y+ph, x:x+pw]
        ground[region] = rgba(tile["ground"])
        normals[region] = rgba(tile["ground_n"])
        if tile["has_water"]:
            bed[region] = rgba(tile["river_bed"])
            water[region] = rgba(tile["river_mask"])[..., 3] >= 128

    distance = edt_2d_exact(water)
    maximum = float(distance.max())
    if verify_edt_exact(rotation, water, distance) != 0.0:
        raise ValueError("Ice distance mismatch")
    print("Checked shore distance for rotation", rotation, "max", maximum, flush=True)
    results = {}
    # Group neighbouring plates, retaining a margin for the snow clusters.
    # Global pixel origins keep ripples and highlights aligned across seams.
    for row in range(0, spec["plate_rows"], 2):
        for col in range(0, spec["plate_cols"], 2):
            group = [p for p in plates if p["tx"]//2 == col//2 and p["ty"]//2 == row//2]
            if not group:
                continue
            x0, y0 = max(0, col*pw-48), max(0, row*ph-48)
            region = np.s_[y0:(row+2)*ph+48, x0:(col+2)*pw+48]
            wet = water[region]
            snow, checks = bake_ground_canvas(ground[region], normals[region], wet,
                                              ox+x0, oy+y0, shared_lum_bounds=(70., 215.))
            if snow[..., 0][checks["masks"]["never"] | wet].any():
                raise ValueError("Snow on water or cutaway")
            ice, info = bake_ice_canvas(wet, bed[region], ox+x0, oy+y0, int(rotation)+1,
                                        distance_field=distance[region], basin_maximum=maximum)
            for tile in group:
                x, y = tile["world_x"]-ox-x0, tile["world_y"]-oy-y0
                cut = np.s_[y:y+ph, x:x+pw]
                name = f'c{tile["tx"]}_{tile["ty"]}'
                record = {}
                for kind, data in [("snow", snow), ("ice", ice)]:
                    if kind == "ice" and not tile["has_water"]:
                        continue
                    path = DEST / f"r{rotation}_{name}_{kind}.png"
                    Image.fromarray(data[cut]).save(path)
                    record[kind+"_map"] = "res://assets/iso/weather_maps/atlantic/" + path.name
                results[name] = record
        print("Baked", len(results), "/", len(plates), "weather plates", flush=True)
    return {"global_max_dist": maximum, "dist_scale": info["dist_scale"], "plates": results}


if __name__ == "__main__":
    DEST.mkdir(parents=True, exist_ok=True)
    spec = json.loads((SRC / "continent_slab_manifest.json").read_text())
    rotations = {key: bake(spec, key) for key in spec["rotations"]}
    report = {"version": 1, "continent_rotations": rotations,
              "continent_global_max_dist": rotations["0"]["global_max_dist"],
              "continent_dist_scale": rotations["0"]["dist_scale"]}
    (DEST / "weather_bake_manifest.json").write_text(json.dumps(report, indent=2)+"\n")
