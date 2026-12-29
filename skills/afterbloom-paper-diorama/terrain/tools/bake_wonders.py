"""Install the full native canvases and derive the shared Atlantic weather maps."""
import argparse
from collections import defaultdict
import json
from pathlib import Path
import shutil
import numpy as np
from PIL import Image

from bake_fjord_weather import ATLANTIC, bake, weather
from bake_grand_canyon import envelope

ROOT = ATLANTIC.parent / "wonders"
ART = weather.REPO_ROOT / "aseprite/atlantic"
MASTERS = weather.REPO_ROOT / "aseprite/iso/wonders"
SITES = {"shield": (55, 193), "canyon": (56, 318), "iguazu": (322, 264)}


def survey(raw, center, radius=53, extent=63):
    before = np.asarray(json.loads((weather.ISO_DIR.parent / "data/atlantic_layout.json").read_text())["corner_heights"]).reshape(385, 385)
    cx, cz = center
    y, x = np.indices(before.shape)
    cells = (abs(x-cx)+abs(y-cz) <= extent) & ((x-cx)**2+(y-cz)**2 <= radius**2)
    assert len(raw["water"]) + len(raw["rock"]) == int(cells.sum())
    interior = cells & np.roll(cells, 1, 0) & np.roll(cells, 1, 1) & np.roll(cells, (1, 1), (0, 1))
    low = envelope(np.where(interior, 0, before), np.maximum, -1)
    high = envelope(np.where(interior, 8, before), np.minimum, 1)
    heights = before.copy()
    for dx, dz, h in raw["corners"]:
        heights[cz+dz, cx+dx] = h
    # Keep the whole lake system, including channels separated by islands.
    wet, rock = [], list(raw["rock"])
    for dx, dz in raw["water"]:
        region = np.s_[cz+dz:cz+dz+2, cx+dx:cx+dx+2]
        if low[region].any():
            rock.append([dx, dz])
        else:
            heights[region] = 0
            wet.append([dx, dz])
    heights = envelope(np.clip(heights, low, high), np.minimum, 1)
    assert np.array_equal(before[~interior], heights[~interior])
    corners = [[int(i), int(j), int(heights[j, i])] for j, i in zip(*np.where(before != heights))]
    return dict(center=center, water=wet, rock=rock, corners=corners, pins=[])


def install(folder):
    for name, center in SITES.items():
        dest = ROOT / name
        dest.mkdir(exist_ok=True)
        source = folder / name
        data = survey(json.loads((source / "survey.json").read_text()), center)
        review = ART / "wonders" / name if name != "shield" else ART / "canadian_shield/art"
        if name == "shield":
            shutil.copyfile(review / "dawn_Mist.png", dest / "mist.png")
        for r in range(4):
            layer = "rim" if name == "shield" else "pick"
            shutil.copyfile(source / f"view{r}_{layer}.png", dest / f"pick{r}.png")
            if name == "shield":
                x, y = ((620,424),(457,394),(516,313),(679,342))[r]
                data["pins"].append(dict(x=x-664, y=y-432))
                for key in ("Glints","Dive"):
                    shutil.copyfile(review / f"view{r}_{key}.png", dest / f"{key.lower()}{r}.png")
            if name == "iguazu":
                data["pins"].append(dict(x=-396, y=-310, w=792, h=512))
                for key in ("Current","Spindrift","Veil"):
                    shutil.copyfile(review / f"view{r}_{key}.png", dest / f"{key.lower()}{r}.png")
        (dest / "profile.json").write_text(json.dumps(data,separators=(",",":")) + "\n")
        print(name,len(data["water"]),"wet",len(data["rock"]),"land",len(data["corners"]),"corners",flush=True)
    maps = {}
    for r in range(4):
        maps[str(r)] = [p.stem[3:-7] for p in sorted((ROOT / "plates").glob(f"r{r}_c*_ground.png"))]
    (ROOT / "profile.json").write_text(json.dumps(dict(plates=maps),separators=(",",":")) + "\n")
    return maps


def seasons(maps, turns, district=ROOT, previous=()):
    terrain = json.loads((ATLANTIC/"continent_slab_manifest.json").read_text())
    climates = json.loads((weather.WEATHER_OUT_DIR/"atlantic/weather_bake_manifest.json").read_text())
    output = weather.WEATHER_OUT_DIR / district.name
    output.mkdir(parents=True, exist_ok=True)
    for r in turns:
        climate = climates["continent_rotations"][r]
        groups = defaultdict(list)
        for tile in maps[r]:
            x,y=map(int,tile[1:].split("_"))
            groups[x//3,y//3].append(tile)
        prior = {}
        for folder in previous:
            for key in json.loads((folder / "profile.json").read_text())["plates"][r]:
                prior[key] = folder
        for keys in groups.values():
            bake(r, keys, terrain, climate, district=district, output=output, adjacent=maps[r], previous=prior)


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder",type=Path)
    parser.add_argument("--turns",default="0123")
    parser.add_argument("--weather-only",action="store_true")
    args = parser.parse_args()
    plates = json.loads((ROOT/"profile.json").read_text())["plates"] if args.weather_only else install(args.folder)
    seasons(plates,args.turns)
