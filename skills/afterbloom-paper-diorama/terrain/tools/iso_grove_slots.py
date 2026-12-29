"""Rebuild grove/centres.json after exporting the three Aseprite scripts.

Run python3 -B tools/iso_grove_slots.py. Only slot metadata is written.
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image


COAST = {
    "flora_trees:0": ("fjord_tall", "shield_tall"),
    "flora_trees:1": ("fjord_short", "shield_short"),
}


def leaf_centres(ink, width):
    # Use only the resting pose. Slots 0 and 1 are fixed wood.
    points = []
    for x in range(2 * width, ink.shape[1], width):
        rows, cols = np.nonzero(ink[:64, x:x+width, 3])
        if not len(rows):
            raise ValueError("empty leaf layer")
        points.append([round(float(axis.mean()), 2) for axis in (cols, rows)])
    return points


def bake(root):
    forms = json.loads((root / "forms.json").read_text())
    result = {}
    for key, names in forms.items():
        width = 64 if key.startswith("flora_trees:") else 48
        for name in (*names, *COAST.get(key, ())):
            with Image.open(root / (name + ".png")) as sheet:
                result[name] = leaf_centres(np.asarray(sheet.convert("RGBA")), width)
    lines = [f'  "{name}": {json.dumps(points)}' for name, points in sorted(result.items())]
    (root / "centres.json").write_text("{\n" + ",\n".join(lines) + "\n}\n")
    print(f"Registered {sum(map(len, result.values()))} boughs on {len(result)} forms")


if __name__ == "__main__":
    bake(Path(__file__).resolve().parents[1] / "godot/assets/iso/weather_maps/trees/grove")
