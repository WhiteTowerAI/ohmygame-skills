extends RefCounted

## One Aseprite plate per direction. The shared river mirror clips the
## reflected headland against the actual water mask and animates its surface.
const Survey := preload("res://scripts/sim/atlantic_fjord.gd")
const Grid := preload("res://scripts/iso/iso_grid_math.gd")
const Assets := preload("res://scripts/iso/iso_asset_io.gd")
const WEATHER := "res://assets/iso/weather_maps/fjord/"
const FPS := 24
const ANCHOR := Vector2(480, 310)

var rock: Sprite2D
var falls: Sprite2D
var reflection: Sprite2D
var _frame := -1


func has_pines(grid, cell: Vector2i) -> bool:
	return grid.relief_version >= Survey.VERSION and Survey.FOREST.has_point(cell)


func _layer(w, name: String, point: Vector2, z: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = "Fjord_" + name
	sprite.texture = w._load_iso_tex(Survey.DIR + name + ".png")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	sprite.position = point
	sprite.z_index = z
	return sprite


func rebuild(w) -> void:
	# The sorted layer owns rock and falls. The mirror has a separate lifetime.
	rock = null
	falls = null
	_frame = -1
	if is_instance_valid(reflection):
		reflection.free()
	reflection = null
	w._river_mirror.dirty = true
	var grid = w.sim.grid
	if grid.relief_version < Survey.VERSION:
		return
	var r: int = w._rot_index
	var suffix := str(r)
	var origin := Grid.grid_to_world(Vector2(Survey.CENTER), grid.grid_w, grid.grid_h, r)
	var depth := Grid.cell_sort_y(Vector2(Survey.CENTER), grid.grid_w, grid.grid_h, r)
	var pin := Assets.load_json_dict(Survey.DIR + "pin" + suffix + ".json")
	if pin.is_empty() or int(pin.count) != FPS:
		push_error("Missing fjord animation registration " + suffix)
		return
	rock = _layer(w, "rock" + suffix, origin - ANCHOR, depth)
	var base := Survey.DIR + "rock" + suffix
	w._weather_caps_lookup[base + ".png"] = WEATHER + "rock" + suffix + "_cap.png"
	rock.material = w._get_shaded_material("", base + "_n.png", base + ".png")
	w._sorted_layer.add_child(rock)
	falls = _layer(w, "falls" + suffix, origin + Vector2(pin.x, pin.y), depth + 1)
	falls.material = w._get_shaded_material("", "")
	falls.hframes = int(pin.count)
	w._sorted_layer.add_child(falls)
	if falls.texture.get_size() != Vector2(pin.width * pin.count, pin.height):
		push_error("Incorrect fjord strip size " + suffix)
	sync(w)


func bind_mirror(w, buffer: SubViewport) -> void:
	if not is_instance_valid(rock) or is_instance_valid(reflection):
		return
	reflection = _layer(w, "reflection" + str(w._rot_index), rock.position, 0)
	buffer.add_child(reflection)


func sync(w) -> void:
	if not is_instance_valid(falls):
		return
	var frame := floori(w._sim_anim_time_sec * FPS + 0.00001) % FPS
	if w.is_water_reflection_paused_by_freeze():
		frame = 0
	if frame != _frame:
		falls.frame = frame
		_frame = frame
