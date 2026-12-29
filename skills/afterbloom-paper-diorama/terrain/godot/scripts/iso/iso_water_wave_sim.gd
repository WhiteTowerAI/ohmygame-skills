class_name IsoWaterWaveSim
extends Node

## GPU ping-pong 2:1 anisotropic shallow-water wave simulator with 4-slot continent multi-plate
## support, smooth 4 px bank + advancing ice-front sponge damping, and zero-leak cleanup.
## Reads IsoTrailCanvas channel G (fresh paint impulse >= 0.22) strictly on unfrozen open water.

const SHADER_PATH := "res://shaders/iso/iso_water_wave.gdshader"
const MAX_WATER_PLATES: int = 4
const WAVE_DECAY_FRAMES: int = 320

var _win_size: Vector2i = Vector2i(512, 288)
var _origin: Vector2i = Vector2i.ZERO
var _cur: int = 0
var _configured: bool = false
var _ignore_prev_next: bool = true
var _last_paused: bool = false
var _is_sleeping: bool = true
var _active_frames_remaining: int = 0
var _water_rot_index: int = 0
var _water_y_offset: float = 0.0
var _dispatch_count: int = 0

var _vps: Array[SubViewport] = []
var _mats: Array[ShaderMaterial] = []
var _shader: Shader = null
var _fallback_tex: ImageTexture = null

# Active water plate slots (up to 4 intersecting plates in continent mode, or 1 in legacy valley).
var _plates: Array[Dictionary] = []
var _freeze_amount: float = 0.0
var _plate_rects: PackedVector4Array = PackedVector4Array()
var _plate_metas: PackedVector4Array = PackedVector4Array()

# Per-slot cached uniform state to avoid redundant set_shader_parameter() calls.
var _slot_has_trail: PackedInt32Array = PackedInt32Array([-1, -1])
var _slot_trail_tex: Array[Texture2D] = [null, null]
var _slot_origin_x: PackedInt32Array = PackedInt32Array([999999, 999999])
var _slot_origin_y: PackedInt32Array = PackedInt32Array([999999, 999999])
var _slot_scroll_x: PackedInt32Array = PackedInt32Array([999999, 999999])
var _slot_scroll_y: PackedInt32Array = PackedInt32Array([999999, 999999])
var _slot_paused: PackedInt32Array = PackedInt32Array([-1, -1])
var _slot_ignore_prev: PackedInt32Array = PackedInt32Array([-1, -1])
var _slot_clear_all: PackedInt32Array = PackedInt32Array([-1, -1])


func _init() -> void:
	_plate_rects.resize(MAX_WATER_PLATES)
	_plate_metas.resize(MAX_WATER_PLATES)
	_ensure_fallback_tex()


func _exit_tree() -> void:
	detach_resources()


func _ensure_fallback_tex() -> void:
	if _fallback_tex == null:
		var fb_img := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
		fb_img.set_pixel(0, 0, Color8(128, 128, 0, 255))
		_fallback_tex = ImageTexture.create_from_image(fb_img)


func detach_resources() -> void:
	for mat in _mats:
		if mat != null:
			mat.set_shader_parameter("prev_wave", null)
			mat.set_shader_parameter("trail_tex", null)
			for s in MAX_WATER_PLATES:
				mat.set_shader_parameter("river_mask_%d" % s, null)
				mat.set_shader_parameter("ice_map_%d" % s, null)
	_mats.clear()
	_vps.clear()
	_plates.clear()
	_slot_trail_tex[0] = null
	_slot_trail_tex[1] = null
	_configured = false
	_ignore_prev_next = true
	_last_paused = false
	_is_sleeping = true
	_active_frames_remaining = 0
	_shader = null


func configure(win_size: Vector2i = Vector2i(512, 288)) -> void:
	_win_size = Vector2i(maxi(win_size.x, 16), maxi(win_size.y, 16))
	_cur = 0
	_ignore_prev_next = true
	_last_paused = false
	_is_sleeping = true
	_active_frames_remaining = 0
	_ensure_fallback_tex()

	if _shader == null:
		_shader = load(SHADER_PATH) as Shader

	for mat in _mats:
		if mat != null:
			mat.set_shader_parameter("prev_wave", null)
			mat.set_shader_parameter("trail_tex", null)
			for s in MAX_WATER_PLATES:
				mat.set_shader_parameter("river_mask_%d" % s, null)
				mat.set_shader_parameter("ice_map_%d" % s, null)
	for vp in _vps:
		if vp != null and is_instance_valid(vp):
			if vp.get_parent() == self:
				remove_child(vp)
			vp.free()
	_vps.clear()
	_mats.clear()

	var win_sz_f := Vector2(_win_size)
	for i in 2:
		var vp := SubViewport.new()
		vp.name = "IsoWaveVP_%d" % i
		vp.size = _win_size
		vp.transparent_bg = false
		vp.use_hdr_2d = false
		vp.disable_3d = true
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

		var rect := ColorRect.new()
		rect.name = "IsoWaveRect"
		rect.position = Vector2.ZERO
		rect.size = win_sz_f
		rect.color = Color(128.0 / 255.0, 128.0 / 255.0, 0.0, 1.0)
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

		var mat := ShaderMaterial.new()
		mat.shader = _shader
		mat.set_shader_parameter("sim_size", win_sz_f)
		mat.set_shader_parameter("sim_origin", Vector2(_origin))
		mat.set_shader_parameter("scroll_px", Vector2.ZERO)
		mat.set_shader_parameter("plate_count", 0)
		mat.set_shader_parameter("freeze_amount", _freeze_amount)
		mat.set_shader_parameter("paused", 0.0)
		mat.set_shader_parameter("ignore_prev", 1.0)
		mat.set_shader_parameter("clear_all", 1.0)
		mat.set_shader_parameter("has_trail", 0.0)
		mat.set_shader_parameter("water_rot_index", _water_rot_index)
		mat.set_shader_parameter("water_y_offset", _water_y_offset)
		rect.material = mat

		vp.add_child(rect)
		add_child(vp)
		_vps.append(vp)
		_mats.append(mat)
		_slot_has_trail[i] = 0
		_slot_trail_tex[i] = null
		_slot_origin_x[i] = _origin.x
		_slot_origin_y[i] = _origin.y
		_slot_scroll_x[i] = 0
		_slot_scroll_y[i] = 0
		_slot_paused[i] = 0
		_slot_ignore_prev[i] = 1
		_slot_clear_all[i] = 1

	# Ping-pong prev_wave references are invariant per slot; bind once.
	_mats[0].set_shader_parameter("prev_wave", _vps[1].get_texture())
	_mats[1].set_shader_parameter("prev_wave", _vps[0].get_texture())

	_configured = true
	_sync_plate_uniforms()
	clear_waves()


## Single-plate convenience setter (legacy 18/24/28 valley slabs & standalone unit tests).
func set_water_context(
	river_mask_tex: Texture2D,
	ice_map_tex: Texture2D,
	plate_world_origin: Vector2,
	plate_size: Vector2,
	freeze_amount: float,
	ice_max_dist: float,
	ice_dist_scale: float
) -> void:
	_freeze_amount = clampf(freeze_amount, 0.0, 1.0)
	_plates.clear()
	_plates.append({
		"rect": Rect2(plate_world_origin, Vector2(maxf(plate_size.x, 1.0), maxf(plate_size.y, 1.0))),
		"river_mask_tex": river_mask_tex,
		"ice_map_tex": ice_map_tex,
		"max_dist": maxf(ice_max_dist, 1.0),
		"dist_scale": maxf(ice_dist_scale, 0.25),
	})
	_sync_plate_uniforms()


## Multi-plate setter for 96x96 continent mode (binds up to 4 water plates intersecting the wave window).
## Each plate entry supports {rect: Rect2, river_mask_tex: Texture2D, ice_map_tex: Texture2D, max_dist: float, dist_scale: float}.
func set_water_plates(plates: Array, freeze_amount: float = -1.0) -> void:
	if freeze_amount >= 0.0:
		_freeze_amount = clampf(freeze_amount, 0.0, 1.0)
	_plates.clear()
	var limit: int = mini(plates.size(), MAX_WATER_PLATES)
	for i in limit:
		var item = plates[i]
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var r: Rect2
		if d.has("rect") and d["rect"] is Rect2:
			r = d["rect"]
		else:
			var orig: Vector2 = d.get("origin", d.get("plate_origin", Vector2.ZERO))
			var sz: Vector2 = d.get("size", d.get("plate_size", Vector2(768.0, 560.0)))
			r = Rect2(orig, sz)
		r.size = Vector2(maxf(r.size.x, 1.0), maxf(r.size.y, 1.0))
		var rm_tex: Texture2D = d.get("river_mask_tex", d.get("river_mask", null)) as Texture2D
		var im_tex: Texture2D = d.get("ice_map_tex", d.get("ice_map", null)) as Texture2D
		var m_dist: float = maxf(float(d.get("max_dist", d.get("ice_max_dist", 52.0))), 1.0)
		var d_scale: float = maxf(float(d.get("dist_scale", d.get("ice_dist_scale", 4.0))), 0.25)
		_plates.append({
			"rect": r,
			"river_mask_tex": rm_tex,
			"ice_map_tex": im_tex,
			"max_dist": m_dist,
			"dist_scale": d_scale,
		})
	_sync_plate_uniforms()


func set_rotation_context(rot_index: int, y_offset: float = 0.0) -> void:
	var next_rot: int = posmod(rot_index, 4)
	if next_rot == _water_rot_index and absf(y_offset - _water_y_offset) <= 0.001:
		return
	var rot_changed: bool = (next_rot != _water_rot_index)
	_water_rot_index = next_rot
	_water_y_offset = y_offset
	if not _configured:
		return
	for mat in _mats:
		mat.set_shader_parameter("water_rot_index", _water_rot_index)
		mat.set_shader_parameter("water_y_offset", _water_y_offset)
	if rot_changed:
		clear_waves()


func get_rotation_index() -> int:
	return _water_rot_index


func get_water_y_offset() -> float:
	return _water_y_offset


func set_freeze_amount(freeze_amount: float) -> void:
	var next_freeze := clampf(freeze_amount, 0.0, 1.0)
	if absf(next_freeze - _freeze_amount) <= 0.0005:
		return
	_freeze_amount = next_freeze
	if not _configured:
		return
	for mat in _mats:
		mat.set_shader_parameter("freeze_amount", _freeze_amount)


func _sync_plate_uniforms() -> void:
	if not _configured:
		return
	var pcount: int = mini(_plates.size(), MAX_WATER_PLATES)

	for s in MAX_WATER_PLATES:
		if s < pcount:
			var p: Dictionary = _plates[s]
			var r: Rect2 = p["rect"]
			var rm_tex: Texture2D = p["river_mask_tex"]
			var im_tex: Texture2D = p["ice_map_tex"]
			_plate_rects[s] = Vector4(r.position.x, r.position.y, r.size.x, r.size.y)
			_plate_metas[s] = Vector4(
				1.0 if rm_tex != null else 0.0,
				1.0 if im_tex != null else 0.0,
				float(p["max_dist"]),
				float(p["dist_scale"])
			)
		else:
			_plate_rects[s] = Vector4(0.0, 0.0, 1.0, 1.0)
			_plate_metas[s] = Vector4(0.0, 0.0, 52.0, 4.0)

	for mat in _mats:
		mat.set_shader_parameter("plate_count", pcount)
		mat.set_shader_parameter("plate_rects", _plate_rects)
		mat.set_shader_parameter("plate_meta", _plate_metas)
		mat.set_shader_parameter("freeze_amount", _freeze_amount)
		for s in MAX_WATER_PLATES:
			if s < pcount:
				var p: Dictionary = _plates[s]
				mat.set_shader_parameter("river_mask_%d" % s, p["river_mask_tex"])
				mat.set_shader_parameter("ice_map_%d" % s, p["ice_map_tex"])
			else:
				mat.set_shader_parameter("river_mask_%d" % s, null)
				mat.set_shader_parameter("ice_map_%d" % s, null)


func step_waves(
	trail_tex: Texture2D,
	new_origin: Vector2i,
	paused: bool = false,
	has_fresh_impulse: bool = true
) -> void:
	if not _configured:
		configure(_win_size)

	# Deep Winter full freeze (ice_freeze >= 0.99): zero open water exists anywhere.
	# Clear once if still awake, then enter sleep so camera pans dispatch ZERO GPU wave passes!
	if _freeze_amount >= 0.99:
		_last_paused = true
		if _is_sleeping:
			_origin = new_origin
			return
		_dispatch_wave_pass(null, new_origin, Vector2i.ZERO, true, true)
		_is_sleeping = true
		_active_frames_remaining = 0
		_ignore_prev_next = true
		return

	# When paused (e.g. sim_speed == 0 while open water has ripples), skip GPU work if sleeping or stationary.
	if paused:
		if _is_sleeping:
			_last_paused = true
			return
		var scroll_p := Vector2i.ZERO if _ignore_prev_next else (new_origin - _origin)
		if _last_paused and scroll_p == Vector2i.ZERO and not _ignore_prev_next:
			return
		_dispatch_wave_pass(trail_tex, new_origin, scroll_p, true, false)
		return

	# When zero water plates intersect the simulation window, keep neutral 128 and auto-sleep.
	if _plates.is_empty():
		_last_paused = false
		if _is_sleeping:
			return
		_dispatch_wave_pass(null, new_origin, Vector2i.ZERO, false, true)
		_is_sleeping = true
		_active_frames_remaining = 0
		_ignore_prev_next = true
		return

	var excited := has_fresh_impulse and trail_tex != null
	if excited:
		_is_sleeping = false
		_active_frames_remaining = WAVE_DECAY_FRAMES
	elif _is_sleeping:
		_last_paused = false
		return

	var scroll := Vector2i.ZERO if _ignore_prev_next else (new_origin - _origin)
	if not excited and (absi(scroll.x) >= _win_size.x or absi(scroll.y) >= _win_size.y):
		_active_frames_remaining = 1

	_dispatch_wave_pass(trail_tex if excited else null, new_origin, scroll, false, false)

	if not excited:
		_active_frames_remaining -= 1
		if _active_frames_remaining <= 0:
			_active_frames_remaining = 0
			_is_sleeping = true
			_ignore_prev_next = true


func _dispatch_wave_pass(
	trail_tex: Texture2D,
	new_origin: Vector2i,
	scroll: Vector2i,
	paused: bool,
	clear_only: bool
) -> void:
	var next_idx := 1 - _cur
	var dst_vp: SubViewport = _vps[next_idx]
	var dst_mat: ShaderMaterial = _mats[next_idx]

	var has_tr_i: int = 1 if (not clear_only and trail_tex != null) else 0
	var paused_i: int = 1 if paused else 0
	var ign_i: int = 1 if _ignore_prev_next else 0
	var clr_i: int = 1 if clear_only else 0

	if _slot_clear_all[next_idx] != clr_i:
		dst_mat.set_shader_parameter("clear_all", 1.0 if clear_only else 0.0)
		_slot_clear_all[next_idx] = clr_i
	if not clear_only:
		if _slot_has_trail[next_idx] != has_tr_i:
			dst_mat.set_shader_parameter("has_trail", 1.0 if has_tr_i == 1 else 0.0)
			_slot_has_trail[next_idx] = has_tr_i
		if has_tr_i == 1 and _slot_trail_tex[next_idx] != trail_tex:
			dst_mat.set_shader_parameter("trail_tex", trail_tex)
			_slot_trail_tex[next_idx] = trail_tex
		if _slot_origin_x[next_idx] != new_origin.x or _slot_origin_y[next_idx] != new_origin.y:
			dst_mat.set_shader_parameter("sim_origin", Vector2(new_origin))
			_slot_origin_x[next_idx] = new_origin.x
			_slot_origin_y[next_idx] = new_origin.y
		if _slot_scroll_x[next_idx] != scroll.x or _slot_scroll_y[next_idx] != scroll.y:
			dst_mat.set_shader_parameter("scroll_px", Vector2(scroll))
			_slot_scroll_x[next_idx] = scroll.x
			_slot_scroll_y[next_idx] = scroll.y
		if _slot_paused[next_idx] != paused_i:
			dst_mat.set_shader_parameter("paused", 1.0 if paused else 0.0)
			_slot_paused[next_idx] = paused_i
		if _slot_ignore_prev[next_idx] != ign_i:
			dst_mat.set_shader_parameter("ignore_prev", 1.0 if _ignore_prev_next else 0.0)
			_slot_ignore_prev[next_idx] = ign_i

	dst_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_dispatch_count += 1
	_cur = next_idx
	_origin = new_origin
	_ignore_prev_next = false
	_last_paused = paused


func get_wave_texture() -> Texture2D:
	if not _configured or _vps.is_empty():
		_ensure_fallback_tex()
		return _fallback_tex
	return _vps[_cur].get_texture()


func get_origin() -> Vector2i:
	return _origin


func get_size() -> Vector2i:
	return _win_size


func get_plate_count() -> int:
	return _plates.size()


func is_paused() -> bool:
	return _last_paused


func is_sleeping() -> bool:
	return _is_sleeping


func get_dispatch_count() -> int:
	return _dispatch_count


func reset_dispatch_count() -> void:
	_dispatch_count = 0


func clear_waves() -> void:
	_ignore_prev_next = true
	_last_paused = false
	_is_sleeping = true
	_active_frames_remaining = 0
	if not _configured:
		return
	for i in 2:
		var mat: ShaderMaterial = _mats[i]
		if _slot_clear_all[i] != 1:
			mat.set_shader_parameter("clear_all", 1.0)
			_slot_clear_all[i] = 1
		_vps[i].render_target_update_mode = SubViewport.UPDATE_ONCE
