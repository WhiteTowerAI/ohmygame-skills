# Agent Sprite & Map Forge

![Agent Sprite & Map Forge](cover.webp)

Five linked Skills (`v1.1.2`) for turning ideas or master stills into playable 2D pixel and HD-2D game worlds: characters, image-painted keyframe moves without video clips, 8-direction walkers, 32-angle breakable props, multi-part bosses, image-to-video sprite loops, and walkable layered maps exported to Tiled, Godot 4, LDtk, Phaser, PixiJS or Aseprite.

> **Upstream & Author**: Built on [0x0funky/agent-sprite-forge](https://github.com/0x0funky/agent-sprite-forge) (`v1.1.2`, MIT) by [@0x0funky](https://x.com/0x0funky) ([GitHub](https://github.com/0x0funky)) · OhMyGame native `omg gen` integration maintained in [WhiteTowerAI/ohmygame-skills](https://github.com/WhiteTowerAI/ohmygame-skills).

| Skill | For |
| --- | --- |
| [generate2dsprite](generate2dsprite/SKILL.md) | 2D characters, image-painted moves (`painted_motion.py`), 8-direction walkers (`eight_ways.py`), 32-angle breakable props (`solid_forms.py`), bosses and engine atlases |
| [video2dsprite](video2dsprite/SKILL.md) | Turn one approved master still into seamless, soft-matte keyed, foot-registered animation loops via image-to-video |
| [generate2dmap](generate2dmap/SKILL.md) | Walkable top-down layered pixel maps, WebKit-safe depth-lit side-scrolling streets and HD-2D battle stages with collision checks and Tiled/Godot 4/LDtk export |
| [generate2dmedia](generate2dmedia/SKILL.md) | Unified media routing with built-in native `local:omg-cli` (`omg gen image` / `omg gen video`), capability doctor and spend ledger |
| [codeart2d](codeart2d/SKILL.md) | Explicit-only zero-model code renderer for PixelSpec sprites, SVG icons, seam-proven autotiles and collision layouts |

The Skills link to each other, so install them together.

## What it needs

OhMyGame's built-in `omg gen image` / `omg gen video` (wired natively into `route_media.py` as `local:omg-cli` inside any project with `ohmygame.json`, or any configured image/video route), plus Python 3.10+ with `numpy` and `Pillow` (`scipy` recommended; `uv run --with numpy --with pillow --with scipy python3 ...`; `generate2dsprite/scripts/sprite_forge.py` also runs on bare stdlib Python 3).

## Try it

> $generate2dsprite Paint a true-pixel swordswoman in dark-blue trousers and design her 13-frame leaping slash move directly with painted_motion.py (no video clip needed), then export for Phaser and Godot 4.

> $generate2dmap Plan and build a walkable top-down pixel waterfall village with an 8-direction hero figure, wooden bridge, parting tall grass, Y-sorted trees and cottage props, collision checks, and Tiled export.
