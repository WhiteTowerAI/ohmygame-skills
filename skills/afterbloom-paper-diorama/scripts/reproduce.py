"""Verify a pristine skill, then optionally build an isolated Godot project."""
from __future__ import annotations

import argparse
import hashlib
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys

BASE = Path(__file__).resolve().parents[1]
ASSETS = BASE / "assets"
STAGES = (
    "build_iso_diorama_canvas", "build_iso_atlantic_cottages", "build_bridge",
    "finish_iso_buildings", "architecture/houses",
    "build_iso_characters", "build_field_vehicles", "build_iso_hovercar",
    "build_iso_grove", "build_iso_maples", "build_iso_leaf_crowns",
)
PNG_ROOT = Path("godot/assets/iso")
BAD = re.compile(r"(?im)(?:\b(?:script error|shader error|parse error|error|fatal):|"
                 r"\.lua:\d+|stack traceback|orphan nodes|instances leaked|resources still in use|"
                 r"\bskipped\b|\[fail\])")


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def verify():
    names = []
    for line in (BASE / "SHA256SUMS").read_text(encoding="utf-8").splitlines():
        value, name = line.split("  ", 1)
        p = BASE / name
        if not p.resolve().is_relative_to(BASE) or p.is_symlink() or not p.is_file():
            raise ValueError(f"Missing or unsafe member {name}")
        if name in names or digest(p) != value:
            raise ValueError(f"Duplicate or altered member {name}")
        names.append(name)
    paths = [Path(n).relative_to("assets") for n in names if n.startswith("assets/")]
    if sum(p.suffix == ".png" for p in paths) != 120:
        raise ValueError("Expected 120 reference textures")
    print(f"Verified {len(names)} package files", flush=True)
    return paths


def executable(value, fallback):
    name = value or fallback
    resolved = shutil.which(name)
    if not resolved:
        raise ValueError(f"Provide --{fallback} or put {fallback} on PATH")
    return str(Path(resolved).absolute())


def run(cmd, cwd, marker=None, timeout=240):
    result = subprocess.run(cmd, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            encoding="utf-8", errors="replace", timeout=timeout)
    log = re.sub(r"\x1b\[[0-9;]*[mKG]", "", result.stdout)
    if result.returncode or BAD.search(log) or (marker and marker not in log):
        diagnostics = [s for s in log.splitlines() if BAD.search(s)] or log.splitlines()[-6:]
        for row in diagnostics[:8]:
            print(row.replace(str(cwd), "<study>").replace(str(Path.home()), "~"), file=sys.stderr)
        raise ValueError(f"{Path(cmd[0]).name} did not complete cleanly")
    return log


def compare(out, paths):
    expected = {p for p in paths if p.suffix == ".png"}
    actual = {p.relative_to(out) for p in (out / PNG_ROOT).rglob("*.png")}
    if actual != expected:
        raise ValueError(f"Missing or extra PNGs: {sorted(map(str, actual ^ expected))}")
    different = [p for p in sorted(expected) if digest(out / p) != digest(ASSETS / p)]
    if different:
        try:
            from PIL import Image
        except ImportError:
            raise ValueError("PNG bytes differ. Install Pillow to check decoded RGBA.") from None
        for p in different:
            with Image.open(ASSETS / p) as a, Image.open(out / p) as b:
                if a.size != b.size or a.convert("RGBA").tobytes() != b.convert("RGBA").tobytes():
                    raise ValueError(f"Different pixel data in {p}")
    print(f"PNGs: {len(expected)-len(different)} byte-identical, {len(different)} re-encoded with identical RGBA")
    masters = {p.relative_to(out / "aseprite/iso").as_posix(): p
               for p in (out / "aseprite/iso").rglob("*.aseprite")}
    required = {"diorama_canvas.aseprite", "props_atlantic_balconies.aseprite"}
    for p in expected:
        if p.stem.endswith(("_n", "_emit", "_winter", "_cap_map")):
            continue
        if p.parent.name in ("buildings", "grove", "sprites"):
            required.add(("grove/" if p.parent.name == "grove" else "") + p.stem + ".aseprite")
    if set(masters) != required:
        raise ValueError(f"Missing or extra layered masters: {sorted(set(masters) ^ required)}")
    for name, p in masters.items():
        data = p.read_bytes()
        size, magic, frames, width, height, depth = struct.unpack_from("<I5H", data)
        walker = name.startswith("iso_")
        nframes = 16 if walker or name=="hovercar.aseprite" else 1
        if (size, magic, frames, depth) != (len(data), 0xA5E0, nframes, 32) or not width or not height:
            raise ValueError(f"Invalid Aseprite header in {name}")
        # The frame's layer chunks include invisible source layers.
        position, end, count = 144, 128 + struct.unpack_from("<I", data, 128)[0], 0
        while position < end:
            length, kind = struct.unpack_from("<IH", data, position)
            if length < 6 or position + length > end:
                raise ValueError(f"Invalid Aseprite chunk in {name}")
            count += kind == 0x2004
            position += length
        if count < (1 if walker else 2):
            raise ValueError(f"Flat master {name}")
    print(f"Editable masters: {len(required)}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, help="Create a new working directory here")
    parser.add_argument("--rebuild", action="store_true", help="Generate all PNGs and layered masters with Aseprite")
    parser.add_argument("--test", action="store_true", help="Import and run Godot checks")
    parser.add_argument("--capture", action="store_true", help="Open Godot and save three native frames")
    parser.add_argument("--view", action="store_true", help="Open the interactive study")
    parser.add_argument("--lint", action="store_true", help="Check art rules with Pillow")
    parser.add_argument("--godot", default=os.getenv("GODOT"))
    parser.add_argument("--aseprite", default=os.getenv("ASEPRITE"))
    args = parser.parse_args()
    files = verify()
    engine = args.test or args.capture or args.view
    if not args.out:
        if args.rebuild or engine:
            parser.error("Specify a new --out directory")
        if args.lint:
            run([sys.executable, "-B", str(BASE / "scripts/check_art.py"), str(ASSETS / PNG_ROOT)],
                BASE, "Art checks passed")
            print("Art checks passed")
        return
    out = args.out.expanduser().resolve()
    if out.is_relative_to(BASE) or out.exists():
        parser.error("Use a new directory outside the skill. No files were replaced.")
    if engine:
        godot = executable(args.godot, "godot")
    if args.rebuild:
        ase = executable(args.aseprite, "aseprite")
    out.mkdir(parents=True)
    for p in files:
        if args.rebuild and p.suffix == ".png":
            continue
        (out / p).parent.mkdir(exist_ok=True, parents=True)
        shutil.copyfile(ASSETS / p, out / p)
    project = out / "godot"
    # A recipient may run only the house builder on a prebuilt copy.
    for folder in ("aseprite/iso", "godot/assets/iso/sprites", "godot/assets/iso/buildings"):
        (out / folder).mkdir(parents=True, exist_ok=True)
    if args.rebuild:
        print(run([ase, "-b", "--version"], out).strip())
        command = [ase, "-b"]
        for stage in STAGES:
            command.extend(["--script", str(out / "aseprite/scripts_iso" / (stage + ".lua"))])
        run(command, out)
        compare(out, files)
    if args.lint:
        print(run([sys.executable, "-B", str(BASE / "scripts/check_art.py"), str(out / PNG_ROOT)],
                  out, "Art checks passed").strip())
    if engine:
        command = [godot, "--path", str(project)]
        print(run([godot, "--version"], out).strip())
        run(command + ["--headless", "--import"], out)
        if not (project / ".godot/global_script_class_cache.cfg").is_file():
            raise ValueError("Missing Godot class list")
        if args.test:
            summary = "Bank checks: 3489 passed, 0 failed"
            run(command + ["--headless", "--script", "res://checks.gd"], out, summary)
            print(summary)
            motion = "Motion: 281 samples, 0 failures"
            run(command + ["--headless", "--script", "res://motion_checks.gd"], out, motion)
            print(motion)
        if args.capture:
            run(command + ["--", "--proof"], out, "Native views saved: day dusk night")
            seen = set()
            for preset in ("day", "dusk", "night"):
                path = project / (preset + ".png")
                if struct.unpack_from(">II", path.read_bytes(), 16) != (1280,720):
                    raise ValueError("Run at the default 1280 by 720 window size")
                seen.add(digest(path))
            if len(seen) != 3:
                raise ValueError("Expected three distinct captures")
            print("Saved day.png, dusk.png and night.png in the new godot folder")
        if args.view:
            sys.exit(subprocess.call(command, cwd=out))


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, struct.error, subprocess.TimeoutExpired) as error:
        print(f"ERROR: {error}", file=sys.stderr)
        sys.exit(1)
