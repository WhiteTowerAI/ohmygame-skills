# Reproduce and verify

Unzip to a writable location and enter the folder containing `SKILL.md`. The commands work without Codex. To use the skill in Codex, put the whole extracted `afterbloom-paper-diorama` folder in your skills directory, normally `~/.codex/skills/`, and select `$afterbloom-paper-diorama` in a fresh session. Keep the included files together.

## Choose the level of proof

| Goal | What you need | Command from the skill folder |
| --- | --- | --- |
| Check the supplied files | Python 3.10+ | `python3 -B scripts/reproduce.py` |
| Inspect the art rules | Python and Pillow | `python3 -B scripts/reproduce.py --lint` |
| Make a working copy only | Python | `python3 -B scripts/reproduce.py --out ../paper-copy` |
| View the prebuilt art | Python and desktop Godot | `python3 -B scripts/reproduce.py --out ../paper-view --test --view` |
| Rebuild the art without a display | Python and Aseprite with Lua | `python3 -B scripts/reproduce.py --out ../paper-art --rebuild` |
| Test without a window | Python and Godot | `python3 -B scripts/reproduce.py --out ../paper-test --test` |

For the complete run use the command below. It builds every texture from source in an empty project. It then checks the assets, imports Godot classes, runs the headless suite and opens a short-lived native window for three PNGs.

```sh
python3 -B scripts/reproduce.py --out ../paper-proof --rebuild --lint --test --capture
```

Tested on macOS with Python 3.13.5, Pillow 12.1.0, Aseprite 1.3.18.6-dev and Godot 4.8 stable, Forward+ on Metal. Use these versions for a close comparison. Other platforms and versions need their own run. Use a virtual environment for `python3 -m pip install Pillow==12.1.0` if needed. Pillow is optional unless linting or comparing differently encoded PNGs. No editor binaries or packages are distributed here.

Use the Python launcher on your machine, for example `py -3` on Windows. Supply `--godot` and `--aseprite` with quoted executable paths if they are absent from PATH. The equivalent environment variables are `GODOT` and `ASEPRITE`. On macOS a typical full run is

```sh
python3 -B scripts/reproduce.py --out ../paper-mac --rebuild --lint --test --capture \
  --godot "/Applications/Godot.app/Contents/MacOS/Godot" \
  --aseprite "/Applications/Aseprite.app/Contents/MacOS/aseprite"
```

## Read the result

- **Integrity.** `SHA256SUMS` covers the distributed files except itself. It detects unexpected changes to listed files. Reproduction copies only the listed assets, omitting reference textures when rebuilding. A new output directory outside the skill is mandatory, so a failed build cannot look successful by reusing cached PNGs.
- **Art.** Expect 120 PNGs and 41 editable masters. The reference run matched every PNG byte for byte. A different encoder may produce different bytes. In that case Pillow must confirm identical width, height and RGBA for each image. A different pixel fails the run. Master checks cover filenames, headers, frame count and layer structure. Master metadata and bytes may vary.
- **Scene.** Look for `Bank checks: 3489 passed, 0 failed`. The checks include inverse projection in four turns, dry foundations and roots, bridge placement, era swaps, light state, registration of gusts across three passes, calm return and orphan nodes. The motion suite also reports 281 samples with zero failures. A script or shader error, skipped check or missing expected summary fails verification even on a zero exit code.
- **Native.** Compare the three files in the new `godot/` folder with [day](images/study-day.png), [dusk](images/study-dusk.png) and [night](images/study-night.png). The capture uses Era I at rest, zero shader time, a 1280 × 720 viewport and 2× zoom. The script checks size and distinct files. Inspect the actual pictures for differences. GPU, driver or engine changes can alter final shading.
- **Interaction.** Open the new `godot/project.godot` in Godot or run `godot --path ../paper-proof/godot`. Press **L** to cycle the three light settings, **1–5** to change the architectural era, **M** for [the animation study](motion.md), **Space** to hold water and leaves. Close the window to quit. The first view mixes two plans. Eras II–V use the second plan on each coast.

## Where to work

| Within the output folder | Contents |
| --- | --- |
| `aseprite/palettes/`, `aseprite/scripts_iso/` | The locked GPL, source builders and libraries |
| `aseprite/iso/` | Empty until a builder runs. A full rebuild fills it with editable masters, including the grove subfolder |
| `godot/assets/iso/` | Terrain plates, buildings, fittings, grove sheets and associated data maps |
| `godot/bank.gd`, `godot/checks.gd` | The small scene controller and its tests |
| `godot/shaders/iso/`, `godot/scripts/iso/` | Five production shaders and the grid math module |

A resource path error usually means a folder was moved without its siblings. A failed checksum calls for a clean extraction. A missing executable calls for its explicit path. A headless machine can omit `--capture` and `--view`. Import first if running tests by hand. Preserve the upstream skill as a control and make intentional edits in the output folder. To rerun an edited builder, follow [the source order](making.md). The saved reference hashes apply only to the original example.

In a restricted macOS environment Godot may log `ret != noErr` from `get_system_ca_certificates` or fail to create its user directory. The verifier treats engine errors as failures even when the assertion count looks good. Retry in a normal desktop session in a new output directory. No certificate changes or online services are required by the study.

## Scope of the package

The reference sheets and historical comparisons come from the 2D project. The study combines its 14 × 14 canvas, later regional homes, foliage and shader code with a small new controller. The building scripts select only the required bridge and cottage passes. The interactive study uses one painted angle and a simplified reflection, with no saves, audio, playable economy, full weather system or city UI. Production techniques beyond the example are explained separately. Keep the review images, runtime textures and source files distinct when reporting results.
