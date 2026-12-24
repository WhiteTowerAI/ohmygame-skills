---
name: model-cleanup-3d
description: "Clean raw AI-generated 3D models (from omg gen 3d, Tripo, Meshy, Hyper3D) into fast Web-ready GLBs using headless Blender scripts/cleanup_glb.py: polygon decimation, bottom-center ground origin snap, meter scale normalization, and texture downsizing."
metadata:
  ohmygame-title: "3D Model Cleanup"
  ohmygame-title-zh-CN: "3D 模型清理优化"
  ohmygame-description: "Clean AI-generated 3D meshes via headless Blender: decimation, bottom-center origin snap, and texture clamping."
  ohmygame-description-zh-CN: "通过无头 Blender 批处理 AI 生成的 3D 模型：减面、脚底居中归零、米制缩放与贴图瘦身。"
---

# 3D AI Model Cleanup & Web GLB Optimization

Raw 3D meshes from `omg gen 3d` (Tripo, Meshy, Hyper3D) often arrive with `100,000–300,000` triangles, arbitrary center-of-belly origins (sinking half-underground in Three.js), unnormalized scale, and bloated 4K uncompressed textures. Run every generated `.glb` through `scripts/cleanup_glb.py` before loading it in a browser game.

## Find Local Blender (or Zero-Blender Fallback)

1. **Blender Installed (Preferred)**: Locate Blender on `PATH`, `/Applications/Blender.app/Contents/MacOS/Blender` (macOS), or `C:\Program Files\Blender Foundation\Blender <VER>\blender.exe` (Windows), and run `scripts/cleanup_glb.py` below.
2. **No-Blender Graceful Fallback (Never Block the User)**: If Blender is not installed locally and the user did not explicitly demand Blender, **do not halt or ask for a Blender path**. Note once that Blender is unavailable and apply this two-step Web-ready fallback instead:
   - **Decimate & downsize textures via zero-install glTF-Transform**:
     ```bash
     npx -y @gltf-transform/cli optimize assets/raw/hero.glb public/models/hero.glb \
       --simplify --simplify-error 0.01 --compress false --texture-compress webp --texture-size 1024
     ```
   - **Normalize meter height & snap bottom-center feet origin (`minY = 0`) on load in Three.js**:
     Wrap loaded meshes in a `THREE.Group` helper that computes `new THREE.Box3().setFromObject(model)`, scales uniformly by `targetHeight / Math.max(size.y, 1e-4)` (`1.8` humanoids, `4.5` vehicles, `1.0` pickups), recomputes bounds, and offsets `model.position.set(-center.x, -box.min.y, -center.z)` so models never spawn oversized or half-underground.

## Run Headless Cleanup (`scripts/cleanup_glb.py`)

```bash
<blender> --background --python-exit-code 1 --python <SKILL_DIR>/scripts/cleanup_glb.py -- \
  --input assets/raw/hero.glb \
  --output public/models/hero.glb \
  --target-tris 5000 \
  --target-height 1.8 \
  --max-tex-size 1024 \
  --ground-origin \
  --overwrite
```

### What the Script Fixes Deterministically
1. **Scale Normalization (`--target-height 1.8`)**: Scales the combined mesh hierarchy uniformly so world height equals exact meters (`1.8` for humanoids, `4.5` for vehicles/mechs, `1.0` for pickups).
2. **Ground-Center Pivot Snap (`--ground-origin`)**: Shifts geometry so `(0, 0, 0)` sits directly under the character's feet (`minY = 0` in glTF Y-up coordinates, centered in X/Z) — eliminating floating or half-buried spawns.
3. **Budget Decimation (`--target-tris 5000`)**: Collapses dense AI triangles cleanly while preserving UV seams and armature weights when present.
4. **Texture Clamping (`--max-tex-size 1024`)**: Resizes oversized embedded 4K textures in-memory so mobile WebGL tabs do not run out of VRAM and stay well inside OhMyGame's 100 MB bundle cap.

## Verify

Check the JSON metrics printed by `cleanup_glb.py` (`tris_before`, `tris_after`, `bounds_meters`, `bytes_after`), then load the cleaned `.glb` in the game and take an `omg play --step shot` screenshot to confirm facing direction (`+Z` or `-Z` per engine convention) and ground contact.
