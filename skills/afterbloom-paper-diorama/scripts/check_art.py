"""Read-only checks for the study and compatible loose sprite folders. Needs Pillow."""
from pathlib import Path
import argparse
import sys

try:
    from PIL import Image
except ImportError:
    sys.exit("ERROR: Install the optional Pillow dependency for art checks.")

GPL = Path(__file__).resolve().parents[1] / "assets/aseprite/palettes/afterbloom_iso_paper.gpl"
RED = (198,63,53)
MASKS = {"diorama_island_clip", "diorama_river_mask"}


def require(cond, message):
    if not cond:
        raise ValueError(message)


def read(p):
    with Image.open(p) as im:
        return im.convert("RGBA")


def neighbours(points):
    return {(x+dx,y+dy) for x,y in points for dx,dy in ((1,0),(0,1),(-1,0),(0,-1))}


def tree(p, im):
    # For any mixed sequence, the union of each slot's persistent pixels
    # must stay connected. Optional pixels must touch that union directly.
    width = 48 if p.stem in {"banyan","cypress","mahogany","scrub","palm"} else 64
    require(im.height == 320 and im.width % width == 0, "wrong grove size")
    layers = [im, read(p.with_name(p.stem+"_n.png")), read(p.with_name(p.stem+"_cap_map.png"))]
    fixed, possible = set(), set()
    for x0 in range(0, im.width, width):
        def points(row):
            return {(x,y) for y in range(64) for x in range(width)
                    if im.getpixel((x+x0,y+row*64))[3]}
        poses = [points(r) for r in range(5)]
        require(poses[0], "empty slot")
        fixed |= set.intersection(*poses)
        possible |= set.union(*poses)
        for pts in poses:
            require(pts <= neighbours(pts), "isolated pixel in a slot")
    require(possible <= fixed | neighbours(fixed), "detached tip in mixed poses")
    seen, fringe = set(), {next(iter(fixed))}
    while fringe:
        seen |= fringe
        fringe = (neighbours(fringe) & fixed) - seen
    require(seen == fixed, "disconnected tree core")
    for layer in layers:
        require(layer.size == im.size, "tree companion dimensions")
        get = layer.load()
        for row in range(1,5):
            changed = 0
            for y in range(64):
                for x in range(im.width):
                    value = get[x,y+64*row]
                    if value == get[x,y]:
                        continue
                    changed += 1
                    require(x >= 2*width, "moving trunk or branch")
                    require(any(0 <= xx < im.width and xx//width == x//width and get[xx,y] == value
                                for xx in (x-1,x+1)), "displaced by more than one pixel")
            if layer is im:
                require(changed > 0, "identical gust and rest")


def inspect(p, palette):
    im = read(p)
    colors = im.getcolors(im.width*im.height)
    require(all(c[3] in (0,255) for _,c in colors), "fractional alpha")
    rgb = {c[:3] for _,c in colors if c[3]}
    require(rgb, "empty image")
    name = p.stem
    if name in MASKS:
        require(rgb == {(255,255,255)}, "mask must be white on transparent")
        return
    role = next((suffix for suffix in ("_cap_map","_emit","_n") if name.endswith(suffix)), "")
    if role:
        base = name[:-len(role)]
        if base == "diorama_ground":
            base += "_day"
        ref = read(p.with_name(base + ".png"))
        require(im.size == ref.size, "companion dimensions")
        a, b = im.getchannel("A").tobytes(), ref.getchannel("A").tobytes()
        spill = {(i % im.width, i // im.width) for i,(x,y) in enumerate(zip(a,b)) if x and not y}
        if name == "vehicles_field_era14_emit" and im.size == (256,140):
            # Four authored forward lamp pixels sit one pixel beyond the utility cab.
            for x,y in ((186,123),(230,123),(154,124),(198,124)):
                if any(b[(y+dy)*im.width+x+dx] for dx in (-1,0,1) for dy in (-1,0,1)):
                    spill.discard((x,y))
        require(not spill, "outside the albedo")
        if role == "_n":
            require(a == b, "normal alpha differs from albedo")
            require(all(c[2] >= 127 and 0.8**2 <= sum((v/127.5-1)**2 for v in c) <= 1.15**2
                        for c in rgb), "invalid tangent normal")
            return
        if role == "_cap_map":
            require(all(1 <= r <= 4 and g <= 4 for r,g,_ in rgb), "bad snow data")
            return
    require(rgb <= palette, f"off-palette colours {sorted(rgb-palette)[:4]}")
    require((RED in rgb) == (name == "iso_mayor"), "reserved mayor colour")
    if role == "_emit":
        return
    if p.parent.name == "grove" and not name.endswith("_winter"):
        tree(p,im)
        return
    w,h = im.size
    a = im.getchannel("A").tobytes()
    for i,v in enumerate(a):
        if v:
            x,y = i%w, i//w
            require(any(0 <= x+u < w and 0 <= y+d < h and a[i+u+w*d]
                        for u in (-1,0,1) for d in (-1,0,1) if u or d), f"stray pixel {x},{y}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder",type=Path)
    args = parser.parse_args()
    palette = {tuple(map(int,line.split()[:3])) for line in GPL.read_text(encoding="utf-8").splitlines()
               if line.strip() and line.strip()[0].isdigit()}
    require(len(palette)==96 and not {(0,0,0),(255,255,255)} & palette, "invalid palette")
    files = sorted(args.folder.rglob("*.png"))
    require(files, "no PNGs in folder")
    failures = []
    for p in files:
        try:
            inspect(p,palette)
        except (ValueError, OSError, IndexError, StopIteration) as error:
            failures.append(f"ERROR: {p.name}: {error}")
    if failures:
        sys.exit("\n".join(failures))
    print(f"Art checks passed for {len(files)} PNGs")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError) as problem:
        sys.exit(f"ERROR: {problem}")
