"""Assemble the classic terrain engine in a fresh folder. Network use is opt-in."""
from __future__ import annotations

import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / "terrain"
LANGUAGE = "en"
URL = "https://github.com/d8dzmf5mfn/afterbloom-paper-diorama/releases/download/v1.1.0/"
DIGESTS = {
    "Terrain-Data": "63c5bb0ca124b5bf870085c476ddbeb942160dd27ce9fd11e5a4f3b877d8cb0d",
    "Terrain-Art": "f3d4b3773aa59aff0d83a6a6e1e21288329f3e16b276f6aaa01c79cbf8ad2354",
}


def sha(path):
    value = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            value.update(chunk)
    return value.hexdigest()


def locate(name, custom, download, cache):
    path = custom if custom else ROOT.parent / (name + ".zip")
    if not path.is_file():
        if custom or not download:
            raise SystemExit(f"Provide {name}.zip beside the skill or use --download")
        path = cache / (name + ".zip")
        print(f"Downloading {path.name} from the public release", flush=True)
        with urllib.request.urlopen(URL + path.name, timeout=180) as source, path.open("xb") as dest:
            shutil.copyfileobj(source, dest)
    if sha(path) != DIGESTS[name]:
        raise SystemExit(f"Wrong version or damaged archive: {path.name}")
    return path


def unpack(name, path, target):
    lines = (BASE / f"{name}.sha256").read_text(encoding="utf-8").splitlines()
    expected = {line[66:]: line[:64] for line in lines}
    with zipfile.ZipFile(path) as z:
        if len(z.infolist()) != len(expected) or set(z.namelist()) != set(expected):
            raise SystemExit("Unexpected terrain inventory")
        for member, checksum in expected.items():
            dest = target / member
            if not dest.resolve().is_relative_to(target) or dest.exists():
                raise SystemExit(f"Unsafe or duplicate member {member}")
            data = z.read(member)
            if hashlib.sha256(data).hexdigest() != checksum:
                raise SystemExit(f"Damaged file {member}")
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(data)
    print(name, len(expected), "files")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True, help="New directory outside the skill")
    parser.add_argument("--data", type=Path, help="Local Terrain-Data.zip")
    parser.add_argument("--art", type=Path, help="Local Terrain-Art.zip, optional")
    parser.add_argument("--with-art", action="store_true", help="Also install editable masters")
    parser.add_argument("--download", action="store_true", help="Fetch missing packs from GitHub")
    parser.add_argument("--lang", choices=["en","ja","ko","zh-CN"], default=LANGUAGE)
    parser.add_argument("--site", default="iguazu")
    parser.add_argument("--turn", type=int, choices=range(4), default=0)
    parser.add_argument("--godot", default=os.getenv("GODOT","godot"))
    parser.add_argument("--view", action="store_true", help="Import and open the atlas")
    args = parser.parse_args()
    out = args.out.expanduser().resolve()
    if out.exists() or out.is_relative_to(ROOT):
        parser.error("Specify a new directory outside the skill")
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out.parent) as folder:
        cache = Path(folder).resolve()
        stage = cache / "Atlas"
        for line in (ROOT / "SHA256SUMS").read_text(encoding="utf-8").splitlines():
            expected, filename = line.split("  ", 1)
            if not filename.startswith("terrain/"):
                continue
            source = ROOT / filename
            if not source.resolve().is_relative_to(BASE) or sha(source) != expected:
                raise SystemExit(f"Unexpected source file {filename}")
            dest = stage / source.relative_to(BASE)
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, dest)
        packs = {"Terrain-Data": args.data}
        if args.art or args.with_art:
            packs["Terrain-Art"] = args.art
        for name, override in packs.items():
            unpack(name, locate(name,override,args.download,cache), stage)
        # Raw files are decoded by the original renderer. Skip editor texture imports.
        (stage / "godot/assets/.gdignore").touch()
        stage.rename(out)
    print("Open", out / "godot/project.godot", flush=True)
    if args.view:
        cmd = [args.godot, "--path", str(out / "godot")]
        subprocess.run(cmd + ["--headless", "--import"], check=True)
        subprocess.run(cmd + ["--", "--site="+args.site, "--turn="+str(args.turn), "--lang="+args.lang], check=True)


if __name__ == "__main__":
    main()
