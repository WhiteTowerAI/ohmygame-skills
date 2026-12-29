"""Verify the native art inside the new-world plates at every camera angle."""
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
TILES = ROOT / "godot/assets/iso/tiles"
ART = ROOT / "aseprite/atlantic"
CANVAS = TILES / "wonders"
LAYERS = {"ground": "ground", "normal": "ground_n", "bed": "river_bed", "mask": "river_mask"}
MOTION = {"shield": ["Dive", "Glints"], "iguazu": ["Current", "Spindrift", "Veil"], "canyon": [], "mississippi": ["Current", "Rings"], "andes": ["Current", "Rapids"], "amazon": ["Current", "Eddies"]}


def pixels(file):
    with Image.open(file) as image:
        return np.asarray(image.convert("RGBA"))


def identical(a, b):
    if a.read_bytes() != b.read_bytes() and not np.array_equal(pixels(a), pixels(b)):
        raise ValueError(f"Replaced or rescaled art in {b}")


def compare_view(name, turn, plates, district, valleys=()):
    source = ART / ("canadian_shield/art" if name == "shield" else f"wonders/{name}")
    site = CANVAS / name
    overlay = TILES / district
    if district == "amazon" and name in ("andes", "mississippi"):
        overlay = TILES / "andes"
    if district == "amazon" and name == "iguazu":
        site = overlay / name
    if name in ("andes", "mississippi", "amazon"):
        site = overlay if name == overlay.name else overlay / name
        source = ART / name / "art"
    sheets = TILES / name if name == "mississippi" else site
    if name == "iguazu":
        sheets = CANVAS / name
    active = ["wonders", district] if district != "amazon" else ["wonders", "andes", "amazon"]
    active.extend(valleys)
    folders = {key: TILES / area for area in active
               for key in json.loads((TILES / area / "profile.json").read_text())["plates"][str(turn)]}
    x, z = json.loads((site / "profile.json").read_text())["center"]
    a, b = 16 * (x - z), 16 * (x + z - 383)
    for _ in range(turn):
        a, b = -b, a
    anchor = 432 if name in ("shield", "mississippi", "andes", "amazon") else 460
    left, top = a - 664, b // 2 - anchor
    layers = np.zeros((5, 796, 1328, 4), dtype=np.uint8)
    coverage = np.zeros((796, 1328), dtype=np.uint8)
    for tile in plates:
        dx, dy = tile["world_x"] - left, tile["world_y"] - top
        x0, y0 = max(0, dx), max(0, dy)
        x1, y1 = min(1328, dx + tile["w"]), min(796, dy + tile["h"])
        if x0 >= x1 or y0 >= y1:
            continue
        coverage[y0:y1, x0:x1] += 1
        stem = f"r{turn}_c{tile['tx']}_{tile['ty']}"
        folder = folders[stem[3:]]
        if name in ("andes", "mississippi", "amazon") and folder not in (overlay, TILES / district) and folder.name not in valleys:
            raise ValueError(f"Missing {name} plate {stem}")
        for i, kind in enumerate(LAYERS.values()):
            plate = pixels(folder / "plates" / f"{stem}_{kind}.png")
            layers[i, y0:y1, x0:x1] = plate[y0-dy:y1-dy, x0-dx:x1-dx]
    if not (coverage == 1).all():
        raise ValueError(f"Gap or double coverage in {name} at {turn * 90} degrees")
    y = 700 - anchor
    layers[4] = pixels(site / f"mirror{turn}.png")[y:y+796, 424:1752]
    original = np.stack([pixels(source / f"view{turn}_{k}.png") for k in [*LAYERS, "mirror"]])
    # The Canyon master contains six isolated pinholes. The plate generator
    # fills these with the adjacent bank before cutting shared edges.
    if name == "canyon":
        for row, col in {0: [(362, 571), (405, 379), (533, 917)],
                         3: [(416, 755), (428, 723), (429, 721)]}.get(turn, []):
            if np.count_nonzero(original[3, row-1:row+2, col-1:col+2, 3]) != 1:
                raise ValueError("Recheck Canyon water registration after master edit")
            original[:2, row, col] = original[:2, row, col-1]
            original[2:, row, col] = 0
    if not np.array_equal(layers, original):
        raise ValueError(f"Native canvas changed in {name} at {turn * 90} degrees")
    for key in MOTION[name]:
        identical(source / f"view{turn}_{key}.png", sheets / f"{key.lower()}{turn}.png")


def check_shared(turn, plates, overlay):
    # A single plate may contain both new scenery and the approved hills.
    # Compare every pixel previously authored over the Atlantic base.
    districts = ("iberia", "fjord", "andes") if overlay == "amazon" else ("iberia", "fjord", "wonders")
    for district in districts:
        keys = json.loads((TILES / district / "profile.json").read_text())["plates"][str(turn)]
        for tile in plates:
            key = f"c{tile['tx']}_{tile['ty']}"
            if key not in keys:
                continue
            for kind in LAYERS.values():
                file = f"r{turn}_{key}_{kind}.png"
                updated = TILES / overlay / "plates" / file
                if not updated.exists() and district in ("iberia", "fjord"):
                    updated = CANVAS / "plates" / file
                if not updated.exists():
                    continue
                approved = pixels(TILES / district / "plates" / file)
                base = TILES / "atlantic" / tile[kind]
                before = pixels(base) if base.is_file() else np.zeros_like(approved)
                # Revision nine replaces the original falls. Compare the
                # Andean edits on shared plates against their own base.
                if district == "andes" and (CANVAS / "plates" / file).exists():
                    before = pixels(CANVAS / "plates" / file)
                painted = np.any(approved != before, axis=2)
                if not np.array_equal(approved[painted], pixels(updated)[painted]):
                    raise ValueError(f"New plate overwrites {district} in {file}")


if __name__ == "__main__":
    manifest = json.loads((TILES / "atlantic/continent_slab_manifest.json").read_text())
    identical(ART / "canadian_shield/art/dawn_Mist.png", CANVAS / "shield/mist.png")
    for path in (ART / "fjord/art").glob("*.png"):
        identical(path, TILES / "fjord" / path.name)
    for r in range(4):
        view = manifest["rotations"][str(r)]
        for overlay in ("mississippi", "andes", "amazon"):
            for key in MOTION:
                if (key == "andes" and overlay == "mississippi") or (key == "amazon" and overlay != "amazon"):
                    continue
                compare_view(key, r, view, overlay)
            check_shared(r, view, overlay)
        for name in MOTION:
            compare_view(name, r, view, "amazon", ("alder_brook",))
            compare_view(name, r, view, "amazon", ("alder_brook", "willow_vale"))
            compare_view(name, r, view, "amazon", ("alder_brook", "willow_vale", "saltwind"))
        print(f"{90*r} degrees verified at native size, including motion, reflections and shared terrain")
