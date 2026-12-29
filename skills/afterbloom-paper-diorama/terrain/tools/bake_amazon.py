"""Register the complete Amazon channels and southern Iguazú in Atlantic revision nine."""
import argparse
import json
from pathlib import Path
import shutil

from bake_wonders import ART, ATLANTIC, survey, seasons

SITE = ATLANTIC.parent / "amazon"
SITES = {"iguazu": ((331, 331), 51, 63), "amazon": ((332, 222), 50, 59)}


def install(folder):
    tiles = {str(r): [p.stem[3:-7] for p in sorted((SITE / "plates").glob(f"r{r}_c*_ground.png"))]
             for r in range(4)}
    coverage = [len(keys) for keys in tiles.values()]
    if coverage != [24, 21, 23, 20]:
        raise ValueError(f"Check for missing or superseded Amazon plates before baking weather: {coverage}")
    print(coverage, "plates")
    for key, (center, radius, extent) in SITES.items():
        dest = SITE if key == "amazon" else SITE / key
        source = folder / key
        data = survey(json.loads((source / "survey.json").read_text()), center, radius, extent)
        for r in range(4):
            shutil.copyfile(source / f"view{r}_pick.png", dest / f"pick{r}.png")
            if key == "iguazu":
                data["pins"].append(dict(x=-396, y=-310, w=792, h=512))
            else:
                data["pins"].append(dict(x=-336, y=-212, w=672, h=396))
                for layer in ("Current", "Eddies"):
                    shutil.copyfile(ART / f"amazon/art/view{r}_{layer}.png", dest / f"{layer.lower()}{r}.png")
        if key == "amazon":
            data["plates"] = tiles
        print(key, len(data["water"]), "water", len(data["rock"]), "land")
        (dest / "profile.json").write_text(json.dumps(data, separators=(",", ":")) + "\n")
    return tiles


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--turns", default="0123")
    parser.add_argument("--weather-only", action="store_true")
    args = parser.parse_args()
    maps = json.loads((SITE / "profile.json").read_text())["plates"] if args.weather_only else install(args.folder)
    prior = [SITE.parent / name for name in ("fjord", "iberia", "wonders", "andes")]
    seasons(maps, args.turns, SITE, prior)
