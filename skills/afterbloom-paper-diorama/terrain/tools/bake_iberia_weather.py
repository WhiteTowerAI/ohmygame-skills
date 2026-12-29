"""Rebuild the approved 2x2 and 3x2 Iberian terrain weather fields."""
import argparse
import json
from pathlib import Path

from bake_fjord_weather import ATLANTIC, bake, weather


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=weather.WEATHER_OUT_DIR / "iberia")
    out = parser.parse_args().out
    out.mkdir(parents=True, exist_ok=True)
    iberia = ATLANTIC.parent / "iberia"
    terrain = json.loads((ATLANTIC / "continent_slab_manifest.json").read_text())
    seasons = json.loads((weather.WEATHER_OUT_DIR / "atlantic/weather_bake_manifest.json").read_text())
    tiles = json.loads((iberia / "profile.json").read_text())["plates"]
    for angle, keys in tiles.items():
        bake(angle, keys, terrain, seasons["continent_rotations"][angle], district=iberia, output=out)


if __name__ == "__main__":
    main()
