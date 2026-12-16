# 3D Model Cleanup

![3D Model Cleanup](cover.webp)

Clean raw AI-generated 3D meshes via headless Blender: polygon decimation, bottom-center feet origin snapping, meter scaling and texture clamping.

## What it needs

Blender 3.6+ installed locally (invoked headlessly via `blender --background --python scripts/cleanup_glb.py`).

## Try it

> Clean up our raw AI-generated knight GLB: decimate it under 6,000 triangles, scale it to 1.8 meters tall, snap its feet to (0,0,0), and clamp textures to 1024px.
