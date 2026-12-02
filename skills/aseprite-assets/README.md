# Aseprite Assets

![A pixel-art character, its walk cycle and its palette](cover.webp)

Pixel art made in Aseprite and exported as sprite sheets your game can load.

- Draws or edits sprites, keeping the `.aseprite` source apart from what the game loads.
- Exports PNG sheets with JSON frames, tags and timings, packed or on a fixed grid, to match the engine's loader.
- Repeats layer, frame and palette edits with Lua scripts.

## You need

Aseprite, installed. The agent looks for it in the usual places and asks for its path if it can't find it.

## Try it

> $aseprite-assets Draw a 32×32 knight with a four-frame walk cycle and export a sprite sheet for Phaser.
