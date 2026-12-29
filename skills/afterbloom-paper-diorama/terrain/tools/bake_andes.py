"""Register the complete Andean and Mississippi views in Atlantic revision eight."""
import argparse
import json
from pathlib import Path
import shutil

from bake_wonders import ART, ATLANTIC, survey, seasons

SITE = ATLANTIC.parent / "andes"
SITES = {"mississippi": ((157, 286), 53, 63), "andes": ((230, 333), 49, 56)}


def install(folder):
    tiles = {str(r): [p.stem[3:-7] for p in sorted((SITE / "plates").glob(f"r{r}_c*_ground.png"))]
             for r in range(4)}
    print([len(keys) for keys in tiles.values()], "plates")
    for key, (center, radius, extent) in SITES.items():
        dest = SITE if key == "andes" else SITE / key
        source = folder / key
        data = survey(json.loads((source / "survey.json").read_text()), center, radius, extent)
        for r in range(4):
            shutil.copyfile(source / f"view{r}_pick.png", dest / f"pick{r}.png")
            data["pins"].append(dict(x=-336, y=-212, w=672, h=396))
            if key == "andes":
                for layer in ("Current", "Rapids"):
                    shutil.copyfile(ART / f"andes/art/view{r}_{layer}.png", dest / f"{layer.lower()}{r}.png")
        if key == "andes":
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
    prior = [SITE.parent / name for name in ("fjord", "iberia", "wonders")]
    seasons(maps, args.turns, SITE, prior)
