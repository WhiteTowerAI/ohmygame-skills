"""Validate all four Atlantic views, including water-only plates with no dry ground."""
import json
from pathlib import Path
import struct

import numpy as np
from PIL import Image


def check_plate(tile, weather, iso, masters, allowed, seen, expected, errors, *, district="atlantic"):
    tx, ty = tile["tx"], tile["ty"]
    w, h = tile["w"], tile["h"]
    folder = iso / "tiles" / district
    if district in ("fjord", "iberia", "grand_canyon", "iguazu", "wonders", "mississippi", "andes", "amazon", "alder_brook", "willow_vale", "saltwind"):
        folder /= "plates"
    stem = expected + f"c{tx}_{ty}"
    master = masters / district / (stem + ".aseprite")
    with master.open("rb") as f:
        header = f.read(128)
    if len(header) != 128 or struct.unpack_from("<HHHH", header, 4) != (0xA5E0, 1, w, h):
        errors.append(f"{master}: incorrect header or size")

    def load(path, binary=True):
        with Image.open(path) as img:
            if img.size != (w, h):
                raise ValueError(f"{path}: size mismatch")
            data = np.asarray(img.convert("RGBA"))
        if path.resolve() in seen:
            errors.append(f"{path}: repeated plate reference")
        seen.add(path.resolve())
        if binary and np.any((data[..., 3] != 255) & (data[..., 3] != 0)):
            errors.append(f"{path}: partial alpha")
        return data

    def terrain(kind):
        name = stem + "_" + kind + ".png"
        if tile[kind] != name:
            raise ValueError(f"{stem}: mismatched {kind} path")
        return load(folder / name)

    def field(kind):
        path = weather[kind + "_map"]
        if not path.startswith(f"res://assets/iso/weather_maps/{district}/"):
            raise ValueError(f"{stem}: invalid weather path")
        return load(iso / "weather_maps" / district / Path(path).name, False)

    def color(img, kind):
        active = img[..., 3] == 255
        rgb = img[active, :3].astype(np.uint32)
        if not allowed[(rgb[:, 0] << 16) | (rgb[:, 1] << 8) | rgb[:, 2]].all():
            errors.append(f"{stem}: invalid {kind} pigment")
        full = np.pad(active, 1)
        isolated = active.copy()
        for y in range(3):
            for x in range(3):
                if (x, y) != (1, 1):
                    isolated &= ~full[y:y+h, x:x+w]
        if district in ("wonders", "mississippi", "andes", "amazon", "alder_brook", "willow_vale", "saltwind") and isolated.any():
            # A one-pixel cut at a tile edge may be part of a longer inlet.
            # Require an actual neighbour in the adjacent installed layer.
            suffix = "river_bed" if kind == "bed" else "ground"
            for y, x in zip(*np.where(isolated)):
                for j in range(y-1, y+2):
                    for i in range(x-1, x+2):
                        if 0 <= i < w and 0 <= j < h:
                            continue
                        other = folder / f"{expected}c{tx+i//w}_{ty+j//h}_{suffix}.png"
                        if not other.exists() and district in ("amazon", "alder_brook", "willow_vale", "saltwind"):
                            # A plate outside the current edit can still be
                            # loaded from the previous watershed at this seam.
                            layers = ("andes", "wonders", "iberia", "fjord")
                            if district in ("alder_brook", "willow_vale", "saltwind"):
                                layers = ("amazon", *layers)
                            if district == "willow_vale":
                                layers = ("alder_brook", *layers)
                            for previous in layers:
                                candidate = iso / "tiles" / previous / "plates" / other.name
                                if candidate.is_file():
                                    other = candidate
                                    break
                        if other.is_file():
                            with Image.open(other) as image:
                                if image.convert("RGBA").getpixel((i%w, j%h))[3]:
                                    isolated[y, x] = False
        if isolated.any():
            errors.append(f"{stem}: stray {kind} pixels")
        return active

    ground = color(terrain("ground"), "ground")
    normals = terrain("ground_n")
    if not np.array_equal(normals[..., 3] == 255, ground):
        errors.append(f"{stem}: normals differ from ground coverage")
    axes = normals[ground, :3].astype(np.float32) / 127.5 - 1
    lengths = (axes * axes).sum(axis=1)
    if np.any(axes[:, 2] < -0.005) or np.any((lengths < 0.8**2) | (lengths > 1.15**2)):
        errors.append(f"{stem}: invalid normal")
    wet = np.zeros_like(ground)
    if tile["has_water"]:
        bed = color(terrain("river_bed"), "bed")
        mask = terrain("river_mask")
        wet = mask[..., 3] == 255
        if (district not in ("wonders", "mississippi", "andes", "amazon", "alder_brook", "willow_vale", "saltwind") and not wet.any()) or wet.any() != bed.any() or np.any(mask[wet, :3] != 255):
            errors.append(f"{stem}: missing riverbed or invalid water mask")
        ice = field("ice")
        if np.any(ice[..., 3][~wet]) or np.any(ice[..., 3][wet] < 200) or np.any(ice[..., 0] > 254):
            errors.append(f"{stem}: ice mask mismatch")
    if not (ground | wet).any():
        errors.append(f"{stem}: empty terrain plate")
    snow = field("snow")
    if np.any(snow[..., 0][wet]) or np.any(snow[..., 0] > 4):
        errors.append(f"{stem}: snow outside dry ground")
    return ground


def validate(iso: Path, masters: Path, palette, seen, errors):
    folder = iso / "tiles/atlantic"
    size_before = len(seen)
    errors_before = len(errors)
    count = 0
    allowed = np.zeros(1 << 24, dtype=bool)
    for r, g, b in palette - {(0, 0, 0), (255, 255, 255), (198, 63, 53)}:
        allowed[(r << 16) | (g << 8) | b] = True
    try:
        spec = json.loads((folder / "continent_slab_manifest.json").read_text())
        fields = json.loads((iso / "weather_maps/atlantic/weather_bake_manifest.json").read_text())
        layout = json.loads((iso.parent / "data/atlantic_layout.json").read_text())
        width = layout["grid_w"]
        if (width, layout["grid_h"], spec["grid_w"], spec["grid_h"]) != (384,)*4:
            raise ValueError("Unexpected Atlantic dimensions")
        dry = np.array(layout["terrain"]).reshape(width, width) != "W"
        pw, ph = spec["plate_size"]
        ox, oy = spec["world_origin"]
        for turn in range(4):
            weather = fields["continent_rotations"][str(turn)]["plates"]
            tiles = spec["rotations"][str(turn)]
            prefix = "continent_slab_" + (f"r{turn}_" if turn else "")
            if len(tiles) != 120 or len(weather) != len(tiles):
                raise ValueError(f"Missing plates for camera {turn}")
            z, x = np.nonzero(np.rot90(dry, -turn))
            # Dry tile centers are projected in front of the water plane.
            px = (x - z)*16 - ox
            py = (x + z + 1 - width)*8 - oy
            for tile in tiles:
                tx, ty = tile["tx"], tile["ty"]
                if (tile["world_x"], tile["world_y"], tile["w"], tile["h"]) != (ox+tx*pw, oy+ty*ph, pw, ph):
                    raise ValueError(f"Misplaced plate {turn} {tx} {ty}")
                ground = check_plate(tile, weather[f"c{tx}_{ty}"], iso, masters, allowed, seen, prefix, errors)
                if not ground.any() and np.any((px//pw == tx) & (py//ph == ty)):
                    errors.append(f"Missing dry ground on plate {turn} {tx} {ty}")
                count += 1
    except (OSError, KeyError, ValueError, TypeError) as exc:
        errors.append(f"Invalid Atlantic pack: {exc}")
    processed = len(seen) - size_before
    success = len(errors) == errors_before
    print(f"Atlantic atlas verified {count} masters and {processed} textures, {len(errors)-errors_before} errors")
    return count if success else 0, processed if success else 0, processed


def validate_fjord(iso, masters, palette, seen, errors):
    """Check revision 2 separately so the older coast remains fully covered."""
    base = iso / "tiles/fjord"
    weather = iso / "weather_maps/fjord"
    art = masters.parent / "atlantic/fjord"
    prior = len(errors)
    before = len(seen)
    count = 0
    allowed = np.zeros(1 << 24, dtype=bool)
    for r, g, b in palette - {(0, 0, 0), (255, 255, 255), (198, 63, 53)}:
        allowed[(r << 16) | (g << 8) | b] = True
    try:
        profile = json.loads((base / "profile.json").read_text())
        banks = json.loads((art / "banks.json").read_text())
        if any(profile[key] != banks[key] for key in ("north", "south")):
            raise ValueError("The water survey differs from the approved cliff art")
        for r in range(4):
            keys = profile["plates"][str(r)]
            if len(set(keys)) != 4:
                raise ValueError(f"Incorrect fjord extent at {r}")
            for key in keys:
                tx, ty = map(int, key[1:].split("_"))
                stem = f"r{r}_{key}"
                tile = dict(tx=tx, ty=ty, w=768, h=524, has_water=True)
                for layer in ("ground", "ground_n", "river_bed", "river_mask"):
                    tile[layer] = f"{stem}_{layer}.png"
                maps = {f"{layer}_map": f"res://assets/iso/weather_maps/fjord/{stem}_{layer}.png"
                        for layer in ("ice", "snow")}
                check_plate(tile, maps, iso, masters, allowed, seen, f"r{r}_", errors, district="fjord")
                count += 1
            cap = weather / f"rock{r}_cap.png"
            with Image.open(cap) as img, Image.open(base / f"rock{r}.png") as ink:
                stage = np.asarray(img.convert("RGBA"))[..., 0]
                opaque = np.asarray(ink.convert("RGBA"))[..., 3] == 255
                if (stage.shape != opaque.shape or not stage.any() or stage.max() > 3 or stage[~opaque].any()):
                    errors.append(f"{cap}: unregistered cliff snow")
            seen.add(cap.resolve())
            for kind in ("rock", "rock_n", "reflection", "falls", "pin"):
                name = f"rock{r}_n.png" if kind == "rock_n" else f"{kind}{r}." + ("json" if kind == "pin" else "png")
                if (base / name).read_bytes() != (art / "art" / name).read_bytes():
                    errors.append(f"{name}: approved fjord export mismatch")
        for i in range(2):
            name = f"pine{i}.png"
            if (base / name).read_bytes() != (art / "art" / name).read_bytes():
                errors.append(f"{name}: pine export mismatch")
    except (KeyError, OSError, TypeError, ValueError) as exc:
        errors.append(f"Invalid fjord pack: {exc}")
    processed = len(seen) - before
    success = len(errors) == prior
    print(f"Fjord verified {count} masters and {processed} plate and weather textures, {len(errors)-prior} errors")
    return count if success else 0, processed if success else 0, processed


def validate_valley(iso, masters, palette, seen, errors, district, coverage):
    """Validate the original valley masters and composed seasonal plates."""
    base = iso / "tiles" / district
    prior, before = len(errors), len(seen)
    count = 0
    allowed = np.zeros(1 << 24, dtype=bool)
    inks = palette - {(0, 0, 0), (255, 255, 255), (198, 63, 53)}
    for r, g, b in inks:
        allowed[(r << 16) | (g << 8) | b] = True
    try:
        profile = json.loads((base / "profile.json").read_text())
        for r in range(4):
            keys = profile["plates"][str(r)]
            if len(set(keys)) != coverage[r] or len(set(keys)) != len(keys):
                raise ValueError(f"Incorrect {district} extent at {r}")
            for key in keys:
                tx, ty = map(int, key[1:].split("_"))
                stem = f"r{r}_{key}"
                tile = dict(tx=tx, ty=ty, w=768, h=524, has_water=True)
                for layer in ("ground", "ground_n", "river_bed", "river_mask"):
                    tile[layer] = f"{stem}_{layer}.png"
                maps = {f"{k}_map": f"res://assets/iso/weather_maps/{district}/{stem}_{k}.png" for k in ("ice", "snow")}
                check_plate(tile, maps, iso, masters, allowed, seen, f"r{r}_", errors, district=district)
                count += 1
                original = masters.parent / "atlantic" / district / "art" / f"{stem}.aseprite"
                with original.open("rb") as f:
                    if struct.unpack_from("<HHHH", f.read(128), 4) != (0xA5E0, 1, 768, 524):
                        raise ValueError(f"Invalid {district} master {stem}")
                count += 1
    except (KeyError, OSError, TypeError, ValueError, struct.error) as exc:
        errors.append(f"Invalid {district} pack: {exc}")
    total = len(seen) - before
    success = len(errors) == prior
    print(f"{district} verified {count} masters and {total} textures, {len(errors)-prior} errors")
    return count if success else 0, total if success else 0, total


def validate_saltwind(iso, masters, palette, seen, errors):
    """Check all 18 shore plates, the plant atlas and the surf on the wet side only."""
    base = iso / "tiles/saltwind"
    prior, before = len(errors), len(seen)
    count = 0
    allowed = np.zeros(1 << 24, dtype=bool)
    for r, g, b in palette - {(0, 0, 0), (255, 255, 255), (198, 63, 53)}:
        allowed[(r << 16) | (g << 8) | b] = True
    try:
        profile = json.loads((base / "profile.json").read_text())
        maps = json.loads((iso / "tiles/atlantic/continent_slab_manifest.json").read_text())
        plants = profile["plants"]
        if len(plants) != 50 or any(not (1 <= v[3] <= 29 and 0 <= v[4] < 12) for v in plants):
            raise ValueError("Check the simplified planting layout")
        a, b = 16 * (201 - 105), 16 * (201 + 105 - 383)
        for r, expected in enumerate((4, 4, 4, 6)):
            keys = profile["plates"][str(r)]
            if len(keys) != expected or len(set(keys)) != expected:
                raise ValueError(f"Invalid coast coverage at {r}")
            tiles = {f"c{t['tx']}_{t['ty']}": t for t in maps["rotations"][str(r)]}
            wet = np.zeros((396, 672), dtype=bool)
            for key in keys:
                tile = tiles[key].copy()
                stem = f"r{r}_{key}"
                for k in ("ground", "ground_n", "river_bed", "river_mask"):
                    tile[k] = f"{stem}_{k}.png"
                weather = {f"{k}_map": f"res://assets/iso/weather_maps/saltwind/{stem}_{k}.png" for k in ("ice", "snow")}
                check_plate(tile, weather, iso, masters, allowed, seen, f"r{r}_", errors, district="saltwind")
                count += 1
                x, y = tile["world_x"] - a + 336, tile["world_y"] - b // 2 + 212
                i, j, right, bottom = max(x, 0), max(y, 0), min(672, x+768), min(396, y+524)
                if i < right and j < bottom:
                    with Image.open(base / "plates" / tile["river_mask"]) as img:
                        wet[j:bottom, i:right] = np.asarray(img.convert("RGBA"))[j-y:bottom-y, i-x:right-x, 3] > 0
            for name, n, width, height in (("surf", 96, 672, 396), ("grove", 12, 112, 4048)):
                with (masters / "saltwind" / f"{name}{r}.aseprite").open("rb") as src:
                    if struct.unpack_from("<HHHH", src.read(128), 4) != (0xA5E0, n, width, height):
                        raise ValueError(f"Invalid {name} master at {r}")
                _validate_sheet(base / f"{name}{r}.png", allowed, seen, width, height, n, 12)
                count += 1
            with Image.open(base / f"surf{r}.png") as img:
                mask = np.asarray(img.convert("RGBA"))[..., 3].reshape(8, 396, 12, 672)
                if np.any(mask.transpose(0, 2, 1, 3)[:, :, ~wet]):
                    raise ValueError(f"Surf crosses land at {r}")
            a, b = -b, a
    except (IndexError, KeyError, OSError, TypeError, ValueError, struct.error) as exc:
        errors.append(f"Invalid Saltwind pack: {exc}")
    total = len(seen) - before
    success = len(errors) == prior
    print(f"Saltwind verified {count} masters and {total} textures, {len(errors)-prior} errors")
    return count if success else 0, total if success else 0, total


def validate_iberia(iso, masters, palette, seen, errors):
    """Validate the local replacement layers and all five lane materials."""
    base = iso / "tiles/iberia"
    prior, before = len(errors), len(seen)
    count = 0
    allowed = np.zeros(1 << 24, dtype=bool)
    inks = palette - {(0, 0, 0), (255, 255, 255), (198, 63, 53)}
    for r, g, b in inks:
        allowed[(r << 16) | (g << 8) | b] = True
    try:
        profile = json.loads((base / "profile.json").read_text())
        for r in range(4):
            keys = profile["plates"][str(r)]
            if len(set(keys)) != (4, 6, 4, 6)[r] or len(set(keys)) != len(keys):
                raise ValueError(f"Incorrect Iberian extent at {r}")
            for key in keys:
                tx, ty = map(int, key[1:].split("_"))
                stem = f"r{r}_{key}"
                tile = dict(tx=tx, ty=ty, w=768, h=524, has_water=True)
                for layer in ("ground", "ground_n", "river_bed", "river_mask"):
                    tile[layer] = f"{stem}_{layer}.png"
                maps = {f"{k}_map": f"res://assets/iso/weather_maps/iberia/{stem}_{k}.png" for k in ("ice", "snow")}
                check_plate(tile, maps, iso, masters, allowed, seen, f"r{r}_", errors, district="iberia")
                count += 1
        with (masters / "graded_roads.aseprite").open("rb") as source:
            if struct.unpack_from("<HHHH", source.read(128), 4) != (0xA5E0, 1, 1184, 1800):
                raise ValueError("Invalid lane master")
        count += 1
        path = iso / "tiles/graded_roads.png"
        with Image.open(path) as img:
            data = np.asarray(img.convert("RGBA"))
            if data.shape != (1800, 1184, 4) or any(a not in (0, 255) or (a and (r,g,b) not in inks)
                                                  for _, (r,g,b,a) in img.convert("RGBA").getcolors(256)):
                raise ValueError("Invalid lane material")
            # Test each tile independently, including projected transit bays.
            tiles = data[..., 3].reshape(75, 24, 37, 32).transpose(0, 2, 1, 3) > 0
            if not tiles.any(axis=(2, 3)).all():
                raise ValueError("Missing lane connection")
            padded = np.pad(tiles, ((0, 0), (0, 0), (1, 1), (1, 1)))
            near = (padded[:, :, 1:-1, :-2] | padded[:, :, 1:-1, 2:] |
                    padded[:, :, :-2, 1:-1] | padded[:, :, 2:, 1:-1])
            if (tiles & ~near).any():
                raise ValueError("Disconnected lane pixels")
        seen.add(path.resolve())
    except (KeyError, OSError, TypeError, ValueError, struct.error) as exc:
        errors.append(f"Invalid Iberian pack: {exc}")
    total = len(seen) - before
    success = len(errors) == prior
    print(f"Iberia verified {count} masters, {total} textures, {len(errors)-prior} errors")
    return count if success else 0, total if success else 0, total

def validate_grand_canyon(iso, masters, palette, seen, errors):
    return _validate_basin(iso, masters, palette, seen, errors, "grand_canyon", (3, 4, 2, 4), 704, 512, 14)


def validate_iguazu(iso, masters, palette, seen, errors):
    return _validate_basin(iso, masters, palette, seen, errors, "iguazu", (4, 4, 4, 4), 1328, 796, 16)


def validate_amazon(iso, masters, palette, seen, errors):
    return _validate_basin(iso, masters, palette, seen, errors, "amazon", (24, 21, 23, 20), 2176, 1344, 51)


def validate_andes(iso, masters, palette, seen, errors):
    return _validate_basin(iso, masters, palette, seen, errors, "andes", (17, 15, 17, 16), 2176, 1344, 53)


def validate_mississippi(iso, masters, palette, seen, errors):
    return _validate_basin(iso, masters, palette, seen, errors, "mississippi", (9, 9, 9, 10), 2176, 1344, 53)


def validate_wonders(iso, masters, palette, seen, errors):
    return _validate_basin(iso, masters, palette, seen, errors, "wonders", (33, 32, 36, 36), 2176, 1344, 53)


def _validate_flow(base, masters, pin, r, allowed, seen):
    w, h = pin["w"], pin["h"]
    if not (0 < w <= 1024 and 0 < h <= 512 and -w < pin["x"] < 0 and -h < pin["y"] < 0):
        raise ValueError(f"Invalid flow registration {r}")
    master = masters / f"iguazu/flow{r}.aseprite"
    if base.parent.name == "wonders":
        master = masters.parent / f"atlantic/wonders/iguazu/view{r}_flow.aseprite"
    with master.open("rb") as f:
        if struct.unpack_from("<HHHH", f.read(128), 4) != (0xA5E0, 32, w, h):
            raise ValueError("Invalid Iguazú animation master")
    for layer in ("current", "spindrift", "veil"):
        _validate_sheet(base / f"{layer}{r}.png", allowed, seen, w, h, 32, 8)


def _validate_sheet(path, allowed, seen, w, h, frames, columns):
    with Image.open(path) as img:
        if img.size != (w * columns, h * (frames // columns)):
            raise ValueError(f"Invalid sheet dimensions in {path}")
        sheet = np.asarray(img.convert("RGBA"))
    seen.add(path.resolve())
    prior = None
    for i in range(frames):
        x, y = (i % columns)*w, (i // columns)*h
        frame = sheet[y:y+h, x:x+w]
        active = frame[..., 3] == 255
        if not active.any() or ((frame[..., 3] != 0) & ~active).any():
            raise ValueError(f"Empty or translucent frame {i} in {path}")
        rgb = frame[active, :3].astype(np.int32)
        if not allowed[(rgb[:, 0]<<16) | (rgb[:, 1]<<8) | rgb[:, 2]].all():
            raise ValueError(f"Off-palette ink in {path}")
        edges = np.pad(active, 1)
        if (active & ~(edges[1:-1, :-2] | edges[1:-1, 2:] | edges[:-2, 1:-1] | edges[2:, 1:-1])).any():
            raise ValueError(f"Loose pixel in {path} frame {i}")
        if frames == 32 and np.array_equal(frame, prior):
            raise ValueError(f"Repeated frame {i} in {path}")
        prior = frame
    if np.array_equal(prior, sheet[:h, :w]):
        raise ValueError(f"Repeated loop frame in {path}")

def _validate_lake(base, masters, pin, r, allowed, seen):
    if abs(pin["x"]) > 300 or abs(pin["y"]) > 160:
        raise ValueError("Invalid loon position")
    for layer, n, w, h, cols in (("Dive", 96, 192, 128, 12), ("Glints", 48, 672, 388, 8)):
        with (masters.parent / f"atlantic/canadian_shield/art/view{r}_{layer}.aseprite").open("rb") as f:
            if struct.unpack_from("<HHHH", f.read(128), 4) != (0xA5E0, n, w, h):
                raise ValueError(f"Invalid {layer} master")
        _validate_sheet(base / f"{layer.lower()}{r}.png", allowed, seen, w, h, n, cols)
    if r == 0:
        with (masters.parent / "atlantic/canadian_shield/art/dawn_Mist.aseprite").open("rb") as f:
            if struct.unpack_from("<HHHH", f.read(128), 4) != (0xA5E0, 96, 192, 36):
                raise ValueError("Invalid mist master")
        _validate_sheet(base / "mist.png", allowed, seen, 192, 36, 96, 12)


def _validate_basin(iso, masters, palette, seen, errors, district, coverage, width, height, radius):
    """Cover every graded plate, mask, reflected face and encoded pick surface."""
    base = iso / "tiles" / district
    prior, before = len(errors), len(seen)
    count = 0
    inks = palette - {(0, 0, 0), (255, 255, 255), (198, 63, 53)}
    allowed = np.zeros(1 << 24, dtype=bool)
    for r, g, b in inks:
        allowed[(r << 16) | (g << 8) | b] = True
    try:
        profile = json.loads((base / "profile.json").read_text())
        for r, expected in enumerate(coverage):
            keys = profile["plates"][str(r)]
            if len(keys) != expected or len(set(keys)) != expected:
                raise ValueError(f"Invalid {district} coverage at {r}")
            for key in keys:
                tx, ty = map(int, key[1:].split("_"))
                stem = f"r{r}_{key}"
                tile = dict(tx=tx, ty=ty, w=768, h=524, has_water=True)
                for layer in ("ground", "ground_n", "river_bed", "river_mask"):
                    tile[layer] = f"{stem}_{layer}.png"
                maps = {f"{k}_map": f"res://assets/iso/weather_maps/{district}/{stem}_{k}.png"
                        for k in ("ice", "snow")}
                check_plate(tile, maps, iso, masters, allowed, seen, f"r{r}_", errors, district=district)
                count += 1
            sites = ("shield", "canyon", "iguazu") if district == "wonders" else ("",)
            if district == "andes":
                sites = ("mississippi", "")
            if district == "amazon":
                sites = ("iguazu", "")
            for name in sites:
                folder = base / name
                spec = json.loads((folder / "profile.json").read_text()) if name else profile
                prefix = name + "_" if name else ""
                with (masters / f"{district}/{prefix}mirror{r}.aseprite").open("rb") as f:
                    if struct.unpack_from("<HHHH", f.read(128), 4) != (0xA5E0, 1, width, height):
                        raise ValueError("Invalid reflection master")
                count += 1
                for layer in ["mirror", "pick"]:
                    path = folder / f"{layer}{r}.png"
                    with Image.open(path) as img:
                        arr = np.asarray(img.convert("RGBA"))
                    if arr.shape != (height,width,4) or not np.isin(arr[...,3],[0,255]).all():
                        raise ValueError(f"Invalid {path}")
                    pixels = arr[arr[...,3] == 255,:3].astype(np.int32)
                    if len(pixels) < 100:
                        raise ValueError(f"Empty {path}")
                    if layer == "mirror":
                        if not allowed[(pixels[:,0]<<16) | (pixels[:,1]<<8) | pixels[:,2]].all():
                            raise ValueError(f"Off-palette reflection {path}")
                    else:
                        large = bool(name) or district in ("mississippi", "andes", "amazon")
                        is_peak = district == "andes" and not name
                        reach, extent = (49, 56) if is_peak else (radius, 63)
                        if district == "amazon" and not name:
                            reach, extent = 50, 59
                        delta = np.abs(pixels[:, :2] - (64 if large else 32))
                        outside = np.max(delta) > reach or pixels[:, 2].any()
                        if large:
                            outside |= (delta.sum(axis=1) > extent).any() or ((delta**2).sum(axis=1) > reach**2).any()
                        if outside:
                            raise ValueError(f"Pick outside relief in {path}")
                    seen.add(path.resolve())
                if district in ("mississippi", "andes", "amazon") and not name:
                    pin = spec["pins"][r]
                    if pin != dict(x=-336, y=-212, w=672, h=396):
                        raise ValueError(f"{district} motion registration")
                    accent = {"andes": "Rapids", "amazon": "Eddies", "mississippi": "Rings"}[district]
                    for layer, n, cols in (("Current", 96, 12), (accent, 48, 8)):
                        master = masters.parent / f"atlantic/{district}/art/view{r}_{layer}.aseprite"
                        with master.open("rb") as f:
                            if struct.unpack_from("<HHHH", f.read(128), 4) != (0xA5E0, n, 672, 396):
                                raise ValueError(f"Incorrect master for {layer}")
                        _validate_sheet(folder / f"{layer.lower()}{r}.png", allowed, seen, 672, 396, n, cols)
                        count += 1
                if name == "shield":
                    _validate_lake(folder, masters, spec["pins"][r], r, allowed, seen)
                    count += 2 + int(r == 0)
                if (name or district) == "iguazu":
                    if district == "amazon":
                        if spec["pins"][r] != dict(x=-396, y=-310, w=792, h=512):
                            raise ValueError("Southern falls lost the original motion registration")
                        continue  # Atlas.Falls supplies the already validated revision-six sheets.
                    _validate_flow(folder, masters, spec["pins"][r], r, allowed, seen)
                    count += 1
    except (IndexError, KeyError, OSError, TypeError, ValueError, struct.error) as exc:
        errors.append(f"Invalid {district} pack: {exc}")
    total = len(seen) - before
    success = len(errors) == prior
    print(f"{district} verified {count} masters, {total} textures, {len(errors)-prior} errors")
    return count if success else 0, total if success else 0, total
