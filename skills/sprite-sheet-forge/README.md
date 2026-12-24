# Sprite Sheet Forge

![Sprite Sheet Forge](cover.webp)

Turn generated sprite sheets, master stills or animation frame folders into chroma-cleaned (`1px`-outline-safe), foot-baseline-registered, palette-locked sprite atlases for Phaser, PixiJS, Aseprite and Godot 4.

![Paladin attack loop](preview/attack-paladin.gif)

## What it needs

Python 3.10+ with `Pillow` and `numpy`.

## Try it

> Generate a 3-row (`idle`, `walk`, `slash`) 64x64 armored knight sprite sheet on a chroma-green background, then run Sprite Sheet Forge to clean the background, align the foot baselines, lock a 24-color palette, and export a Phaser JSON atlas and QA contact sheet.
