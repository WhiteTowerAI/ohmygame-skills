"""Register the approved Mississippi water layers and bake the transition to revision six."""
from pathlib import Path
import argparse
import json
import shutil

from bake_wonders import ART, ATLANTIC, survey, seasons

SITE = ATLANTIC.parent / "mississippi"
SOURCE = ART / "mississippi/art"
CENTER = (174, 302)


def install(folder):
    data = survey(json.loads((folder / "survey.json").read_text()), CENTER)
    data["plates"] = {}
    for r in range(4):
        shutil.copyfile(folder / f"view{r}_pick.png", SITE / f"pick{r}.png")
        for name in ("Current", "Rings"):
            shutil.copyfile(SOURCE / f"view{r}_{name}.png", SITE / f"{name.lower()}{r}.png")
        data["pins"].append(dict(x=-336, y=-212, w=672, h=396))
        data["plates"][str(r)] = [p.stem[3:-7] for p in sorted((SITE / "plates").glob(f"r{r}_c*_ground.png"))]
    print(len(data["water"]), "water cells,", len(data["rock"]), "land cells")
    print([len(keys) for keys in data["plates"].values()], "plates")
    (SITE / "profile.json").write_text(json.dumps(data, separators=(",", ":")) + "\n")
    return data["plates"]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--turns", default="0123")
    parser.add_argument("--weather-only", action="store_true")
    args = parser.parse_args()
    maps = json.loads((SITE / "profile.json").read_text())["plates"] if args.weather_only else install(args.folder)
    prior = [SITE.parent / name for name in ("fjord", "iberia", "wonders")]
    seasons(maps, args.turns, SITE, prior)
