"""Bake the Grand Canyon survey, pick IDs and local weather after Aseprite export."""
import argparse
import json
import shutil
from pathlib import Path

import numpy as np
from PIL import Image

from bake_fjord_weather import ATLANTIC, bake, weather

ROOT = ATLANTIC.parent / "grand_canyon"
CENTER = (39, 295)


def envelope(field, operation, step):
    # Eight passes cover every legal height. Bound the simulated walk mesh
    # to one step per tile. The painted cliffs have their own pick surface.
    for _ in range(8):
        neighbors = [np.roll(field, (j, k), (0, 1)) for j in (-1, 0, 1) for k in (-1, 0, 1)]
        field = operation(field, operation.reduce(neighbors) + step)
    return field


def survey(raw):
    path = weather.ISO_DIR.parent / "data/atlantic_layout.json"
    before = np.array(json.loads(path.read_text())["corner_heights"]).reshape(385, 385)
    cx, cz = CENTER
    z, x = np.indices(before.shape)
    d2 = (x-cx-.5)**2 + (z-cz-.5)**2
    # The high northwestern flank needs a longer run down to the water.
    fixed = d2 > np.where((x < cx) & (z < cz+2), 16.5**2, 13.5**2)
    low = envelope(np.where(fixed, before, 0), np.maximum, -1)
    heights = before.copy()
    for dx, dz, h in raw["corners"]:
        heights[cz+dz, cx+dx] = h
    for dx, dz in raw["water"]:
        heights[cz+dz:cz+dz+2, cx+dx:cx+dx+2] = 0
    heights = envelope(np.maximum(heights, low), np.minimum, 1)
    assert np.all(before[fixed] == heights[fixed])
    raw["corners"] = [[int(i), int(j), int(heights[j, i])]
                      for j, i in zip(*np.where(before != heights))]
    for dx, dz in raw["water"]:
        assert not heights[cz+dz:cz+dz+2, cx+dx:cx+dx+2].any(), (dx, dz)
    return raw


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path)
    parser.add_argument("--survey-only", action="store_true")
    args = parser.parse_args()
    data = survey(json.loads((args.build / "survey.json").read_text()))
    data["plates"] = {}
    for r in range(4):
        data["plates"][str(r)] = [p.stem[3:-7] for p in sorted((ROOT / "plates").glob(f"r{r}_c*_ground.png"))]
        for kind in ("mirror", "pick"):
            src = args.build / f"view{r}_{kind}.png"
            shutil.copyfile(src, ROOT / f"{kind}{r}.png")
        shutil.copyfile(args.build / f"view{r}_mirror.aseprite",
                        weather.REPO_ROOT / f"aseprite/iso/grand_canyon/mirror{r}.aseprite")
    (ROOT / "profile.json").write_text(json.dumps(data, separators=(",", ":")) + "\n")
    print(len(data["corners"]), "corners", len(data["water"]), "river cells", data["plates"], flush=True)
    if args.survey_only:
        return
    out = weather.WEATHER_OUT_DIR / "grand_canyon"
    out.mkdir(parents=True, exist_ok=True)
    terrain = json.loads((ATLANTIC / "continent_slab_manifest.json").read_text())
    seasons = json.loads((weather.WEATHER_OUT_DIR / "atlantic/weather_bake_manifest.json").read_text())
    for angle, keys in data["plates"].items():
        bake(angle, keys, terrain, seasons["continent_rotations"][angle], district=ROOT, output=out)


if __name__ == "__main__":
    main()
