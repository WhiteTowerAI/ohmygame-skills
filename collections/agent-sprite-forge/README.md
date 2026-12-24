# Agent Sprite & Map Forge

![Agent Sprite & Map Forge](cover.webp)

Five linked Skills for turning ideas or master stills into playable 2D pixel and HD-2D game worlds: characters, multi-part bosses, prop and icon sheets, image-to-video sprite loops, and walkable layered maps exported to Tiled, Godot 4, LDtk, Phaser, PixiJS or Aseprite.

| Skill | For |
| --- | --- |
| [generate2dsprite](generate2dsprite/SKILL.md) | 2D characters, multi-phase destructible bosses, prop packs, icon grids and layered spell FX exported as engine atlases |
| [video2dsprite](video2dsprite/SKILL.md) | Turn one approved master still into seamless, soft-matte keyed, foot-registered animation loops via image-to-video |
| [generate2dmap](generate2dmap/SKILL.md) | Walkable top-down layered pixel maps, depth-lit side-scrolling streets and HD-2D battle stages with collision validation and Tiled/Godot 4/LDtk export |
| [generate2dmedia](generate2dmedia/SKILL.md) | Unified media routing (`omg gen image` / `omg gen video` or configured providers), capability doctor and spend ledger |
| [codeart2d](codeart2d/SKILL.md) | Explicit-only zero-model code renderer for PixelSpec sprites, SVG icons, seam-proven autotiles and collision layouts |

The Skills link to each other, so install them together.

## What it needs

OhMyGame's built-in `omg gen image` / `omg gen video` (or any configured image/video route), plus Python 3.10+ with `numpy` and `Pillow` (`uv run --with numpy --with pillow python3 ...`; `generate2dsprite/scripts/sprite_forge.py` also runs on bare stdlib Python 3).

## Try it

> $generate2dmap Plan and build a walkable top-down pixel waterfall village with a wooden bridge, parting tall grass, Y-sorted trees and cottage props, collision checks, and a playable browser preview plus Tiled export.

> $generate2dsprite Design an approved master still for a lantern-giant boss with a breakable stone arm, then package its idle, smash, and blue-fire breath sprite sheets for Phaser and Godot 4.
