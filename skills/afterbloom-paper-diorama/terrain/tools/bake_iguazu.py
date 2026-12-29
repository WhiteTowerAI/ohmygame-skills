"""Run basin.lua then plates.lua with the same build folder before this bake."""
import argparse
import json
from pathlib import Path
import shutil

import numpy as np

from bake_fjord_weather import ATLANTIC, bake, weather
from bake_grand_canyon import envelope

ROOT = ATLANTIC.parent / "iguazu"
CENTER = (292, 286)


def survey(raw):
    """Fit a continuous navigational boundary under the projected waterfall."""
    path = weather.ISO_DIR.parent / "data/atlantic_layout.json"
    before = np.array(json.loads(path.read_text())["corner_heights"]).reshape(385, 385)
    cx, cz = CENTER
    z, x = np.indices(before.shape)
    fixed = (x-cx-.5)**2 + (z-cz-.5)**2 > 15.25**2
    low = envelope(np.where(fixed, before, 0), np.maximum, -1)
    high = envelope(np.where(fixed, before, 8), np.minimum, 1)
    heights = before.copy()
    for dx, dz, h in raw["corners"]:
        heights[cz+dz, cx+dx] = h
    # Only flat water connected to the plunge pool belongs to the river.
    # Tiny pools on upper shelves are part of the protected bank.
    candidates = {(i, j) for i, j in raw["water"] if not low[cz+j:cz+j+2, cx+i:cx+i+2].any()}
    queue = [(0, 0)]
    river = set()
    while queue:
        i, j = queue.pop()
        if (i, j) not in candidates or (i, j) in river:
            continue
        river.add((i, j))
        queue.extend(((i+1, j), (i-1, j), (i, j+1), (i, j-1)))
        heights[cz+j:cz+j+2, cx+i:cx+i+2] = 0
    land = set(map(tuple, raw["rock"] + raw["water"])) - river
    assert len(river) >= 350 and len(land) + len(river) == 797
    heights = envelope(np.clip(heights, low, high), np.minimum, 1)
    assert np.array_equal(before[fixed], heights[fixed])
    corners = [[int(i), int(j), int(heights[j, i])] for j, i in zip(*np.where(before != heights))]
    return dict(corners=corners, water=sorted(river), rock=sorted(land), plates={}, pins=[])


def main(build):
    data = survey(json.loads((build / "survey.json").read_text()))
    terrain = json.loads((ATLANTIC / "continent_slab_manifest.json").read_text())
    seasons = json.loads((weather.WEATHER_OUT_DIR / "atlantic/weather_bake_manifest.json").read_text())
    masters = weather.REPO_ROOT / "aseprite/iso/iguazu"
    output = weather.WEATHER_OUT_DIR / "iguazu"
    output.mkdir(parents=True, exist_ok=True)
    for r in range(4):
        keys = [p.stem[3:-7] for p in sorted((ROOT / "plates").glob(f"r{r}_c*_ground.png"))]
        assert keys
        data["plates"][str(r)] = keys
        data["pins"].append(json.loads((build / f"view{r}_pin.json").read_text()))
        for kind in ("mirror", "pick", "Current", "Spindrift", "Veil"):
            shutil.copyfile(build / f"view{r}_{kind}.png", ROOT / f"{kind.lower()}{r}.png")
        for kind in ("mirror", "flow"):
            shutil.copyfile(build / f"view{r}_{kind}.aseprite", masters / f"{kind}{r}.aseprite")
    (ROOT / "profile.json").write_text(json.dumps(data, separators=(",", ":")) + "\n")
    print(len(data["corners"]), "corners", len(data["water"]), "river cells", data["plates"], flush=True)
    for angle, keys in data["plates"].items():
        bake(angle, keys, terrain, seasons["continent_rotations"][angle], district=ROOT, output=output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path)
    main(parser.parse_args().build)
