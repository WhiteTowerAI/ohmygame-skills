class_name IsoCameraRotation
extends RefCounted

## Strangler-Fig pure helper for Afterbloom Step 14G:
## Mouse-Only 4-Direction Isometric Camera Rotation (N/E/S/W).
##
## Owns:
## 1. Mouse-only 90-degree snap drag gesture FSM (Middle-Mouse drag OR Shift+Right-Mouse drag)
##    strictly separated from camera pan and plain Right-Click Building Inspector.
##    NEVER binds keyboard Q/E rotation (B-08).
## 2. Elevation-aware focal-tile pivot math across rot 0..3 for both 96x96 Continent
##    (continuous surface inversion via IsoChunkRenderer) and 18/24/28 Legacy Valley slabs.
## 3. Screen-space True North vector helper, ambient particle recentering on rotation,
##    and Step 14G capture CLI flag parsing.

const IsoGridMathRef = preload("res://scripts/iso/iso_grid_math.gd")

const DRAG_STEP_THRESHOLD_PX: float = 72.0

enum DragMode {
	NONE = 0,
	MIDDLE_DRAG = 1,
	SHIFT_RIGHT_DRAG = 2,
}

var _drag_mode: int = DragMode.NONE
var _anchor_x: float = 0.0
var _press_screen: Vector2 = Vector2.ZERO
var _did_rotate: bool = false
var _saw_button_mask: bool = false


func is_dragging() -> bool:
	return _drag_mode != DragMode.NONE


func get_drag_mode() -> int:
	return _drag_mode


func did_rotate_in_drag() -> bool:
	return _did_rotate


func get_drag_threshold_px() -> float:
	return DRAG_STEP_THRESHOLD_PX


func cancel_gesture() -> void:
	_drag_mode = DragMode.NONE
	_anchor_x = 0.0
	_press_screen = Vector2.ZERO
	_did_rotate = false
	_saw_button_mask = false


## Handles MOUSE_BUTTON_MIDDLE and Shift+MOUSE_BUTTON_RIGHT press/release events.
## Returns {consumed: bool, suppress_rmb_inspector: bool}.
func handle_mouse_button(
	mb: InputEventMouseButton,
	can_start_middle: bool,
	can_start_shift_right: bool
) -> Dictionary:
	if mb == null:
		return {"consumed": false, "suppress_rmb_inspector": false}

	if mb.button_index == MOUSE_BUTTON_MIDDLE:
		if mb.pressed:
			if can_start_middle:
				_drag_mode = DragMode.MIDDLE_DRAG
				_anchor_x = mb.position.x
				_press_screen = mb.position
				_did_rotate = false
				_saw_button_mask = (mb.button_mask != 0) or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)
				return {"consumed": true, "suppress_rmb_inspector": false}
			cancel_gesture()
			return {"consumed": false, "suppress_rmb_inspector": false}
		if _drag_mode == DragMode.MIDDLE_DRAG:
			cancel_gesture()
			return {"consumed": true, "suppress_rmb_inspector": false}
		return {"consumed": false, "suppress_rmb_inspector": false}

	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if mb.pressed:
			var shift_held: bool = mb.shift_pressed or Input.is_key_pressed(KEY_SHIFT)
			if shift_held and can_start_shift_right:
				_drag_mode = DragMode.SHIFT_RIGHT_DRAG
				_anchor_x = mb.position.x
				_press_screen = mb.position
				_did_rotate = false
				_saw_button_mask = (mb.button_mask != 0) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
				return {"consumed": true, "suppress_rmb_inspector": true}
			return {"consumed": false, "suppress_rmb_inspector": false}
		if _drag_mode == DragMode.SHIFT_RIGHT_DRAG:
			cancel_gesture()
			return {"consumed": true, "suppress_rmb_inspector": true}
		return {"consumed": false, "suppress_rmb_inspector": false}

	return {"consumed": false, "suppress_rmb_inspector": false}


## Handles horizontal mouse motion while a rotation drag is active, or late-Shift RMB promotion.
## Returns {consumed: bool, step_delta: int, promoted_rmb: bool, hold_rmb_pan: bool}.
func handle_mouse_motion(
	mm: InputEventMouseMotion,
	can_continue_drag: bool,
	rmb_pending_click: bool,
	rmb_press_screen: Vector2,
	can_start_shift_right: bool
) -> Dictionary:
	if mm == null:
		return {"consumed": false, "step_delta": 0, "promoted_rmb": false, "hold_rmb_pan": false}

	if _drag_mode != DragMode.NONE:
		var btn_held: bool = true
		var check_mask: bool = _saw_button_mask or (mm.button_mask != 0)
		if check_mask:
			if _drag_mode == DragMode.MIDDLE_DRAG:
				btn_held = (mm.button_mask & MOUSE_BUTTON_MASK_MIDDLE) != 0
			elif _drag_mode == DragMode.SHIFT_RIGHT_DRAG:
				btn_held = (mm.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0
		if not can_continue_drag or not btn_held:
			cancel_gesture()
			return {"consumed": false, "step_delta": 0, "promoted_rmb": false, "hold_rmb_pan": false}
		var dx: float = mm.position.x - _anchor_x
		if dx >= DRAG_STEP_THRESHOLD_PX:
			_anchor_x = mm.position.x
			_did_rotate = true
			return {"consumed": true, "step_delta": 1, "promoted_rmb": false, "hold_rmb_pan": false}
		if dx <= -DRAG_STEP_THRESHOLD_PX:
			_anchor_x = mm.position.x
			_did_rotate = true
			return {"consumed": true, "step_delta": -1, "promoted_rmb": false, "hold_rmb_pan": false}
		return {"consumed": true, "step_delta": 0, "promoted_rmb": false, "hold_rmb_pan": false}

	# Graceful late-Shift promotion: if player pressed RMB and immediately held Shift before panning.
	if rmb_pending_click and can_start_shift_right:
		var shift_now: bool = mm.shift_pressed or Input.is_key_pressed(KEY_SHIFT)
		if shift_now:
			var dx_late: float = mm.position.x - rmb_press_screen.x
			if absf(dx_late) >= DRAG_STEP_THRESHOLD_PX:
				_drag_mode = DragMode.SHIFT_RIGHT_DRAG
				_anchor_x = mm.position.x
				_press_screen = rmb_press_screen
				_did_rotate = true
				var step_dir: int = 1 if dx_late > 0.0 else -1
				return {"consumed": true, "step_delta": step_dir, "promoted_rmb": true, "hold_rmb_pan": true}
			return {"consumed": false, "step_delta": 0, "promoted_rmb": false, "hold_rmb_pan": true}

	return {"consumed": false, "step_delta": 0, "promoted_rmb": false, "hold_rmb_pan": false}


## Exact elevation-aware inverse mapping from 2D world camera center to continuous full logical grid (gx_f, gz_f).
## Supports both 96x96 Continent (continuous surface elevation h=0..8) and 18/24/28 Legacy Valley slabs,
## keeping round-trip focal-tile drift <= 0.5 tile (typically < 0.02 tile) across 0 -> 1 -> 2 -> 3 -> 0 loops.
static func compute_focal_grid_f(
	world_pos: Vector2,
	is_continent: bool,
	chunk_renderer: Object,
	elev_lookup: Callable,
	grid_w: int,
	grid_h: int,
	slab_rect: Rect2i,
	slab_size: int,
	rot_index: int
) -> Vector2:
	var safe_w: int = maxi(1, grid_w)
	var safe_h: int = maxi(1, grid_h)
	var safe_slab: int = maxi(1, slab_size)
	if not is_finite(world_pos.x) or not is_finite(world_pos.y):
		return Vector2(float(safe_w - 1) * 0.5, float(safe_h - 1) * 0.5)

	if is_continent and chunk_renderer != null and is_instance_valid(chunk_renderer):
		var best_focal: Vector2 = IsoGridMathRef.world_to_grid_f(world_pos, safe_w, safe_h, rot_index)
		var best_proj: Vector2 = chunk_renderer.get_continuous_surface_world(best_focal.x, best_focal.y)
		var best_err: float = absf(world_pos.y - best_proj.y)

		# Seed 1: elevated top-down raymarch pick cell (respects hill occlusion).
		if elev_lookup.is_valid():
			var hit_cell: Vector2i = IsoGridMathRef.world_to_grid_elevated(world_pos, elev_lookup, safe_w, safe_h, rot_index)
			if IsoGridMathRef.is_in_bounds(hit_cell, safe_w, safe_h):
				var hit_surf: Vector2 = chunk_renderer.get_cell_surface_world(hit_cell.x, hit_cell.y)
				var hit_flat: Vector2 = IsoGridMathRef.grid_to_world(Vector2(hit_cell), safe_w, safe_h, rot_index)
				var elev_y: float = hit_surf.y - hit_flat.y
				var seed_hit: Vector2 = IsoGridMathRef.world_to_grid_f(world_pos - Vector2(0.0, elev_y), safe_w, safe_h, rot_index)
				var proj_hit: Vector2 = chunk_renderer.get_continuous_surface_world(seed_hit.x, seed_hit.y)
				var err_hit: float = absf(world_pos.y - proj_hit.y)
				if err_hit < best_err:
					best_err = err_hit
					best_focal = seed_hit

		# Seed 2: sweep discrete elevation tiers 0..8 to avoid local minima on steep slopes/ravines.
		if best_err > 0.25:
			for plane in range(0, 9):
				var off_y: float = IsoGridMathRef.elevation_offset_y(plane)
				var cand: Vector2 = IsoGridMathRef.world_to_grid_f(world_pos - Vector2(0.0, off_y), safe_w, safe_h, rot_index)
				var proj_p: Vector2 = chunk_renderer.get_continuous_surface_world(cand.x, cand.y)
				var err_p: float = absf(world_pos.y - proj_p.y)
				if err_p < best_err:
					best_err = err_p
					best_focal = cand
					if best_err < 0.02:
						break

		# Polish via damped fixed-point iteration along the constant-X elevation line.
		var focal: Vector2 = best_focal
		var gain: float = 0.85
		for _i in range(10):
			if best_err < 0.02:
				break
			var proj: Vector2 = chunk_renderer.get_continuous_surface_world(focal.x, focal.y)
			var flat_p: Vector2 = IsoGridMathRef.grid_to_world_f(focal.x, focal.y, safe_w, safe_h, rot_index)
			var cur_elev_y: float = proj.y - flat_p.y
			var next_focal: Vector2 = IsoGridMathRef.world_to_grid_f(Vector2(world_pos.x, world_pos.y - cur_elev_y), safe_w, safe_h, rot_index)
			var cand_focal: Vector2 = focal.lerp(next_focal, gain)
			var cand_proj: Vector2 = chunk_renderer.get_continuous_surface_world(cand_focal.x, cand_focal.y)
			var cand_err: float = absf(world_pos.y - cand_proj.y)
			if cand_err < best_err:
				best_err = cand_err
				best_focal = cand_focal
				focal = cand_focal
			else:
				gain *= 0.5
				focal = best_focal
		return best_focal

	var local_f: Vector2 = IsoGridMathRef.world_to_grid_f(world_pos, safe_slab, safe_slab, rot_index)
	return local_f + Vector2(slab_rect.position)


## Maps a continuous full logical grid coordinate back to 2D world pixels under the active rotation.
static func focal_grid_f_to_world_2d(
	focal_full: Vector2,
	is_continent: bool,
	chunk_renderer: Object,
	slab_rect: Rect2i,
	slab_size: int,
	rot_index: int
) -> Vector2:
	if not is_finite(focal_full.x) or not is_finite(focal_full.y):
		return Vector2.ZERO
	if is_continent and chunk_renderer != null and is_instance_valid(chunk_renderer):
		return chunk_renderer.get_continuous_surface_world(focal_full.x, focal_full.y)
	var local_f: Vector2 = focal_full - Vector2(slab_rect.position)
	return IsoGridMathRef.grid_to_world(local_f, maxi(1, slab_size), maxi(1, slab_size), rot_index)


## Screen-space unit vector pointing toward logical North (-1, -1) for the given diorama rotation:
## rot 0 -> (0, -1) UP, rot 1 -> (1, 0) RIGHT, rot 2 -> (0, 1) DOWN, rot 3 -> (-1, 0) LEFT.
static func get_screen_north_vector(rot_index: int) -> Vector2:
	match IsoGridMathRef.normalize_rot(rot_index):
		1:
			return Vector2.RIGHT
		2:
			return Vector2.DOWN
		3:
			return Vector2.LEFT
	return Vector2.UP


## Recenters ambient drifting petals and dusk/night fireflies around the new rotated camera position
