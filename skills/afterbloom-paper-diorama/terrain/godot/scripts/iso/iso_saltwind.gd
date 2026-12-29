extends RefCounted

## Only the current camera turn is resident. Coastal plants use the city's
## sorted layer and full silhouette passes. Breakers sit below the frontier.
const Survey := preload("res://scripts/sim/atlantic_saltwind.gd")
const Grid := preload("res://scripts/iso/iso_grid_math.gd")
const Assets := preload("res://scripts/iso/iso_asset_io.gd")
const CELL := Vector2(112, 88)
const SURF := Rect2(-336, -212, 672, 396)
const EXTENT := Rect2(-640, -382, 1280, 764)
var plants: Array[Sprite2D] = []
var surf: Sprite2D
var _turn := -1
var _phase := -1
var _anchors: Array = []


func clear() -> void:
	for spr in plants:
		if is_instance_valid(spr):
			spr.free()
	plants.clear()
	if is_instance_valid(surf):
		surf.free()
	surf = null
	_phase = -1
	_turn = -1


func _mount(world, center: Vector2, turn: int) -> void:
	if _anchors.is_empty():
		_anchors = Survey.profile().plants
	var renderer = world._chunk_renderer
	var grid = world.sim.grid
	var atlas := Assets.load_image_texture(Survey.DIR + "grove%d.png" % turn)
	var foam := Assets.load_image_texture(Survey.DIR + "surf%d.png" % turn)
	if not atlas or not foam or atlas.get_size() != CELL * Vector2(12,46) or foam.get_size() != SURF.size * Vector2(12,8):
		push_error("Saltwind atlas size mismatch")
		return
	var material: Material = world._get_shaded_material("", "")
	for entry in _anchors:
		var p := Vector2(entry[0], entry[1])
		var variant := int(entry[3])
		var spr := Sprite2D.new()
		spr.name = "SaltwindPlant%d" % plants.size()
		spr.centered = false
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.texture = atlas
		spr.region_enabled = true
		spr.region_rect = Rect2(Vector2(0, (variant - 1) * CELL.y), CELL)
		spr.offset = Vector2(-56, -79 if variant <= 4 else -71)
		var ground := Grid.grid_to_world(p, grid.grid_w, grid.grid_h, turn)
		spr.position = (ground + Vector2(0, (1.0 - float(entry[2])) * Grid.SLOPE_STEP_PX)).round()
		spr.z_index = Grid.cell_sort_y(p, grid.grid_w, grid.grid_h, turn)
		spr.material = material
		world._sorted_layer.add_child(spr)
		plants.append(spr)
	surf = Sprite2D.new()
	surf.name = "SaltwindSurf"
	surf.centered = false
	surf.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	surf.texture = foam
	surf.hframes = 12
	surf.vframes = 8
	surf.modulate.a = 0.79
	surf.material = material
	surf.position = center + SURF.position
	renderer._layer_slab_plates.add_child(surf)
	_turn = turn
	world._river_mirror.dirty = true


func sync(world) -> void:
	var grid = world.sim.grid
	if grid.relief_version < Survey.VERSION:
		if _turn >= 0:
			clear()
			world._river_mirror.dirty = true
		return
	var turn: int = world._rot_index
	var center := Grid.grid_to_world(Vector2(Survey.CENTER), grid.grid_w, grid.grid_h, turn)
	var region := Rect2(center + EXTENT.position, EXTENT.size)
	if not world._last_cull_rect.grow(96.0).intersects(region) or world._chunk_renderer._slab_plates.is_empty():
		if _turn >= 0:
			clear()
			world._river_mirror.dirty = true
			world._trigger_shadow_viewport_update()
		return
	if _turn != turn or not is_instance_valid(surf) or surf.is_queued_for_deletion():
		clear()
		_mount(world, center, turn)
		if not is_instance_valid(surf):
			return
	var tick := floori(world._sim_anim_time_sec * 24.0 + 0.00001)
	var frozen: bool = world.is_water_reflection_paused_by_freeze()
	surf.visible = not frozen
	surf.frame = 0 if frozen else tick % 96
	var step := (tick / 4) % 12
	var changed := step != _phase
	for i in plants.size():
		var spr := plants[i]
		var point: Array = _anchors[i]
		var cell := Vector2i(roundi(point[0]), roundi(point[1]))
		var show: bool = world._is_cell_unlocked_for_visuals(cell)
		if spr.visible != show:
			spr.visible = show
			world._river_mirror.dirty = true
			changed = true
		if step != _phase:
			spr.region_rect.position.x = ((step + int(point[4])) % 12) * CELL.x
	if changed:
		_phase = step
		world._trigger_shadow_viewport_update()


func shadows(canvas: Node2D, view: Rect2, sun: Vector2, tint: Color) -> void:
	if plants.is_empty():
		return
	for spr in plants:
		if spr.visible and view.has_point(spr.position):
			canvas.draw_set_transform_matrix(Transform2D(Vector2.RIGHT, sun, spr.position))
			canvas.draw_texture_rect_region(spr.texture, spr.get_rect(), spr.region_rect, tint)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
