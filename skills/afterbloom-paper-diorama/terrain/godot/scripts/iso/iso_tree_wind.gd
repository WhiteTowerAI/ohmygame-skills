class_name IsoTreeWind
extends RefCounted

## One node per tree. The spring drives the timing and direction of local
## leaf motion. Branches, roots and the crown itself never translate.
## Colour, snow, shadows and reflections use the same registered source rows.

const WindSimRef = preload("res://scripts/sim/wind_sim.gd")
const CityStateRef = preload("res://scripts/sim/city_state.gd")
const IsoAssetIORef = preload("res://scripts/iso/iso_asset_io.gd")

const MANIFEST_PATH := "res://assets/iso/weather_maps/trees/tree_split_manifest.json"
const SHADER_DIORAMA_GRADE := "res://shaders/iso/iso_diorama_grade.gdshader"

const TEX_TREES_WINTER := "res://assets/iso/sprites/flora_trees_winter.png"
const TEX_TREES_WINTER_N := "res://assets/iso/sprites/flora_trees_winter_n.png"
const TEX_BIOMES_WINTER := "res://assets/iso/sprites/flora_biomes_winter.png"
const TEX_BIOMES_WINTER_N := "res://assets/iso/sprites/flora_biomes_winter_n.png"

const POSE_TIME: float = 0.1

# Default anchors matching iso_city_world.gd exactly.
const DEFAULT_TREES_ANCHOR := Vector2(-32.0, -56.0)
const DEFAULT_BIOMES_ANCHOR := Vector2(-24.0, -58.0)

var _forms: Dictionary = {}
var _centres: Dictionary = {}
var _loaded: bool = false
var _grade_shader: Shader = null
var _species_cache: Dictionary = {}       # species_key ("sheet:col") -> Dictionary
var _species_materials: Dictionary = {}   # species_key -> ShaderMaterial
var _winter_textures: Dictionary = {}     # sheet_name -> Texture2D
var _winter_normals: Dictionary = {}      # sheet_name -> Texture2D
var _winter_materials: Dictionary = {}    # sheet_name -> ShaderMaterial
var _species_mat_list: Array[ShaderMaterial] = []
var _winter_mat_list: Array[ShaderMaterial] = []

# Pre-allocated light array & dirty-tracking cache for zero-alloc sync_atmosphere().
var _padded_lights: PackedVector4Array = PackedVector4Array()
var _cached_lights: PackedVector4Array = PackedVector4Array()
var _atmo_synced: bool = false
var _last_dusk: float = -1.0
var _last_night: float = -1.0
var _last_rain: float = -1.0
var _last_summer: float = -1.0
var _last_autumn: float = -1.0
var _last_winter: float = -1.0
var _last_winter_cool: float = -1.0
var _last_snow_stage: int = -1
var _last_sun_dir: Vector3 = Vector3.ZERO
var _last_light_count: int = -1


func _init() -> void:
	_padded_lights.resize(8)
	_cached_lights.resize(8)
	for i in 8:
		_padded_lights[i] = Vector4.ZERO
		_cached_lights[i] = Vector4.ZERO


class ClumpTreeNode:
	extends Node2D

	## Slot 0 holds the trunk, slot 1 the inner forks. Later slots have
	## a still row followed by two one-pixel poses in each wind direction.
	var species_key: String = ""
	var sheet_name: String = ""
	var species_col: int = 0
	var world_pos: Vector2 = Vector2.ZERO
	var anchor_offset: Vector2 = Vector2(-32.0, -56.0)
	var cell_size: Vector2 = Vector2(64.0, 64.0)
	var flip_h: bool = false

	var is_pine: bool = false
	var can_go_winter_bare: bool = false
	var push: float = 2.2
	var spring_period: float = 2.2
	var damping: float = 0.35

	var lean: float = 0.0
	var lean_speed: float = 0.0
	var pose_clock: float = 0.0
	var awake: bool = false

	var clump_offsets: PackedVector2Array = PackedVector2Array()
	var clump_slots: PackedInt32Array = PackedInt32Array()
	var clump_centers_rel: PackedVector2Array = PackedVector2Array()
	var clump_weights: PackedFloat32Array = PackedFloat32Array()
	var clump_norm_y: PackedFloat32Array = PackedFloat32Array()

	var atlas_tex: Texture2D = null
	var clump_material: ShaderMaterial = null

	var is_winter_bare: bool = false
	var bare_tex: Texture2D = null
	var bare_src: Rect2 = Rect2(0.0, 0.0, 64.0, 64.0)
	var bare_material: ShaderMaterial = null

	var _flutter_clock := 0.0
	var _has_tip_poses := false

	# Precomputed spring, clump, and draw-rect constants (zero per-frame recomputation).
	var _w0_sq: float = 8.15669
	var _two_damp_w0: float = 1.99919
	var _flip_sign: float = 1.0
	var _pose_stagger: float = 0.0
	var _clump_count: int = 0
	var _clump_rel_x: PackedFloat32Array = PackedFloat32Array()
	var _clump_rel_y: PackedFloat32Array = PackedFloat32Array()
	var _local_rect: Rect2 = Rect2(-32.0, -56.0, 64.0, 64.0)
	var _slot0_src: Rect2 = Rect2(0.0, 0.0, 64.0, 64.0)
	var _slot1_src: Rect2 = Rect2(64.0, 0.0, 64.0, 64.0)
	var _clump_srcs: Array[Rect2] = []

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _exit_tree() -> void:
		material = null
		atlas_tex = null
		bare_tex = null
		clump_material = null
		bare_material = null
		# The culling cache may still hold this detached node until the next
		# pass. Keep its count and arrays in sync during that interval.
		awake = false
		_has_tip_poses = false
		_clump_count = 0
		_clump_srcs.clear()
		clump_offsets.clear()

	func configure_species(
		spec: Dictionary,
		p_world_pos: Vector2,
		p_anchor_offset: Vector2,
		p_flip_h: bool = false,
		p_clump_mat: ShaderMaterial = null,
		p_bare_tex: Texture2D = null,
		p_bare_src: Rect2 = Rect2(),
		p_bare_mat: ShaderMaterial = null
	) -> void:
		species_key = String(spec.get("species_key", ""))
		sheet_name = String(spec.get("sheet", "flora_trees"))
		species_col = int(spec.get("col", 0))
		world_pos = p_world_pos
		anchor_offset = p_anchor_offset
		var cw: float = maxf(float(spec.get("cell_w", 64.0)), 16.0)
		var ch: float = maxf(float(spec.get("cell_h", 64.0)), 16.0)
		cell_size = Vector2(cw, ch)
		flip_h = p_flip_h
		_flip_sign = -1.0 if flip_h else 1.0

		is_pine = bool(spec.get("is_pine", false))
		can_go_winter_bare = bool(spec.get("can_go_winter_bare", not is_pine))
		push = float(spec.get("push", 3.6 if is_pine else 2.2))
		spring_period = maxf(0.4, float(spec.get("spring_period", 2.8 if is_pine else 2.2)))
		damping = clampf(float(spec.get("damping", 0.22 if is_pine else 0.35)), 0.05, 1.5)

		var w0 := TAU / spring_period
		_w0_sq = w0 * w0
		_two_damp_w0 = 2.0 * damping * w0
		_pose_stagger = fposmod(absf(world_pos.x * 0.0173 + world_pos.y * 0.0317), POSE_TIME)

		atlas_tex = spec.get("atlas_tex", null) as Texture2D
		clump_material = p_clump_mat
		bare_tex = p_bare_tex
		bare_src = p_bare_src if p_bare_src.size.x > 0.0 else Rect2(float(species_col) * cw, 0.0, cw, ch)
		bare_material = p_bare_mat

		_local_rect = Rect2(anchor_offset, cell_size)
		_slot0_src = Rect2(0.0, 0.0, cw, ch)
		_slot1_src = Rect2(cw, 0.0, cw, ch)

		var clumps: Array = spec.get("clumps", [])
		var n := clumps.size()
		_clump_count = n
		clump_offsets.resize(n)
		clump_slots.resize(n)
		clump_centers_rel.resize(n)
		clump_weights.resize(n)
		clump_norm_y.resize(n)
		_clump_rel_x.resize(n)
		_clump_rel_y.resize(n)
		_clump_srcs.resize(n)

		var foot_x := -anchor_offset.x
		var foot_y := -anchor_offset.y
		for i in n:
			var c: Dictionary = clumps[i]
			clump_offsets[i] = Vector2.ZERO
			var slot_i := int(c.get("slot", 2 + i))
			clump_slots[i] = slot_i
			var ctr = c.get("center", [foot_x, foot_y * 0.5])
			var cx: float = float(ctr[0]) if (ctr is Array and (ctr as Array).size() >= 2) else foot_x
			var cy: float = float(ctr[1]) if (ctr is Array and (ctr as Array).size() >= 2) else (foot_y * 0.5)
			var rx := cx - foot_x
			var ry := cy - foot_y
			clump_centers_rel[i] = Vector2(rx, ry)
			var w := float(c.get("weight", 0.7))
			var ny := float(c.get("norm_y", clampf((foot_y - cy) / maxf(foot_y, 1.0), 0.0, 1.0)))
			clump_weights[i] = w
			clump_norm_y[i] = ny
			_clump_rel_x[i] = rx * _flip_sign
			_clump_rel_y[i] = ry
			_clump_srcs[i] = Rect2(float(slot_i) * cw, 0.0, cw, ch)

		_has_tip_poses = atlas_tex != null and atlas_tex.get_height() == int(ch) * 5
		lean = 0.0
		lean_speed = 0.0
		pose_clock = 0.0
		_flutter_clock = 0.0
		awake = false
		is_winter_bare = false

		position = Vector2(roundf(world_pos.x), roundf(world_pos.y))
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		material = clump_material
		queue_redraw()

	func set_winter_bare(bare: bool) -> void:
		var target := bare and can_go_winter_bare and bare_tex != null
		if target == is_winter_bare:
			return
		is_winter_bare = target
		material = bare_material if is_winter_bare else clump_material
		queue_redraw()

	func reset_wind_pose() -> void:
		lean = 0.0
		lean_speed = 0.0
		pose_clock = 0.0
		_flutter_clock = 0.0
		awake = false
		var changed := false
		for i in _clump_srcs.size():
			if _clump_srcs[i].position.y != 0.0:
				_clump_srcs[i].position.y = 0.0
				clump_offsets[i] = Vector2.ZERO
				changed = true
		if changed:
			queue_redraw()

	# A single impulse travels across the tree. Pairs of leaf tips catch it
	# at different times. Only the source strip changes, never the destination.
	func _set_leaf_pose(i: int, wave: float, gust: float, breeze: float, direction: float) -> bool:
		if not _has_tip_poses:
			return false
		var power := clampf(gust * 0.88 + breeze * 0.42, 0.0, 1.0)
		var phase := _flutter_clock + 0.52 * wave + 1.42 * i + 0.75 * clump_norm_y[i] + 23.0 * _pose_stagger
		var impulse := sin(phase) + 0.21 * sin(phase * 1.77)
		var cutoff := 1.20 - power * (0.79 + 0.15 * clump_weights[i])
		var row := 0
		var shift := 0.0
		if absf(impulse) > cutoff and power > 0.02:
			shift = signf(lean) if absf(lean) > 0.08 else signf(direction)
			row = 1 if impulse > 0.0 else 2
			if shift * _flip_sign < 0.0:
				row += 2
		var offset := cell_size.y * row
		if _clump_srcs[i].position.y == offset:
			return false
		_clump_srcs[i].position.y = offset
		clump_offsets[i] = Vector2(shift, 0.0)
		return true

	## Zero-WindSim-call inner stepper used by batch IsoTreeWind.step_visible_trees() and step_clump_wind().
	## Receives pre-sampled tree-foot (g_foot, b_foot, wave_foot), unit screen wind direction (ux, uy),
	## wave scale, and signed horizontal screen wind direction wind_sign_x (-1.0 left .. +1.0 right).
	func step_clump_wind_fast(
		dt: float,
		g_foot: float,
		b_foot: float,
		wave_foot: float,
		wind_ux: float,
		wind_uy: float,
		wave_ap_scale: float,
		wind_sign_x: float = 1.0
	) -> bool:
		if not awake:
			if g_foot <= 0.001 and b_foot <= 0.001:
				return false
			awake = true
			pose_clock = _pose_stagger

		var lean_dir: float = clampf(wind_sign_x, -1.0, 1.0)
		if absf(lean_dir) < 0.001:
			lean_dir = -1.0 if wind_ux < 0.0 else 1.0

		# Damped wind response keeps the previous direction briefly on a reversal.
		var acc := _w0_sq * (push * g_foot * lean_dir - lean) - _two_damp_w0 * lean_speed
		lean_speed += acc * dt
		lean += lean_speed * dt

		# Snap gently back to rock-still rest in calm air so sleeping trees cost zero CPU.
		if g_foot <= 0.001 and b_foot <= 0.001 and absf(lean) < 0.004 and absf(lean_speed) < 0.004:
			reset_wind_pose()
			return true

		_flutter_clock = fmod(_flutter_clock + dt * (5.0 + 7.0 * clampf(g_foot + b_foot * 0.5, 0.0, 1.0)), 100.0 * TAU)
		pose_clock += dt
		if pose_clock < POSE_TIME:
			return false
		pose_clock = fmod(pose_clock, POSE_TIME)

		var visual_changed := false
		if not is_winter_bare:
			for i in _clump_count:
				var a := wave_foot - (_clump_rel_x[i] * wind_ux + _clump_rel_y[i] * wind_uy) * wave_ap_scale
				if _set_leaf_pose(i, a, g_foot, b_foot, lean_dir):
					visual_changed = true

		if visual_changed:
			queue_redraw()
		return visual_changed

	## Step the wind response each frame and sample leaf tips at 10 Hz.
	## Uses single combined WindSim sampling per tree + exact per-clump wave phase projected through rot_index.
	## Returns true when visible pixel pose changed (allowing caller to refresh swaying shadows).
	func step_clump_wind(
		dt: float,
		sim_state: CityStateRef,
		gust_foot: float = -1.0,
		breeze_foot: float = -1.0,
		rot_index: int = 0,
		screen_wind_dir: Vector2 = Vector2.ZERO
	) -> bool:
		if dt <= 0.0:
			return false
		var g_foot := gust_foot
		var b_foot := breeze_foot
		var wave_foot := 0.0
		var sdir := Vector2(0.920742, 0.390172)
		var wind_sign := 1.0
		const WAVE_AP_SCALE: float = TAU / WindSimRef.CLUMP_WAVE_LENGTH_PX

		var has_explicit_dir := is_finite(screen_wind_dir.x) and is_finite(screen_wind_dir.y) and screen_wind_dir.length_squared() > 1e-6
		if has_explicit_dir:
			sdir = screen_wind_dir.normalized()
			wind_sign = (-1.0 if sdir.x < 0.0 else 1.0) if absf(sdir.x) > 1e-4 else (-1.0 if sdir.y < 0.0 else 1.0)
		elif sim_state != null:
			sdir = WindSimRef.get_screen_wind_dir(sim_state, rot_index)
			wind_sign = WindSimRef.get_screen_wind_sign(sim_state, rot_index)

		var ux := sdir.x
		var uy := sdir.y

		if sim_state != null:
			if g_foot < 0.0 and b_foot < 0.0:
				if not WindSimRef.has_active_localized_wind(sim_state):
					if not awake:
						return false
					return step_clump_wind_fast(dt, 0.0, 0.0, 0.0, ux, uy, 0.0, wind_sign)
				var need_wave := (not is_winter_bare) and (((pose_clock if awake else _pose_stagger) + dt) >= POSE_TIME)
				if need_wave:
					var wv := WindSimRef.sample_localized_wind_vec3(sim_state, world_pos, sdir)
					g_foot = wv.x
					b_foot = wv.y
					wave_foot = wv.z
				else:
					var gb := WindSimRef.sample_localized_gust_breeze(sim_state, world_pos, sdir)
					g_foot = gb.x
					b_foot = gb.y
			else:
				if g_foot < 0.0:
					g_foot = WindSimRef.sample_localized_gust(sim_state, world_pos, sdir)
				if b_foot < 0.0:
					b_foot = WindSimRef.sample_localized_breeze(sim_state, world_pos, sdir)
				if not is_winter_bare and (((pose_clock if awake else _pose_stagger) + dt) >= POSE_TIME):
					wave_foot = WindSimRef.sample_clump_wave_phase(sim_state, world_pos, sdir)
		else:
			g_foot = maxf(g_foot, 0.0)
			b_foot = maxf(b_foot, 0.0)

		return step_clump_wind_fast(dt, g_foot, b_foot, wave_foot, ux, uy, WAVE_AP_SCALE, wind_sign)

	## Alternate sampler-driven step method (useful for custom wind fields and unit tests).
	## sample_clump_fn(world_pos: Vector2) -> Vector3(gust, breeze, wave_phase).
	func step_clump_wind_with_sampler(
		dt: float,
		gust_foot: float,
		breeze_foot: float,
		sample_clump_fn: Callable,
		wind_sign_x: float = 1.0
	) -> bool:
		if dt <= 0.0:
			return false
		var g_foot := maxf(gust_foot, 0.0)
		var b_foot := maxf(breeze_foot, 0.0)
		var lean_dir := -1.0 if wind_sign_x < 0.0 else 1.0

		if not awake:
			if g_foot <= 0.001 and b_foot <= 0.001:
				return false
			awake = true
			pose_clock = _pose_stagger

		var acc := _w0_sq * (push * g_foot * lean_dir - lean) - _two_damp_w0 * lean_speed
		lean_speed += acc * dt
		lean += lean_speed * dt

		if g_foot <= 0.001 and b_foot <= 0.001 and absf(lean) < 0.004 and absf(lean_speed) < 0.004:
			reset_wind_pose()
			return true

		_flutter_clock = fmod(_flutter_clock + dt * (5.0 + 7.0 * clampf(g_foot + b_foot * 0.5, 0.0, 1.0)), 100.0 * TAU)
		pose_clock += dt
		if pose_clock < POSE_TIME:
			return false
		pose_clock = fmod(pose_clock, POSE_TIME)

		var visual_changed := false
		if not is_winter_bare:
			var has_fn := sample_clump_fn.is_valid()
			for i in _clump_count:
				var g := g_foot
				var b := b_foot
				var a := 0.0
				if has_fn:
					var wp := Vector2(world_pos.x + _clump_rel_x[i], world_pos.y + _clump_rel_y[i])
					var res = sample_clump_fn.call(wp)
					if res is Vector3:
						g = (res as Vector3).x
						b = (res as Vector3).y
						a = (res as Vector3).z
				if _set_leaf_pose(i, a, g, b, lean_dir):
					visual_changed = true

		if visual_changed:
			queue_redraw()
		return visual_changed

	func _draw() -> void:
		_draw_registered(self, Transform2D.IDENTITY, Color.WHITE)

	func draw_shadow_silhouette(canvas: CanvasItem, shadow_xform: Transform2D, shadow_col: Color) -> void:
		_draw_registered(canvas, shadow_xform, shadow_col)

	func _draw_registered(canvas: CanvasItem, xf: Transform2D, tint: Color) -> void:
		if canvas == null:
			return
		if flip_h:
			xf.x = -xf.x
		if canvas != self or flip_h:
			canvas.draw_set_transform_matrix(xf)
		if is_winter_bare and bare_tex != null:
			canvas.draw_texture_rect_region(bare_tex, _local_rect, bare_src, tint)
		elif atlas_tex != null:
			canvas.draw_texture_rect_region(atlas_tex, _local_rect, _slot1_src, tint)
			canvas.draw_texture_rect_region(atlas_tex, _local_rect, _slot0_src, tint)
			for src in _clump_srcs:
				canvas.draw_texture_rect_region(atlas_tex, _local_rect, src, tint)
		if canvas == self and flip_h:
			canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

	## Optional helper for flipped river reflections matching current clump pose.
	func draw_reflection_silhouette(canvas: CanvasItem, refl_xform: Transform2D, tint: Color = Color.WHITE) -> void:
		draw_shadow_silhouette(canvas, refl_xform, tint)


# Backward-compatible alias so both IsoTreeWind.ClumpTreeNode and IsoTreeWind.ClumpTreeSprite refer to the same class.
const ClumpTreeSprite = ClumpTreeNode


static func make_species_key(sheet_name: String, col: int) -> String:
	return "%s:%d" % [sheet_name, col]


static func _default_anchor_for_sheet(sheet_name: String) -> Vector2:
	if sheet_name == "flora_biomes":
		return DEFAULT_BIOMES_ANCHOR
	return DEFAULT_TREES_ANCHOR


static func _default_can_go_winter_bare(sheet_name: String, col: int, is_pine_flag: bool) -> bool:
	if is_pine_flag:
		return false
	if sheet_name == "flora_trees":
		# Cols 0,1 = evergreen pines; cols 2..5 = sakura/willow/oak (bare Winter branches).
		return col >= 2
	if sheet_name == "flora_biomes":
		# Col 6 = Delta weeping cypress (bare Winter silhouette); jungle cols 0,1,3 & canyon pine 4 stay evergreen.
		return col == 6
	return false


static func _load_tex_safe(res_path: String) -> Texture2D:
	return IsoAssetIORef.load_texture(res_path)


func load_manifest(manifest_path: String = MANIFEST_PATH, grade_shader: Shader = null) -> bool:
	if grade_shader != null:
		_grade_shader = grade_shader
	elif _grade_shader == null and ResourceLoader.exists(SHADER_DIORAMA_GRADE):
		_grade_shader = ResourceLoader.load(SHADER_DIORAMA_GRADE) as Shader

	_ensure_winter_sheet("flora_trees", TEX_TREES_WINTER, TEX_TREES_WINTER_N)
	_ensure_winter_sheet("flora_biomes", TEX_BIOMES_WINTER, TEX_BIOMES_WINTER_N)

	var root: Dictionary = IsoAssetIORef.load_json_dict(manifest_path)
	if root.is_empty():
		_loaded = false
		return false

	_species_cache.clear()
	_species_materials.clear()
	_species_mat_list.clear()
	_atmo_synced = false

	_forms = IsoAssetIORef.load_json_dict(GROVE + "forms.json")
	_centres = IsoAssetIORef.load_json_dict(GROVE + "centres.json")

	# Support top-level keys "flora_trees" / "flora_biomes" OR nested under "sheets".
	var sheets_root: Dictionary = root.get("sheets", root) if (root.get("sheets", null) is Dictionary) else root
	for sheet_name in ["flora_trees", "flora_biomes"]:
		if not sheets_root.has(sheet_name):
			continue
		var block = sheets_root[sheet_name]
		if block is Dictionary:
			for k in (block as Dictionary).keys():
				var entry = (block as Dictionary)[k]
				if not (entry is Dictionary):
					continue
				var col_idx := int((entry as Dictionary).get("col", int(String(k)) if String(k).is_valid_int() else -1))
				if col_idx >= 0:
					_register_species_entry(sheet_name, col_idx, entry as Dictionary)
		elif block is Array:
			for entry in (block as Array):
				if not (entry is Dictionary):
					continue
				var col_idx := int((entry as Dictionary).get("col", -1))
				if col_idx >= 0:
					_register_species_entry(sheet_name, col_idx, entry as Dictionary)

	_loaded = not _species_cache.is_empty()
	return _loaded


func _ensure_winter_sheet(sheet_name: String, tex_path: String, norm_path: String) -> void:
	if not _winter_textures.has(sheet_name):
		var wtex := _load_tex_safe(tex_path)
		if wtex != null:
			_winter_textures[sheet_name] = wtex
	if not _winter_normals.has(sheet_name):
		var wntex := _load_tex_safe(norm_path)
		if wntex != null:
			_winter_normals[sheet_name] = wntex
	if not _winter_materials.has(sheet_name) and _grade_shader != null:
		var wmat := ShaderMaterial.new()
		wmat.shader = _grade_shader
		var wntex: Texture2D = _winter_normals.get(sheet_name, null) as Texture2D
		if wntex != null:
			wmat.set_shader_parameter("normal_tex", wntex)
			wmat.set_shader_parameter("has_normal", 1.0)
		else:
			wmat.set_shader_parameter("has_normal", 0.0)
		wmat.set_shader_parameter("has_snow_map", 0.0)
		wmat.set_shader_parameter("wind_sway_amp", 0.0)
		wmat.set_shader_parameter("wind_flutter_amp", 0.0)
		_winter_materials[sheet_name] = wmat
		_winter_mat_list.append(wmat)
		_atmo_synced = false


const Maples := preload("res://scripts/iso/iso_lake_maples.gd")
const GROVE := "res://assets/iso/weather_maps/trees/grove/"


func _register_species_entry(sheet_name: String, col: int, entry: Dictionary, form: String = "") -> void:
	var variants: Array = _forms.get(make_species_key(sheet_name, col), [])
	# The source split still supplies all foot and spring data. A complete
	# new drawing inherits those slots without retaining a duplicate atlas.
	var oak := sheet_name == "flora_trees" and col == Maples.OAK
	if form.is_empty() and (variants.size() == 1 or (oak and not variants.is_empty())):
		entry = _shape_entry(entry, variants.front())
	var atlas_path := String(entry.get("atlas", ""))
	var atlas_n_path := String(entry.get("atlas_n", ""))
	var atlas_cap_path := String(entry.get("atlas_cap", ""))

	var atlas_tex := _load_tex_safe(atlas_path)
	if atlas_tex == null:
		return
	var atlas_n_tex := _load_tex_safe(atlas_n_path)
	var atlas_cap_tex := _load_tex_safe(atlas_cap_path)

	var cell_w := int(entry.get("cell_w", 48 if sheet_name == "flora_biomes" else 64))
	var cell_h := int(entry.get("cell_h", 64))
	var is_pine := bool(entry.get("is_pine", (sheet_name == "flora_trees" and col <= 1) or (sheet_name == "flora_biomes" and col == 4)))
	var default_can_bare := (not bool(entry["is_evergreen"])) if entry.has("is_evergreen") else _default_can_go_winter_bare(sheet_name, col, is_pine)
	var can_bare := bool(entry.get("can_go_winter_bare", default_can_bare))
	var clumps: Array = entry.get("clumps", [])
	var skey := make_species_key(sheet_name, col) + form

	var spec := {
		"species_key": skey,
		"sheet": sheet_name,
		"col": col,
		"name": String(entry.get("name", skey)),
		"cell_w": cell_w,
		"cell_h": cell_h,
		"is_pine": is_pine,
		"can_go_winter_bare": can_bare,
		"push": float(entry.get("push", 3.6 if is_pine else 2.2)),
		"spring_period": float(entry.get("spring_period", 2.8 if is_pine else 2.2)),
		"damping": float(entry.get("damping", 0.22 if is_pine else 0.35)),
		"atlas_path": atlas_path,
		"atlas_tex": atlas_tex,
		"atlas_n_tex": atlas_n_tex,
		"atlas_cap_tex": atlas_cap_tex,
		"clumps": clumps,
	}
	var shape_name := String(spec.name)
	if Maples.FORMS.has(shape_name):
		var bare_path := GROVE + shape_name + "_winter"
		_ensure_winter_sheet(shape_name, bare_path + ".png", bare_path + "_n.png")
		spec.winter_sheet = shape_name
	_species_cache[skey] = spec

	if _grade_shader != null:
		var mat := ShaderMaterial.new()
		mat.shader = _grade_shader
		if atlas_n_tex != null:
			mat.set_shader_parameter("normal_tex", atlas_n_tex)
			mat.set_shader_parameter("has_normal", 1.0)
		else:
			mat.set_shader_parameter("has_normal", 0.0)
		if atlas_cap_tex != null:
			mat.set_shader_parameter("snow_map", atlas_cap_tex)
			mat.set_shader_parameter("has_snow_map", 1.0)
		else:
			mat.set_shader_parameter("has_snow_map", 0.0)
		mat.set_shader_parameter("wind_sway_amp", 0.0)
		mat.set_shader_parameter("wind_flutter_amp", 0.0)
		mat.set_shader_parameter("foliage_finish",true)
		_species_materials[skey] = mat
		_species_mat_list.append(mat)
		_atmo_synced = false

	# Distant pines belong to the landmark plate. Freestanding coastal
	# trees have their own registered needle, normal and snow rows.
	if form.is_empty() and sheet_name == "flora_trees" and col in [0, 1]:
		var height := "_tall" if col == 0 else "_short"
		for stand: String in ["fjord", "shield"]:
			_register_species_entry(sheet_name, col, _shape_entry(entry, stand + height), "/" + stand)

	# Each shape has the same trunk, interior and bough slots as its parent
	# species. Register once, including its own paired snow and normal maps.
	if form.is_empty() and variants.size() > 1:
		for shape: String in variants:
			if oak and shape == variants.front():
				continue
			_register_species_entry(sheet_name, col, _shape_entry(entry, shape), "/" + shape)


func _shape_entry(parent: Dictionary, shape: String) -> Dictionary:
	var variant := parent.duplicate()
	var prefix := GROVE + shape
	variant["atlas"] = prefix + ".png"
	variant["atlas_n"] = prefix + "_n.png"
	variant["atlas_cap"] = prefix + "_cap_map.png"
	variant["name"] = shape
	# Gusts travel through the centre of the actual painted boughs. Keep
	# the original species spring and damping, and leave its template intact.
	var points: Array = _centres.get(shape, [])
	var branches: Array = parent.get("clumps", [])
	if points.size() == branches.size():
		var slots: Array = branches.duplicate(true)
		var height := -_default_anchor_for_sheet(String(parent.sheet)).y
		for i in slots.size():
			slots[i].center = points[i]
			slots[i].norm_y = (height - float(points[i][1])) / height
		variant["clumps"] = slots
	return variant


func is_loaded() -> bool:
	return _loaded


func has_species(sheet_name: String, col: int) -> bool:
	return _species_cache.has(make_species_key(sheet_name, col))


func has_species_key(species_key: String) -> bool:
	return _species_cache.has(species_key)


func get_species_keys() -> Array[String]:
	var out: Array[String] = []
	for k in _species_cache.keys():
		out.append(String(k))
	out.sort()
	return out


func get_species_data(species_key: String) -> Dictionary:
	return _species_cache.get(species_key, {})


func get_species_material(species_key: String) -> ShaderMaterial:
	return _species_materials.get(species_key, null) as ShaderMaterial


func get_winter_material(sheet_name: String) -> ShaderMaterial:
	return _winter_materials.get(sheet_name, null) as ShaderMaterial


func get_all_materials() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for mat in _species_materials.values():
		if mat is ShaderMaterial:
			out.append(mat as ShaderMaterial)
	for wmat in _winter_materials.values():
		if wmat is ShaderMaterial:
			out.append(wmat as ShaderMaterial)
	return out


## Frustum-culled batch clump wind stepper for 96x96 Continent & Legacy Valley trees.
## Checks AABB against visible_rect first (caller pads >= 160-200 px for cast shadows!),
## resets awake trees leaving visible_rect cleanly to sleep, skips calm air in O(1),
## and samples localized wind ONCE per visible tree + exact per-clump wave phase.
static func step_visible_trees(
	trees: Array,
	visible_rect: Rect2,
	dt: float,
	sim_state: CityStateRef,
	rot_index: int = 0,
	screen_wind_dir: Vector2 = Vector2.ZERO
) -> bool:
	if dt <= 0.0 or sim_state == null or trees.is_empty():
		return false

	var use_cull := visible_rect.size.x > 0.0 and visible_rect.size.y > 0.0
	var rx0 := visible_rect.position.x
	var ry0 := visible_rect.position.y
	var rx1 := rx0 + visible_rect.size.x
	var ry1 := ry0 + visible_rect.size.y

	var sdir: Vector2
	var wind_sign: float
	var has_explicit_dir := is_finite(screen_wind_dir.x) and is_finite(screen_wind_dir.y) and screen_wind_dir.length_squared() > 1e-6
	if has_explicit_dir:
		sdir = screen_wind_dir.normalized()
		wind_sign = (-1.0 if sdir.x < 0.0 else 1.0) if absf(sdir.x) > 1e-4 else (-1.0 if sdir.y < 0.0 else 1.0)
	else:
		sdir = WindSimRef.get_screen_wind_dir(sim_state, rot_index)
		wind_sign = WindSimRef.get_screen_wind_sign(sim_state, rot_index)
	var ux: float = sdir.x
	var uy: float = sdir.y

	var any_changed := false
	if not WindSimRef.has_active_localized_wind(sim_state):
		for i in trees.size():
			var cn: ClumpTreeNode = trees[i] as ClumpTreeNode
			if cn == null or not is_instance_valid(cn) or not cn.awake:
				continue
			if use_cull:
				var wp := cn.world_pos
				if wp.x < rx0 or wp.x > rx1 or wp.y < ry0 or wp.y > ry1:
					cn.reset_wind_pose()
					continue
			if not cn.visible:
				continue
			if cn.step_clump_wind_fast(dt, 0.0, 0.0, 0.0, ux, uy, 0.0, wind_sign):
				any_changed = true
		return any_changed

	const WAVE_AP_SCALE: float = TAU / WindSimRef.CLUMP_WAVE_LENGTH_PX

	for i in trees.size():
		var cn: ClumpTreeNode = trees[i] as ClumpTreeNode
		if cn == null or not is_instance_valid(cn):
			continue
		var wp := cn.world_pos
		if use_cull and (wp.x < rx0 or wp.x > rx1 or wp.y < ry0 or wp.y > ry1):
			if cn.awake:
				cn.reset_wind_pose()
			continue
		if not cn.visible:
			continue
		var need_wave := (not cn.is_winter_bare) and (((cn.pose_clock if cn.awake else cn._pose_stagger) + dt) >= POSE_TIME)
		if need_wave:
			var wv := WindSimRef.sample_localized_wind_vec3(sim_state, wp, sdir)
			if cn.step_clump_wind_fast(dt, wv.x, wv.y, wv.z, ux, uy, WAVE_AP_SCALE, wind_sign):
				any_changed = true
		else:
			var gb := WindSimRef.sample_localized_gust_breeze(sim_state, wp, sdir)
			if cn.step_clump_wind_fast(dt, gb.x, gb.y, 0.0, ux, uy, WAVE_AP_SCALE, wind_sign):
				any_changed = true
	return any_changed


func sync_atmosphere(
	dusk: float,
	night: float,
	rain: float,
	season_summer: float,
	season_autumn: float,
	season_winter: float,
	winter_cool: float,
	foliage_snow_stage: int,
	sun_dir: Vector3,
	point_lights: PackedVector4Array,
	light_count: int
) -> void:
	var lc := clampi(light_count, 0, 8)
	var copy_n := mini(lc, point_lights.size())
	var stage := clampi(foliage_snow_stage, 0, 3)

	var first := not _atmo_synced
	var d_dusk := first or absf(dusk - _last_dusk) > 0.0005
	var d_night := first or absf(night - _last_night) > 0.0005
	var d_rain := first or absf(rain - _last_rain) > 0.0005
	var d_summer := first or absf(season_summer - _last_summer) > 0.0005
	var d_autumn := first or absf(season_autumn - _last_autumn) > 0.0005
	var d_winter := first or absf(season_winter - _last_winter) > 0.0005
	var d_wcool := first or absf(winter_cool - _last_winter_cool) > 0.0005
	var d_stage := first or stage != _last_snow_stage
	var d_sun := first or sun_dir.distance_squared_to(_last_sun_dir) > 0.00001
	var d_lc := first or lc != _last_light_count

	var d_lights := false
	if lc > 0:
		if first or d_lc:
			d_lights = true
			for i in copy_n:
				var v := point_lights[i]
				_padded_lights[i] = v
				_cached_lights[i] = v
			for i in range(copy_n, 8):
				_padded_lights[i] = Vector4.ZERO
				_cached_lights[i] = Vector4.ZERO
		else:
			for i in copy_n:
				var v := point_lights[i]
				var prev := _cached_lights[i]
				if absf(v.x - prev.x) > 0.005 or absf(v.y - prev.y) > 0.005 or absf(v.z - prev.z) > 0.005 or absf(v.w - prev.w) > 0.001:
					d_lights = true
					_padded_lights[i] = v
					_cached_lights[i] = v
			for i in range(copy_n, 8):
				if _cached_lights[i] != Vector4.ZERO:
					d_lights = true
					_padded_lights[i] = Vector4.ZERO
					_cached_lights[i] = Vector4.ZERO

	if not (d_dusk or d_night or d_rain or d_summer or d_autumn or d_winter or d_wcool or d_stage or d_sun or d_lc or d_lights):
		return

	_atmo_synced = true
	_last_dusk = dusk
	_last_night = night
	_last_rain = rain
	_last_summer = season_summer
	_last_autumn = season_autumn
	_last_winter = season_winter
	_last_winter_cool = winter_cool
	_last_snow_stage = stage
	_last_sun_dir = sun_dir
	_last_light_count = lc

	for sm in _species_mat_list:
		if sm == null:
			continue
		if d_dusk:
			sm.set_shader_parameter("dusk_amount", dusk)
		if d_night:
			sm.set_shader_parameter("night_amount", night)
		if d_rain:
			sm.set_shader_parameter("rain_amount", rain)
		if d_summer:
			sm.set_shader_parameter("season_summer", season_summer)
		if d_autumn:
			sm.set_shader_parameter("season_autumn", season_autumn)
		if d_winter:
			sm.set_shader_parameter("season_winter", season_winter)
		if d_wcool:
			sm.set_shader_parameter("winter_cool", winter_cool)
		if d_stage:
			sm.set_shader_parameter("snow_stage", stage)
		if d_sun:
			sm.set_shader_parameter("sun_dir", sun_dir)
		if d_lc:
			sm.set_shader_parameter("point_light_count", lc)
		if d_lights:
			sm.set_shader_parameter("point_lights", _padded_lights)

	for sm in _winter_mat_list:
		if sm == null:
			continue
		if d_dusk:
			sm.set_shader_parameter("dusk_amount", dusk)
		if d_night:
			sm.set_shader_parameter("night_amount", night)
		if d_rain:
			sm.set_shader_parameter("rain_amount", rain)
		if d_summer:
			sm.set_shader_parameter("season_summer", season_summer)
		if d_autumn:
			sm.set_shader_parameter("season_autumn", season_autumn)
		if d_winter:
			sm.set_shader_parameter("season_winter", season_winter)
		if d_wcool:
			sm.set_shader_parameter("winter_cool", winter_cool)
		if first:
			sm.set_shader_parameter("snow_stage", 0)
		if d_sun:
			sm.set_shader_parameter("sun_dir", sun_dir)
		if d_lc:
			sm.set_shader_parameter("point_light_count", lc)
		if d_lights:
			sm.set_shader_parameter("point_lights", _padded_lights)


func grove_key(sheet_name: String, col: int, cell: Vector2i, coast: String = "") -> String:
	if sheet_name != "flora_trees" or col not in [0, 1]:
		return ""
	var base := make_species_key(sheet_name, col)
	# On exposed banks, inland forms still grow among the windswept pines.
	# Always sample in grid space, before the camera turns or the wind rises.
	if not coast.is_empty() and posmod(hash(cell), 4) != 0:
		return base + "/" + coast
	var choices: Array = _forms.get(base, [])
	if choices.is_empty():
		return ""
	var stand := hash(Vector2i(cell.x >> 3, cell.y >> 3))
	var pick := posmod(((cell.x-cell.y) >> 1) + ((cell.x+cell.y) >> 2) + stand, choices.size())
	return base + "/" + String(choices[pick])


func create_clump_tree_node(
	sheet_name: String,
	col: int,
	world_pos: Vector2,
	anchor_offset: Vector2 = Vector2.ZERO,
	flip_h: bool = false,
	variant: String = ""
) -> ClumpTreeNode:
	var skey := make_species_key(sheet_name, col)
	if not _species_cache.has(skey):
		return null
	if not variant.is_empty() and _species_cache.has(variant):
		skey = variant
	var spec: Dictionary = _species_cache[skey]
	var resolved_anchor := anchor_offset if anchor_offset != Vector2.ZERO else _default_anchor_for_sheet(sheet_name)
	var cw: float = float(spec["cell_w"])
	var ch: float = float(spec["cell_h"])
	var winter_sheet: String = spec.get("winter_sheet", sheet_name)
	var bare_tex: Texture2D = _winter_textures.get(winter_sheet, null) as Texture2D
	var bare_src := Rect2(0.0 if spec.has("winter_sheet") else float(col) * cw, 0.0, cw, ch)
	var bare_mat: ShaderMaterial = _winter_materials.get(winter_sheet, null) as ShaderMaterial
	var clump_mat: ShaderMaterial = _species_materials.get(skey, null) as ShaderMaterial

	var node := ClumpTreeNode.new()
	node.configure_species(spec, world_pos, resolved_anchor, flip_h, clump_mat, bare_tex, bare_src, bare_mat)
	return node


func detach_resources() -> void:
	for mat in _species_materials.values():
		var sm := mat as ShaderMaterial
		if sm != null:
			sm.set_shader_parameter("normal_tex", null)
			sm.set_shader_parameter("snow_map", null)
			sm.set_shader_parameter("emit_tex", null)
			sm.set_shader_parameter("trail_tex", null)
	for wmat in _winter_materials.values():
		var sm := wmat as ShaderMaterial
		if sm != null:
			sm.set_shader_parameter("normal_tex", null)
			sm.set_shader_parameter("snow_map", null)
			sm.set_shader_parameter("emit_tex", null)
			sm.set_shader_parameter("trail_tex", null)
	_species_materials.clear()
	_winter_materials.clear()
	_species_mat_list.clear()
	_winter_mat_list.clear()
	_species_cache.clear()
	_winter_textures.clear()
	_winter_normals.clear()
	_grade_shader = null
	_atmo_synced = false
	_loaded = false
