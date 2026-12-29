class_name IsoTrailCanvas
extends Node

## World-anchored GPU ping-pong trail buffer supporting up to 512 simultaneous Gaussian stamps per frame.
## Channel R holds persistent footprint / cart wheel-rut depth (0..1) for snow dents in iso_diorama_grade.
## Channel G holds exact new-paint impulse max(0, R - faded) for exciting 2:1 ripples in IsoWaterWaveSim.

const SHADER_PATH := "res://shaders/iso/iso_trail_update.gdshader"
const MAX_DOTS: int = 512

var _win_size: Vector2i = Vector2i(512, 288)
var _fade_levels: int = 3
var _fade_frames_max: int = 87
var _origin: Vector2i = Vector2i.ZERO
var _cur: int = 0
var _configured: bool = false
var _ignore_prev_next: bool = true
var _dot_count_last: int = 0
var _dirty_frames_remaining: int = 0
var _is_sleeping: bool = true
var _has_fresh_impulse_last: bool = false

var _vps: Array[SubViewport] = []
var _mats: Array[ShaderMaterial] = []
var _shader: Shader = null

var _brush_img: Image = null
var _brush_tex: ImageTexture = null
var _fallback_tex: ImageTexture = null

# Per-slot cached uniform state to avoid redundant set_shader_parameter() calls.
var _slot_dot_count: PackedInt32Array = PackedInt32Array([-1, -1])
var _slot_scroll_x: PackedInt32Array = PackedInt32Array([999999, 999999])
var _slot_scroll_y: PackedInt32Array = PackedInt32Array([999999, 999999])
var _slot_ignore_prev: PackedInt32Array = PackedInt32Array([-1, -1])
var _slot_clear_all: PackedInt32Array = PackedInt32Array([-1, -1])

# Pre-allocated dot staging buffers (zero per-frame heap allocations).
var _dot_x: PackedFloat32Array = PackedFloat32Array()
var _dot_y: PackedFloat32Array = PackedFloat32Array()
var _dot_rx: PackedFloat32Array = PackedFloat32Array()
var _dot_ry: PackedFloat32Array = PackedFloat32Array()
var _dot_peak: PackedFloat32Array = PackedFloat32Array()
var _pending_count: int = 0


func _init() -> void:
	_dot_x.resize(MAX_DOTS)
	_dot_y.resize(MAX_DOTS)
	_dot_rx.resize(MAX_DOTS)
	_dot_ry.resize(MAX_DOTS)
	_dot_peak.resize(MAX_DOTS)
	_ensure_fallback_tex()


func _exit_tree() -> void:
	detach_resources()


func _ensure_fallback_tex() -> void:
	if _fallback_tex == null:
		var fb_img := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
		fb_img.fill(Color(0.0, 0.0, 0.0, 1.0))
		_fallback_tex = ImageTexture.create_from_image(fb_img)


func detach_resources() -> void:
	for mat in _mats:
		if mat != null:
			mat.set_shader_parameter("prev_tex", null)
			mat.set_shader_parameter("brush_tex", null)
	_mats.clear()
	_vps.clear()
	_configured = false
	_pending_count = 0
	_dot_count_last = 0
	_dirty_frames_remaining = 0
	_is_sleeping = true
	_has_fresh_impulse_last = false
	_ignore_prev_next = true
	_brush_tex = null
	_brush_img = null
	_shader = null


func configure(win_size: Vector2i = Vector2i(512, 288), fade_levels: int = 3) -> void:
	_win_size = Vector2i(maxi(win_size.x, 16), maxi(win_size.y, 16))
	_fade_levels = clampi(fade_levels, 0, 255)
	_fade_frames_max = (int(ceili(255.0 / float(_fade_levels))) + 2) if _fade_levels > 0 else -1
	_pending_count = 0
	_dot_count_last = 0
	_dirty_frames_remaining = 0
	_is_sleeping = true
	_has_fresh_impulse_last = false
	_cur = 0
	_ignore_prev_next = true
	_ensure_fallback_tex()

	if _shader == null:
		_shader = load(SHADER_PATH) as Shader

	if _brush_img == null:
		_brush_img = Image.create_empty(MAX_DOTS, 2, false, Image.FORMAT_RGBAF)
		_brush_img.fill(Color(0.0, 0.0, 0.0, 0.0))
		_brush_tex = ImageTexture.create_from_image(_brush_img)

	# Tear down previous ping-pong viewports cleanly if reconfigured (zero orphan leaks).
	for mat in _mats:
		if mat != null:
			mat.set_shader_parameter("prev_tex", null)
			mat.set_shader_parameter("brush_tex", null)
	for vp in _vps:
		if vp != null and is_instance_valid(vp):
			if vp.get_parent() == self:
				remove_child(vp)
			vp.free()
	_vps.clear()
	_mats.clear()

	var win_sz_f := Vector2(_win_size)
	var fade_f := float(_fade_levels) / 255.0
	for i in 2:
		var vp := SubViewport.new()
		vp.name = "IsoTrailVP_%d" % i
		vp.size = _win_size
		vp.transparent_bg = false
		vp.use_hdr_2d = false
		vp.disable_3d = true
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

		var rect := ColorRect.new()
		rect.name = "IsoTrailRect"
		rect.position = Vector2.ZERO
		rect.size = win_sz_f
		rect.color = Color.BLACK
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

		var mat := ShaderMaterial.new()
		mat.shader = _shader
		mat.set_shader_parameter("brush_tex", _brush_tex)
		mat.set_shader_parameter("canvas_size", win_sz_f)
		mat.set_shader_parameter("fade_step", fade_f)
		mat.set_shader_parameter("dot_count", 0)
		mat.set_shader_parameter("scroll_px", Vector2.ZERO)
		mat.set_shader_parameter("ignore_prev", 1.0)
		mat.set_shader_parameter("clear_all", 1.0)
		rect.material = mat

		vp.add_child(rect)
		add_child(vp)
		_vps.append(vp)
		_mats.append(mat)
		_slot_dot_count[i] = 0
		_slot_scroll_x[i] = 0
		_slot_scroll_y[i] = 0
		_slot_ignore_prev[i] = 1
		_slot_clear_all[i] = 1

	# Ping-pong prev_tex references are invariant per slot; bind once.
	_mats[0].set_shader_parameter("prev_tex", _vps[1].get_texture())
	_mats[1].set_shader_parameter("prev_tex", _vps[0].get_texture())

	_configured = true
	clear_canvas()


func add_dot(world_pos: Vector2, radius: Vector2, peak: float) -> void:
	if _pending_count >= MAX_DOTS:
		return
	var idx := _pending_count
	_dot_x[idx] = world_pos.x
	_dot_y[idx] = world_pos.y
	_dot_rx[idx] = maxf(radius.x, 0.5)
	_dot_ry[idx] = maxf(radius.y, 0.5)
	_dot_peak[idx] = clampf(peak, 0.0, 1.0)
	_pending_count += 1


func add_cart_wheels(world_pos: Vector2, dir: Vector2, track_half_w: float = 4.0) -> void:
	var fwd := dir.normalized() if dir.length_squared() > 0.0001 else Vector2.RIGHT
	var perp := Vector2(-fwd.y, fwd.x)
	var offset := perp * track_half_w
	var wheel_r := Vector2(2.3, 1.5)
	add_dot(world_pos + offset, wheel_r, 0.94)
	add_dot(world_pos - offset, wheel_r, 0.94)


func step_and_draw(new_origin: Vector2i) -> void:
	if not _configured:
		configure(_win_size, _fade_levels)

	var count := _pending_count
	if count == 0 and _is_sleeping:
		_dot_count_last = 0
		_has_fresh_impulse_last = false
		return

	if count > 0:
		_is_sleeping = false
		_dirty_frames_remaining = _fade_frames_max
		_has_fresh_impulse_last = true
	else:
		_has_fresh_impulse_last = false

	var scroll := Vector2i.ZERO if _ignore_prev_next else (new_origin - _origin)
	if count == 0 and (absi(scroll.x) >= _win_size.x or absi(scroll.y) >= _win_size.y):
		_dirty_frames_remaining = 1

	if count > 0:
		var ox := float(new_origin.x)
		var oy := float(new_origin.y)
		for i in count:
			_brush_img.set_pixel(i, 0, Color(_dot_x[i] - ox, _dot_y[i] - oy, _dot_rx[i], _dot_ry[i]))
			_brush_img.set_pixel(i, 1, Color(_dot_peak[i], 0.0, 0.0, 1.0))
		if _brush_tex != null:
			_brush_tex.update(_brush_img)

	_dot_count_last = count
	_pending_count = 0

	var next_idx := 1 - _cur
	var dst_vp: SubViewport = _vps[next_idx]
	var dst_mat: ShaderMaterial = _mats[next_idx]
	var ign_i: int = 1 if _ignore_prev_next else 0

	if _slot_dot_count[next_idx] != count:
		dst_mat.set_shader_parameter("dot_count", count)
		_slot_dot_count[next_idx] = count
	if _slot_scroll_x[next_idx] != scroll.x or _slot_scroll_y[next_idx] != scroll.y:
		dst_mat.set_shader_parameter("scroll_px", Vector2(scroll))
		_slot_scroll_x[next_idx] = scroll.x
		_slot_scroll_y[next_idx] = scroll.y
	if _slot_ignore_prev[next_idx] != ign_i:
		dst_mat.set_shader_parameter("ignore_prev", 1.0 if _ignore_prev_next else 0.0)
		_slot_ignore_prev[next_idx] = ign_i
	if _slot_clear_all[next_idx] != 0:
		dst_mat.set_shader_parameter("clear_all", 0.0)
		_slot_clear_all[next_idx] = 0

	dst_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_cur = next_idx
	_origin = new_origin
	_ignore_prev_next = false

	if count == 0 and _fade_levels > 0:
		_dirty_frames_remaining -= 1
		if _dirty_frames_remaining <= 0:
			_dirty_frames_remaining = 0
			_is_sleeping = true
			_ignore_prev_next = true


func get_trail_texture() -> Texture2D:
	if not _configured or _vps.is_empty():
		_ensure_fallback_tex()
		return _fallback_tex
	return _vps[_cur].get_texture()


func get_origin() -> Vector2i:
	return _origin


func get_size() -> Vector2i:
	return _win_size


func get_dot_count_last() -> int:
	return _dot_count_last


func is_sleeping() -> bool:
	return _is_sleeping


func has_fresh_impulse() -> bool:
	return _has_fresh_impulse_last


func clear_canvas() -> void:
	_pending_count = 0
	_dot_count_last = 0
	_dirty_frames_remaining = 0
	_is_sleeping = true
	_has_fresh_impulse_last = false
	_ignore_prev_next = true
	if not _configured:
		return
	for i in 2:
		var mat: ShaderMaterial = _mats[i]
		if _slot_clear_all[i] != 1:
			mat.set_shader_parameter("clear_all", 1.0)
			_slot_clear_all[i] = 1
		if _slot_dot_count[i] != 0:
			mat.set_shader_parameter("dot_count", 0)
			_slot_dot_count[i] = 0
		_vps[i].render_target_update_mode = SubViewport.UPDATE_ONCE
