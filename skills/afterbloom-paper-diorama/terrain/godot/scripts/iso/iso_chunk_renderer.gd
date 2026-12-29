class_name IsoChunkRenderer
extends Node2D

## Modular 16x16-tile chunked isometric continent renderer for Afterbloom.
## Hybrid Ghibli Sloped Terrain architecture (ZERO interior vertical cube walls!):
##   - Continuous vertex corner-height sloped hills & V-shaped ravines (SLOPE_STEP_PX = 8.0,
##     h in 0..8, 15 canonical pixel-locked slope shapes 0..14 from biome_sloped_tiles.png)
##     composited losslessly with biome_ground_tiles.png into a single 480x160 albedo+normal
##     atlas for strict back-to-front painter's order with ZERO pinholes and ZERO cube steps.
##   - Sleek outer-perimeter-only floating-island cutaway skirts (canyon_cliff_walls.png cols 5..7).
##   - Seamless sloped CanvasGroup archival parchment frontier hugging every hill slope.
##   - Depth-sorted 3D sculptural props seated dead-flush on slopes & benches:
##     large 64x64 mountain peaks & cliff buttresses (props_canyon_hills), large irregular
##     64x64 branching fissures (props_canyon_fissures), 32x48 rocky outcrops (props_canyon_geology),
##     and exposed Coal/Rare Crystal outcrops (props_canyon_minerals + _emit.png).

const IsoGridMathRef = preload("res://scripts/iso/iso_grid_math.gd")
const IsoAssetIORef = preload("res://scripts/iso/iso_asset_io.gd")
const Canyon = preload("res://scripts/iso/iso_canyon_surface.gd")
const CityConfigRef = preload("res://scripts/sim/city_config.gd")

var _sector_size: int = 16
const MAX_HEIGHT: int = 8

const TILE_W: float = 32.0
const TILE_H: float = 16.0
const SLOPE_W: float = 32.0
const SLOPE_H: float = 24.0
const SLOPED_ATLAS_Y_OFF: float = 64.0
const COMBINED_ATLAS_W: int = 480
const COMBINED_ATLAS_H: int = 160

const CLIFF_W: float = 32.0
const CLIFF_H: float = 34.0
const PROP_W: float = 32.0
const PROP_H: float = 48.0
const PROP_FOOT_OFFSET := Vector2(16.0, 40.0)
const WALL_MINERAL_SLOPE_OFFSET := Vector2(16.0, 38.0) # Plants Coal/Copper/Crystal dead-flush on sloped escarpment
const FISSURE_W: float = 64.0
const FISSURE_H: float = 64.0
const FISSURE_ANCHOR_OFFSET := Vector2(32.0, 36.0)
const HILL_W: float = 64.0
const HILL_H: float = 64.0
const HILL_FOOT_OFFSET := Vector2(32.0, 52.0)

const PlateBatch = preload("res://scripts/iso/iso_plate_batch.gd")
const SHADER_DIORAMA_GRADE := "res://shaders/iso/iso_diorama_grade.gdshader"
const SHADER_WATER_REFLECTION := "res://shaders/iso/iso_water_reflection.gdshader"

const CONTINENT_CHUNKS_DIR := "res://assets/iso/tiles/continent_chunks"
const CONTINENT_SLAB_MANIFEST := "res://assets/iso/tiles/continent_chunks/continent_slab_manifest.json"
const WEATHER_BAKE_MANIFEST := "res://assets/iso/weather_maps/weather_bake_manifest.json"

const TEX_BIOME_GROUND := "res://assets/iso/tiles/biome_ground_tiles.png"
const TEX_BIOME_GROUND_N := "res://assets/iso/tiles/biome_ground_tiles_n.png"
const TEX_BIOME_SLOPED := "res://assets/iso/tiles/biome_sloped_tiles.png"
const TEX_BIOME_SLOPED_N := "res://assets/iso/tiles/biome_sloped_tiles_n.png"
const TEX_CANYON_CLIFFS := "res://assets/iso/tiles/canyon_cliff_walls.png"
const TEX_CANYON_CLIFFS_N := "res://assets/iso/tiles/canyon_cliff_walls_n.png"
const TEX_CANYON_GEOLOGY := "res://assets/iso/sprites/props_canyon_geology.png"
const TEX_CANYON_GEOLOGY_N := "res://assets/iso/sprites/props_canyon_geology_n.png"
const TEX_CANYON_MINERALS := "res://assets/iso/sprites/props_canyon_minerals.png"
const TEX_CANYON_MINERALS_N := "res://assets/iso/sprites/props_canyon_minerals_n.png"
const TEX_CANYON_MINERALS_EMIT := "res://assets/iso/sprites/props_canyon_minerals_emit.png"
const TEX_CANYON_FISSURES := "res://assets/iso/sprites/props_canyon_fissures.png"
const TEX_CANYON_FISSURES_N := "res://assets/iso/sprites/props_canyon_fissures_n.png"
const TEX_CANYON_HILLS := "res://assets/iso/sprites/props_canyon_hills.png"
const TEX_CANYON_HILLS_N := "res://assets/iso/sprites/props_canyon_hills_n.png"

const TERRAIN_RAVINE_STR := "ravine"

const BIOME_PLAINS: int = 0
const BIOME_JUNGLE: int = 1
const BIOME_CANYON: int = 2
const BIOME_DELTA: int = 3

const UNLOCK_FX_DURATION: float = 1.05

# ============================================================================
# Lightweight Chunk Canvas Sub-Nodes (100% Native Aseprite World Art)
# ============================================================================

## Draws interleaved flat (32x16) and sloped (32x24) tiles from the combined 480x160
## native Aseprite albedo+normal atlas in exact back-to-front painter's order.
class _ChunkTerrainCanvas:
	extends Node2D

	var texture_ref: Texture2D = null
	var dst_positions: PackedVector2Array = PackedVector2Array()
	var src_origins: PackedVector2Array = PackedVector2Array()
	var is_sloped_flags: PackedByteArray = PackedByteArray()
	var tints: PackedColorArray = PackedColorArray()
	var flat_count: int = 0
	var sloped_count: int = 0

	const FLAT_SZ := Vector2(32.0, 16.0)
	const SLOPE_SZ := Vector2(32.0, 24.0)

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func clear_draws() -> void:
		dst_positions.clear()
		src_origins.clear()
		is_sloped_flags.clear()
		tints.clear()
		flat_count = 0
		sloped_count = 0

	func add_flat_tile(top_left: Vector2, col: int, row: int, tint: Color) -> void:
		dst_positions.append(top_left)
		src_origins.append(Vector2(float(col) * 32.0, float(row) * 16.0))
		is_sloped_flags.append(0)
		tints.append(tint)
		flat_count += 1

	func add_sloped_tile(top_left: Vector2, mask: int, biome_row: int, tint: Color) -> void:
		dst_positions.append(top_left)
		src_origins.append(Vector2(float(mask) * 32.0, SLOPED_ATLAS_Y_OFF + float(biome_row) * 24.0))
		is_sloped_flags.append(1)
		tints.append(tint)
		sloped_count += 1

	func has_content() -> bool:
		return not dst_positions.is_empty()

	func _draw() -> void:
		if texture_ref == null or dst_positions.is_empty():
			return
		var count: int = dst_positions.size()
		for i in range(count):
			var sz: Vector2 = SLOPE_SZ if is_sloped_flags[i] != 0 else FLAT_SZ
			draw_texture_rect_region(
				texture_ref,
				Rect2(dst_positions[i], sz),
				Rect2(src_origins[i], sz),
				tints[i]
			)


class _ChunkTileCanvas:
	extends Node2D

	var texture_ref: Texture2D = null
	var cell_size: Vector2 = Vector2(32.0, 34.0)
	var positions: PackedVector2Array = PackedVector2Array()
	var cols: PackedByteArray = PackedByteArray()
	var rows: PackedByteArray = PackedByteArray()
	var tints: PackedColorArray = PackedColorArray()
	var draw_tint: Color = Color.WHITE
	var use_per_sprite_tint: bool = false

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func clear_draws() -> void:
		positions.clear()
		cols.clear()
		rows.clear()
		tints.clear()
		use_per_sprite_tint = false

	func add_sprite(top_left: Vector2, col: int, row: int, per_tint: Color = Color(-1.0, 0.0, 0.0, 0.0)) -> void:
		positions.append(top_left)
		cols.append(col)
		rows.append(row)
		if per_tint.r >= 0.0:
			if not use_per_sprite_tint:
				use_per_sprite_tint = true
				tints.resize(positions.size() - 1)
				tints.fill(draw_tint)
			tints.append(per_tint)
		elif use_per_sprite_tint:
			tints.append(draw_tint)

	func has_content() -> bool:
		return not positions.is_empty()

	func _draw() -> void:
		if texture_ref == null or positions.is_empty():
			return
		var cw: float = cell_size.x
		var ch: float = cell_size.y
		var count: int = positions.size()
		if use_per_sprite_tint and tints.size() == count:
			for i in range(count):
				var src := Rect2(float(cols[i]) * cw, float(rows[i]) * ch, cw, ch)
				draw_texture_rect_region(texture_ref, Rect2(positions[i], cell_size), src, tints[i])
		else:
			for i in range(count):
				var src := Rect2(float(cols[i]) * cw, float(rows[i]) * ch, cw, ch)
				draw_texture_rect_region(texture_ref, Rect2(positions[i], cell_size), src, draw_tint)


class _ChunkShadowCanvas:
	extends Node2D

	var centers: PackedVector2Array = PackedVector2Array()
	var radii_x: PackedFloat32Array = PackedFloat32Array()
	var shadow_color: Color = Color(0.18, 0.11, 0.09, 0.30)

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func clear_draws() -> void:
		centers.clear()
		radii_x.clear()

	func add_shadow(foot_center: Vector2, rx: float) -> void:
		centers.append(foot_center + Vector2(2.0, 1.0))
		radii_x.append(rx)

	func has_content() -> bool:
		return not centers.is_empty()

	func _draw() -> void:
		var count: int = centers.size()
		if count == 0:
			return
		var soft_col := Color(shadow_color.r, shadow_color.g, shadow_color.b, shadow_color.a * 0.55)
		for i in range(count):
			var c: Vector2 = centers[i]
			var rx: float = radii_x[i]
			var ry: float = rx * 0.5
			var outer := PackedVector2Array([
				c + Vector2(0.0, -ry * 1.15),
				c + Vector2(rx * 0.78, -ry * 0.78),
				c + Vector2(rx * 1.15, 0.0),
				c + Vector2(rx * 0.78, ry * 0.78),
				c + Vector2(0.0, ry * 1.15),
				c + Vector2(-rx * 0.78, ry * 0.78),
				c + Vector2(-rx * 1.15, 0.0),
				c + Vector2(-rx * 0.78, -ry * 0.78),
			])
			var core := PackedVector2Array([
				c + Vector2(0.0, -ry * 0.75),
				c + Vector2(rx * 0.75, 0.0),
				c + Vector2(0.0, ry * 0.75),
				c + Vector2(-rx * 0.75, 0.0),
			])
			draw_colored_polygon(outer, soft_col)
			draw_colored_polygon(core, shadow_color)


class _ChunkPropContainer:
	extends Node2D

	var shadow_canvas: _ChunkShadowCanvas = null
	var sprites_root: Node2D = null
	var pending_items: Array[Dictionary] = []
	var rock_count: int = 0
	var surface_mineral_count: int = 0
	var wall_mineral_count: int = 0
	var wall_coal_count: int = 0
	var wall_copper_count: int = 0
	var wall_crystal_count: int = 0
	var hill_count: int = 0

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		shadow_canvas = _ChunkShadowCanvas.new()
		shadow_canvas.name = "Shadows"
		add_child(shadow_canvas)
		sprites_root = Node2D.new()
		sprites_root.name = "Sprites"
		sprites_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(sprites_root)

	func clear_props() -> void:
		shadow_canvas.clear_draws()
		pending_items.clear()
		for ch in sprites_root.get_children():
			sprites_root.remove_child(ch)
			ch.free()
		rock_count = 0
		surface_mineral_count = 0
		wall_mineral_count = 0
		wall_coal_count = 0
		wall_copper_count = 0
		wall_crystal_count = 0
		hill_count = 0

	func queue_prop_sprite(sort_key: int, tie_x: float, tex: Texture2D, mat: Material, top_left: Vector2, src_rect: Rect2, tint: Color) -> void:
		if tex == null:
			return
		pending_items.append({
			"sort_key": sort_key,
			"tie_x": tie_x,
			"tex": tex,
			"mat": mat,
			"pos": top_left,
			"src": src_rect,
			"tint": tint,
		})

	func commit_sorted_sprites() -> void:
		if pending_items.is_empty():
			return
		pending_items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var sa: int = int(a["sort_key"])
			var sb: int = int(b["sort_key"])
			if sa != sb:
				return sa < sb
			return float(a["tie_x"]) < float(b["tie_x"])
		)
		for item in pending_items:
			var sp := Sprite2D.new()
			sp.texture = item["tex"] as Texture2D
			sp.material = item["mat"] as Material
			sp.region_enabled = true
			sp.region_rect = item["src"] as Rect2
			sp.centered = false
			sp.position = item["pos"] as Vector2
			sp.modulate = item["tint"] as Color
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sprites_root.add_child(sp)
		pending_items.clear()

	func has_content() -> bool:
		return sprites_root.get_child_count() > 0


## Draws exact-shape opaque sloped archival parchment silhouettes (masks 0..14, 32x24)
## inside a parent CanvasGroup so overlapping edges flatten cleanly with ZERO wireframe grid.
class _ChunkSlopedParchmentCanvas:
	extends Node2D

	var parchment_sloped_tex: Texture2D = null
	var fallback_ground_tex: Texture2D = null
	var positions: PackedVector2Array = PackedVector2Array()
	var masks: PackedByteArray = PackedByteArray()

	const SLOPE_SZ := Vector2(32.0, 24.0)
	const FLAT_SZ := Vector2(32.0, 16.0)
	const PARCHMENT_FLAT_SRC := Rect2(6.0 * 32.0, 3.0 * 16.0, 32.0, 16.0)

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func clear_draws() -> void:
		positions.clear()
		masks.clear()

	func add_tile(base_center: Vector2, mask: int) -> void:
		positions.append(base_center)
		masks.append(clampi(mask, 0, 14))

	func has_content() -> bool:
		return not positions.is_empty()

	func _draw() -> void:
		var count: int = positions.size()
		if count == 0:
			return
		if parchment_sloped_tex != null:
			for i in range(count):
				var tl: Vector2 = positions[i] - Vector2(16.0, 16.0)
				var src := Rect2(float(masks[i]) * 32.0, 0.0, 32.0, 24.0)
				draw_texture_rect_region(parchment_sloped_tex, Rect2(tl, SLOPE_SZ), src, Color.WHITE)
		elif fallback_ground_tex != null:
			for i in range(count):
				var tl: Vector2 = positions[i] - Vector2(16.0, 8.0)
				draw_texture_rect_region(fallback_ground_tex, Rect2(tl, FLAT_SZ), PARCHMENT_FLAT_SRC, Color.WHITE)


class _ChunkBorderCanvas:
	extends Node2D

	var border_starts: PackedVector2Array = PackedVector2Array()
	var border_ends: PackedVector2Array = PackedVector2Array()
	var unlock_ring_pts: PackedVector2Array = PackedVector2Array()
	var unlock_center: Vector2 = Vector2.ZERO
	var border_color: Color = Color(0.36, 0.25, 0.17, 0.88)
	var border_shadow: Color = Color(0.14, 0.10, 0.08, 0.44)
	var unlock_alpha: float = 1.0
	var unlock_glow: float = 0.0
	var unlock_progress: float = 0.0

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func clear_draws() -> void:
		border_starts.clear()
		border_ends.clear()
		unlock_ring_pts.clear()
		unlock_center = Vector2.ZERO
		unlock_progress = 0.0

	func has_content() -> bool:
		return (not border_starts.is_empty() and unlock_alpha > 0.005) \
			or (unlock_glow > 0.005 and unlock_ring_pts.size() >= 4)

	func _draw() -> void:
		var seg_count: int = border_starts.size()
		if seg_count > 0 and unlock_alpha > 0.005:
			var sa: float = clampf(unlock_alpha, 0.0, 1.0)
			var col_main := Color(border_color.r, border_color.g, border_color.b, border_color.a * sa)
			var col_sh := Color(border_shadow.r, border_shadow.g, border_shadow.b, border_shadow.a * sa)
			for i in range(seg_count):
				var a: Vector2 = border_starts[i]
				var b: Vector2 = border_ends[i]
				_draw_dashed_segment(a + Vector2(0.0, 0.8), b + Vector2(0.0, 0.8), col_sh, 3.6, 2.8, 1.6)
				_draw_dashed_segment(a, b, col_main, 3.6, 2.8, 1.15)

		if unlock_glow > 0.005 and unlock_ring_pts.size() >= 4:
			var p_t: float = clampf(unlock_progress, 0.0, 1.0)
			var inv_t: float = 1.0 - p_t
			var ease_out: float = 1.0 - inv_t * inv_t * inv_t

			# 1. Warm golden archival sector perimeter glow
			var g_col := Color(0.95, 0.78, 0.34, 0.84 * unlock_glow)
			var g_halo := Color(0.99, 0.91, 0.62, 0.36 * unlock_glow)
			var g_ink := Color(0.24, 0.16, 0.11, 0.56 * unlock_glow)
			for i in range(4):
				var pa: Vector2 = unlock_ring_pts[i]
				var pb: Vector2 = unlock_ring_pts[(i + 1) % 4]
				draw_line(pa, pb, g_halo, 4.0, false)
				draw_line(pa, pb, g_col, 1.6, false)

			# 2. Primary expanding golden archival-ink diamond contour ripple (0.24 -> 1.04)
			var s1: float = lerpf(0.24, 1.04, ease_out)
			var a1: float = clampf((1.0 - smoothstep(0.55, 1.0, p_t)) * smoothstep(0.0, 0.10, p_t), 0.0, 1.0)
			if a1 > 0.01:
				var ring1 := PackedVector2Array()
				ring1.resize(4)
				for i in range(4):
					ring1[i] = unlock_center.lerp(unlock_ring_pts[i], s1)
				var c1_ink := Color(g_ink.r, g_ink.g, g_ink.b, 0.66 * a1)
				var c1_gold := Color(0.98, 0.84, 0.42, 0.96 * a1)
				var c1_halo := Color(0.99, 0.93, 0.68, 0.40 * a1)
				for i in range(4):
					var ra: Vector2 = ring1[i]
					var rb: Vector2 = ring1[(i + 1) % 4]
					_draw_dashed_segment(ra + Vector2(0.0, 1.0), rb + Vector2(0.0, 1.0), c1_ink, 5.2, 3.0, 2.4)
					_draw_dashed_segment(ra, rb, c1_halo, 5.2, 3.0, 3.6)
					_draw_dashed_segment(ra, rb, c1_gold, 5.2, 3.0, 1.5)
				for i in range(4):
					var pt: Vector2 = ring1[i]
					var px: float = roundf(pt.x)
					var py: float = roundf(pt.y)
					var pip_sh := PackedVector2Array([
						Vector2(px, py - 3.2), Vector2(px + 3.6, py + 0.5),
						Vector2(px, py + 4.2), Vector2(px - 3.6, py + 0.5),
					])
					var pip := PackedVector2Array([
						Vector2(px, py - 2.4), Vector2(px + 2.4, py),
						Vector2(px, py + 2.4), Vector2(px - 2.4, py),
					])
					draw_colored_polygon(pip_sh, c1_ink)
					draw_colored_polygon(pip, c1_gold)

			# 3. Secondary delayed archival-ink echo ripple (0.12 -> 0.92)
			var p2: float = clampf((p_t - 0.14) / 0.86, 0.0, 1.0)
			if p2 > 0.01:
				var inv2: float = 1.0 - p2
				var ease2: float = 1.0 - inv2 * inv2
				var s2: float = lerpf(0.12, 0.92, ease2)
				var a2: float = clampf(sin(p2 * PI) * 0.78, 0.0, 0.80)
				if a2 > 0.01:
					var ring2 := PackedVector2Array()
					ring2.resize(4)
					for i in range(4):
						ring2[i] = unlock_center.lerp(unlock_ring_pts[i], s2)
					var c2_col := Color(0.99, 0.92, 0.66, a2)
					for i in range(4):
						_draw_dashed_segment(ring2[i], ring2[(i + 1) % 4], c2_col, 4.0, 4.0, 1.2)

	func _draw_dashed_segment(a: Vector2, b: Vector2, col: Color, dash_len: float, gap_len: float, width: float) -> void:
		var total: float = a.distance_to(b)
		if total < 0.5:
			return
		var dir: Vector2 = (b - a) / total
		var d: float = 0.0
		var step: float = dash_len + gap_len
		while d < total:
			var end_d: float = minf(d + dash_len, total)
			draw_line(a + dir * d, a + dir * end_d, col, width, false)
			d += step


class _SlabPlateNode:
	extends Node2D

	var plate_id: String = ""
	var rot_index: int = 0
	var tx: int = 0
	var ty: int = 0
	var world_bounds: Rect2 = Rect2()
	var has_water: bool = false
	var river_bed_sprite: Sprite2D = null
	var water_sprite: Sprite2D = null
	var ground_sprite: Sprite2D = null
	var ground_mat: ShaderMaterial = null
	var water_mat: ShaderMaterial = null
	var river_mask_tex: Texture2D = null
	var snow_map_tex: Texture2D = null
	var ice_map_tex: Texture2D = null
	var ground_path: String = ""
	var ground_n_path: String = ""
	var river_mask_path: String = ""
	var snow_map_path: String = ""
	var ice_map_path: String = ""
	var ice_max_dist: float = 52.0
	var ice_dist_scale: float = 4.0
	var atmo_gen: int = -1
	var lights_gen: int = -1
	var winter_gen: int = -1
	var wind_gen: int = -1
	var trail_gen: int = -1
	var wave_gen: int = -1

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func detach_resources() -> void:
		if water_mat != null:
			water_mat.set_shader_parameter("river_mask", null)
			water_mat.set_shader_parameter("reflection_tex", null)
			water_mat.set_shader_parameter("ice_map", null)
			water_mat.set_shader_parameter("wave_tex", null)
			water_mat.set_shader_parameter("has_ice_map", 0.0)
			water_mat.set_shader_parameter("has_wave", 0.0)
		if ground_mat != null:
			ground_mat.set_shader_parameter("normal_tex", null)
			ground_mat.set_shader_parameter("emit_tex", null)
			ground_mat.set_shader_parameter("snow_map", null)
			ground_mat.set_shader_parameter("trail_tex", null)
			ground_mat.set_shader_parameter("has_snow_map", 0.0)
			ground_mat.set_shader_parameter("has_trail", 0.0)
		for sp in [river_bed_sprite, water_sprite, ground_sprite]:
			if sp != null and is_instance_valid(sp):
				sp.texture = null
				sp.material = null
		ground_mat = null
		water_mat = null
		river_mask_tex = null
		snow_map_tex = null
		ice_map_tex = null
		ground_path = ""
		ground_n_path = ""
		river_mask_path = ""
		snow_map_path = ""
		ice_map_path = ""


class _ChunkRecord:
	extends RefCounted

	var sx: int = 0
	var sy: int = 0
	var index: int = 0
	var world_bounds: Rect2 = Rect2()
	var visible: bool = true
	var dirty: bool = true
	var was_unlocked: bool = true
	var unlock_fx_t: float = 0.0

	var terrain: _ChunkTerrainCanvas = null
	var rot_water: _ChunkTerrainCanvas = null
	var fissures: _ChunkTileCanvas = null
	var skirt: _ChunkTileCanvas = null
	var parchment: _ChunkSlopedParchmentCanvas = null
	var props: _ChunkPropContainer = null
	var emit_props: _ChunkTileCanvas = null
	var unlock_group: CanvasGroup = null
	var unlock_parchment: _ChunkSlopedParchmentCanvas = null
	var border: _ChunkBorderCanvas = null


# ============================================================================
# Renderer State
# ============================================================================

var _grid: CityGrid = null
var _grid_w: int = 0
var _grid_h: int = 0
var _rot_index: int = 0
var _rot_w: int = 0
var _rot_h: int = 0
var _sector_cols: int = 0
var _sector_rows: int = 0

var _chunks: Array[_ChunkRecord] = []
var _visible_chunk_count: int = 0
var _continent_bounds: Rect2 = Rect2()

# Museum-grade continuous painterly 4x3 continent plates across all 4 rotations (rot 0..3)
var _slab_plates: Array[_SlabPlateNode] = []
var _water_slab_plates: Array[_SlabPlateNode] = []
var _slab_manifest: Dictionary = {}
var _loaded_slab_rot: int = -1
var _static_grade_mats: Array[ShaderMaterial] = []
var _slab_surface_heights: PackedByteArray = PackedByteArray()
var _visible_slab_plate_count: int = 0
var _water_time_sec: float = 0.0
var _external_water_time_driven: bool = false
var _water_paused: bool = false
var _water_wind_strength: float = 0.0
var _water_wind_dir: Vector2 = Vector2(0.92, 0.39)
var _water_wind_wave_phase: float = 0.0
var _atmo_gen: int = 0
var _lights_gen: int = 0
var _winter_gen: int = 0
var _wind_gen: int = 0
var _trail_gen: int = 0
var _wave_gen: int = 0
var _last_sun_dir: Vector3 = Vector3(-0.60, 0.72, 0.35)
var _last_point_lights: PackedVector4Array = PackedVector4Array()
var _last_light_count: int = 0
var _last_water_shimmer: PackedVector4Array = PackedVector4Array()
var _last_shimmer_count: int = 0
var _has_synced_lights: bool = false
var _has_synced_atmo: bool = false
var _has_synced_winter: bool = false
var _has_synced_wind: bool = false
var _out_of_band_poll_accum: float = 0.0
var _active_unlock_fx_count: int = 0

# Step 14C Baked Weather Maps (snow/ice), trail snow dents & GPU 2:1 water wave textures
var _weather_manifest: Dictionary = {}
var _continent_global_max_dist: float = 52.0
var _continent_dist_scale: float = 4.0
var _snow_stage_ground: int = 0
var _snow_stage_foliage: int = 0
var _ice_freeze: float = 0.0
var _ice_snow_stage: int = 0
var _winter_cool: float = 0.0
var _trail_tex: Texture2D = null
var _trail_origin: Vector2 = Vector2.ZERO
var _trail_size: Vector2 = Vector2(512.0, 288.0)
var _wave_tex: Texture2D = null
var _wave_origin: Vector2 = Vector2.ZERO
var _wave_size: Vector2 = Vector2(512.0, 288.0)

# Clean layered architecture (ZERO interior vertical cube cliffs!)
var _layers_ready: bool = false
var _layer_slab_plates: Node2D = null
var _layer_terrain: Node2D = null
var _layer_rot_water: Node2D = null
var _layer_fissures: Node2D = null
var _layer_skirt: Node2D = null
var _layer_parchment: CanvasGroup = null
var canyon: Canyon
var amazon := preload("res://scripts/iso/iso_amazon.gd").new()
var andes := preload("res://scripts/iso/iso_andes.gd").new()
var floodplain := preload("res://scripts/iso/iso_mississippi.gd").new()
var shield := preload("res://scripts/iso/iso_canadian_shield.gd").new()
var falls := preload("res://scripts/iso/iso_iguazu.gd").new()
var gorge := preload("res://scripts/iso/iso_grand_canyon.gd").new()
var _layer_props: Node2D = null
var _layer_emit_props: Node2D = null
var _layer_unlock_fx: Node2D = null
var _layer_border: Node2D = null

# Textures & Shaders
var _img_ground_albedo: Image = null
var _img_ground_normal: Image = null
var _img_sloped_albedo: Image = null
var _img_sloped_normal: Image = null

var _tex_ground_albedo: Texture2D = null
var _tex_combined_terrain_albedo: Texture2D = null
var _tex_combined_terrain_normal: Texture2D = null
var _tex_combined_terrain_snow_map: Texture2D = null
var _tex_combined_terrain_canvas: CanvasTexture = null
var _tex_parchment_sloped: Texture2D = null
var _tex_rot_ice_map: Texture2D = null
var _rot_ice_max_dist: float = 48.0
var _rot_ice_dist_scale: float = 4.0

var _tex_cliff_albedo: Texture2D = null
var _tex_cliff_normal: Texture2D = null
var _tex_cliff_canvas: CanvasTexture = null
var _tex_geology_albedo: Texture2D = null
var _tex_geology_normal: Texture2D = null
var _tex_geology_canvas: CanvasTexture = null
var _tex_minerals_albedo: Texture2D = null
var _tex_minerals_normal: Texture2D = null
var _tex_minerals_emit: Texture2D = null
var _tex_minerals_canvas: CanvasTexture = null
var _tex_fissures_albedo: Texture2D = null
var _tex_fissures_normal: Texture2D = null
var _tex_fissures_canvas: CanvasTexture = null
var _tex_hills_albedo: Texture2D = null
var _tex_hills_normal: Texture2D = null
var _tex_hills_canvas: CanvasTexture = null

var _shader_grade: Shader = null
var _shader_water_refl: Shader = null
var _external_grade_mat: ShaderMaterial = null
var _mat_slab_river_bed: ShaderMaterial = null
var _mat_terrain: ShaderMaterial = null
var _mat_rot_water: ShaderMaterial = null
var _mat_skirt: ShaderMaterial = null
var _mat_geology: ShaderMaterial = null
var _mat_minerals: ShaderMaterial = null
var _mat_fissures: ShaderMaterial = null
var _mat_hills: ShaderMaterial = null
var _mat_emit_add: CanvasItemMaterial = null

var _fissure_anchor_lookup: Dictionary = {}
var _hill_anchor_lookup: Dictionary = {}
var _used_slope_masks: Dictionary = {}
var _max_height_seen: int = 1
var _has_sloped_zero_tiles: bool = false

# Atmosphere state
var _day_phase: float = 0.25
var _season_name: String = "spring"
var _dusk_amount: float = 0.0
var _night_amount: float = 0.0
var _rain_amount: float = 0.0
var _season_summer: float = 0.0
var _season_autumn: float = 0.0
var _season_winter: float = 0.0

var _last_ext_dusk: float = 0.0
var _last_ext_night: float = 0.0
var _last_ext_rain: float = 0.0
var _last_ext_summer: float = 0.0
var _last_ext_autumn: float = 0.0
var _last_ext_winter: float = 0.0

var _has_grid_continent_api: bool = false
var _has_grid_corner_api: bool = false
var _has_grid_sector_unlock_api: bool = false
var _has_grid_cell_unlock_api: bool = false
var _last_cull_rect: Rect2 = Rect2()
var _has_cull_rect: bool = false


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_layers()


func _exit_tree() -> void:
	_disconnect_grid_signals()
	for plate in _slab_plates:
		if plate != null and is_instance_valid(plate):
			plate.detach_resources()
	_slab_plates.clear()
	_water_slab_plates.clear()
	_slab_manifest.clear()
	_loaded_slab_rot = -1
	_static_grade_mats.clear()
	_slab_surface_heights.clear()
	_last_point_lights.clear()
	_last_water_shimmer.clear()
	_visible_slab_plate_count = 0
	_active_unlock_fx_count = 0
	_has_synced_lights = false
	_has_synced_atmo = false
	_has_synced_winter = false
	_has_synced_wind = false
	_weather_manifest.clear()
	_trail_tex = null
	_wave_tex = null
	for rec in _chunks:
		if rec != null:
			rec.unlock_fx_t = 0.0
			if rec.unlock_parchment != null and is_instance_valid(rec.unlock_parchment):
				rec.unlock_parchment.clear_draws()
			if rec.border != null and is_instance_valid(rec.border):
				rec.border.clear_draws()
			rec.terrain = null
			rec.rot_water = null
			rec.fissures = null
			rec.skirt = null
			rec.parchment = null
			rec.props = null
			rec.emit_props = null
			rec.unlock_group = null
			rec.unlock_parchment = null
			rec.border = null
	_chunks.clear()
	_fissure_anchor_lookup.clear()
	_hill_anchor_lookup.clear()
	_used_slope_masks.clear()
	if _mat_terrain != null:
		_mat_terrain.set_shader_parameter("snow_map", null)
		_mat_terrain.set_shader_parameter("trail_tex", null)
		_mat_terrain.set_shader_parameter("normal_tex", null)
		_mat_terrain.set_shader_parameter("has_snow_map", 0.0)
		_mat_terrain.set_shader_parameter("has_trail", 0.0)
	if _mat_rot_water != null:
		_mat_rot_water.set_shader_parameter("river_mask", null)
		_mat_rot_water.set_shader_parameter("reflection_tex", null)
		_mat_rot_water.set_shader_parameter("ice_map", null)
		_mat_rot_water.set_shader_parameter("wave_tex", null)
		_mat_rot_water.set_shader_parameter("has_ice_map", 0.0)
		_mat_rot_water.set_shader_parameter("has_wave", 0.0)
	_external_grade_mat = null
	_mat_slab_river_bed = null
	_mat_terrain = null
	_mat_rot_water = null
	_mat_skirt = null
	_mat_geology = null
	_mat_minerals = null
	_mat_fissures = null
	_mat_hills = null
	_mat_emit_add = null
	_tex_combined_terrain_snow_map = null
	_tex_rot_ice_map = null
	_grid = null


func _disconnect_grid_signals() -> void:
	if _grid != null and _grid.has_signal("sector_unlocked"):
		if _grid.is_connected("sector_unlocked", _on_grid_sector_unlocked):
			_grid.disconnect("sector_unlocked", _on_grid_sector_unlocked)


func _on_grid_sector_unlocked(sx: int, sy: int) -> void:
	mark_sector_dirty(sx, sy)


func _process(delta: float) -> void:
	if _grid == null:
		return
	canyon.refresh()

	if not _external_water_time_driven and not _water_paused and _ice_freeze < 0.99:
		_water_time_sec += delta
		_push_water_time_to_active_materials()

	# Out-of-band external-material & sector-unlock safety poll throttled to 4 Hz
	# (live changes arrive immediately via set_atmosphere_weights() and sector_unlocked signal).
	_out_of_band_poll_accum += delta
	if _out_of_band_poll_accum >= 0.25:
		_out_of_band_poll_accum = 0.0
		if _external_grade_mat != null and not _has_synced_atmo:
			_sync_from_external_grade_mat()

		if _has_grid_sector_unlock_api and not _chunks.is_empty():
			var any_unlock_changed: bool = false
			for rec in _chunks:
				if bool(_grid.call("is_sector_unlocked", rec.sx, rec.sy)) != rec.was_unlocked:
					any_unlock_changed = true
					break
			if any_unlock_changed:
				var unlocked_changed: Array[Vector2i] = []
				for rec in _chunks:
					var cur_u: bool = bool(_grid.call("is_sector_unlocked", rec.sx, rec.sy))
					if cur_u != rec.was_unlocked:
						unlocked_changed.append(Vector2i(rec.sx, rec.sy))
				for sc in unlocked_changed:
					mark_sector_dirty(sc.x, sc.y)

	# Advance golden-ink expanding contour/ripple reveal & parchment fade ONLY when active.
	if _active_unlock_fx_count > 0:
		var parch_base: Color = _get_archival_parchment_tint()
		var remaining_fx: int = 0
		for rec in _chunks:
			if rec.unlock_fx_t > 0.0:
				rec.unlock_fx_t = maxf(0.0, rec.unlock_fx_t - delta)
				var norm_t: float = rec.unlock_fx_t / UNLOCK_FX_DURATION
				var progress: float = clampf(1.0 - norm_t, 0.0, 1.0)
				var fade_a: float = norm_t * norm_t
				var glow_a: float = sin(progress * PI)
				if rec.unlock_group != null:
					rec.unlock_group.self_modulate = Color(parch_base.r, parch_base.g, parch_base.b, parch_base.a * fade_a)
					rec.unlock_group.visible = rec.visible and fade_a > 0.005 and rec.unlock_parchment != null and rec.unlock_parchment.has_content()
				if rec.border != null:
					rec.border.unlock_alpha = fade_a
					rec.border.unlock_glow = glow_a
					rec.border.unlock_progress = progress
					rec.border.visible = rec.visible and rec.border.has_content()
					rec.border.queue_redraw()
				if rec.unlock_fx_t <= 0.0:
					if rec.unlock_parchment != null:
						rec.unlock_parchment.clear_draws()
					if rec.unlock_group != null:
						rec.unlock_group.visible = false
					if rec.border != null:
						rec.border.unlock_glow = 0.0
						rec.border.unlock_progress = 0.0
					rec.dirty = true
					_rebuild_chunk(rec)
				else:
					remaining_fx += 1
		_active_unlock_fx_count = remaining_fx


# ============================================================================
# Public API
# ============================================================================

func setup(grid: CityGrid, rot_index: int = 0, grade_mat: ShaderMaterial = null) -> void:
	_disconnect_grid_signals()
	_grid = grid
	_rot_index = IsoGridMathRef.normalize_rot(rot_index)
	_external_grade_mat = grade_mat
	_has_cull_rect = false
	_last_cull_rect = Rect2()

	_ensure_layers()
	_load_assets()
	_setup_materials(grade_mat)
	canyon.setup(_grid, _rot_index, _mat_hills, _static_grade_mats)
	_clear_chunks()
	_clear_slab_plates()

	if _grid == null:
		_grid_w = 0
		_grid_h = 0
		_rot_w = 0
		_rot_h = 0
		_sector_cols = 0
		_sector_rows = 0
		_visible_chunk_count = 0
		_continent_bounds = Rect2()
		return

	if _grid.has_signal("sector_unlocked") and not _grid.is_connected("sector_unlocked", _on_grid_sector_unlocked):
		_grid.connect("sector_unlocked", _on_grid_sector_unlocked)

	_sector_size = _grid.sector_size
	_grid_w = maxi(1, _grid.grid_w)
	_grid_h = maxi(1, _grid.grid_h)
	var rsize: Vector2i = IsoGridMathRef.rotated_grid_size(_grid_w, _grid_h, _rot_index)
	_rot_w = rsize.x
	_rot_h = rsize.y
	_sector_cols = ceili(float(_grid_w) / float(_sector_size))
	_sector_rows = ceili(float(_grid_h) / float(_sector_size))
	_has_grid_continent_api = _grid.has_method("get_cell_biome") and _grid.has_method("get_cell_elevation")
	_has_grid_corner_api = _grid.has_method("get_cell_corner_heights") and _grid.has_method("get_cell_slope_mask")
	_has_grid_sector_unlock_api = _grid.has_method("is_sector_unlocked")
	_has_grid_cell_unlock_api = _grid.has_method("is_cell_unlocked")
	_active_unlock_fx_count = 0
	_out_of_band_poll_accum = 0.0
	_has_synced_lights = false
	_has_synced_atmo = false
	_has_synced_winter = false
	_has_synced_wind = false
	_detect_sloped_zero_tiles()

	_load_slab_manifests()
	_load_slab_plates_for_rotation(_rot_index)
	_build_slab_surface_heights()
	_build_rot_water_ice_map()
	_sync_rotated_water_material_all()

	_chunks.clear()
	var idx: int = 0
	for sy in range(_sector_rows):
		for sx in range(_sector_cols):
			var rec := _ChunkRecord.new()
			rec.sx = sx
			rec.sy = sy
			rec.index = idx
			rec.visible = true
			rec.dirty = true
			rec.was_unlocked = _is_sector_unlocked_safe(sx, sy)
			_chunks.append(rec)
			idx += 1

	_update_terrain_mode_visibility()
	_apply_winter_weather_to_materials()
	_rebuild_all_chunks()
	_apply_atmosphere_to_materials_and_frontiers()


func set_diorama_rotation(rot_index: int) -> void:
	var norm_rot: int = IsoGridMathRef.normalize_rot(rot_index)
	if norm_rot == _rot_index and not _chunks.is_empty():
		return
	_rot_index = norm_rot
	if _grid == null:
		return
	var rsize: Vector2i = IsoGridMathRef.rotated_grid_size(_grid_w, _grid_h, _rot_index)
	_rot_w = rsize.x
	_rot_h = rsize.y
	_load_slab_plates_for_rotation(_rot_index)
	canyon.set_turn(_rot_index)
	_update_terrain_mode_visibility()
	_sync_rotated_water_material_all()
	_apply_winter_weather_to_materials()
	_apply_atmosphere_to_materials_and_frontiers()
	_rebuild_all_chunks()
	for rec in _chunks:
		if rec.unlock_fx_t > 0.0:
			_populate_unlock_fx_geometry(rec)
			if rec.unlock_parchment != null:
				rec.unlock_parchment.queue_redraw()
			if rec.border != null:
				rec.border.queue_redraw()
	if _has_cull_rect:
		update_frustum_culling(_last_cull_rect)


func set_iso_rotation(rot_index: int) -> void:
	set_diorama_rotation(rot_index)


func get_diorama_rotation() -> int:
	return _rot_index


func get_iso_rotation() -> int:
	return _rot_index


func set_atmosphere(day_phase: float, season_name: String = "spring") -> void:
	_day_phase = fposmod(day_phase, 1.0)
	_season_name = season_name.strip_edges().to_lower()
	_compute_lighting_from_day_phase(_day_phase)
	_compute_season_weights(_season_name)

	if _external_grade_mat != null:
		_external_grade_mat.set_shader_parameter("dusk_amount", _dusk_amount)
		_external_grade_mat.set_shader_parameter("night_amount", _night_amount)
		_external_grade_mat.set_shader_parameter("season_summer", _season_summer)
		_external_grade_mat.set_shader_parameter("season_autumn", _season_autumn)
		_external_grade_mat.set_shader_parameter("season_winter", _season_winter)
		_snapshot_external_grade_mat()

	_apply_atmosphere_to_materials_and_frontiers()


func mark_sector_dirty(sx: int, sy: int) -> void:
	if _grid == null or _chunks.is_empty():
		return
	var coords: Array[Vector2i] = [
		Vector2i(sx, sy),
		Vector2i(sx - 1, sy),
		Vector2i(sx + 1, sy),
		Vector2i(sx, sy - 1),
		Vector2i(sx, sy + 1),
	]
	for c in coords:
		if c.x >= 0 and c.x < _sector_cols and c.y >= 0 and c.y < _sector_rows:
			var rec: _ChunkRecord = _chunks[c.y * _sector_cols + c.x]
			rec.dirty = true
			_rebuild_chunk(rec)
	_reorder_layer_children_for_rotation()
	_recompute_continent_bounds()


func mark_all_dirty() -> void:
	if _grid == null or _chunks.is_empty():
		return
	_rebuild_all_chunks()


func update_frustum_culling(cam_view_rect: Rect2) -> int:
	_last_cull_rect = cam_view_rect
	_has_cull_rect = true
	var vis_count: int = 0
	var emit_on: bool = _get_crystal_emit_strength() > 0.02
	for rec in _chunks:
		var is_vis: bool = rec.world_bounds.intersects(cam_view_rect)
		rec.visible = is_vis
		_apply_chunk_visibility(rec, is_vis, emit_on)
		if is_vis:
			vis_count += 1
	_visible_chunk_count = vis_count

	var plate_vis: int = 0
	var use_slabs: bool = _is_continuous_slab_active()
	for plate in _slab_plates:
		var p_vis: bool = use_slabs and plate.world_bounds.intersects(cam_view_rect)
		if plate.visible != p_vis:
			plate.visible = p_vis
		if p_vis:
			_sync_plate_uniforms_if_stale(plate)
			plate_vis += 1
	_visible_slab_plate_count = plate_vis
	return vis_count


func play_sector_unlock_reveal(sx: int, sy: int) -> bool:
	if _grid == null or _chunks.is_empty():
		return false
	if sx < 0 or sx >= _sector_cols or sy < 0 or sy >= _sector_rows:
		return false
	var rec: _ChunkRecord = _chunks[sy * _sector_cols + sx]
	if rec.unlock_fx_t <= 0.0:
		_active_unlock_fx_count += 1
	rec.unlock_fx_t = UNLOCK_FX_DURATION
	_populate_unlock_fx_geometry(rec)
	if rec.unlock_group != null:
		rec.unlock_group.self_modulate = _get_archival_parchment_tint()
		rec.unlock_group.visible = rec.visible and rec.unlock_parchment != null and rec.unlock_parchment.has_content()
	if rec.unlock_parchment != null:
		rec.unlock_parchment.queue_redraw()
	if rec.border != null:
		rec.border.unlock_alpha = 1.0
		rec.border.unlock_glow = 0.08
		rec.border.unlock_progress = 0.02
		rec.border.visible = rec.visible and rec.border.has_content()
		rec.border.queue_redraw()
	var neighbors: Array[Vector2i] = [
		Vector2i(sx - 1, sy),
		Vector2i(sx + 1, sy),
		Vector2i(sx, sy - 1),
		Vector2i(sx, sy + 1),
	]
	for n in neighbors:
		if n.x >= 0 and n.x < _sector_cols and n.y >= 0 and n.y < _sector_rows:
			var nrec: _ChunkRecord = _chunks[n.y * _sector_cols + n.x]
			nrec.dirty = true
			_rebuild_chunk(nrec)
	return true


func trigger_sector_unlock_fx(sx: int, sy: int) -> void:
	play_sector_unlock_reveal(sx, sy)


func is_sector_reveal_active(sx: int = -1, sy: int = -1) -> bool:
	if _chunks.is_empty():
		return false
	if sx >= 0 and sy >= 0:
		if sx >= _sector_cols or sy >= _sector_rows:
			return false
		return _chunks[sy * _sector_cols + sx].unlock_fx_t > 0.0
	for rec in _chunks:
		if rec.unlock_fx_t > 0.0:
			return true
	return false


func finish_sector_unlock_reveals() -> void:
	if _chunks.is_empty():
		return
	var settled_any: bool = false
	for rec in _chunks:
		if rec.unlock_fx_t <= 0.0:
			continue
		rec.unlock_fx_t = 0.0
		settled_any = true
		if rec.unlock_parchment != null and is_instance_valid(rec.unlock_parchment):
			rec.unlock_parchment.clear_draws()
		if rec.unlock_group != null and is_instance_valid(rec.unlock_group):
			rec.unlock_group.visible = false
		if rec.border != null and is_instance_valid(rec.border):
			rec.border.unlock_glow = 0.0
			rec.border.unlock_progress = 0.0
			rec.border.unlock_ring_pts = PackedVector2Array()
			rec.border.unlock_alpha = 0.0 if _is_sector_unlocked_safe(rec.sx, rec.sy) else 1.0
			rec.border.queue_redraw()
		rec.dirty = true
	if settled_any:
		_active_unlock_fx_count = 0
		for rec in _chunks:
			if rec.dirty:
				_rebuild_chunk(rec)
		_reorder_layer_children_for_rotation()
		_recompute_continent_bounds()


func get_camera_world_bounds(pad_x: float = 120.0, pad_y: float = 100.0) -> Rect2:
	if _continent_bounds.size.x <= 1.0 or _continent_bounds.size.y <= 1.0:
		var hw: float = float(maxi(1, _rot_w)) * IsoGridMathRef.HALF_W
		var hh: float = float(maxi(1, _rot_h)) * IsoGridMathRef.HALF_H
		return Rect2(-hw - pad_x, -hh - pad_y, (hw + pad_x) * 2.0, (hh + pad_y) * 2.0)
	return _continent_bounds.grow_individual(pad_x, pad_y, pad_x, pad_y)


func get_slab_surface_corners(gx: int, gz: int) -> Vector4i:
	if _grid == null:
		return Vector4i(1, 1, 1, 1)
	var cx: int = clampi(gx, 0, maxi(0, _grid_w - 1))
	var cz: int = clampi(gz, 0, maxi(0, _grid_h - 1))
	var vw: int = _grid_w + 1
	if _slab_surface_heights.size() == vw * (_grid_h + 1):
		var r0: int = cz * vw
		var r1: int = r0 + vw
		return Vector4i(
			int(_slab_surface_heights[r0 + cx]),
			int(_slab_surface_heights[r0 + cx + 1]),
			int(_slab_surface_heights[r1 + cx + 1]),
			int(_slab_surface_heights[r1 + cx])
		)
	var raw_c: Vector4i = _get_cell_corners_safe(cx, cz)
	if _grid.get_terrain(cx, cz) == CityGrid.TERRAIN_RIVER:
		return Vector4i(maxi(1, raw_c.x), maxi(1, raw_c.y), maxi(1, raw_c.z), maxi(1, raw_c.w))
	return raw_c


func get_bridge_surface_world(gx: int, gz: int) -> Vector2:
	if _grid == null:
		return Vector2.ZERO
	var cx: int = clampi(gx, 0, maxi(0, _grid_w - 1))
	var cz: int = clampi(gz, 0, maxi(0, _grid_h - 1))
	return _cell_surface_center_world(Vector2i(cx, cz), get_slab_surface_corners(cx, cz))


func get_active_cell_corners(gx: int, gz: int) -> Vector4i:
	if _grid == null:
		return Vector4i(1, 1, 1, 1)
	var cx: int = clampi(gx, 0, maxi(0, _grid_w - 1))
	var cz: int = clampi(gz, 0, maxi(0, _grid_h - 1))
	if _is_continuous_slab_active() or _grid.has_bridge(cx, cz):
		return get_slab_surface_corners(cx, cz)
	var raw_c: Vector4i = _get_cell_corners_safe(cx, cz)
	return _get_active_surface_corners(cx, cz, raw_c)


func get_cell_surface_world(gx: int, gz: int) -> Vector2:
	if _grid == null:
		return Vector2.ZERO
	var cx: int = clampi(gx, 0, maxi(0, _grid_w - 1))
	var cz: int = clampi(gz, 0, maxi(0, _grid_h - 1))
	var active_c: Vector4i = get_active_cell_corners(cx, cz)
	return _cell_surface_center_world(Vector2i(cx, cz), active_c)


func get_footprint_surface_world(origin: Vector2i, fp: Vector2i) -> Vector2:
	if _grid == null:
		return Vector2.ZERO
	var fw: int = maxi(1, fp.x)
	var fh: int = maxi(1, fp.y)
	var sum_h: float = 0.0
	var cnt: int = 0
	for dz in range(fh):
		for dx in range(fw):
			var cx: int = clampi(origin.x + dx, 0, maxi(0, _grid_w - 1))
			var cz: int = clampi(origin.y + dz, 0, maxi(0, _grid_h - 1))
			var ac: Vector4i = get_active_cell_corners(cx, cz)
			sum_h += 0.25 * float(ac.x + ac.y + ac.z + ac.w)
			cnt += 1
	var avg_h: float = (sum_h / float(maxi(1, cnt))) if cnt > 0 else 1.0
	var flat_center: Vector2 = IsoGridMathRef.footprint_center_world(origin, Vector2i(fw, fh), _grid_w, _grid_h, _rot_index)
	return flat_center + Vector2(0.0, _terrain_height_offset_f(avg_h))


func get_continuous_surface_world(gx_f: float, gz_f: float) -> Vector2:
	if _grid == null:
		return Vector2.ZERO
	var cx: int = clampi(int(floor(gx_f + 0.5)), 0, maxi(0, _grid_w - 1))
	var cz: int = clampi(int(floor(gz_f + 0.5)), 0, maxi(0, _grid_h - 1))
	var ac: Vector4i = get_active_cell_corners(cx, cz)
	var u: float = clampf((gx_f + 0.5) - float(cx), 0.0, 1.0)
	var v: float = clampf((gz_f + 0.5) - float(cz), 0.0, 1.0)
	# Bilinear corner height interpolation across (hN=(0,0), hE=(1,0), hS=(1,1), hW=(0,1))
	var h_top: float = lerpf(float(ac.x), float(ac.y), u)
	var h_bot: float = lerpf(float(ac.w), float(ac.z), u)
	var interp_h: float = lerpf(h_top, h_bot, v)
	var flat_w: Vector2 = IsoGridMathRef.grid_to_world_f(gx_f, gz_f, _grid_w, _grid_h, _rot_index)
	return flat_w + Vector2(0.0, _terrain_height_offset_f(interp_h))


func get_sector_center_world(sx: int, sy: int) -> Vector2:
	if _grid == null:
		return Vector2.ZERO
	var csx: int = clampi(sx, 0, maxi(0, _sector_cols - 1))
	var csy: int = clampi(sy, 0, maxi(0, _sector_rows - 1))
	var x0: int = csx * _sector_size
	var z0: int = csy * _sector_size
	var cx: int = clampi(x0 + _sector_size / 2, 0, maxi(0, _grid_w - 1))
	var cz: int = clampi(z0 + _sector_size / 2, 0, maxi(0, _grid_h - 1))
	return get_cell_surface_world(cx, cz)


func is_sector_visible(sx: int, sy: int) -> bool:
	if _chunks.is_empty() or sx < 0 or sx >= _sector_cols or sy < 0 or sy >= _sector_rows:
		return false
	return _chunks[sy * _sector_cols + sx].visible


func get_sector_world_bounds(sx: int, sy: int) -> Rect2:
	if _chunks.is_empty() or sx < 0 or sx >= _sector_cols or sy < 0 or sy >= _sector_rows:
		return Rect2()
	return _chunks[sy * _sector_cols + sx].world_bounds


func set_atmosphere_weights(
	dusk: float,
	night: float,
	rain: float,
	season_summer: float,
	season_autumn: float,
	season_winter: float
) -> void:
	var nd: float = clampf(dusk, 0.0, 1.0)
	var nn: float = clampf(night, 0.0, 1.0)
	var nr: float = clampf(rain, 0.0, 1.0)
	var nsu: float = clampf(season_summer, 0.0, 1.0)
	var nau: float = clampf(season_autumn, 0.0, 1.0)
	var nwi: float = clampf(season_winter, 0.0, 1.0)
	if _has_synced_atmo \
		and absf(nd - _dusk_amount) <= 0.0005 \
		and absf(nn - _night_amount) <= 0.0005 \
		and absf(nr - _rain_amount) <= 0.0005 \
		and absf(nsu - _season_summer) <= 0.0005 \
		and absf(nau - _season_autumn) <= 0.0005 \
		and absf(nwi - _season_winter) <= 0.0005:
		return
	_has_synced_atmo = true
	_dusk_amount = nd
	_night_amount = nn
	_rain_amount = nr
	_season_summer = nsu
	_season_autumn = nau
	_season_winter = nwi
	_last_ext_dusk = _dusk_amount
	_last_ext_night = _night_amount
	_last_ext_rain = _rain_amount
	_last_ext_summer = _season_summer
	_last_ext_autumn = _season_autumn
	_last_ext_winter = _season_winter
	_apply_atmosphere_to_materials_and_frontiers()


func sync_point_lights(
	sun_dir: Vector3,
	point_lights: PackedVector4Array,
	light_count: int,
	water_shimmer: PackedVector4Array = PackedVector4Array(),
	shimmer_count: int = 0
) -> void:
	var sun_changed: bool = (not _has_synced_lights) or (sun_dir.distance_squared_to(_last_sun_dir) > 0.000001)
	var lights_changed: bool = (not _has_synced_lights) or (light_count != _last_light_count) or (shimmer_count != _last_shimmer_count)
	if not lights_changed and light_count > 0:
		if _last_point_lights.size() != point_lights.size():
			lights_changed = true
		else:
			for i in range(mini(light_count, point_lights.size())):
				if point_lights[i].distance_squared_to(_last_point_lights[i]) > 0.0001:
					lights_changed = true
					break
	if not lights_changed and shimmer_count > 0 and not water_shimmer.is_empty():
		if _last_water_shimmer.size() != water_shimmer.size():
			lights_changed = true
		else:
			for i in range(mini(shimmer_count, water_shimmer.size())):
				if water_shimmer[i].distance_squared_to(_last_water_shimmer[i]) > 0.0001:
					lights_changed = true
					break
	if not sun_changed and not lights_changed:
		return

	_has_synced_lights = true
	_last_sun_dir = sun_dir
	_last_light_count = light_count
	_last_shimmer_count = shimmer_count
	_last_point_lights = point_lights.duplicate()
	if not water_shimmer.is_empty():
		_last_water_shimmer = water_shimmer.duplicate()
	_lights_gen += 1

	for mat in _static_grade_mats:
		if sun_changed:
			mat.set_shader_parameter("sun_dir", sun_dir)
		if lights_changed:
			mat.set_shader_parameter("point_light_count", light_count)
			if light_count > 0:
				mat.set_shader_parameter("point_lights", point_lights)

	for plate in _slab_plates:
		if not plate.visible:
			continue
		if plate.ground_mat != null:
			if sun_changed:
				plate.ground_mat.set_shader_parameter("sun_dir", sun_dir)
			if lights_changed:
				plate.ground_mat.set_shader_parameter("point_light_count", light_count)
				if light_count > 0:
					plate.ground_mat.set_shader_parameter("point_lights", point_lights)
		if plate.water_mat != null and lights_changed:
			plate.water_mat.set_shader_parameter("point_light_count", light_count)
			if light_count > 0:
				plate.water_mat.set_shader_parameter("point_lights", point_lights)
			if not water_shimmer.is_empty():
				plate.water_mat.set_shader_parameter("water_shimmer_anchors", water_shimmer)
			plate.water_mat.set_shader_parameter("water_shimmer_count", shimmer_count)
		plate.lights_gen = _lights_gen

	if _mat_rot_water != null and lights_changed:
		_mat_rot_water.set_shader_parameter("point_light_count", light_count)
		if light_count > 0:
			_mat_rot_water.set_shader_parameter("point_lights", point_lights)
		if not water_shimmer.is_empty():
			_mat_rot_water.set_shader_parameter("water_shimmer_anchors", water_shimmer)
		_mat_rot_water.set_shader_parameter("water_shimmer_count", shimmer_count)


func get_chunk_count() -> int:
	return _chunks.size()


func get_visible_chunk_count() -> int:
	return _visible_chunk_count


func is_using_continuous_slabs() -> bool:
	return _is_continuous_slab_active()


func get_slab_plate_count() -> int:
	return _slab_plates.size()


func get_visible_slab_plate_count() -> int:
	return _visible_slab_plate_count


func set_water_time(anim_time_sec: float) -> void:
	_external_water_time_driven = true
	var next_t: float = maxf(0.0, anim_time_sec)
	if absf(next_t - _water_time_sec) <= 0.00001:
		return
	_water_time_sec = next_t
	if _ice_freeze < 0.99:
		_push_water_time_to_active_materials()


func get_water_time() -> float:
	return _water_time_sec


func set_paused(paused: bool) -> void:
	_water_paused = paused


func _push_water_time_to_active_materials() -> void:
	if _is_continuous_slab_active():
		for plate in _water_slab_plates:
			if plate.visible and plate.water_mat != null:
				plate.water_mat.set_shader_parameter("time_sec", _water_time_sec)
	elif _mat_rot_water != null:
		_mat_rot_water.set_shader_parameter("time_sec", _water_time_sec)


func get_rotated_terrain_material() -> ShaderMaterial:
	return _mat_terrain


func get_rotated_water_material() -> ShaderMaterial:
	return _mat_rot_water


func set_water_wind(wind_strength: float, wind_dir: Vector2, wind_wave_phase: float) -> void:
	var ns: float = clampf(wind_strength, 0.0, 1.0)
	var strength_changed: bool = (not _has_synced_wind) or absf(ns - _water_wind_strength) > 0.001
	var dir_changed: bool = (not _has_synced_wind) or wind_dir.distance_squared_to(_water_wind_dir) > 0.0001
	var phase_changed: bool = (ns > 0.001) and (absf(wind_wave_phase - _water_wind_wave_phase) > 0.001)
	if not strength_changed and not dir_changed and not phase_changed:
		return
	_has_synced_wind = true
	_water_wind_strength = ns
	_water_wind_dir = wind_dir
	_water_wind_wave_phase = wind_wave_phase
	_wind_gen += 1
	if _ice_freeze >= 0.99 and not strength_changed and not dir_changed:
		return
	for plate in _water_slab_plates:
		if not plate.visible or plate.water_mat == null:
			continue
		if strength_changed:
			plate.water_mat.set_shader_parameter("wind_strength", _water_wind_strength)
		if dir_changed:
			plate.water_mat.set_shader_parameter("wind_dir", _water_wind_dir)
		if phase_changed or strength_changed:
			plate.water_mat.set_shader_parameter("wind_wave_phase", _water_wind_wave_phase)
		plate.wind_gen = _wind_gen
	if _mat_rot_water != null:
		if strength_changed:
			_mat_rot_water.set_shader_parameter("wind_strength", _water_wind_strength)
		if dir_changed:
			_mat_rot_water.set_shader_parameter("wind_dir", _water_wind_dir)
		if phase_changed or strength_changed:
			_mat_rot_water.set_shader_parameter("wind_wave_phase", _water_wind_wave_phase)


func set_winter_weather_visuals(
	snow_ground_stage: int,
	snow_foliage_stage: int,
	ice_freeze: float,
	ice_snow_stage: int,
	winter_cool: float
) -> void:
	var ng: int = clampi(snow_ground_stage, 0, 4)
	var nf: int = clampi(snow_foliage_stage, 0, 3)
	var nfr: float = clampf(ice_freeze, 0.0, 1.0)
	var nis: int = clampi(ice_snow_stage, 0, 3)
	var nwc: float = clampf(winter_cool, 0.0, 1.0)
	if _has_synced_winter \
		and ng == _snow_stage_ground \
		and nf == _snow_stage_foliage \
		and absf(nfr - _ice_freeze) <= 0.0005 \
		and nis == _ice_snow_stage \
		and absf(nwc - _winter_cool) <= 0.0005:
		return
	var prev_snow_ground: int = _snow_stage_ground
	_has_synced_winter = true
	_snow_stage_ground = ng
	_snow_stage_foliage = nf
	_ice_freeze = nfr
	_ice_snow_stage = nis
	_winter_cool = nwc
	_winter_gen += 1
	if prev_snow_ground == 0 and _snow_stage_ground > 0:
		_trail_gen += 1
	_apply_winter_weather_to_materials()


func set_trail_and_wave_textures(
	trail_tex: Texture2D,
	trail_origin: Vector2,
	trail_size: Vector2,
	wave_tex: Texture2D,
	wave_origin: Vector2,
	wave_size: Vector2
) -> void:
	var next_t_size := Vector2(maxf(trail_size.x, 1.0), maxf(trail_size.y, 1.0))
	var next_w_size := Vector2(maxf(wave_size.x, 1.0), maxf(wave_size.y, 1.0))
	var trail_changed: bool = (trail_tex != _trail_tex) or (trail_origin != _trail_origin) or (next_t_size != _trail_size)
	var wave_changed: bool = (wave_tex != _wave_tex) or (wave_origin != _wave_origin) or (next_w_size != _wave_size)
	if not trail_changed and not wave_changed:
		return

	var trail_tex_changed: bool = (trail_tex != _trail_tex)
	var wave_tex_changed: bool = (wave_tex != _wave_tex)
	_trail_tex = trail_tex
	_trail_origin = trail_origin
	_trail_size = next_t_size
	_wave_tex = wave_tex
	_wave_origin = wave_origin
	_wave_size = next_w_size

	var has_tr: float = 1.0 if _trail_tex != null else 0.0
	var has_wv: float = 1.0 if _wave_tex != null else 0.0

	if trail_changed:
		_trail_gen += 1
		# Push trail uniforms onto rotated chunk terrain material too so rot_index 1..3 keeps snow trails!
		if _mat_terrain != null:
			_mat_terrain.set_shader_parameter("has_trail", has_tr)
			_mat_terrain.set_shader_parameter("trail_tex", _trail_tex)
			_mat_terrain.set_shader_parameter("trail_origin", _trail_origin)
			_mat_terrain.set_shader_parameter("trail_size", _trail_size)
		# Only push trail uniforms onto visible ground plates when ground snow is present
		# (when snow_stage == 0, iso_diorama_grade.gdshader never reads trail_tex!).
		if _snow_stage_ground > 0:
			for plate in _slab_plates:
				if not plate.visible or plate.ground_mat == null:
					continue
				if trail_tex_changed or plate.trail_gen < 0:
					plate.ground_mat.set_shader_parameter("has_trail", has_tr)
					plate.ground_mat.set_shader_parameter("trail_tex", _trail_tex)
				plate.ground_mat.set_shader_parameter("trail_origin", _trail_origin)
				plate.ground_mat.set_shader_parameter("trail_size", _trail_size)
				plate.trail_gen = _trail_gen

	if wave_changed:
		_wave_gen += 1
		if _mat_rot_water != null:
			_mat_rot_water.set_shader_parameter("has_wave", has_wv)
			_mat_rot_water.set_shader_parameter("wave_tex", _wave_tex)
			_mat_rot_water.set_shader_parameter("wave_origin", _wave_origin)
			_mat_rot_water.set_shader_parameter("wave_size", _wave_size)
		for plate in _water_slab_plates:
			if not plate.visible or plate.water_mat == null:
				continue
			if wave_tex_changed or plate.wave_gen < 0:
				plate.water_mat.set_shader_parameter("has_wave", has_wv)
				plate.water_mat.set_shader_parameter("wave_tex", _wave_tex)
			plate.water_mat.set_shader_parameter("wave_origin", _wave_origin)
			plate.water_mat.set_shader_parameter("wave_size", _wave_size)
			plate.wave_gen = _wave_gen


static func _unrotate_iso_world_pt(wp: Vector2, rot_idx: int) -> Vector2:
	match IsoGridMathRef.normalize_rot(rot_idx):
		1:
			return Vector2(wp.y * 2.0, -wp.x * 0.5)
		2:
			return Vector2(-wp.x, -wp.y)
		3:
			return Vector2(-wp.y * 2.0, wp.x * 0.5)
	return wp


func get_visible_water_plates_for_rect(world_rect: Rect2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var query_rect: Rect2 = world_rect
	if _rot_index != 0 and not _is_continuous_slab_active():
		# Fallback-only: unrotate rotated camera window back into rot_index == 0 plate space.
		var y_shift := Vector2(0.0, 8.0)
		var c0: Vector2 = _unrotate_iso_world_pt(world_rect.position - y_shift, _rot_index)
		var c1: Vector2 = _unrotate_iso_world_pt(Vector2(world_rect.end.x, world_rect.position.y) - y_shift, _rot_index)
		var c2: Vector2 = _unrotate_iso_world_pt(world_rect.end - y_shift, _rot_index)
		var c3: Vector2 = _unrotate_iso_world_pt(Vector2(world_rect.position.x, world_rect.end.y) - y_shift, _rot_index)
		var min_x: float = minf(minf(c0.x, c1.x), minf(c2.x, c3.x))
		var max_x: float = maxf(maxf(c0.x, c1.x), maxf(c2.x, c3.x))
		var min_y: float = minf(minf(c0.y, c1.y), minf(c2.y, c3.y))
		var max_y: float = maxf(maxf(c0.y, c1.y), maxf(c2.y, c3.y))
		query_rect = Rect2(min_x, min_y, maxf(1.0, max_x - min_x), maxf(1.0, max_y - min_y))
	for plate in _slab_plates:
		if not plate.has_water:
			continue
		if not plate.world_bounds.intersects(query_rect):
			continue
		out.append({
			"id": plate.plate_id,
			"rect": plate.world_bounds,
			"river_mask_tex": plate.river_mask_tex,
			"ice_map_tex": plate.ice_map_tex,
			"dist_scale": plate.ice_dist_scale,
			"max_dist": plate.ice_max_dist,
		})
		if out.size() >= 4:
			break
	return out


func get_water_mask_plates_in_rect(world_rect: Rect2) -> Array[Dictionary]:
	return get_visible_water_plates_for_rect(world_rect)


func get_bound_snow_plate_count() -> int:
	var c: int = 0
	for plate in _slab_plates:
		if plate.snow_map_tex != null and plate.ground_mat != null:
			c += 1
	return c


func get_bound_ice_plate_count() -> int:
	var c: int = 0
	for plate in _slab_plates:
		if plate.has_water and plate.ice_map_tex != null and plate.water_mat != null:
			c += 1
	return c


func get_weather_manifest() -> Dictionary:
	return _weather_manifest


func _apply_winter_weather_to_materials() -> void:
	if canyon != null: canyon.set_snow(_snow_stage_ground)
	for mat in _static_grade_mats:
		mat.set_shader_parameter("winter_cool", _winter_cool)

	var has_tr: float = 1.0 if _trail_tex != null else 0.0
	if _mat_terrain != null:
		_mat_terrain.set_shader_parameter("snow_stage", _snow_stage_ground)
		_mat_terrain.set_shader_parameter("winter_cool", _winter_cool)
		_mat_terrain.set_shader_parameter("has_trail", has_tr)
		if _trail_tex != null:
			_mat_terrain.set_shader_parameter("trail_tex", _trail_tex)
			_mat_terrain.set_shader_parameter("trail_origin", _trail_origin)
			_mat_terrain.set_shader_parameter("trail_size", _trail_size)
	if _mat_rot_water != null:
		_mat_rot_water.set_shader_parameter("freeze_amount", _ice_freeze)
		_mat_rot_water.set_shader_parameter("ice_snow_stage", _ice_snow_stage)

	for plate in _slab_plates:
		if not plate.visible:
			continue
		if plate.ground_mat != null:
			plate.ground_mat.set_shader_parameter("snow_stage", _snow_stage_ground)
			plate.ground_mat.set_shader_parameter("winter_cool", _winter_cool)
			if _snow_stage_ground > 0 and plate.trail_gen != _trail_gen:
				plate.ground_mat.set_shader_parameter("has_trail", has_tr)
				plate.ground_mat.set_shader_parameter("trail_tex", _trail_tex)
				plate.ground_mat.set_shader_parameter("trail_origin", _trail_origin)
				plate.ground_mat.set_shader_parameter("trail_size", _trail_size)
				plate.trail_gen = _trail_gen
		if plate.water_mat != null:
			plate.water_mat.set_shader_parameter("freeze_amount", _ice_freeze)
			plate.water_mat.set_shader_parameter("ice_snow_stage", _ice_snow_stage)
		plate.winter_gen = _winter_gen


func _sync_plate_uniforms_if_stale(plate: _SlabPlateNode) -> void:
	if plate == null:
		return
	if plate.atmo_gen != _atmo_gen:
		if plate.ground_mat != null:
			plate.ground_mat.set_shader_parameter("dusk_amount", _dusk_amount)
			plate.ground_mat.set_shader_parameter("night_amount", _night_amount)
			plate.ground_mat.set_shader_parameter("rain_amount", _rain_amount)
			plate.ground_mat.set_shader_parameter("season_summer", _season_summer)
			plate.ground_mat.set_shader_parameter("season_autumn", _season_autumn)
			plate.ground_mat.set_shader_parameter("season_winter", _season_winter)
		if plate.water_mat != null:
			plate.water_mat.set_shader_parameter("time_sec", _water_time_sec)
			plate.water_mat.set_shader_parameter("dusk_amount", _dusk_amount)
			plate.water_mat.set_shader_parameter("night_amount", _night_amount)
			plate.water_mat.set_shader_parameter("rain_amount", _rain_amount)
		plate.atmo_gen = _atmo_gen
	if plate.lights_gen != _lights_gen and _has_synced_lights:
		if plate.ground_mat != null:
			plate.ground_mat.set_shader_parameter("sun_dir", _last_sun_dir)
			plate.ground_mat.set_shader_parameter("point_light_count", _last_light_count)
			if _last_light_count > 0 and not _last_point_lights.is_empty():
				plate.ground_mat.set_shader_parameter("point_lights", _last_point_lights)
		if plate.water_mat != null:
			plate.water_mat.set_shader_parameter("point_light_count", _last_light_count)
			if _last_light_count > 0 and not _last_point_lights.is_empty():
				plate.water_mat.set_shader_parameter("point_lights", _last_point_lights)
			if not _last_water_shimmer.is_empty():
				plate.water_mat.set_shader_parameter("water_shimmer_anchors", _last_water_shimmer)
			plate.water_mat.set_shader_parameter("water_shimmer_count", _last_shimmer_count)
		plate.lights_gen = _lights_gen
	if plate.winter_gen != _winter_gen:
		if plate.ground_mat != null:
			plate.ground_mat.set_shader_parameter("snow_stage", _snow_stage_ground)
			plate.ground_mat.set_shader_parameter("winter_cool", _winter_cool)
		if plate.water_mat != null:
			plate.water_mat.set_shader_parameter("freeze_amount", _ice_freeze)
			plate.water_mat.set_shader_parameter("ice_snow_stage", _ice_snow_stage)
		plate.winter_gen = _winter_gen
	if plate.wind_gen != _wind_gen and plate.water_mat != null:
		plate.water_mat.set_shader_parameter("wind_strength", _water_wind_strength)
		plate.water_mat.set_shader_parameter("wind_dir", _water_wind_dir)
		plate.water_mat.set_shader_parameter("wind_wave_phase", _water_wind_wave_phase)
		plate.wind_gen = _wind_gen
	if _snow_stage_ground > 0 and plate.trail_gen != _trail_gen and plate.ground_mat != null:
		plate.ground_mat.set_shader_parameter("has_trail", 1.0 if _trail_tex != null else 0.0)
		plate.ground_mat.set_shader_parameter("trail_tex", _trail_tex)
		plate.ground_mat.set_shader_parameter("trail_origin", _trail_origin)
		plate.ground_mat.set_shader_parameter("trail_size", _trail_size)
		plate.trail_gen = _trail_gen
	if plate.wave_gen != _wave_gen and plate.water_mat != null:
		plate.water_mat.set_shader_parameter("has_wave", 1.0 if _wave_tex != null else 0.0)
		plate.water_mat.set_shader_parameter("wave_tex", _wave_tex)
		plate.water_mat.set_shader_parameter("wave_origin", _wave_origin)
		plate.water_mat.set_shader_parameter("wave_size", _wave_size)
		plate.wave_gen = _wave_gen
	if plate.water_mat != null and _ice_freeze < 0.99:
		plate.water_mat.set_shader_parameter("time_sec", _water_time_sec)


func get_continent_world_bounds() -> Rect2:
	return _continent_bounds


func get_rendered_prop_stats() -> Dictionary:
	var flat_tiles: int = 0
	var sloped_tiles: int = 0
	var skirt_tiles: int = 0
	var rocks: int = 0
	var surf_mins: int = 0
	var wall_mins: int = 0
	var wall_coal: int = 0
	var wall_copper: int = 0
	var wall_crystal: int = 0
	var hills: int = 0
	var crystal_emits: int = 0
	var canyon_fissures: int = 0
	for rec in _chunks:
		if rec.terrain != null:
			flat_tiles += rec.terrain.flat_count
			sloped_tiles += rec.terrain.sloped_count
		if rec.skirt != null:
			skirt_tiles += rec.skirt.cols.size()
		if rec.fissures != null:
			canyon_fissures += rec.fissures.cols.size()
		if rec.props != null:
			rocks += rec.props.rock_count
			surf_mins += rec.props.surface_mineral_count
			wall_mins += rec.props.wall_mineral_count
			wall_coal += rec.props.wall_coal_count
			wall_copper += rec.props.wall_copper_count
			wall_crystal += rec.props.wall_crystal_count
			hills += rec.props.hill_count
		if rec.emit_props != null:
			crystal_emits += rec.emit_props.cols.size()
	var water_plates: int = 0
	for plate in _slab_plates:
		if plate.has_water:
			water_plates += 1
	return {
		"using_continuous_slabs": _is_continuous_slab_active(),
		"slab_plate_count": _slab_plates.size(),
		"visible_slab_plates": _visible_slab_plate_count,
		"water_slab_plates": water_plates,
		"interior_cliffs": 0,
		"flat_tiles": flat_tiles,
		"sloped_tiles": sloped_tiles,
		"distinct_slope_masks": _used_slope_masks.size(),
		"max_height": _max_height_seen,
		"skirt_tiles": skirt_tiles,
		"rock_props": rocks,
		"surface_minerals": surf_mins,
		"wall_minerals": wall_mins,
		"wall_coal": wall_coal,
		"wall_copper": wall_copper,
		"wall_crystal": wall_crystal,
		"canyon_hills": hills,
		"canyon_fissures": canyon_fissures,
		"crystal_emits": crystal_emits,
	}


# ============================================================================
# Scene Layers, Assets & Shaders
# ============================================================================

func _ensure_layers() -> void:
	if _layers_ready:
		return
	_layers_ready = true
	_layer_slab_plates = _create_layer("LayerSlabPlates")
	_layer_slab_plates.z_index = 0
	_layer_skirt = _create_layer("LayerSkirt")
	_layer_skirt.z_index = 0
	_layer_terrain = _create_layer("LayerTerrain")
	_layer_terrain.z_index = 0
	_layer_rot_water = _create_layer("LayerRotWater")
	_layer_rot_water.z_index = 0
	# Sort with the land beneath fissures, territory tint, roads and structures.
	canyon = Canyon.new()
	canyon.name = "CanyonSand"
	add_child(canyon)
	_layer_fissures = _create_layer("LayerFissures")
	_layer_fissures.z_index = 1
	_layer_parchment = _create_parchment_group("LayerParchment")
	_layer_parchment.z_index = 2
	_layer_props = _create_layer("LayerProps")
	_layer_props.z_index = 12
	_layer_emit_props = _create_layer("LayerEmitProps")
	_layer_emit_props.z_index = 13
	_layer_unlock_fx = _create_layer("LayerUnlockFX")
	_layer_unlock_fx.z_index = 14
	_layer_border = _create_layer("LayerFrontierBorder")
	_layer_border.z_index = 15


func _create_layer(layer_name: String) -> Node2D:
	var n := Node2D.new()
	n.name = layer_name
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(n)
	return n


func _create_parchment_group(group_name: String) -> CanvasGroup:
	var cg := CanvasGroup.new()
	cg.name = group_name
	cg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cg.use_mipmaps = false
	cg.self_modulate = _get_archival_parchment_tint()
	add_child(cg)
	return cg


func _load_image_raw(res_path: String, warn_missing: bool = true) -> Image:
	if not IsoAssetIORef.asset_exists(res_path):
		if warn_missing:
			push_warning("[IsoChunkRenderer] Asset not found yet: %s" % res_path)
		return null
	var img: Image = IsoAssetIORef.load_rgba_image(res_path)
	if img == null or img.is_empty():
		push_error("[IsoChunkRenderer] Failed to load image: %s" % res_path)
		return null
	return img


# Keep authored PNGs lossless. The water mask only reads opacity (also
# used by Sprite2D.is_pixel_opaque). Ground snow reads stage and tone in RG.
# Ice, unlike snow, uses all four channels and must stay RGBA.
func _load_image_tex(
	res_path: String, warn_missing: bool = true,
	format: Image.Format = Image.FORMAT_RGBA8, batch: PlateBatch = null
) -> Texture2D:
	var img: Image = batch.take(res_path) if batch != null else null
	if img == null:
		img = _load_image_raw(res_path, warn_missing)
	if img == null:
		return null
	if img.get_format() != format:
		img.convert(format)
	return ImageTexture.create_from_image(img)


func _make_canvas_tex(albedo: Texture2D, normal: Texture2D) -> CanvasTexture:
	if albedo == null:
		return null
	var ct := CanvasTexture.new()
	ct.diffuse_texture = albedo
	if normal != null:
		ct.normal_texture = normal
	ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return ct


func _build_combined_terrain_and_parchment_atlases() -> void:
	if _img_ground_albedo == null:
		return
	# Combine flat biome_ground_tiles (256x64 at y=0..63) + biome_sloped_tiles (480x96 at y=64..159)
	# into a single lossless 480x160 RGBA8 albedo + normal atlas for 1-pass strict painter's order!
	var comb_a: Image = Image.create(COMBINED_ATLAS_W, COMBINED_ATLAS_H, false, Image.FORMAT_RGBA8)
	comb_a.fill(Color(0.0, 0.0, 0.0, 0.0))
	comb_a.blit_rect(_img_ground_albedo, Rect2i(0, 0, _img_ground_albedo.get_width(), _img_ground_albedo.get_height()), Vector2i(0, 0))
	if _img_sloped_albedo != null:
		comb_a.blit_rect(_img_sloped_albedo, Rect2i(0, 0, _img_sloped_albedo.get_width(), _img_sloped_albedo.get_height()), Vector2i(0, int(SLOPED_ATLAS_Y_OFF)))
	_tex_combined_terrain_albedo = ImageTexture.create_from_image(comb_a)

	if _img_ground_normal != null or _img_sloped_normal != null:
		var comb_n: Image = Image.create(COMBINED_ATLAS_W, COMBINED_ATLAS_H, false, Image.FORMAT_RGBA8)
		comb_n.fill(Color(0.5, 0.72, 0.94, 0.0))
		if _img_ground_normal != null:
			comb_n.blit_rect(_img_ground_normal, Rect2i(0, 0, _img_ground_normal.get_width(), _img_ground_normal.get_height()), Vector2i(0, 0))
		if _img_sloped_normal != null:
			comb_n.blit_rect(_img_sloped_normal, Rect2i(0, 0, _img_sloped_normal.get_width(), _img_sloped_normal.get_height()), Vector2i(0, int(SLOPED_ATLAS_Y_OFF)))
		_tex_combined_terrain_normal = ImageTexture.create_from_image(comb_n)

	_tex_combined_terrain_canvas = _make_canvas_tex(_tex_combined_terrain_albedo, _tex_combined_terrain_normal)

	# Build pixel-locked 480x160 staged ground snow map matching the combined flat+sloped atlas
	# so rotated Continent views (rot_index 1..3) preserve full 4-stage pixel-art snow & snow trails!
	var snow_img: Image = Image.create(COMBINED_ATLAS_W, COMBINED_ATLAS_H, false, Image.FORMAT_RGBA8)
	snow_img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var g_w: int = _img_ground_albedo.get_width()
	var g_h: int = _img_ground_albedo.get_height()
	for py in range(g_h):
		var tile_row: int = py >> 4
		for px in range(g_w):
			var tile_col: int = px >> 5
			# Row 3 cols 3, 4, 5, 7 are river/ocean water tiles (never snowed as dry ground).
			if tile_row == 3 and (tile_col == 3 or tile_col == 4 or tile_col == 5 or tile_col == 7):
				continue
			var c: Color = _img_ground_albedo.get_pixel(px, py)
			if c.a < 0.5:
				continue
			var lx: int = px & 31
			var ly: int = py & 15
			var h_val: int = _hash2(px * 3 + 7, py * 5 + 11) % 100
			var edge_d: int = mini(mini(lx, 31 - lx), mini(ly * 2, (15 - ly) * 2))
			var st: int = 3
			if tile_row == 2 and (tile_col == 1 or tile_col == 3):
				st = 4 if h_val < 65 else 3 # Deep canyon ravine snows late
			elif edge_d <= 2:
				st = 1 if h_val < 42 else 2
			elif h_val < 14:
				st = 2
			elif h_val < 82:
				st = 3
			else:
				st = 4
			var luma: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			var tone_k: int = clampi(int(roundf(luma * 2.4 + (0.6 if h_val > 60 else 0.0))) + 1, 1, 4)
			snow_img.set_pixel(px, py, Color8(st, tone_k, 0, 255))

	if _img_sloped_albedo != null:
		var s_w: int = mini(COMBINED_ATLAS_W, _img_sloped_albedo.get_width())
		var s_h: int = mini(COMBINED_ATLAS_H - int(SLOPED_ATLAS_Y_OFF), _img_sloped_albedo.get_height())
		var has_sn: bool = _img_sloped_normal != null
		var y_off_i: int = int(SLOPED_ATLAS_Y_OFF)
		for py in range(s_h):
			var is_canyon_row: bool = (py >= 48 and py < 72)
			for px in range(s_w):
				var c: Color = _img_sloped_albedo.get_pixel(px, py)
				if c.a < 0.5:
					continue
				var h_val: int = _hash2(px * 5 + 13, py * 7 + 19) % 100
				var luma: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				var st: int
				if is_canyon_row:
					st = 2 if h_val < 12 else (3 if h_val < 78 else 4)
				else:
					# Snow shaded bank-slope albedo cleanly at stage 3 so dark moss never forms vertical grey boxes
					st = 2 if h_val < 18 else (3 if (h_val < 86 or luma < 0.60) else 4)
				var sun_s: float = 0.55
				if has_sn and px < _img_sloped_normal.get_width() and py < _img_sloped_normal.get_height():
					var nc: Color = _img_sloped_normal.get_pixel(px, py)
					var nx: float = nc.r * 2.0 - 1.0
					var ny: float = nc.g * 2.0 - 1.0
					sun_s = -nx * 0.60 + ny * 0.72
				# Keep sloped snow tone_k aligned with flat meadow snow (3..4) and let iso_diorama_grade's
				# single-pass normal_tex day_relief supply natural slope shading (zero double-shading!).
				var tone_k: int = 4 if (h_val > 56 or (sun_s > 0.65 and h_val > 28)) else 3
				if is_canyon_row and sun_s < 0.25 and h_val < 40:
					tone_k = 2
				snow_img.set_pixel(px, y_off_i + py, Color8(st, tone_k, 0, 255))
	_tex_combined_terrain_snow_map = ImageTexture.create_from_image(snow_img)

	# Build seamless sloped archival parchment atlas (480x24, masks 0..14) using exact binary alpha
	# from biome_sloped_tiles Row 0 filled with native archival parchment (6,3) paper grain!
	if _img_sloped_albedo != null:
		var parch_img: Image = Image.create(COMBINED_ATLAS_W, int(SLOPE_H), false, Image.FORMAT_RGBA8)
		parch_img.fill(Color(0.0, 0.0, 0.0, 0.0))
		var paper_base := Color(0.984, 0.969, 0.918, 1.0)
		var paper_speck := Color(0.922, 0.882, 0.796, 1.0)
		var src_w: int = mini(COMBINED_ATLAS_W, _img_sloped_albedo.get_width())
		var src_h: int = mini(int(SLOPE_H), _img_sloped_albedo.get_height())
		for py in range(src_h):
			for px in range(src_w):
				var sa: float = _img_sloped_albedo.get_pixel(px, py).a
				if sa > 0.5:
					var h: int = _hash2(px & 31, py) % 100
					var col: Color = paper_speck if (h < 10 or ((px + py * 2) % 11 == 0 and h < 28)) else paper_base
					parch_img.set_pixel(px, py, col)
		_tex_parchment_sloped = ImageTexture.create_from_image(parch_img)


func _load_assets() -> void:
	var need_combine: bool = false
	if _img_ground_albedo == null:
		_img_ground_albedo = _load_image_raw(TEX_BIOME_GROUND)
		_img_ground_normal = _load_image_raw(TEX_BIOME_GROUND_N)
		if _img_ground_albedo != null:
			_tex_ground_albedo = ImageTexture.create_from_image(_img_ground_albedo)
			need_combine = true

	if _img_sloped_albedo == null:
		_img_sloped_albedo = _load_image_raw(TEX_BIOME_SLOPED)
		_img_sloped_normal = _load_image_raw(TEX_BIOME_SLOPED_N)
		if _img_sloped_albedo != null:
			need_combine = true

	if need_combine:
		_build_combined_terrain_and_parchment_atlases()

	if _tex_cliff_albedo == null:
		_tex_cliff_albedo = _load_image_tex(TEX_CANYON_CLIFFS)
		_tex_cliff_normal = _load_image_tex(TEX_CANYON_CLIFFS_N)
		_tex_cliff_canvas = _make_canvas_tex(_tex_cliff_albedo, _tex_cliff_normal)

	if _tex_geology_albedo == null:
		_tex_geology_albedo = _load_image_tex(TEX_CANYON_GEOLOGY)
		_tex_geology_normal = _load_image_tex(TEX_CANYON_GEOLOGY_N)
		_tex_geology_canvas = _make_canvas_tex(_tex_geology_albedo, _tex_geology_normal)

	if _tex_minerals_albedo == null:
		_tex_minerals_albedo = _load_image_tex(TEX_CANYON_MINERALS)
		_tex_minerals_normal = _load_image_tex(TEX_CANYON_MINERALS_N)
		_tex_minerals_emit = _load_image_tex(TEX_CANYON_MINERALS_EMIT)
		_tex_minerals_canvas = _make_canvas_tex(_tex_minerals_albedo, _tex_minerals_normal)

	if _tex_fissures_albedo == null:
		_tex_fissures_albedo = _load_image_tex(TEX_CANYON_FISSURES)
		_tex_fissures_normal = _load_image_tex(TEX_CANYON_FISSURES_N)
		_tex_fissures_canvas = _make_canvas_tex(_tex_fissures_albedo, _tex_fissures_normal)

	if _tex_hills_albedo == null:
		_tex_hills_albedo = _load_image_tex(TEX_CANYON_HILLS)
		_tex_hills_normal = _load_image_tex(TEX_CANYON_HILLS_N)
		_tex_hills_canvas = _make_canvas_tex(_tex_hills_albedo, _tex_hills_normal)

	if _shader_grade == null:
		_shader_grade = load(SHADER_DIORAMA_GRADE) as Shader

	if _shader_water_refl == null:
		_shader_water_refl = load(SHADER_WATER_REFLECTION) as Shader

	if _mat_emit_add == null:
		_mat_emit_add = CanvasItemMaterial.new()
		_mat_emit_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_mat_emit_add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED


func _make_sub_grade_mat(grade_mat: ShaderMaterial, normal_tex: Texture2D, emit_tex: Texture2D) -> ShaderMaterial:
	var m: ShaderMaterial
	if grade_mat != null:
		m = grade_mat.duplicate() as ShaderMaterial
	else:
		m = ShaderMaterial.new()
		if _shader_grade != null:
			m.shader = _shader_grade
	if m != null:
		m.set_shader_parameter("has_normal", 1.0 if normal_tex != null else 0.0)
		if normal_tex != null:
			m.set_shader_parameter("normal_tex", normal_tex)
		m.set_shader_parameter("has_emit", 1.0 if emit_tex != null else 0.0)
		if emit_tex != null:
			m.set_shader_parameter("emit_tex", emit_tex)
	return m


func _setup_materials(grade_mat: ShaderMaterial) -> void:
	if grade_mat != null:
		_snapshot_external_grade_mat()
		_dusk_amount = _last_ext_dusk
		_night_amount = _last_ext_night
		_rain_amount = _last_ext_rain
		_season_summer = _last_ext_summer
		_season_autumn = _last_ext_autumn
		_season_winter = _last_ext_winter

	_mat_slab_river_bed = _make_sub_grade_mat(grade_mat, null, null)
	_mat_terrain = _make_sub_grade_mat(grade_mat, _tex_combined_terrain_normal, null)
	if _mat_terrain != null:
		_mat_terrain.set_shader_parameter("ground_finish", true)
	if _mat_terrain != null and _tex_combined_terrain_snow_map != null:
		_mat_terrain.set_shader_parameter("snow_map", _tex_combined_terrain_snow_map)
		_mat_terrain.set_shader_parameter("has_snow_map", 1.0)
		_mat_terrain.set_shader_parameter("snow_stage", _snow_stage_ground)
		_mat_terrain.set_shader_parameter("winter_cool", _winter_cool)
	if _shader_water_refl != null:
		_mat_rot_water = ShaderMaterial.new()
		_mat_rot_water.shader = _shader_water_refl
		_mat_rot_water.set_shader_parameter("water_logical_mode", 1.0)
		_mat_rot_water.set_shader_parameter("water_world_remap", 0.0)
		_mat_rot_water.set_shader_parameter("water_y_offset", 8.0)
		_mat_rot_water.set_shader_parameter("has_reflection", 0.0)
		_mat_rot_water.set_shader_parameter("water_rot_index", _rot_index)
		_mat_rot_water.set_shader_parameter("time_sec", _water_time_sec)
		_mat_rot_water.set_shader_parameter("dusk_amount", _dusk_amount)
		_mat_rot_water.set_shader_parameter("night_amount", _night_amount)
		_mat_rot_water.set_shader_parameter("rain_amount", _rain_amount)
		_mat_rot_water.set_shader_parameter("wind_strength", _water_wind_strength)
		_mat_rot_water.set_shader_parameter("wind_dir", _water_wind_dir)
		_mat_rot_water.set_shader_parameter("wind_wave_phase", _water_wind_wave_phase)
		_mat_rot_water.set_shader_parameter("freeze_amount", _ice_freeze)
		_mat_rot_water.set_shader_parameter("ice_snow_stage", _ice_snow_stage)
	_mat_skirt = _make_sub_grade_mat(grade_mat, _tex_cliff_normal, null)
	_mat_geology = _make_sub_grade_mat(grade_mat, _tex_geology_normal, null)
	_mat_minerals = _make_sub_grade_mat(grade_mat, _tex_minerals_normal, _tex_minerals_emit)
	_mat_fissures = _make_sub_grade_mat(grade_mat, _tex_fissures_normal, null)
	_mat_hills = _make_sub_grade_mat(grade_mat, _tex_hills_normal, null)
	_static_grade_mats.clear()
	for m in [
		_mat_slab_river_bed,
		_mat_terrain,
		_mat_skirt,
		_mat_geology,
		_mat_minerals,
		_mat_fissures,
		_mat_hills,
	]:
		if m != null:
			_static_grade_mats.append(m)


static func _read_mat_float(mat: ShaderMaterial, param: String, fallback: float = 0.0) -> float:
	if mat == null:
		return fallback
	var v: Variant = mat.get_shader_parameter(param)
	if v == null:
		return fallback
	return float(v)


func _snapshot_external_grade_mat() -> void:
	if _external_grade_mat == null:
		return
	_last_ext_dusk = _read_mat_float(_external_grade_mat, "dusk_amount", 0.0)
	_last_ext_night = _read_mat_float(_external_grade_mat, "night_amount", 0.0)
	_last_ext_rain = _read_mat_float(_external_grade_mat, "rain_amount", 0.0)
	_last_ext_summer = _read_mat_float(_external_grade_mat, "season_summer", 0.0)
	_last_ext_autumn = _read_mat_float(_external_grade_mat, "season_autumn", 0.0)
	_last_ext_winter = _read_mat_float(_external_grade_mat, "season_winter", 0.0)


func _sync_from_external_grade_mat() -> void:
	var d: float = _read_mat_float(_external_grade_mat, "dusk_amount", 0.0)
	var n: float = _read_mat_float(_external_grade_mat, "night_amount", 0.0)
	var r: float = _read_mat_float(_external_grade_mat, "rain_amount", 0.0)
	var su: float = _read_mat_float(_external_grade_mat, "season_summer", 0.0)
	var au: float = _read_mat_float(_external_grade_mat, "season_autumn", 0.0)
	var wi: float = _read_mat_float(_external_grade_mat, "season_winter", 0.0)

	var changed: bool = absf(d - _last_ext_dusk) > 0.001 \
		or absf(n - _last_ext_night) > 0.001 \
		or absf(r - _last_ext_rain) > 0.001 \
		or absf(su - _last_ext_summer) > 0.001 \
		or absf(au - _last_ext_autumn) > 0.001 \
		or absf(wi - _last_ext_winter) > 0.001
	if not changed:
		return

	_last_ext_dusk = d
	_last_ext_night = n
	_last_ext_rain = r
	_last_ext_summer = su
	_last_ext_autumn = au
	_last_ext_winter = wi

	_dusk_amount = d
	_night_amount = n
	_rain_amount = r
	_season_summer = su
	_season_autumn = au
	_season_winter = wi
	_apply_atmosphere_to_materials_and_frontiers()


func _compute_lighting_from_day_phase(p: float) -> void:
	var dawn_end: float = CityConfigRef.PHASE_DAWN_END
	var dusk_start: float = CityConfigRef.PHASE_DUSK_START
	var dusk_end: float = CityConfigRef.PHASE_DUSK_END
	var night_start: float = CityConfigRef.PHASE_NIGHT_START
	var night_end: float = CityConfigRef.PHASE_NIGHT_END
	var dawn_start: float = CityConfigRef.PHASE_DAWN_START

	if p >= dawn_end and p < dusk_start:
		_dusk_amount = 0.0
		_night_amount = 0.0
	elif p >= dusk_start and p < dusk_end:
		var t: float = (p - dusk_start) / maxf(0.001, dusk_end - dusk_start)
		_dusk_amount = sin(t * PI)
		_night_amount = smoothstep(0.55, 1.0, t)
	elif p >= night_start and p <= night_end:
		_dusk_amount = 0.0
		_night_amount = 1.0
	else:
		var dawn_span: float = (1.0 - dawn_start) + dawn_end
		var dawn_p: float = (p - dawn_start) if p >= dawn_start else ((1.0 - dawn_start) + p)
		var t: float = clampf(dawn_p / maxf(0.001, dawn_span), 0.0, 1.0)
		_dusk_amount = sin(t * PI) * 0.72
		_night_amount = 1.0 - smoothstep(0.0, 0.70, t)


func _compute_season_weights(season_lower: String) -> void:
	_season_summer = 0.0
	_season_autumn = 0.0
	_season_winter = 0.0
	match season_lower:
		"summer":
			_season_summer = 1.0
		"autumn", "fall":
			_season_autumn = 1.0
		"winter":
			_season_winter = 1.0


func _get_crystal_emit_strength() -> float:
	return clampf(_dusk_amount * 0.72 + _night_amount * 1.22, 0.0, 1.28)


func _get_archival_parchment_tint() -> Color:
	var day_col := Color(0.96, 0.93, 0.85, 0.56)
	var dusk_col := Color(0.76, 0.63, 0.55, 0.52)
	var night_col := Color(0.30, 0.35, 0.48, 0.52)
	var c: Color = day_col.lerp(dusk_col, clampf(_dusk_amount, 0.0, 1.0))
	c = c.lerp(night_col, clampf(_night_amount, 0.0, 1.0))
	return c


func _get_locked_prop_tint() -> Color:
	var day_c := Color(0.95, 0.92, 0.86, 0.48)
	var dusk_c := Color(0.84, 0.76, 0.72, 0.46)
	var night_c := Color(0.60, 0.66, 0.80, 0.46)
	var c: Color = day_c.lerp(dusk_c, clampf(_dusk_amount, 0.0, 1.0))
	return c.lerp(night_c, clampf(_night_amount, 0.0, 1.0))


func _get_prop_shadow_color(sector_unlocked: bool) -> Color:
	var alpha: float = 0.30 if sector_unlocked else 0.14
	var day_c := Color(0.18, 0.11, 0.09, alpha)
	var dusk_c := Color(0.15, 0.10, 0.16, alpha * 1.08)
	var night_c := Color(0.06, 0.08, 0.14, alpha * 0.90)
	var c: Color = day_c.lerp(dusk_c, clampf(_dusk_amount, 0.0, 1.0))
	return c.lerp(night_c, clampf(_night_amount, 0.0, 1.0))


func _get_frontier_border_colors() -> Array[Color]:
	var day_main := Color(0.36, 0.25, 0.17, 0.88)
	var dusk_main := Color(0.28, 0.19, 0.20, 0.84)
	var night_main := Color(0.56, 0.62, 0.76, 0.68)
	var main_c: Color = day_main.lerp(dusk_main, clampf(_dusk_amount, 0.0, 1.0))
	main_c = main_c.lerp(night_main, clampf(_night_amount, 0.0, 1.0))
	var sh_c := Color(0.14, 0.10, 0.08, 0.44)
	return [main_c, sh_c]


func _apply_atmosphere_to_materials_and_frontiers() -> void:
	_atmo_gen += 1
	var copy_ext_lights: bool = (not _has_synced_lights) and (_external_grade_mat != null)
	var ext_sun: Variant = _external_grade_mat.get_shader_parameter("sun_dir") if copy_ext_lights else null
	var ext_lights: Variant = _external_grade_mat.get_shader_parameter("point_lights") if copy_ext_lights else null
	var ext_light_cnt: Variant = _external_grade_mat.get_shader_parameter("point_light_count") if copy_ext_lights else null

	for mat in _static_grade_mats:
		mat.set_shader_parameter("dusk_amount", _dusk_amount)
		mat.set_shader_parameter("night_amount", _night_amount)
		mat.set_shader_parameter("rain_amount", _rain_amount)
		mat.set_shader_parameter("season_summer", _season_summer)
		mat.set_shader_parameter("season_autumn", _season_autumn)
		mat.set_shader_parameter("season_winter", _season_winter)
		if ext_sun != null:
			mat.set_shader_parameter("sun_dir", ext_sun)
		if ext_lights != null:
			mat.set_shader_parameter("point_lights", ext_lights)
		if ext_light_cnt != null:
			mat.set_shader_parameter("point_light_count", ext_light_cnt)

	for plate in _slab_plates:
		if not plate.visible:
			continue
		if plate.ground_mat != null:
			plate.ground_mat.set_shader_parameter("dusk_amount", _dusk_amount)
			plate.ground_mat.set_shader_parameter("night_amount", _night_amount)
			plate.ground_mat.set_shader_parameter("rain_amount", _rain_amount)
			plate.ground_mat.set_shader_parameter("season_summer", _season_summer)
			plate.ground_mat.set_shader_parameter("season_autumn", _season_autumn)
			plate.ground_mat.set_shader_parameter("season_winter", _season_winter)
			if ext_sun != null:
				plate.ground_mat.set_shader_parameter("sun_dir", ext_sun)
			if ext_lights != null:
				plate.ground_mat.set_shader_parameter("point_lights", ext_lights)
			if ext_light_cnt != null:
				plate.ground_mat.set_shader_parameter("point_light_count", ext_light_cnt)
		if plate.water_mat != null:
			plate.water_mat.set_shader_parameter("time_sec", _water_time_sec)
			plate.water_mat.set_shader_parameter("dusk_amount", _dusk_amount)
			plate.water_mat.set_shader_parameter("night_amount", _night_amount)
			plate.water_mat.set_shader_parameter("rain_amount", _rain_amount)
			if ext_lights != null:
				plate.water_mat.set_shader_parameter("point_lights", ext_lights)
			if ext_light_cnt != null:
				plate.water_mat.set_shader_parameter("point_light_count", ext_light_cnt)
		plate.atmo_gen = _atmo_gen

	if _mat_rot_water != null:
		_mat_rot_water.set_shader_parameter("time_sec", _water_time_sec)
		_mat_rot_water.set_shader_parameter("dusk_amount", _dusk_amount)
		_mat_rot_water.set_shader_parameter("night_amount", _night_amount)
		_mat_rot_water.set_shader_parameter("rain_amount", _rain_amount)
		if ext_lights != null:
			_mat_rot_water.set_shader_parameter("point_lights", ext_lights)
		if ext_light_cnt != null:
			_mat_rot_water.set_shader_parameter("point_light_count", ext_light_cnt)

	var emit_str: float = _get_crystal_emit_strength()
	var emit_on: bool = emit_str > 0.02
	var emit_col := Color(0.82, 0.95, 1.0, clampf(emit_str * 0.44, 0.0, 0.54))
	var emit_locked := Color(0.75, 0.88, 0.98, clampf(emit_str * 0.16, 0.0, 0.22))
	var parch_col: Color = _get_archival_parchment_tint()
	var b_cols: Array[Color] = _get_frontier_border_colors()
	var locked_prop_col: Color = _get_locked_prop_tint()

	if _layer_parchment != null and _layer_parchment.self_modulate != parch_col:
		_layer_parchment.self_modulate = parch_col

	for rec in _chunks:
		if rec.emit_props != null:
			var next_emit_col: Color = emit_col if rec.was_unlocked else emit_locked
			var next_emit_vis: bool = rec.visible and emit_on and rec.emit_props.has_content()
			var emit_changed: bool = (rec.emit_props.draw_tint != next_emit_col) or (rec.emit_props.visible != next_emit_vis)
			rec.emit_props.draw_tint = next_emit_col
			rec.emit_props.visible = next_emit_vis
			if next_emit_vis and emit_changed:
				rec.emit_props.queue_redraw()
		if rec.props != null:
			var next_sc: Color = _get_prop_shadow_color(rec.was_unlocked)
			if rec.props.shadow_canvas.shadow_color != next_sc:
				rec.props.shadow_canvas.shadow_color = next_sc
				if rec.props.shadow_canvas.has_content():
					rec.props.shadow_canvas.queue_redraw()
			if not rec.was_unlocked:
				for sp in rec.props.sprites_root.get_children():
					var ci := sp as CanvasItem
					if ci.modulate != locked_prop_col:
						ci.modulate = locked_prop_col
		if rec.border != null:
			var b_changed: bool = (rec.border.border_color != b_cols[0]) or (rec.border.border_shadow != b_cols[1])
			if b_changed:
				rec.border.border_color = b_cols[0]
				rec.border.border_shadow = b_cols[1]
				if rec.border.visible:
					rec.border.queue_redraw()


# ============================================================================
# Chunk Lifecycle & Rebuilding
# ============================================================================

func _clear_layer_children(layer: Node2D) -> void:
	if layer == null:
		return
	for child in layer.get_children():
		layer.remove_child(child)
		child.free()


func _clear_chunks() -> void:
	if _layers_ready:
		_clear_layer_children(_layer_terrain)
		_clear_layer_children(_layer_rot_water)
		_clear_layer_children(_layer_fissures)
		_clear_layer_children(_layer_skirt)
		_clear_layer_children(_layer_parchment)
		_clear_layer_children(_layer_props)
		_clear_layer_children(_layer_emit_props)
		_clear_layer_children(_layer_unlock_fx)
		_clear_layer_children(_layer_border)
	_chunks.clear()
	_fissure_anchor_lookup.clear()
	_hill_anchor_lookup.clear()
	_used_slope_masks.clear()
	_max_height_seen = 1
	_visible_chunk_count = 0


func _is_continuous_slab_active() -> bool:
	return _loaded_slab_rot == _rot_index and not _slab_plates.is_empty()


func _update_terrain_mode_visibility() -> void:
	var use_slabs: bool = _is_continuous_slab_active()
	if _layer_slab_plates != null:
		_layer_slab_plates.visible = use_slabs
	if _layer_terrain != null:
		_layer_terrain.visible = not use_slabs
	if _layer_rot_water != null:
		_layer_rot_water.visible = not use_slabs
	if _layer_skirt != null:
		_layer_skirt.visible = not use_slabs
	var plate_vis: int = 0
	for plate in _slab_plates:
		var p_vis: bool = use_slabs and (not _has_cull_rect or plate.world_bounds.intersects(_last_cull_rect))
		plate.visible = p_vis
		if p_vis:
			_sync_plate_uniforms_if_stale(plate)
			plate_vis += 1
	_visible_slab_plate_count = plate_vis


func _detach_slab_plates() -> void:
	for plate in _slab_plates:
		if plate != null and is_instance_valid(plate):
			plate.detach_resources()
	if _layers_ready and _layer_slab_plates != null:
		_clear_layer_children(_layer_slab_plates)
	_slab_plates.clear()
	_water_slab_plates.clear()
	_visible_slab_plate_count = 0
	_loaded_slab_rot = -1


func _clear_slab_plates() -> void:
	_detach_slab_plates()
	_slab_surface_heights.clear()
	_slab_manifest.clear()
	_weather_manifest.clear()
	_trail_tex = null
	_wave_tex = null


func _resolve_slab_asset_path(raw_val: Variant) -> String:
	if raw_val == null:
		return ""
	var p: String = String(raw_val).strip_edges()
	if p.is_empty() or p == "<null>":
		return ""
	if p.begins_with("res://"):
		return p
	if p.begins_with("assets/"):
		return "res://" + p
	return ("res://assets/iso/tiles/atlantic/" if _atlantic() else CONTINENT_CHUNKS_DIR).path_join(p)


static func _read_json_dict(res_path: String) -> Dictionary:
	return IsoAssetIORef.load_json_dict(res_path)


func _atlantic() -> bool:
	return _grid != null and _grid.continent_layout == CityGrid.BiomeWorldGenRef.Sites.ATLANTIC


func _load_weather_bake_manifest() -> void:
	_weather_manifest.clear()
	_continent_global_max_dist = 52.0
	_continent_dist_scale = 4.0
	var parsed: Dictionary = _read_json_dict("res://assets/iso/weather_maps/atlantic/weather_bake_manifest.json" if _atlantic() else WEATHER_BAKE_MANIFEST)
	if parsed.is_empty():
		return
	_weather_manifest = parsed
	_continent_global_max_dist = maxf(1.0, float(_weather_manifest.get("continent_global_max_dist", 52.0)))
	_continent_dist_scale = maxf(0.25, float(_weather_manifest.get("continent_dist_scale", 4.0)))


func _load_slab_manifests() -> void:
	_load_weather_bake_manifest()
	_slab_manifest = _read_json_dict("res://assets/iso/tiles/atlantic/continent_slab_manifest.json" if _atlantic() else CONTINENT_SLAB_MANIFEST)


func _get_manifest_plates_for_rotation(rot_index: int) -> Array:
	var rot_key: String = str(IsoGridMathRef.normalize_rot(rot_index))
	var rots_v: Variant = _slab_manifest.get("rotations", null)
	if rots_v is Dictionary:
		var rot_arr: Variant = (rots_v as Dictionary).get(rot_key, null)
		if rot_arr is Array and not (rot_arr as Array).is_empty():
			return rot_arr as Array
	if rot_key == "0":
		var top_arr: Variant = _slab_manifest.get("plates", null)
		if top_arr is Array:
			return top_arr as Array
	return []


func _get_weather_plates_for_rotation(rot_index: int) -> Dictionary:
	var rot_key: String = str(IsoGridMathRef.normalize_rot(rot_index))
	var g_max: float = _continent_global_max_dist
	var d_scale: float = _continent_dist_scale
	var raw_plates: Variant = null

	var cont_rots_v: Variant = _weather_manifest.get("continent_rotations", null)
	if cont_rots_v is Dictionary and (cont_rots_v as Dictionary).has(rot_key):
		var rot_entry_v: Variant = (cont_rots_v as Dictionary).get(rot_key, null)
		if rot_entry_v is Dictionary:
			var rot_d: Dictionary = rot_entry_v as Dictionary
			g_max = maxf(1.0, float(rot_d.get("global_max_dist", rot_d.get("continent_global_max_dist", g_max))))
			d_scale = maxf(0.25, float(rot_d.get("dist_scale", rot_d.get("continent_dist_scale", d_scale))))
			raw_plates = rot_d.get("plates", null)

	if raw_plates == null and rot_key == "0":
		raw_plates = _weather_manifest.get("plates", null)
		if raw_plates == null:
			var top_cont_v: Variant = _weather_manifest.get("continent", null)
			if top_cont_v is Dictionary:
				raw_plates = (top_cont_v as Dictionary).get("plates", null)

	var out_plates: Dictionary = {}
	if raw_plates is Dictionary:
		for k in (raw_plates as Dictionary).keys():
			var item_v: Variant = (raw_plates as Dictionary)[k]
			if item_v is Dictionary:
				var item_d: Dictionary = item_v as Dictionary
				out_plates[String(k)] = item_d
				if item_d.has("tx") and item_d.has("ty"):
					out_plates["c%d_%d" % [int(item_d["tx"]), int(item_d["ty"])]] = item_d
	elif raw_plates is Array:
		for item_v in (raw_plates as Array):
			if item_v is Dictionary:
				var item_d: Dictionary = item_v as Dictionary
				var pk: String = "c%d_%d" % [int(item_d.get("tx", 0)), int(item_d.get("ty", 0))]
				out_plates[pk] = item_d
				var pid: String = String(item_d.get("id", ""))
				if not pid.is_empty():
					out_plates[pid] = item_d

	return {
		"plates": out_plates,
		"global_max_dist": g_max,
		"dist_scale": d_scale,
	}


func _load_slab_plates_for_rotation(rot_index: int) -> void:
	const Basins := CityGrid.BiomeWorldGenRef.Atlantic.Wonders
	var amazon_active := _atlantic() and _grid.relief_version >= Basins.Channels.VERSION
	var headwaters := _atlantic() and _grid.relief_version >= Basins.Headwaters.VERSION
	if headwaters != (floodplain.survey == Basins.River):
		floodplain.release_mirror()
		floodplain.clear()
		floodplain = preload("res://scripts/iso/iso_mississippi.gd").new(headwaters)
	var full := _atlantic() and _grid.relief_version >= Basins.VERSION
	if full != (gorge.survey == Basins.Canyon):
		gorge.release_mirror()
		gorge = preload("res://scripts/iso/iso_grand_canyon.gd").new(full)
	var falls_site := Basins.SouthernFalls if amazon_active else (Basins.Falls if full else CityGrid.BiomeWorldGenRef.Atlantic.Iguazu)
	if falls.survey != falls_site:
		falls.release_mirror()
		falls.clear()
		falls = preload("res://scripts/iso/iso_iguazu.gd").new(falls_site)
	if not _atlantic() and (_grid_w != 96 or _grid_h != 96):
		_detach_slab_plates()
		return
	var norm_rot: int = IsoGridMathRef.normalize_rot(rot_index)
	if _loaded_slab_rot == norm_rot and not _slab_plates.is_empty():
		return
	if _slab_manifest.is_empty():
		_load_slab_manifests()

	var plates_arr: Array = _get_manifest_plates_for_rotation(norm_rot)
	if plates_arr.is_empty():
		return
	_detach_slab_plates()

	var w_info: Dictionary = _get_weather_plates_for_rotation(norm_rot)
	var weather_plates: Dictionary = w_info.get("plates", {}) as Dictionary
	var rot_global_max_dist: float = maxf(1.0, float(w_info.get("global_max_dist", _continent_global_max_dist)))
	var rot_dist_scale: float = maxf(0.25, float(w_info.get("dist_scale", _continent_dist_scale)))

	var has_tr: float = 1.0 if _trail_tex != null else 0.0
	var has_wv: float = 1.0 if _wave_tex != null else 0.0
	var expected_count: int = 0
	var channels: Dictionary = {}
	if _grid.continent_layout == CityGrid.BiomeWorldGenRef.Sites.CURRENT:
		var chart: Dictionary = CityGrid.BiomeWorldGenRef.Sites.waterways()
		channels = chart.get("views",{}).get(str(norm_rot),{})

	if _atlantic() and _grid.relief_version >= CityGrid.BiomeWorldGenRef.Atlantic.Fjord.VERSION:
		plates_arr = plates_arr.duplicate()
		const Plates := preload("res://scripts/iso/iso_atlantic_plates.gd")
		const Atlantic := CityGrid.BiomeWorldGenRef.Atlantic
		Plates.select_plates(plates_arr, weather_plates, norm_rot, Atlantic.Fjord, "fjord")
		if _grid.relief_version >= Atlantic.Iberia.VERSION:
			Plates.select_plates(plates_arr, weather_plates, norm_rot, Atlantic.Iberia, "iberia")
		if _grid.relief_version >= Atlantic.Wonders.VERSION:
			Plates.select_plates(plates_arr, weather_plates, norm_rot, Atlantic.Wonders, "wonders")
			if headwaters:
				Plates.select_plates(plates_arr, weather_plates, norm_rot, Basins.Headwaters, "andes")
				if amazon_active:
					Plates.select_plates(plates_arr, weather_plates, norm_rot, Basins.Channels, "amazon")
					if _grid.relief_version >= Atlantic.Brook.VERSION:
						Plates.select_plates(plates_arr, weather_plates, norm_rot, Atlantic.Brook, "alder_brook")
					if _grid.relief_version >= Atlantic.Vale.VERSION:
						Plates.select_plates(plates_arr, weather_plates, norm_rot, Atlantic.Vale, "willow_vale")
					if _grid.relief_version >= Atlantic.Saltwind.VERSION:
						Plates.select_plates(plates_arr, weather_plates, norm_rot, Atlantic.Saltwind, "saltwind")
			elif _grid.relief_version >= Atlantic.Wonders.Floodplain.VERSION:
				Plates.select_plates(plates_arr, weather_plates, norm_rot, Atlantic.Wonders.Floodplain, "mississippi")
		else:
			if _grid.relief_version >= Atlantic.GrandCanyon.VERSION:
				Plates.select_plates(plates_arr, weather_plates, norm_rot, Atlantic.GrandCanyon, "grand_canyon")
			if _grid.relief_version >= Atlantic.Iguazu.VERSION:
				Plates.select_plates(plates_arr, weather_plates, norm_rot, Atlantic.Iguazu, "iguazu")

	var batch := PlateBatch.new() if _atlantic() and OS.get_processor_count() >= 4 else null
	for plate_index in plates_arr.size():
		if batch != null and plate_index % PlateBatch.PLATES == 0:
			batch.prepare(plates_arr, weather_plates, plate_index, _resolve_slab_asset_path)
		var item: Variant = plates_arr[plate_index]
		if not (item is Dictionary):
			continue
		expected_count += 1
		var pd: Dictionary = item as Dictionary
		var key := "c%d_%d" % [pd.tx,pd.ty]
		var stem := String(channels.get(key,""))
		if not stem.is_empty():
			# Copy just the affected entries. Old towns still reference the
			# original plate and winter masks even on the very same seed.
			pd = pd.duplicate()
			pd.has_water = true
			var base := "res://assets/iso/tiles/floodplain/" + stem
			for which: String in ["ground","ground_n","river_bed","river_mask"]:
				pd[which] = base + "_" + which + ".png"
		var ground_path: String = _resolve_slab_asset_path(pd.get("ground", null))
		if ground_path.is_empty():
			continue
		var ground_tex: Texture2D = _load_image_tex(ground_path, norm_rot == 0, Image.FORMAT_RGBA8, batch)
		if ground_tex == null:
			continue
		var ground_n_path: String = _resolve_slab_asset_path(pd.get("ground_n", null))
		var ground_n_tex: Texture2D = _load_image_tex(ground_n_path, norm_rot == 0, Image.FORMAT_RGBA8, batch) if not ground_n_path.is_empty() else null

		var tx: int = int(pd.get("tx", 0))
		var ty: int = int(pd.get("ty", 0))
		var plate_key: String = "c%d_%d" % [tx, ty]
		var w_pd: Dictionary = weather_plates.get(plate_key, {}) if (weather_plates.get(plate_key, null) is Dictionary) else {}
		if not stem.is_empty():
			w_pd = w_pd.duplicate()
			var frozen := "res://assets/iso/weather_maps/floodplain/" + stem
			w_pd["snow_map"] = frozen + "_snow_map.png"
			w_pd["ice_map"] = frozen + "_ice_map.png"
		var wx: float = float(pd.get("world_x", 0.0))
		var wy: float = float(pd.get("world_y", 0.0))
		var pw: float = float(pd.get("w", ground_tex.get_width()))
		var ph: float = float(pd.get("h", ground_tex.get_height()))
		var has_water: bool = bool(pd.get("has_water", false))

		var plate := _SlabPlateNode.new()
		plate.name = "SlabPlate_r%d_%d_%d" % [norm_rot, tx, ty]
		plate.plate_id = plate_key if norm_rot == 0 else ("r%d_%s" % [norm_rot, plate_key])
		plate.rot_index = norm_rot
		plate.tx = tx
		plate.ty = ty
		plate.position = Vector2(wx, wy)
		plate.world_bounds = Rect2(wx, wy, pw, ph)
		plate.has_water = has_water
		plate.ground_path = ground_path
		plate.ground_n_path = ground_n_path

		if has_water:
			var rbed_path: String = _resolve_slab_asset_path(pd.get("river_bed", null))
			var rmask_path: String = _resolve_slab_asset_path(pd.get("river_mask", null))
			var rbed_tex: Texture2D = _load_image_tex(rbed_path, norm_rot == 0, Image.FORMAT_RGBA8, batch) if not rbed_path.is_empty() else null
			var rmask_tex: Texture2D = _load_image_tex(rmask_path, norm_rot == 0, Image.FORMAT_LA8, batch) if not rmask_path.is_empty() else null
			plate.river_mask_tex = rmask_tex
			plate.river_mask_path = rmask_path

			if rbed_tex != null:
				var rbed_sp := Sprite2D.new()
				rbed_sp.name = "RiverBed"
				rbed_sp.centered = false
				rbed_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				rbed_sp.texture = rbed_tex
				rbed_sp.material = _mat_slab_river_bed
				plate.add_child(rbed_sp)
				plate.river_bed_sprite = rbed_sp

			if rmask_tex != null and _shader_water_refl != null:
				var ice_path: String = _resolve_slab_asset_path(w_pd.get("ice_map", ""))
				var ice_tex: Texture2D = _load_image_tex(ice_path, norm_rot == 0, Image.FORMAT_RGBA8, batch) if not ice_path.is_empty() else null
				var g_max_d: float = maxf(1.0, float(w_pd.get("global_max_dist", rot_global_max_dist)))
				var d_scale: float = maxf(0.25, float(w_pd.get("dist_scale", rot_dist_scale)))
				plate.ice_map_tex = ice_tex
				plate.ice_map_path = ice_path
				plate.ice_max_dist = g_max_d
				plate.ice_dist_scale = d_scale

				var wmat := ShaderMaterial.new()
				wmat.shader = _shader_water_refl
				wmat.set_shader_parameter("river_mask", rmask_tex)
				wmat.set_shader_parameter("canvas_size", Vector2(pw, ph))
				wmat.set_shader_parameter("water_world_remap", 0.0)
				wmat.set_shader_parameter("water_logical_mode", 0.0)
				wmat.set_shader_parameter("water_rot_index", 0)
				wmat.set_shader_parameter("water_y_offset", 0.0)
				wmat.set_shader_parameter("has_reflection", 0.0)
				wmat.set_shader_parameter("time_sec", _water_time_sec)
				wmat.set_shader_parameter("dusk_amount", _dusk_amount)
				wmat.set_shader_parameter("night_amount", _night_amount)
				wmat.set_shader_parameter("rain_amount", _rain_amount)
				wmat.set_shader_parameter("wind_strength", _water_wind_strength)
				wmat.set_shader_parameter("wind_dir", _water_wind_dir)
				wmat.set_shader_parameter("wind_wave_phase", _water_wind_wave_phase)
				wmat.set_shader_parameter("has_ice_map", 1.0 if ice_tex != null else 0.0)
				if ice_tex != null:
					wmat.set_shader_parameter("ice_map", ice_tex)
				wmat.set_shader_parameter("ice_max_dist", g_max_d)
				wmat.set_shader_parameter("ice_dist_scale", d_scale)
				wmat.set_shader_parameter("freeze_amount", _ice_freeze)
				wmat.set_shader_parameter("ice_snow_stage", _ice_snow_stage)
				wmat.set_shader_parameter("has_wave", has_wv)
				if _wave_tex != null:
					wmat.set_shader_parameter("wave_tex", _wave_tex)
					wmat.set_shader_parameter("wave_origin", _wave_origin)
					wmat.set_shader_parameter("wave_size", _wave_size)
				# Seed point lights & golden lantern shimmer immediately on freshly built plates (E-08).
				if _has_synced_lights:
					wmat.set_shader_parameter("point_light_count", _last_light_count)
					if _last_light_count > 0 and not _last_point_lights.is_empty():
						wmat.set_shader_parameter("point_lights", _last_point_lights)
					if not _last_water_shimmer.is_empty():
						wmat.set_shader_parameter("water_shimmer_anchors", _last_water_shimmer)
					wmat.set_shader_parameter("water_shimmer_count", _last_shimmer_count)
				elif _external_grade_mat != null:
					var init_lc: Variant = _external_grade_mat.get_shader_parameter("point_light_count")
					var init_pl: Variant = _external_grade_mat.get_shader_parameter("point_lights")
					if init_lc != null:
						wmat.set_shader_parameter("point_light_count", init_lc)
					if init_pl != null:
						wmat.set_shader_parameter("point_lights", init_pl)
				var wsp := Sprite2D.new()
				wsp.name = "WaterReflection"
				wsp.centered = false
				wsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				wsp.texture = rmask_tex
				wsp.material = wmat
				plate.add_child(wsp)
				plate.water_sprite = wsp
				plate.water_mat = wmat

		var snow_path: String = _resolve_slab_asset_path(w_pd.get("snow_map", ""))
		var snow_tex: Texture2D = _load_image_tex(snow_path, norm_rot == 0, Image.FORMAT_RG8, batch) if not snow_path.is_empty() else null
		plate.snow_map_tex = snow_tex
		plate.snow_map_path = snow_path

		var gmat: ShaderMaterial = _make_sub_grade_mat(_external_grade_mat, ground_n_tex, null)
		if gmat != null:
			gmat.set_shader_parameter("ground_finish", true)
			gmat.set_shader_parameter("snow_world_remap", 0.0)
			gmat.set_shader_parameter("snow_rot_index", 0)
			gmat.set_shader_parameter("dusk_amount", _dusk_amount)
			gmat.set_shader_parameter("night_amount", _night_amount)
			gmat.set_shader_parameter("rain_amount", _rain_amount)
			gmat.set_shader_parameter("season_summer", _season_summer)
			gmat.set_shader_parameter("season_autumn", _season_autumn)
			gmat.set_shader_parameter("season_winter", _season_winter)
			gmat.set_shader_parameter("has_snow_map", 1.0 if snow_tex != null else 0.0)
			if snow_tex != null:
				gmat.set_shader_parameter("snow_map", snow_tex)
			gmat.set_shader_parameter("snow_stage", _snow_stage_ground)
			gmat.set_shader_parameter("winter_cool", _winter_cool)
			gmat.set_shader_parameter("has_trail", has_tr)
			if _trail_tex != null:
				gmat.set_shader_parameter("trail_tex", _trail_tex)
				gmat.set_shader_parameter("trail_origin", _trail_origin)
				gmat.set_shader_parameter("trail_size", _trail_size)
			if _has_synced_lights:
				gmat.set_shader_parameter("sun_dir", _last_sun_dir)
				gmat.set_shader_parameter("point_light_count", _last_light_count)
				if _last_light_count > 0 and not _last_point_lights.is_empty():
					gmat.set_shader_parameter("point_lights", _last_point_lights)
		var gsp := Sprite2D.new()
		gsp.name = "Ground"
		gsp.centered = false
		gsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		gsp.texture = _make_canvas_tex(ground_tex, ground_n_tex)
		gsp.material = gmat
		plate.add_child(gsp)
		plate.ground_sprite = gsp
		plate.ground_mat = gmat

		_layer_slab_plates.add_child(plate)
		_slab_plates.append(plate)
		if plate.water_mat != null:
			_water_slab_plates.append(plate)

	if expected_count > 0 and _slab_plates.size() == expected_count:
		_loaded_slab_rot = norm_rot
	else:
		_detach_slab_plates()


func _build_rot_water_ice_map() -> void:
	_tex_rot_ice_map = null
	_rot_ice_max_dist = _continent_global_max_dist
	_rot_ice_dist_scale = _continent_dist_scale
	if _grid == null or _grid_w <= 0 or _grid_h <= 0:
		return

	if _atlantic() and _is_continuous_slab_active():
		return # Each continuous plate already carries its own ice field.

	# High-resolution sub-tile 4x4 logical Chamfer-Euclidean distance field (384x384 for 96x96 Continent)
	# so rotated river ice creeps smoothly & organically inward from banks with zero checkerboard blocks!
	const SUB: int = 4
	var sw: int = _grid_w * SUB
	var sh: int = _grid_h * SUB
	var total: int = sw * sh
	var is_riv := PackedByteArray()
	is_riv.resize(total)
	is_riv.fill(0)
	var river_sub_count: int = 0

	for gz in range(_grid_h):
		var by0: int = gz * SUB
		for gx in range(_grid_w):
			if _grid.get_terrain(gx, gz) == CityGrid.TERRAIN_RIVER:
				var bx0: int = gx * SUB
				for oy in range(SUB):
					var row_i: int = (by0 + oy) * sw + bx0
					for ox in range(SUB):
						is_riv[row_i + ox] = 1
				river_sub_count += SUB * SUB

	if river_sub_count == 0:
		return

	# Exact O(N) 2-pass 8-neighbor Chamfer-Euclidean distance transform (ortho=10, diag=14).
	const INF_D: int = 999999
	var dist := PackedInt32Array()
	dist.resize(total)
	for sy in range(sh):
		var row_off: int = sy * sw
		var on_y_edge: bool = (sy == 0 or sy == sh - 1)
		for sx in range(sw):
			var idx: int = row_off + sx
			if is_riv[idx] == 0:
				dist[idx] = 0
			elif on_y_edge or sx == 0 or sx == sw - 1:
				dist[idx] = 10
			else:
				dist[idx] = INF_D

	# Forward scan (top-left -> bottom-right)
	for sy in range(sh):
		var row_off: int = sy * sw
		var has_up: bool = sy > 0
		for sx in range(sw):
			var idx: int = row_off + sx
			if is_riv[idx] == 0:
				continue
			var d: int = dist[idx]
			if sx > 0:
				var dl: int = dist[idx - 1] + 10
				if dl < d:
					d = dl
			if has_up:
				var up: int = idx - sw
				var du: int = dist[up] + 10
				if du < d:
					d = du
				if sx > 0:
					var dul: int = dist[up - 1] + 14
					if dul < d:
						d = dul
				if sx < sw - 1:
					var dur: int = dist[up + 1] + 14
					if dur < d:
						d = dur
			dist[idx] = d

	# Backward scan (bottom-right -> top-left)
	var max_chamfer: int = 10
	for sy in range(sh - 1, -1, -1):
		var row_off: int = sy * sw
		var has_dn: bool = sy < sh - 1
		for sx in range(sw - 1, -1, -1):
			var idx: int = row_off + sx
			if is_riv[idx] == 0:
				continue
			var d: int = dist[idx]
			if sx < sw - 1:
				var dr: int = dist[idx + 1] + 10
				if dr < d:
					d = dr
			if has_dn:
				var dn: int = idx + sw
				var dd: int = dist[dn] + 10
				if dd < d:
					d = dd
				if sx < sw - 1:
					var ddr: int = dist[dn + 1] + 14
					if ddr < d:
						d = ddr
				if sx > 0:
					var ddl: int = dist[dn - 1] + 14
					if ddl < d:
						d = ddl
			dist[idx] = d
			if d > max_chamfer:
				max_chamfer = d

	# Perpendicular 2:1 iso width of 1 sub-cell at SUB=4 is (256 / sqrt(320)) / 4 = 3.5777 px.
	const STEP_PX: float = 3.578
	var max_dist_px: float = maxf(14.0, float(max_chamfer) * 0.1 * STEP_PX)
	var dist_scale: float = clampf(248.0 / max_dist_px, 0.5, maxf(1.0, _continent_dist_scale))
	_rot_ice_max_dist = max_dist_px
	_rot_ice_dist_scale = dist_scale

	var img: Image = Image.create(sw, sh, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for sy in range(sh):
		var row_off: int = sy * sw
		for sx in range(sw):
			var idx: int = row_off + sx
			if is_riv[idx] == 0:
				continue
			var d_px: float = maxf(0.5, (float(dist[idx]) * 0.1 - 0.5) * STEP_PX)
			var r_byte: int = clampi(roundi(d_px * dist_scale), 1, 255)
			img.set_pixel(sx, sy, Color8(r_byte, 2, 0, 255))
	_tex_rot_ice_map = ImageTexture.create_from_image(img)


func _sync_rotated_water_material_all() -> void:
	if _mat_rot_water == null:
		return
	var has_ice: float = 1.0 if _tex_rot_ice_map != null else 0.0
	_mat_rot_water.set_shader_parameter("water_logical_mode", 1.0)
	_mat_rot_water.set_shader_parameter("water_world_remap", 0.0)
	_mat_rot_water.set_shader_parameter("water_rot_index", _rot_index)
	_mat_rot_water.set_shader_parameter("water_grid_size", Vector2(float(maxi(1, _grid_w)), float(maxi(1, _grid_h))))
	_mat_rot_water.set_shader_parameter("water_y_offset", 8.0)
	_mat_rot_water.set_shader_parameter("has_reflection", 0.0)
	_mat_rot_water.set_shader_parameter("canvas_size", Vector2(float(maxi(1, _grid_w)) * TILE_W, float(maxi(1, _grid_h)) * TILE_H))
	_mat_rot_water.set_shader_parameter("has_ice_map", has_ice)
	if _tex_rot_ice_map != null:
		_mat_rot_water.set_shader_parameter("river_mask", _tex_rot_ice_map)
		_mat_rot_water.set_shader_parameter("ice_map", _tex_rot_ice_map)
	_mat_rot_water.set_shader_parameter("ice_max_dist", _rot_ice_max_dist)
	_mat_rot_water.set_shader_parameter("ice_dist_scale", _rot_ice_dist_scale)
	_mat_rot_water.set_shader_parameter("freeze_amount", _ice_freeze)
	_mat_rot_water.set_shader_parameter("ice_snow_stage", _ice_snow_stage)
	_mat_rot_water.set_shader_parameter("time_sec", _water_time_sec)
	_mat_rot_water.set_shader_parameter("dusk_amount", _dusk_amount)
	_mat_rot_water.set_shader_parameter("night_amount", _night_amount)
	_mat_rot_water.set_shader_parameter("rain_amount", _rain_amount)
	_mat_rot_water.set_shader_parameter("wind_strength", _water_wind_strength)
	_mat_rot_water.set_shader_parameter("wind_dir", _water_wind_dir)
	_mat_rot_water.set_shader_parameter("wind_wave_phase", _water_wind_wave_phase)
	_mat_rot_water.set_shader_parameter("has_wave", 1.0 if _wave_tex != null else 0.0)
	if _wave_tex != null:
		_mat_rot_water.set_shader_parameter("wave_tex", _wave_tex)
		_mat_rot_water.set_shader_parameter("wave_origin", _wave_origin)
		_mat_rot_water.set_shader_parameter("wave_size", _wave_size)
	if _has_synced_lights:
		_mat_rot_water.set_shader_parameter("point_light_count", _last_light_count)
		if _last_light_count > 0 and not _last_point_lights.is_empty():
			_mat_rot_water.set_shader_parameter("point_lights", _last_point_lights)
		if not _last_water_shimmer.is_empty():
			_mat_rot_water.set_shader_parameter("water_shimmer_anchors", _last_water_shimmer)
		_mat_rot_water.set_shader_parameter("water_shimmer_count", _last_shimmer_count)


func _build_slab_surface_heights() -> void:
	_slab_surface_heights.clear()
	if _grid == null or not _has_grid_corner_api:
		return
	var vw: int = _grid_w + 1
	var vh: int = _grid_h + 1
	var vcount: int = vw * vh
	_slab_surface_heights.resize(vcount)
	var touches_ravine := PackedByteArray()
	var touches_river := PackedByteArray()
	touches_ravine.resize(vcount)
	touches_river.resize(vcount)
	touches_ravine.fill(0)
	touches_river.fill(0)

	for vz in range(vh):
		var row_off: int = vz * vw
		for vx in range(vw):
			_slab_surface_heights[row_off + vx] = clampi(int(_grid.call("get_corner_height", vx, vz)), 0, MAX_HEIGHT)

	for gz in range(_grid_h):
		var r0: int = gz * vw
		var r1: int = (gz + 1) * vw
		for gx in range(_grid_w):
			var terr: String = _grid.get_terrain(gx, gz)
			if terr == TERRAIN_RAVINE_STR:
				touches_ravine[r0 + gx] = 1
				touches_ravine[r0 + gx + 1] = 1
				touches_ravine[r1 + gx] = 1
				touches_ravine[r1 + gx + 1] = 1
			elif terr == CityGrid.TERRAIN_RIVER:
				touches_river[r0 + gx] = 1
				touches_river[r0 + gx + 1] = 1
				touches_river[r1 + gx] = 1
				touches_river[r1 + gx + 1] = 1

	# Match build_iso_continent_slabs.lua: lift ONLY river-locked h=0 vertices to h=1 terrace
	# so archival parchment, dashed frontiers, and props sit 0.0px flush on rot=0 continuous plates.
	for i in range(vcount):
		if _slab_surface_heights[i] == 0 and touches_river[i] != 0 and touches_ravine[i] == 0:
			_slab_surface_heights[i] = 1


func _get_active_surface_corners(gx: int, gz: int, raw_corners: Vector4i) -> Vector4i:
	if not _is_continuous_slab_active():
		return raw_corners
	var vw: int = _grid_w + 1
	if _slab_surface_heights.size() != vw * (_grid_h + 1):
		return raw_corners
	var r0: int = gz * vw
	var r1: int = (gz + 1) * vw
	return Vector4i(
		int(_slab_surface_heights[r0 + gx]),
		int(_slab_surface_heights[r0 + gx + 1]),
		int(_slab_surface_heights[r1 + gx + 1]),
		int(_slab_surface_heights[r1 + gx])
	)


static func _mask_from_rotated_corners(rc: Vector4i) -> int:
	var mn: int = mini(mini(rc.x, rc.y), mini(rc.z, rc.w))
	var m: int = (1 if rc.x > mn else 0) \
		| (2 if rc.y > mn else 0) \
		| (4 if rc.z > mn else 0) \
		| (8 if rc.w > mn else 0)
	return clampi(m, 0, 14)


func _detect_sloped_zero_tiles() -> void:
	_has_sloped_zero_tiles = _has_grid_corner_api


func _refresh_multi_tile_prop_lookups() -> void:
	_fissure_anchor_lookup.clear()
	_hill_anchor_lookup.clear()
	if _grid == null:
		return
	if _grid.has_method("get_all_canyon_fissures"):
		var all_f: Variant = _grid.call("get_all_canyon_fissures")
		if all_f is Array:
			for item in (all_f as Array):
				if item is Dictionary:
					var d: Dictionary = item as Dictionary
					var key := Vector2i(int(d.get("gx", -1)), int(d.get("gz", -1)))
					if key.x >= 0 and key.y >= 0:
						_fissure_anchor_lookup[key] = d
	if _grid.has_method("get_all_canyon_hills"):
		var all_h: Variant = _grid.call("get_all_canyon_hills")
		if all_h is Array:
			for item in (all_h as Array):
				if item is Dictionary:
					var d: Dictionary = item as Dictionary
					var key := Vector2i(int(d.get("gx", -1)), int(d.get("gz", -1)))
					if key.x >= 0 and key.y >= 0:
						_hill_anchor_lookup[key] = d


func _rebuild_all_chunks() -> void:
	_refresh_multi_tile_prop_lookups()
	_used_slope_masks.clear()
	_max_height_seen = 1
	for rec in _chunks:
		rec.dirty = true
		_rebuild_chunk(rec)
	_reorder_layer_children_for_rotation()
	_recompute_continent_bounds()
	var emit_on: bool = _get_crystal_emit_strength() > 0.02
	var vis_c: int = 0
	for rec in _chunks:
		_apply_chunk_visibility(rec, rec.visible, emit_on)
		if rec.visible:
			vis_c += 1
	_visible_chunk_count = vis_c


func _ensure_terrain_canvas(rec: _ChunkRecord, terrain_tex: Texture2D) -> _ChunkTerrainCanvas:
	if rec.terrain != null:
		rec.terrain.texture_ref = terrain_tex
		rec.terrain.material = _mat_terrain
		return rec.terrain
	var c := _ChunkTerrainCanvas.new()
	c.name = "T_%d_%d" % [rec.sx, rec.sy]
	c.texture_ref = terrain_tex
	c.material = _mat_terrain
	_layer_terrain.add_child(c)
	rec.terrain = c
	return c


func _ensure_rot_water_canvas(rec: _ChunkRecord, terrain_tex: Texture2D) -> _ChunkTerrainCanvas:
	if rec.rot_water != null:
		rec.rot_water.texture_ref = terrain_tex
		rec.rot_water.material = _mat_rot_water
		return rec.rot_water
	var c := _ChunkTerrainCanvas.new()
	c.name = "RW_%d_%d" % [rec.sx, rec.sy]
	c.texture_ref = terrain_tex
	c.material = _mat_rot_water
	_layer_rot_water.add_child(c)
	rec.rot_water = c
	return c


func _ensure_tile_canvas(layer: Node2D, existing: _ChunkTileCanvas, tex: Texture2D, mat: Material, cell_sz: Vector2, cname: String) -> _ChunkTileCanvas:
	if existing != null:
		existing.texture_ref = tex
		existing.material = mat
		existing.cell_size = cell_sz
		return existing
	var c := _ChunkTileCanvas.new()
	c.name = cname
	c.texture_ref = tex
	c.material = mat
	c.cell_size = cell_sz
	layer.add_child(c)
	return c


func _ensure_prop_container(rec: _ChunkRecord, sector_unlocked: bool) -> _ChunkPropContainer:
	var sh_col: Color = _get_prop_shadow_color(sector_unlocked)
	if rec.props != null:
		rec.props.shadow_canvas.shadow_color = sh_col
		return rec.props
	var pc := _ChunkPropContainer.new()
	pc.name = "PR_%d_%d" % [rec.sx, rec.sy]
	pc.shadow_canvas.shadow_color = sh_col
	_layer_props.add_child(pc)
	rec.props = pc
	return pc


func _ensure_parchment_canvas(rec: _ChunkRecord) -> _ChunkSlopedParchmentCanvas:
	if rec.parchment != null:
		rec.parchment.parchment_sloped_tex = _tex_parchment_sloped
		rec.parchment.fallback_ground_tex = _tex_ground_albedo
		return rec.parchment
	var pc := _ChunkSlopedParchmentCanvas.new()
	pc.name = "P_%d_%d" % [rec.sx, rec.sy]
	pc.parchment_sloped_tex = _tex_parchment_sloped
	pc.fallback_ground_tex = _tex_ground_albedo
	_layer_parchment.add_child(pc)
	rec.parchment = pc
	return pc


func _ensure_unlock_parchment(rec: _ChunkRecord) -> _ChunkSlopedParchmentCanvas:
	if rec.unlock_group == null:
		var cg := CanvasGroup.new()
		cg.name = "UnlockGroup_%d_%d" % [rec.sx, rec.sy]
		cg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cg.use_mipmaps = false
		cg.self_modulate = _get_archival_parchment_tint()
		_layer_unlock_fx.add_child(cg)
		rec.unlock_group = cg
	if rec.unlock_parchment == null:
		var pc := _ChunkSlopedParchmentCanvas.new()
		pc.name = "UnlockParch_%d_%d" % [rec.sx, rec.sy]
		pc.parchment_sloped_tex = _tex_parchment_sloped
		pc.fallback_ground_tex = _tex_ground_albedo
		rec.unlock_group.add_child(pc)
		rec.unlock_parchment = pc
	else:
		rec.unlock_parchment.parchment_sloped_tex = _tex_parchment_sloped
		rec.unlock_parchment.fallback_ground_tex = _tex_ground_albedo
	return rec.unlock_parchment


func _ensure_border_canvas(rec: _ChunkRecord) -> _ChunkBorderCanvas:
	var b_cols: Array[Color] = _get_frontier_border_colors()
	if rec.border != null:
		rec.border.border_color = b_cols[0]
		rec.border.border_shadow = b_cols[1]
		return rec.border
	var bc := _ChunkBorderCanvas.new()
	bc.name = "Border_%d_%d" % [rec.sx, rec.sy]
	bc.border_color = b_cols[0]
	bc.border_shadow = b_cols[1]
	_layer_border.add_child(bc)
	rec.border = bc
	return bc


func _apply_chunk_visibility(rec: _ChunkRecord, is_vis: bool, emit_on: bool) -> void:
	if rec.terrain != null: rec.terrain.visible = is_vis and rec.terrain.has_content()
	if rec.rot_water != null: rec.rot_water.visible = is_vis and rec.rot_water.has_content()
	if rec.fissures != null: rec.fissures.visible = is_vis and rec.fissures.has_content()
	if rec.skirt != null: rec.skirt.visible = is_vis and rec.skirt.has_content()
	if rec.parchment != null: rec.parchment.visible = is_vis and rec.parchment.has_content()
	if rec.props != null: rec.props.visible = is_vis and rec.props.has_content()
	if rec.emit_props != null: rec.emit_props.visible = is_vis and emit_on and rec.emit_props.has_content()
	if rec.unlock_group != null:
		rec.unlock_group.visible = is_vis and rec.unlock_fx_t > 0.0 and rec.unlock_parchment != null and rec.unlock_parchment.has_content()
	if rec.border != null: rec.border.visible = is_vis and rec.border.has_content()


func _reorder_layer_children_for_rotation() -> void:
	if _chunks.is_empty():
		return
	var ordered: Array[_ChunkRecord] = _chunks.duplicate()
	ordered.sort_custom(func(a: _ChunkRecord, b: _ChunkRecord) -> bool:
		var ra: Vector2i = IsoGridMathRef.logical_to_rotated(Vector2i(a.sx, a.sy), _sector_cols, _sector_rows, _rot_index)
		var rb: Vector2i = IsoGridMathRef.logical_to_rotated(Vector2i(b.sx, b.sy), _sector_cols, _sector_rows, _rot_index)
		var da: int = ra.x + ra.y
		var db: int = rb.x + rb.y
		if da != db:
			return da < db
		return ra.x < rb.x
	)

	var idx_map: Dictionary = {}
	for rec in ordered:
		_move_if_valid(_layer_terrain, rec.terrain, idx_map)
		_move_if_valid(_layer_rot_water, rec.rot_water, idx_map)
		_move_if_valid(_layer_fissures, rec.fissures, idx_map)
		_move_if_valid(_layer_skirt, rec.skirt, idx_map)
		_move_if_valid(_layer_parchment, rec.parchment, idx_map)
		_move_if_valid(_layer_props, rec.props, idx_map)
		_move_if_valid(_layer_emit_props, rec.emit_props, idx_map)
		_move_if_valid(_layer_border, rec.border, idx_map)


static func _move_if_valid(layer: Node2D, child: Node2D, idx_map: Dictionary) -> void:
	if layer == null or child == null:
		return
	var k: int = layer.get_instance_id()
	var i: int = int(idx_map.get(k, 0))
	layer.move_child(child, i)
	idx_map[k] = i + 1


func _recompute_continent_bounds() -> void:
	if _chunks.is_empty():
		_continent_bounds = Rect2()
		return
	var merged: Rect2 = _chunks[0].world_bounds
	for i in range(1, _chunks.size()):
		merged = merged.merge(_chunks[i].world_bounds)
	if _is_continuous_slab_active():
		for plate in _slab_plates:
			merged = merged.merge(plate.world_bounds)
	_continent_bounds = merged


func _rebuild_chunk(rec: _ChunkRecord) -> void:
	if _grid == null:
		return

	if rec.terrain != null: rec.terrain.clear_draws()
	if rec.rot_water != null: rec.rot_water.clear_draws()
	if rec.fissures != null: rec.fissures.clear_draws()
	if rec.skirt != null: rec.skirt.clear_draws()
	if rec.props != null: rec.props.clear_props()
	if rec.emit_props != null: rec.emit_props.clear_draws()
	if rec.unlock_fx_t <= 0.0:
		if rec.parchment != null: rec.parchment.clear_draws()
		if rec.border != null: rec.border.clear_draws()

	var x0: int = rec.sx * _sector_size
	var z0: int = rec.sy * _sector_size
	var x1: int = mini(x0 + _sector_size, _grid_w) - 1
	var z1: int = mini(z0 + _sector_size, _grid_h) - 1
	if x0 > x1 or z0 > z1:
		rec.world_bounds = Rect2()
		rec.dirty = false
		return

	var sector_unlocked: bool = _is_sector_unlocked_safe(rec.sx, rec.sy)
	rec.was_unlocked = sector_unlocked

	var c00: Vector2i = IsoGridMathRef.logical_to_rotated(Vector2i(x0, z0), _grid_w, _grid_h, _rot_index)
	var c10: Vector2i = IsoGridMathRef.logical_to_rotated(Vector2i(x1, z0), _grid_w, _grid_h, _rot_index)
	var c01: Vector2i = IsoGridMathRef.logical_to_rotated(Vector2i(x0, z1), _grid_w, _grid_h, _rot_index)
	var c11: Vector2i = IsoGridMathRef.logical_to_rotated(Vector2i(x1, z1), _grid_w, _grid_h, _rot_index)

	var rx_min: int = mini(mini(c00.x, c10.x), mini(c01.x, c11.x))
	var rx_max: int = maxi(maxi(c00.x, c10.x), maxi(c01.x, c11.x))
	var rz_min: int = mini(mini(c00.y, c10.y), mini(c01.y, c11.y))
	var rz_max: int = maxi(maxi(c00.y, c10.y), maxi(c01.y, c11.y))

	var terrain_tex: Texture2D = _tex_combined_terrain_canvas if _tex_combined_terrain_canvas != null else _tex_combined_terrain_albedo
	var skirt_tex: Texture2D = _tex_cliff_canvas if _tex_cliff_canvas != null else _tex_cliff_albedo
	var geo_tex: Texture2D = _tex_geology_canvas if _tex_geology_canvas != null else _tex_geology_albedo
	var min_tex: Texture2D = _tex_minerals_canvas if _tex_minerals_canvas != null else _tex_minerals_albedo
	var fis_tex: Texture2D = _tex_fissures_canvas if _tex_fissures_canvas != null else _tex_fissures_albedo
	var hill_tex: Texture2D = _tex_hills_canvas if _tex_hills_canvas != null else _tex_hills_albedo

	var t_canvas: _ChunkTerrainCanvas = _ensure_terrain_canvas(rec, terrain_tex)

	var min_x: float = INF
	var min_y: float = INF
	var max_x: float = -INF
	var max_y: float = -INF

	var skirt_tint: Color = Color.WHITE if sector_unlocked else Color(0.94, 0.91, 0.86, 1.0)
	var prop_tint: Color = Color.WHITE if sector_unlocked else _get_locked_prop_tint()
	var emit_str: float = _get_crystal_emit_strength()
	var emit_col: Color = Color(0.82, 0.95, 1.0, clampf(emit_str * 0.44, 0.0, 0.54)) if sector_unlocked else Color(0.75, 0.88, 0.98, clampf(emit_str * 0.16, 0.0, 0.22))

	var diag_min: int = rx_min + rz_min
	var diag_max: int = rx_max + rz_max

	# The Atlantic already has continuous painted ground, rim and water for
	# every angle. Avoid constructing an invisible second set of 147,456
	# tiles. Keep projection, picking, exposed minerals and locked overlays.
	var painted := _atlantic() and _is_continuous_slab_active()
	for diag in range(diag_min, diag_max + 1):
		var rx_start: int = maxi(rx_min, diag - rz_max)
		var rx_end: int = mini(rx_max, diag - rz_min)
		for rx in range(rx_start, rx_end + 1):
			var rz: int = diag - rx
			var cell: Vector2i = IsoGridMathRef.rotated_to_logical(Vector2i(rx, rz), _grid_w, _grid_h, _rot_index)
			var gx: int = cell.x
			var gz: int = cell.y
			if gx < x0 or gx > x1 or gz < z0 or gz > z1:
				continue

			var biome: int = _get_cell_biome_safe(gx, gz)
			var terr: String = _grid.get_terrain(gx, gz)
			var is_ravine: bool = (terr == TERRAIN_RAVINE_STR)
			var is_water: bool = (terr == CityGrid.TERRAIN_RIVER)

			var corners: Vector4i = _get_cell_corners_safe(gx, gz)
			var base_h: int = mini(mini(corners.x, corners.y), mini(corners.z, corners.w))
			var max_h: int = maxi(maxi(corners.x, corners.y), maxi(corners.z, corners.w))
			if max_h > _max_height_seen:
				_max_height_seen = max_h
			var slope_mask: int = 0 if painted and base_h == max_h else _get_cell_slope_mask_safe(gx, gz, corners)
			if is_water:
				slope_mask = 0 # Rivers stay crisp planar water diamonds

			var flat_world := IsoGridMathRef.rotated_to_world(Vector2(rx, rz), _rot_w, _rot_h)
			var base_center: Vector2 = flat_world + Vector2(0.0, _terrain_height_offset_y(base_h))
			var overlay_corners: Vector4i = _get_active_surface_corners(gx, gz, corners)

			# Generous chunk cull bounds (>= 150px headroom above h=1 base for h=8 peaks + 64x64 crowns!)
			min_x = minf(min_x, base_center.x - (48.0 if biome == BIOME_CANYON else 20.0))
			min_y = minf(min_y, minf(base_center.y - 16.0, flat_world.y - (156.0 if biome == BIOME_CANYON else 48.0)))
			max_x = maxf(max_x, base_center.x + (48.0 if biome == BIOME_CANYON else 20.0))
			max_y = maxf(max_y, flat_world.y + 32.0)

			# 1. Smooth Sloped or Flat Ground Tile in Single Back-to-Front Pass (ZERO interior cubes!)
			if painted:
				if slope_mask != 0:
					_used_slope_masks[slope_mask] = true
			else:
				var tile_tint: Color = _compute_terrain_tint(base_h, is_ravine, is_water)
				if is_water or slope_mask == 0 or _img_sloped_albedo == null:
					var g_atlas: Vector2i = _pick_flat_ground_tile(gx, gz, biome, terr, is_water, is_ravine)
					t_canvas.add_flat_tile(base_center - Vector2(16.0, 8.0), g_atlas.x, g_atlas.y, tile_tint)
					if is_water and _mat_rot_water != null and _tex_rot_ice_map != null:
						var rw_canvas: _ChunkTerrainCanvas = _ensure_rot_water_canvas(rec, terrain_tex)
						rw_canvas.add_flat_tile(base_center - Vector2(16.0, 8.0), 4, 3, Color.WHITE)
				else:
					_used_slope_masks[slope_mask] = true
					t_canvas.add_sloped_tile(base_center - Vector2(16.0, 16.0), slope_mask, clampi(biome, 0, 3), tile_tint)

			# 2. Large Irregular 64x64 Branching Canyon Fissures (strictly on flat benches, below parchment & props)
			if _fissure_anchor_lookup.has(cell) and fis_tex != null and not _grid.is_natural_landmark(gx, gz):
				var f_dict: Dictionary = _fissure_anchor_lookup[cell]
				var f_bounds: Rect2 = _emit_large_fissure(rec, cell, f_dict, fis_tex)
				min_x = minf(min_x, f_bounds.position.x)
				min_y = minf(min_y, f_bounds.position.y)
				max_x = maxf(max_x, f_bounds.end.x)
				max_y = maxf(max_y, f_bounds.end.y)

			# 3. Outer Floating-Island Perimeter Cutaway Skirt ONLY (r.y == rot_h - 1 SW & r.x == rot_w - 1 SE)
			var rot_c: Vector4i = _rotate_corners_cw(corners, _rot_index) # (sN, sE, sS, sW)
			if not painted and rz == _rot_h - 1 and skirt_tex != null:
				var sw_edge_h: int = maxi(rot_c.w, rot_c.z) # max(sW, sS) seals sloped bank undersides behind LayerTerrain
				_emit_outer_cutaway_skirt(rec, cell, biome, is_water, sw_edge_h, 0, skirt_tex, skirt_tint)
			if not painted and rx == _rot_w - 1 and skirt_tex != null:
				var se_edge_h: int = maxi(rot_c.z, rot_c.y) # max(sS, sE) seals sloped bank undersides behind LayerTerrain
				_emit_outer_cutaway_skirt(rec, cell, biome, is_water, se_edge_h, 1, skirt_tex, skirt_tint)

			# 4. Seamless Sloped CanvasGroup Archival Parchment Frontier + Corner-Elevated Dashed Border
			if not sector_unlocked and rec.unlock_fx_t <= 0.0:
				var ov_base_h: int = mini(mini(overlay_corners.x, overlay_corners.y), mini(overlay_corners.z, overlay_corners.w))
				var ov_rot_c: Vector4i = _rotate_corners_cw(overlay_corners, _rot_index)
				var ov_mask: int = 0 if is_water else _mask_from_rotated_corners(ov_rot_c)
				var ov_base_center: Vector2 = flat_world + Vector2(0.0, _terrain_height_offset_y(ov_base_h))
				var pc_parch: _ChunkSlopedParchmentCanvas = _ensure_parchment_canvas(rec)
				pc_parch.add_tile(ov_base_center, ov_mask)
				_append_sloped_frontier_edges(rec, rx, rz, flat_world, ov_rot_c)

			# 5. Depth-Sorted 3D Sculptural Props Seated Dead-Flush on Slopes & Benches
			if painted and not (_grid.rock_props.has(cell) or _grid.surface_minerals.has(cell)
					or _grid.wall_veins.has(cell) or _hill_anchor_lookup.has(cell)):
				continue
			# Older saves can still carry stock props below a hand-painted site.
			if _grid.is_natural_landmark(gx, gz):
				continue
			var surface_center := _cell_surface_center_world(cell, overlay_corners)
			var cell_sort: int = IsoGridMathRef.cell_sort_y(Vector2(cell), _grid_w, _grid_h, _rot_index)

			var rock_prop: Dictionary = _get_rock_prop_safe(gx, gz)
			if not rock_prop.is_empty() and geo_tex != null and not gorge.occludes(_grid, _rot_index, surface_center):
				_emit_rock_prop(rec, cell_sort, surface_center, rock_prop, geo_tex, prop_tint, sector_unlocked)

			var surf_min: Dictionary = _get_surface_mineral_safe(gx, gz)
			if not surf_min.is_empty() and min_tex != null and not Canyon.is_buried(surf_min.kind, biome):
				_emit_surface_mineral(rec, cell_sort, surface_center, surf_min, min_tex, prop_tint, emit_col, sector_unlocked)

			var vein: Dictionary = _get_wall_vein_safe(gx, gz)
			if not vein.is_empty() and min_tex != null and not Canyon.is_buried(vein.kind, biome):
				var vis_face: int = _logical_vein_face_to_visual(String(vein.get("face", "")).to_lower(), _rot_index)
				if vis_face >= 0:
					_emit_wall_mineral_prop(rec, cell_sort + 2, surface_center, vein, vis_face, min_tex, prop_tint, emit_col, sector_unlocked)

			if _hill_anchor_lookup.has(cell) and hill_tex != null:
				var h_dict: Dictionary = _hill_anchor_lookup[cell]
				var h_bounds: Rect2 = _emit_canyon_hill(rec, cell, h_dict, hill_tex, prop_tint, sector_unlocked)
				min_x = minf(min_x, h_bounds.position.x)
				min_y = minf(min_y, h_bounds.position.y)
				max_x = maxf(max_x, h_bounds.end.x)
				max_y = maxf(max_y, h_bounds.end.y)

	if rec.props != null:
		rec.props.commit_sorted_sprites()

	if min_x <= max_x and min_y <= max_y:
		rec.world_bounds = Rect2(min_x - 4.0, min_y - 4.0, (max_x - min_x) + 8.0, (max_y - min_y) + 8.0)
	else:
		rec.world_bounds = Rect2()

	rec.dirty = false

	var emit_on: bool = emit_str > 0.02
	_apply_chunk_visibility(rec, rec.visible, emit_on)
	if rec.terrain != null: rec.terrain.queue_redraw()
	if rec.rot_water != null: rec.rot_water.queue_redraw()
	if rec.fissures != null: rec.fissures.queue_redraw()
	if rec.skirt != null: rec.skirt.queue_redraw()
	if rec.parchment != null: rec.parchment.queue_redraw()
	if rec.props != null: rec.props.shadow_canvas.queue_redraw()
	if rec.emit_props != null: rec.emit_props.queue_redraw()
	if rec.border != null: rec.border.queue_redraw()


func _compute_terrain_tint(base_h: int, is_ravine: bool, is_water: bool) -> Color:
	if is_ravine:
		return Color(0.62, 0.48, 0.43, 1.0)
	if is_water or base_h <= 1:
		return Color.WHITE
	# Graceful sunlit altitude lift (+2.2% per level above 1 -> +15% on h=8 soaring summits)
	var lift: float = float(clampi(base_h - 1, 0, MAX_HEIGHT)) * 0.022
	return Color(1.0 + lift, 1.0 + lift * 0.72, 1.0 + lift * 0.28, 1.0)


func _emit_outer_cutaway_skirt(
	rec: _ChunkRecord,
	cell: Vector2i,
	biome: int,
	is_water: bool,
	edge_h: int,
	visual_row: int,
	skirt_tex: Texture2D,
	skirt_tint: Color
) -> void:
	rec.skirt = _ensure_tile_canvas(_layer_skirt, rec.skirt, skirt_tex, _mat_skirt, Vector2(CLIFF_W, CLIFF_H), "SK_%d_%d" % [rec.sx, rec.sy])
	rec.skirt.draw_tint = skirt_tint
	var flat_w: Vector2 = IsoGridMathRef.grid_to_world(Vector2(cell), _grid_w, _grid_h, _rot_index)
	var skirt_col: int = _pick_cutaway_skirt_col(biome, is_water)
	# Base slab cutaway skirt at rim level (h=0..1)
	var base_y: float = _terrain_height_offset_y(mini(edge_h, 1))
	rec.skirt.add_sprite(flat_w + Vector2(-16.0, base_y - 8.0), skirt_col, visual_row)
	# If an outer perimeter hill rises above h=1, cleanly stack bedrock down to base rim
	if edge_h >= 2:
		var lv: int = 2
		while lv <= edge_h:
			var y_off: float = _terrain_height_offset_y(lv)
			var bcol: int = _hash2(cell.x * 13 + lv * 37, cell.y * 17 + visual_row * 53) % 5
			rec.skirt.add_sprite(flat_w + Vector2(-16.0, y_off - 8.0), bcol, visual_row)
			lv += 2
		if (edge_h % 2) == 1:
			var top_y: float = _terrain_height_offset_y(edge_h)
			var tcol: int = _hash2(cell.x * 13 + edge_h * 37, cell.y * 17 + visual_row * 53) % 5
			rec.skirt.add_sprite(flat_w + Vector2(-16.0, top_y - 8.0), tcol, visual_row)


func _emit_large_fissure(rec: _ChunkRecord, cell: Vector2i, f_dict: Dictionary, fis_tex: Texture2D) -> Rect2:
	var f_h: int = clampi(int(f_dict.get("elev", _get_cell_base_height_safe(cell.x, cell.y))), 0, MAX_HEIGHT)
	var fw: float = float(maxi(1, int(f_dict.get("w", 2))))
	var fh: float = float(maxi(1, int(f_dict.get("h", 2))))
	var col: int = clampi(int(f_dict.get("col", 0)), 0, 3)
	if (col == 0 or col == 1) and (_rot_index == 1 or _rot_index == 3):
		col = 1 if col == 0 else 0

	var flat_center: Vector2 = IsoGridMathRef.grid_to_world_f(
		float(cell.x) + (fw - 1.0) * 0.5,
		float(cell.y) + (fh - 1.0) * 0.5,
		_grid_w,
		_grid_h,
		_rot_index
	)
	var center_w: Vector2 = flat_center + Vector2(0.0, _terrain_height_offset_y(f_h))
	var f_tl: Vector2 = center_w - FISSURE_ANCHOR_OFFSET
	rec.fissures = _ensure_tile_canvas(_layer_fissures, rec.fissures, fis_tex, _mat_fissures, Vector2(FISSURE_W, FISSURE_H), "F_%d_%d" % [rec.sx, rec.sy])
	rec.fissures.add_sprite(f_tl, col, 0, _compute_terrain_tint(f_h, false, false))
	return Rect2(f_tl, Vector2(FISSURE_W, FISSURE_H))


func _emit_canyon_hill(
	rec: _ChunkRecord,
	cell: Vector2i,
	h_dict: Dictionary,
	hill_tex: Texture2D,
	prop_tint: Color,
	sector_unlocked: bool
) -> Rect2:
	var hw: int = maxi(1, int(h_dict.get("w", 2)))
	var hh: int = maxi(1, int(h_dict.get("h", 2)))
	var col: int = clampi(int(h_dict.get("col", 0)), 0, 3)
	if (col == 1 or col == 2) and (_rot_index == 1 or _rot_index == 3):
		col = 2 if col == 1 else 1

	# Compute exact average surface height across the 2x2 footprint so mountain peaks sit flush on slopes!
	var sum_h: float = 0.0
	var cnt: int = 0
	for dz in range(hh):
		for dx in range(hw):
			var cx: int = clampi(cell.x + dx, 0, _grid_w - 1)
			var cz: int = clampi(cell.y + dz, 0, _grid_h - 1)
			var cc: Vector4i = get_active_cell_corners(cx, cz)
			sum_h += 0.25 * float(cc.x + cc.y + cc.z + cc.w)
			cnt += 1
	var avg_h: float = (sum_h / float(maxi(1, cnt))) if cnt > 0 else float(h_dict.get("elev", 1))
	var flat_center: Vector2 = IsoGridMathRef.grid_to_world_f(
		float(cell.x) + float(hw - 1) * 0.5,
		float(cell.y) + float(hh - 1) * 0.5,
		_grid_w,
		_grid_h,
		_rot_index
	)
	var center_w: Vector2 = flat_center + Vector2(0.0, _terrain_height_offset_f(avg_h))
	var top_left: Vector2 = center_w - HILL_FOOT_OFFSET
	var sort_key: int = IsoGridMathRef.footprint_sort_y(cell, Vector2i(hw, hh), _grid_w, _grid_h, _rot_index)

	var pc: _ChunkPropContainer = _ensure_prop_container(rec, sector_unlocked)
	pc.shadow_canvas.add_shadow(center_w + Vector2(0.0, 2.0), 21.0)
	pc.queue_prop_sprite(
		sort_key,
		center_w.x,
		hill_tex,
		_mat_hills,
		top_left,
		Rect2(float(col) * HILL_W, 0.0, HILL_W, HILL_H),
		prop_tint
	)
	pc.hill_count += 1
	return Rect2(top_left, Vector2(HILL_W, HILL_H))


func _emit_rock_prop(
	rec: _ChunkRecord,
	sort_key: int,
	surface_center: Vector2,
	rock_prop: Dictionary,
	geo_tex: Texture2D,
	prop_tint: Color,
	sector_unlocked: bool
) -> void:
	var col: int = clampi(int(rock_prop.get("col", 3)), 0, 7)
	var pc: _ChunkPropContainer = _ensure_prop_container(rec, sector_unlocked)
	var rx: float = 10.5
	match col:
		0: rx = 9.5  # Tall Sandstone Spire
		1: rx = 11.0 # Twin Canyon Crag
		2: rx = 12.0 # Broad Mesa Rock Ridge
		3: rx = 10.0 # Boulder & Talus Cluster
		4: rx = 10.0 # Carved Natural Stone Arch
		5: rx = 11.0 # Shattered Shale Slab Outcrop
		6: rx = 11.5 # Weathered Stepped Buttress Rock
		7: rx = 11.0 # Canyon Rim Overhang
	pc.shadow_canvas.add_shadow(surface_center + Vector2(0.0, 1.5), rx)

	var top_left: Vector2 = surface_center - PROP_FOOT_OFFSET
	pc.queue_prop_sprite(
		sort_key,
		surface_center.x,
		geo_tex,
		_mat_geology,
		top_left,
		Rect2(float(col) * PROP_W, 0.0, PROP_W, PROP_H),
		prop_tint
	)
	pc.rock_count += 1


func _emit_surface_mineral(
	rec: _ChunkRecord,
	sort_key: int,
	surface_center: Vector2,
	surf_min: Dictionary,
	min_tex: Texture2D,
	prop_tint: Color,
	emit_col: Color,
	sector_unlocked: bool
) -> void:
	var col: int = int(surf_min.get("col", 6))
	if col != 6 and col != 7:
		var kind_s: String = String(surf_min.get("kind", "")).to_lower()
		col = 7 if "crystal" in kind_s else 6

	var pc: _ChunkPropContainer = _ensure_prop_container(rec, sector_unlocked)
	pc.shadow_canvas.add_shadow(surface_center + Vector2(0.0, 1.5), 10.5)
	var top_left: Vector2 = surface_center - PROP_FOOT_OFFSET
	pc.queue_prop_sprite(
		sort_key,
		surface_center.x,
		min_tex,
		_mat_minerals,
		top_left,
		Rect2(float(col) * PROP_W, 0.0, PROP_W, PROP_H),
		prop_tint
	)
	pc.surface_mineral_count += 1

	if col == 7 and _tex_minerals_emit != null:
		rec.emit_props = _ensure_tile_canvas(_layer_emit_props, rec.emit_props, _tex_minerals_emit, _mat_emit_add, Vector2(PROP_W, PROP_H), "EP_%d_%d" % [rec.sx, rec.sy])
		rec.emit_props.draw_tint = emit_col
		rec.emit_props.add_sprite(top_left, 7, 0)


func _emit_wall_mineral_prop(
	rec: _ChunkRecord,
	sort_key: int,
	surface_center: Vector2,
	vein: Dictionary,
	visual_face_idx: int,
	min_tex: Texture2D,
	prop_tint: Color,
	emit_col: Color,
	sector_unlocked: bool
) -> void:
	var v_kind: String = String(vein.get("kind", "")).to_lower()
	var base_col: int = 0
	var is_crystal: bool = false
	match v_kind:
		"coal":
			base_col = 0
		"copper":
			base_col = 2
		"crystal":
			base_col = 4
			is_crystal = true
		_:
			return
	var col: int = base_col + (1 if visual_face_idx == 1 else 0)
	var pc: _ChunkPropContainer = _ensure_prop_container(rec, sector_unlocked)
	pc.shadow_canvas.add_shadow(surface_center + Vector2(0.0, 2.0), 10.0)
	var top_left: Vector2 = surface_center - WALL_MINERAL_SLOPE_OFFSET
	pc.queue_prop_sprite(
		sort_key,
		surface_center.x,
		min_tex,
		_mat_minerals,
		top_left,
		Rect2(float(col) * PROP_W, 0.0, PROP_W, PROP_H),
		prop_tint
	)
	pc.wall_mineral_count += 1
	if v_kind == "coal":
		pc.wall_coal_count += 1
	elif v_kind == "copper":
		pc.wall_copper_count += 1
	elif is_crystal:
		pc.wall_crystal_count += 1
		if _tex_minerals_emit != null:
			rec.emit_props = _ensure_tile_canvas(_layer_emit_props, rec.emit_props, _tex_minerals_emit, _mat_emit_add, Vector2(PROP_W, PROP_H), "EP_%d_%d" % [rec.sx, rec.sy])
			rec.emit_props.draw_tint = emit_col
			rec.emit_props.add_sprite(top_left, col, 0)


func _append_sloped_frontier_edges(rec: _ChunkRecord, rx: int, rz: int, flat_world: Vector2, rot_c: Vector4i) -> void:
	# Corner-elevated diamond vertices (sN, sE, sS, sW) so dashed frontier hugs every hill slope!
	var n_pt: Vector2 = flat_world + Vector2(0.0, -8.0 + _terrain_height_offset_y(rot_c.x))
	var e_pt: Vector2 = flat_world + Vector2(16.0, _terrain_height_offset_y(rot_c.y))
	var s_pt: Vector2 = flat_world + Vector2(0.0, 8.0 + _terrain_height_offset_y(rot_c.z))
	var w_pt: Vector2 = flat_world + Vector2(-16.0, _terrain_height_offset_y(rot_c.w))

	if rz > 0:
		var nb_ne: Vector2i = IsoGridMathRef.rotated_to_logical(Vector2i(rx, rz - 1), _grid_w, _grid_h, _rot_index)
		if _is_cell_unlocked_safe(nb_ne.x, nb_ne.y):
			var bc: _ChunkBorderCanvas = _ensure_border_canvas(rec)
			bc.unlock_alpha = 1.0
			bc.unlock_glow = 0.0
			bc.border_starts.append(n_pt)
			bc.border_ends.append(e_pt)

	if rx < _rot_w - 1:
		var nb_se: Vector2i = IsoGridMathRef.rotated_to_logical(Vector2i(rx + 1, rz), _grid_w, _grid_h, _rot_index)
		if _is_cell_unlocked_safe(nb_se.x, nb_se.y):
			var bc_se: _ChunkBorderCanvas = _ensure_border_canvas(rec)
			bc_se.unlock_alpha = 1.0
			bc_se.unlock_glow = 0.0
			bc_se.border_starts.append(e_pt)
			bc_se.border_ends.append(s_pt)

	if rz < _rot_h - 1:
		var nb_sw: Vector2i = IsoGridMathRef.rotated_to_logical(Vector2i(rx, rz + 1), _grid_w, _grid_h, _rot_index)
		if _is_cell_unlocked_safe(nb_sw.x, nb_sw.y):
			var bc_sw: _ChunkBorderCanvas = _ensure_border_canvas(rec)
			bc_sw.unlock_alpha = 1.0
			bc_sw.unlock_glow = 0.0
			bc_sw.border_starts.append(s_pt)
			bc_sw.border_ends.append(w_pt)

	if rx > 0:
		var nb_nw: Vector2i = IsoGridMathRef.rotated_to_logical(Vector2i(rx - 1, rz), _grid_w, _grid_h, _rot_index)
		if _is_cell_unlocked_safe(nb_nw.x, nb_nw.y):
			var bc_nw: _ChunkBorderCanvas = _ensure_border_canvas(rec)
			bc_nw.unlock_alpha = 1.0
			bc_nw.unlock_glow = 0.0
			bc_nw.border_starts.append(w_pt)
			bc_nw.border_ends.append(n_pt)


func _populate_unlock_fx_geometry(rec: _ChunkRecord) -> void:
	if _grid == null:
		return
	if rec.parchment != null:
		rec.parchment.clear_draws()
	var upc: _ChunkSlopedParchmentCanvas = _ensure_unlock_parchment(rec)
	upc.clear_draws()
	var bc: _ChunkBorderCanvas = _ensure_border_canvas(rec)
	bc.clear_draws()

	var x0: int = rec.sx * _sector_size
	var z0: int = rec.sy * _sector_size
	var x1: int = mini(x0 + _sector_size, _grid_w) - 1
	var z1: int = mini(z0 + _sector_size, _grid_h) - 1
	if x0 > x1 or z0 > z1:
		return

	var c00: Vector2i = IsoGridMathRef.logical_to_rotated(Vector2i(x0, z0), _grid_w, _grid_h, _rot_index)
	var c10: Vector2i = IsoGridMathRef.logical_to_rotated(Vector2i(x1, z0), _grid_w, _grid_h, _rot_index)
	var c01: Vector2i = IsoGridMathRef.logical_to_rotated(Vector2i(x0, z1), _grid_w, _grid_h, _rot_index)
	var c11: Vector2i = IsoGridMathRef.logical_to_rotated(Vector2i(x1, z1), _grid_w, _grid_h, _rot_index)
	var rx_min: int = mini(mini(c00.x, c10.x), mini(c01.x, c11.x))
	var rx_max: int = maxi(maxi(c00.x, c10.x), maxi(c01.x, c11.x))
	var rz_min: int = mini(mini(c00.y, c10.y), mini(c01.y, c11.y))
	var rz_max: int = maxi(maxi(c00.y, c10.y), maxi(c01.y, c11.y))

	for diag in range(rx_min + rz_min, rx_max + rz_max + 1):
		var rx_start: int = maxi(rx_min, diag - rz_max)
		var rx_end: int = mini(rx_max, diag - rz_min)
		for rx in range(rx_start, rx_end + 1):
			var rz: int = diag - rx
			var cell: Vector2i = IsoGridMathRef.rotated_to_logical(Vector2i(rx, rz), _grid_w, _grid_h, _rot_index)
			if cell.x < x0 or cell.x > x1 or cell.y < z0 or cell.y > z1:
				continue
			var corners: Vector4i = _get_cell_corners_safe(cell.x, cell.y)
			var ov_corners: Vector4i = _get_active_surface_corners(cell.x, cell.y, corners)
			var ov_base_h: int = mini(mini(ov_corners.x, ov_corners.y), mini(ov_corners.z, ov_corners.w))
			var ov_rot_c: Vector4i = _rotate_corners_cw(ov_corners, _rot_index)
			var mask: int = 0 if _grid.get_terrain(cell.x, cell.y) == CityGrid.TERRAIN_RIVER else _mask_from_rotated_corners(ov_rot_c)
			var flat_w: Vector2 = IsoGridMathRef.grid_to_world(Vector2(cell), _grid_w, _grid_h, _rot_index)
			upc.add_tile(flat_w + Vector2(0.0, _terrain_height_offset_y(ov_base_h)), mask)

	var fp := Vector2i(x1 - x0 + 1, z1 - z0 + 1)
	var flat_ring: PackedVector2Array = IsoGridMathRef.footprint_diamond_points(Vector2i(x0, z0), fp, _grid_w, _grid_h, _rot_index)
	# Lift the 4 outer diamond vertices to match their corner elevations so golden contours hug Canyon hills!
	var corner_cells: Array[Vector2i] = [
		IsoGridMathRef.rotated_to_logical(Vector2i(rx_min, rz_min), _grid_w, _grid_h, _rot_index),
		IsoGridMathRef.rotated_to_logical(Vector2i(rx_max, rz_min), _grid_w, _grid_h, _rot_index),
		IsoGridMathRef.rotated_to_logical(Vector2i(rx_max, rz_max), _grid_w, _grid_h, _rot_index),
		IsoGridMathRef.rotated_to_logical(Vector2i(rx_min, rz_max), _grid_w, _grid_h, _rot_index),
	]
	var elev_ring := PackedVector2Array()
	elev_ring.resize(4)
	var sum_pts := Vector2.ZERO
	for ci in range(4):
		var cc: Vector2i = corner_cells[ci]
		var ac: Vector4i = get_active_cell_corners(cc.x, cc.y)
		var rc: Vector4i = _rotate_corners_cw(ac, _rot_index)
		var corner_h: int = rc.x if ci == 0 else (rc.y if ci == 1 else (rc.z if ci == 2 else rc.w))
		elev_ring[ci] = flat_ring[ci] + Vector2(0.0, _terrain_height_offset_y(corner_h))
		sum_pts += elev_ring[ci]
	bc.unlock_ring_pts = elev_ring
	bc.unlock_center = sum_pts * 0.25


# ============================================================================
# Height Math, Deterministic Flat Tile Selection & Safe Grid Helpers
# ============================================================================

func _terrain_height_offset_y(h: int) -> float:
	if not _has_sloped_zero_tiles and h <= 0:
		return 0.0
	return IsoGridMathRef.elevation_offset_y(h)


func _terrain_height_offset_f(h: float) -> float:
	if not _has_sloped_zero_tiles and h < 1.0:
		return 0.0
	return -(maxf(0.0, h) - 1.0) * IsoGridMathRef.SLOPE_STEP_PX


func _cell_surface_center_world(cell: Vector2i, corners: Vector4i) -> Vector2:
	if not _has_sloped_zero_tiles:
		var avg_h: float = 0.25 * float(corners.x + corners.y + corners.z + corners.w)
		return IsoGridMathRef.grid_to_world(Vector2(cell), _grid_w, _grid_h, _rot_index) + Vector2(0.0, -maxf(0.0, avg_h - 1.0) * IsoGridMathRef.SLOPE_STEP_PX)
	return IsoGridMathRef.get_cell_surface_center_world(cell, corners, _grid_w, _grid_h, _rot_index)


static func _rotate_corners_cw(corners: Vector4i, rot_index: int) -> Vector4i:
	# Logical (hN, hE, hS, hW) rotated clockwise into screen (sN, sE, sS, sW)
	match IsoGridMathRef.normalize_rot(rot_index):
		1: return Vector4i(corners.w, corners.x, corners.y, corners.z)
		2: return Vector4i(corners.z, corners.w, corners.x, corners.y)
		3: return Vector4i(corners.y, corners.z, corners.w, corners.x)
		_: return corners


static func _logical_vein_face_to_visual(face_lower: String, rot_index: int) -> int:
	# Returns 0 for visual SW face, 1 for visual SE face, -1 if rotated to back side.
	var r: int = IsoGridMathRef.normalize_rot(rot_index)
	if face_lower == "sw":
		if r == 0: return 0
		if r == 3: return 1
		return -1
	if face_lower == "se":
		if r == 0: return 1
		if r == 1: return 0
		return -1
	return -1


func _pick_flat_ground_tile(gx: int, gz: int, biome: int, terr: String, is_water: bool, is_ravine: bool) -> Vector2i:
	if is_ravine:
		return Vector2i(3, 2) if (_hash2(gx, gz) % 100) < 62 else Vector2i(1, 2)

	if is_water:
		if biome == BIOME_CANYON:
			var hr: int = _hash2(gx, gz) % 100
			return Vector2i(7, 3) if hr < 78 else Vector2i(3, 3)
		var water_nbs: int = _count_water_neighbors(gx, gz)
		if water_nbs < 4:
			return Vector2i(3, 3)
		if biome == BIOME_DELTA and _count_water_ring2(gx, gz) >= 4:
			return Vector2i(5, 3)
		return Vector2i(4, 3)

	var macro_h: int = _hash2(floori(float(gx) / 3.0), floori(float(gz) / 3.0)) % 100
	var micro_h: int = _hash2(gx * 7 + 13, gz * 11 + 29) % 100

	match biome:
		BIOME_PLAINS:
			if terr == CityGrid.TERRAIN_BANK:
				return Vector2i(5, 0)
			if micro_h < 5:
				return Vector2i(2, 0)
			if micro_h < 12:
				return Vector2i(4, 0)
			if macro_h < 16:
				return Vector2i(7, 0)
			if macro_h < 22 and micro_h < 55:
				return Vector2i(3, 0)
			if macro_h < 64:
				return Vector2i(0, 0) if micro_h < 78 else Vector2i(1, 0)
			return Vector2i(1, 0) if micro_h < 72 else Vector2i(0, 0)

		BIOME_JUNGLE:
			if terr == CityGrid.TERRAIN_BANK:
				return Vector2i(6, 1)
			if micro_h < 4:
				return Vector2i(5, 1)
			if micro_h < 15:
				return Vector2i(2, 1)
			if macro_h < 18:
				return Vector2i(7, 1)
			if macro_h < 30 and micro_h < 60:
				return Vector2i(3, 1)
			if macro_h < 42 and micro_h < 45:
				return Vector2i(4, 1)
			if macro_h < 72:
				return Vector2i(0, 1) if micro_h < 74 else Vector2i(1, 1)
			return Vector2i(1, 1) if micro_h < 74 else Vector2i(0, 1)

		BIOME_CANYON:
			if terr == CityGrid.TERRAIN_BANK:
				return Vector2i(5, 2)
			if macro_h < 10 and micro_h < 72:
				return Vector2i(2, 2)
			if micro_h < 12:
				return Vector2i(3, 2)
			if macro_h < 64:
				return Vector2i(0, 2) if micro_h < 76 else Vector2i(1, 2)
			return Vector2i(1, 2) if micro_h < 72 else Vector2i(0, 2)

		BIOME_DELTA:
			if terr == CityGrid.TERRAIN_BANK:
				return Vector2i(2, 3)
			if _count_water_neighbors(gx, gz) > 0 and micro_h < 58:
				return Vector2i(2, 3)
			if macro_h < 60:
				return Vector2i(0, 3) if micro_h < 76 else Vector2i(1, 3)
			return Vector2i(1, 3) if micro_h < 68 else Vector2i(0, 3)

	return Vector2i(0, 0)


func _pick_cutaway_skirt_col(biome: int, is_water: bool) -> int:
	if is_water:
		return 6 # Water Cutaway Skirt
	if biome == BIOME_CANYON:
		return 0 # Sandstone Cutaway Skirt
	if biome == BIOME_DELTA:
		return 7 # Delta Sand-Clay Cutaway Skirt
	return 5 # Meadow / Jungle Earth-Grass Cutaway Skirt


func _count_water_neighbors(gx: int, gz: int) -> int:
	var c: int = 0
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = gx + d.x
		var nz: int = gz + d.y
		if nx < 0 or nz < 0 or nx >= _grid_w or nz >= _grid_h:
			continue
		if _grid.get_terrain(nx, nz) == CityGrid.TERRAIN_RIVER:
			c += 1
	return c


func _count_water_ring2(gx: int, gz: int) -> int:
	var c: int = 0
	for d in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
		var nx: int = gx + d.x
		var nz: int = gz + d.y
		if nx < 0 or nz < 0 or nx >= _grid_w or nz >= _grid_h:
			c += 1
		elif _grid.get_terrain(nx, nz) == CityGrid.TERRAIN_RIVER:
			c += 1
	return c


static func _hash2(x: int, y: int) -> int:
	var h: int = (x * 374761393 + y * 668265263) ^ 0x5BF03635
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return h & 0x7FFFFFFF


func _get_cell_biome_safe(gx: int, gz: int) -> int:
	if _has_grid_continent_api:
		return int(_grid.call("get_cell_biome", gx, gz))
	return BIOME_PLAINS


func _get_cell_base_height_safe(gx: int, gz: int) -> int:
	if _grid.has_method("get_cell_base_height"):
		return int(_grid.call("get_cell_base_height", gx, gz))
	if _has_grid_continent_api:
		return int(_grid.call("get_cell_elevation", gx, gz))
	return 0 if _grid.get_terrain(gx, gz) == CityGrid.TERRAIN_RIVER else 1


func _get_cell_corners_safe(gx: int, gz: int) -> Vector4i:
	if _has_grid_corner_api:
		return _grid.call("get_cell_corner_heights", gx, gz) as Vector4i
	var h: int = _get_cell_base_height_safe(gx, gz)
	return Vector4i(h, h, h, h)


func _get_cell_slope_mask_safe(gx: int, gz: int, corners: Vector4i) -> int:
	if _has_grid_corner_api:
		return clampi(int(_grid.call("get_cell_slope_mask", gx, gz, _rot_index)), 0, 14)
	var rc: Vector4i = _rotate_corners_cw(corners, _rot_index)
	var mn: int = mini(mini(rc.x, rc.y), mini(rc.z, rc.w))
	var m: int = (1 if rc.x > mn else 0) \
		| (2 if rc.y > mn else 0) \
		| (4 if rc.z > mn else 0) \
		| (8 if rc.w > mn else 0)
	return clampi(m, 0, 14)


func _is_sector_unlocked_safe(sx: int, sy: int) -> bool:
	if _has_grid_sector_unlock_api:
		return bool(_grid.call("is_sector_unlocked", sx, sy))
	return true


func _is_cell_unlocked_safe(gx: int, gz: int) -> bool:
	if _has_grid_cell_unlock_api:
		return bool(_grid.call("is_cell_unlocked", gx, gz))
	return true


func _get_wall_vein_safe(gx: int, gz: int) -> Dictionary:
	if _grid.has_method("get_wall_vein"):
		var v: Variant = _grid.call("get_wall_vein", gx, gz)
		if v is Dictionary:
			return v as Dictionary
	return {}


func _get_rock_prop_safe(gx: int, gz: int) -> Dictionary:
	if _grid.has_method("get_rock_prop"):
		var v: Variant = _grid.call("get_rock_prop", gx, gz)
		if v is Dictionary:
			return v as Dictionary
	return {}


func _get_surface_mineral_safe(gx: int, gz: int) -> Dictionary:
	if _grid.has_method("get_surface_mineral"):
		var v: Variant = _grid.call("get_surface_mineral", gx, gz)
		if v is Dictionary:
			return v as Dictionary
	return {}
