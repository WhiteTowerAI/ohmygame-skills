extends "res://scripts/iso/iso_atlantic_relief.gd"

## One active angle per basin. The terrain covers distant props before the
## water animation is drawn. The city owns the sorted nodes and the clock.
const FPS := 24
var period: int
var area: Rect2
var layers: Array[Sprite2D] = []
var _surface: BackBufferCopy
var _rim: Sprite2D
var _direction := -1
var _frame := -1
var _frozen := false
var _pins: Array = []


func _init(site: Script, pin: Vector2, label: String, rect: Rect2, frames: int) -> void:
	if site.VERSION >= Atlas.VERSION:
		super(site, Vector2(1088, 700), Vector2(2176, 1344), label)
		rect = Rect2(-1088, -700, 2176, 1344)
	else:
		super(site, pin, Vector2(1328, 796), label)
	period = frames
	area = rect


func clear() -> void:
	if is_instance_valid(_surface):
		_surface.free()
	if is_instance_valid(_rim):
		_rim.free()
	_surface = null
	_rim = null
	for layer in layers:
		if is_instance_valid(layer):
			layer.free()
	layers.clear()
	_direction = -1
	_frame = -1


func _mount(world, turn: int, center: Vector2) -> void:
	if _pins.is_empty():
		_pins = survey.profile().pins
	var pin: Dictionary = _pins[turn]
	var depth := Grid.cell_sort_y(Vector2(survey.CENTER), world.sim.grid.grid_w, world.sim.grid.grid_h, turn)
	# A distant tree or the conservatory can project onto the upper river.
	# Use the same silhouette as picking, between the back and front rows.
	_surface = BackBufferCopy.new()
	_surface.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_surface.position = center
	_surface.z_index = -1
	world._sorted_layer.add_child(_surface)
	_rim = Sprite2D.new()
	_rim.texture = world._load_iso_tex(survey.DIR + "pick%d.png" % turn)
	_rim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rim.centered = false
	_rim.region_enabled = true
	_rim.region_rect = Rect2(area.position + anchor, area.size)
	_rim.position = center + area.position
	_rim.z_index = depth
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/iso/iso_iguazu_rim.gdshader")
	_rim.material = material
	world._sorted_layer.add_child(_rim)
	if not _populate(world, turn, center, depth + 1, pin):
		clear()
		return
	_direction = turn


func _populate(_world, _turn: int, _center: Vector2, _depth: int, _pin: Dictionary) -> bool:
	return false


func _layer(world, label: String, texture: Texture2D, point: Vector2, depth: int,
		columns: int, rows: int, frame_size: Vector2, opacity: float = 1.0, phase: int = 0) -> bool:
	if texture == null or texture.get_size() != frame_size * Vector2(columns, rows):
		push_error("Incorrect basin animation sheet " + label)
		return false
	var sprite := Sprite2D.new()
	sprite.name = label
	sprite.texture = texture
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.hframes = columns
	sprite.vframes = rows
	sprite.position = point
	sprite.modulate.a = opacity
	sprite.z_index = depth
	sprite.material = world._get_shaded_material("", "")
	sprite.set_meta("phase", phase)
	world._sorted_layer.add_child(sprite)
	layers.append(sprite)
	return true


func _animate(frame: int, _frozen: bool) -> void:
	for layer in layers:
		layer.frame = (frame + int(layer.get_meta("phase"))) % (layer.hframes * layer.vframes)


func sync(world) -> void:
	var grid = world.sim.grid
	if grid.relief_version < survey.VERSION:
		if not layers.is_empty():
			clear()
		return
	var turn: int = world._rot_index
	var center := Grid.grid_to_world(Vector2(survey.CENTER), grid.grid_w, grid.grid_h, turn)
	var view: Rect2 = world._last_cull_rect
	# Retain the current sheets for one extra pan near the viewport edge.
	var margin := 96.0 if not layers.is_empty() else 0.0
	if not view.grow(margin).intersects(Rect2(center + area.position, area.size)):
		if not layers.is_empty():
			clear()
		return
	if turn != _direction:
		clear()
		_mount(world, turn, center)
	var frame := floori(world._sim_anim_time_sec * FPS + 0.00001) % period
	var frozen: bool = world.is_water_reflection_paused_by_freeze()
	if frozen:
		frame = 0
	if _frame != frame or _frozen != frozen:
		_animate(frame, frozen)
		_frame = frame
		_frozen = frozen
