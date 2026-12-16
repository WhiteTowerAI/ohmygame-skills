"""
Headless Blender Cleanup Pipeline for AI-Generated 3D Models (GLB/FBX/OBJ -> Web-Ready GLB).
Normalizes meter height, snaps origin to bottom-center feet, decimates excess triangles,
clamps oversized embedded textures, and prints a deterministic JSON report.
"""
import argparse
import json
import os
from pathlib import Path
import sys
import tempfile

import bpy
from mathutils import Vector


def world_bounds(meshes):
    min_v = Vector((1e9, 1e9, 1e9))
    max_v = Vector((-1e9, -1e9, -1e9))
    for obj in meshes:
        for corner in obj.bound_box:
            wc = obj.matrix_world @ Vector(corner)
            min_v.x = min(min_v.x, wc.x)
            min_v.y = min(min_v.y, wc.y)
            min_v.z = min(min_v.z, wc.z)
            max_v.x = max(max_v.x, wc.x)
            max_v.y = max(max_v.y, wc.y)
            max_v.z = max(max_v.z, wc.z)
    return min_v, max_v


def count_tris(meshes, depsgraph):
    total = 0
    for obj in meshes:
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()
        total += len(mesh.loop_triangles)
        eval_obj.to_mesh_clear()
    return total


def import_any(filepath: Path):
    ext = filepath.suffix.lower()
    if ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=str(filepath))
    elif ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=str(filepath))
    elif ext == ".obj":
        bpy.ops.wm.obj_import(filepath=str(filepath))
    else:
        raise ValueError(f"Unsupported input format: {ext}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--target-tris", type=int, default=6000)
    parser.add_argument("--target-height", type=float, default=0.0, help="Uniformly scale Z height in meters if > 0")
    parser.add_argument("--max-tex-size", type=int, default=1024)
    parser.add_argument("--ground-origin", action="store_true", help="Snap bottom-center of bounding box to (0,0,0)")
    parser.add_argument("--overwrite", action="store_true")
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    opts = parser.parse_args(argv)

    in_path = Path(opts.input).expanduser().resolve()
    out_path = Path(opts.output).expanduser().resolve()
    if not in_path.is_file():
        raise FileNotFoundError(f"Input model not found: {in_path}")
    if out_path.exists() and not opts.overwrite:
        raise FileExistsError(f"Output exists (pass --overwrite): {out_path}")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    import_any(in_path)

    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not meshes:
        raise RuntimeError("Imported file contains no MESH objects")

    deps = bpy.context.evaluated_depsgraph_get()
    tris_before = count_tris(meshes, deps)

    roots = [o for o in bpy.context.scene.objects if o.parent is None]
    min_v, max_v = world_bounds(meshes)
    height = max_v.z - min_v.z

    if opts.target_height > 0 and height > 1e-5:
        factor = opts.target_height / height
        for r in roots:
            r.scale = r.scale * factor
        bpy.context.view_layer.update()
        min_v, max_v = world_bounds(meshes)

    if opts.ground_origin:
        shift = Vector((-(min_v.x + max_v.x) * 0.5, -(min_v.y + max_v.y) * 0.5, -min_v.z))
        for r in roots:
            r.location = r.location + shift
        bpy.context.view_layer.update()

    # Decimate if polygon count exceeds budget
    has_armature = any(o.type == "ARMATURE" for o in bpy.context.scene.objects)
    if opts.target_tris > 0 and tris_before > opts.target_tris:
        ratio = max(0.03, min(1.0, opts.target_tris / float(tris_before)))
        for obj in meshes:
            mod = obj.modifiers.new(name="OMG_Decimate", type="DECIMATE")
            mod.ratio = ratio
            if not has_armature:
                bpy.context.view_layer.objects.active = obj
                bpy.ops.object.modifier_apply(modifier=mod.name)

    # Downscale oversized textures
    resized_textures = 0
    if opts.max_tex_size > 0:
        for img in bpy.data.images:
            w, h = img.size[0], img.size[1]
            if max(w, h) > opts.max_tex_size:
                scale = opts.max_tex_size / float(max(w, h))
                img.scale(max(1, int(w * scale)), max(1, int(h * scale)))
                resized_textures += 1

    deps = bpy.context.evaluated_depsgraph_get()
    tris_after = count_tris(meshes, deps)
    min_after, max_after = world_bounds(meshes)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".omg-glb-", dir=out_path.parent) as tmpdir:
        tmp_glb = Path(tmpdir) / "clean.glb"
        res = bpy.ops.export_scene.gltf(
            filepath=str(tmp_glb),
            export_format="GLB",
            export_cameras=False,
            export_lights=False,
            export_apply=not has_armature,
        )
        if "FINISHED" not in res or not tmp_glb.is_file():
            raise RuntimeError("GLB export failed")
        os.replace(tmp_glb, out_path)

    print(json.dumps({
        "input": str(in_path),
        "output": str(out_path),
        "tris_before": tris_before,
        "tris_after": tris_after,
        "has_armature": has_armature,
        "resized_textures": resized_textures,
        "bounds_meters": {
            "width": round(max_after.x - min_after.x, 3),
            "depth": round(max_after.y - min_after.y, 3),
            "height": round(max_after.z - min_after.z, 3),
            "min_z": round(min_after.z, 4),
        },
        "bytes_after": out_path.stat().st_size,
    }))


if __name__ == "__main__":
    main()
