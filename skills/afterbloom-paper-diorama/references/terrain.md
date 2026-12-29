# 2D Terrain Atlas

The atlas uses the 2D terrain modules from 25 December 2026 and a new standalone viewer. It includes the 384 × 384 Atlantic map, both revisions of the 96 × 96 continent and 18, 24 and 28 tile valley slabs. Twenty starting views cover alpine ridges, valleys, canyon relief, animated waterfalls, river basins, ordinary slopes, dunes and coasts.

The camera in the original bank study is fixed. The separate terrain viewer supports all four directions. Left and right arrows change sites. Drag with the left mouse button to pan. Right-click to turn 90°, Alt + right-click to turn back, or drag with the middle button. Scroll for 1–4× zoom. Home recentres, L changes the light, W switches winter and Space pauses. Click to inspect a cell or disturb open water.

## Terrain-Data.zip · Terrain-Art.zip

Use Python 3.10+ and Godot 4.8. The first command downloads the data, creates a new directory and opens the atlas. To work offline, put both ZIP files beside the skill folder and run the second command instead. Omit --with-art for play only. Each run requires a new output directory.

```sh
python3 -B scripts/terrain.py --out ../atlas --download --view
python3 -B scripts/terrain.py --out ../atlas-offline --with-art --view
```

- `--data ../Terrain-Data.zip` · Shared terrain data · 6,258
- `--art ../Terrain-Art.zip` · Editable terrain art · 1,226 Aseprite + 183 PNG
- `--godot` / `GODOT` · Godot 4.8
- `--lang en|ja|ko|zh-CN` · `--turn 0|1|2|3`
- `--site iguazu|andes|canyon|fjord|alps|alder|willow|iberia|shield|amazon|mississippi|saltwind|plains|jungle|badlands|delta|continent|valley18|valley24|valley28`

## Source and rebuild notes

Projection, terrain generation, protected basins, picking, weather maps, water simulation, tree wind, graded roads and four authored views are included. The standalone host exposes terrain inspection. It excludes city gameplay, save files and 3D work. The baked surfaces correspond to the supplied seed. If you change a layout, recompose its plates and weather maps. Keep the original placement and mask alignment across all four views.

| | |
| --- | --- |
| Godot | [terrain.gd](../terrain/godot/terrain.gd), [sites.gd](../terrain/godot/sites.gd), [woodland.gd](../terrain/godot/woodland.gd) |
| 384 × 384 | [Atlantic](../terrain/godot/scripts/sim/atlantic_world.gd), [relief](../terrain/godot/scripts/sim/atlantic_wonders.gd) |
| 96 × 96 | [BiomeWorldGen](../terrain/godot/scripts/sim/biome_world_gen.gd), [CityGrid](../terrain/godot/scripts/sim/city_grid.gd) |
| 0° / 90° / 180° / 270° | [IsoChunkRenderer](../terrain/godot/scripts/iso/iso_chunk_renderer.gd), [IsoCameraRotation](../terrain/godot/scripts/iso/iso_camera_rotation.gd) |
| 24 fps | [Iguazú](../terrain/godot/scripts/iso/iso_iguazu.gd), [Fjord](../terrain/godot/scripts/iso/iso_fjord_view.gd), [Andes](../terrain/godot/scripts/iso/iso_andes.gd) |
| Aseprite Lua | [Alps](../terrain/aseprite/scripts_iso/build_alpine.lua), [Valley](../terrain/aseprite/scripts_iso/build_iso_valley_slabs.lua), [Continent](../terrain/aseprite/scripts_iso/build_iso_continent_slabs.lua), [Iguazú](../terrain/aseprite/atlantic/iguazu/basin.lua) |
| Python · Pillow · NumPy | [Atlas](../terrain/tools/check_atlantic_views.py), [Snow / Ice](../terrain/tools/bake_iso_snow_ice.py), [Andes](../terrain/tools/bake_andes.py) |

```sh
cd ../atlas-offline
godot --headless --path godot --import
godot --path godot -- --site=andes --turn=2 --lang=en
python3 -B tools/check_atlantic_views.py
```
