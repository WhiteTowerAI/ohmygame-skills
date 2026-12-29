extends RefCounted

## Slopes live on the grid. The summit and low shoulder extend the native
## ground plates using the two silhouettes baked for each camera turn.
const Survey := preload("res://scripts/sim/atlantic_world.gd")
const Grid := preload("res://scripts/iso/iso_grid_math.gd")
const ANCHOR := Vector2(240, 226)
const SIZE := Vector2(480, 352)

var rises: Array[Sprite2D] = []
var _base_depth: Array[int] = []
var _rail_id := 0


func rebuild(w) -> void:
	# The world owns and frees all children of its sorted layer together.
	rises.clear()
	_base_depth.clear()
	_rail_id = 0
	if w.sim.grid.relief_version < 1:
		return
	_place(w, "ridge", Survey.PEAK)
	_place(w, "lip", Survey.SPUR)


func _place(w, stem: String, origin: Vector2i) -> void:
	var path := Survey.ALPINE_DIR + stem + str(w._rot_index)
	var tex: Texture2D = w._load_iso_tex(path + ".png")
	if tex == null or tex.get_size() != SIZE:
		push_error("Invalid Alpine plate " + path)
		return
	var body := Sprite2D.new()
	body.name = "Alpine_" + stem
	body.texture = tex
	body.centered = false
	body.offset = -ANCHOR
	body.material = w._get_shaded_material("", path + "_n.png")
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.position = Grid.grid_to_world(Vector2(origin), Survey.W, Survey.W, w._rot_index)
	body.z_index = Grid.cell_sort_y(Vector2(origin), Survey.W, Survey.W, w._rot_index)
	w._sorted_layer.add_child(body)
	rises.append(body)
	_base_depth.append(body.z_index)


# The viaduct groups its spans and the train above the terminal. At a
# parallel pass the two banks belong on opposite sides of that group.
# Only recompute after the line is built, removed, or projected anew.
func sync_rail(w, rail) -> void:
	if rises.is_empty():
		return
	var rail_id: int = 0 if rail.parts.is_empty() else rail.parts[0].body.get_instance_id()
	if _rail_id == rail_id:
		return
	_rail_id = rail_id
	for i in rises.size():
		rises[i].z_index = _base_depth[i]
	if rail_id == 0:
		return
	var route: Dictionary = w.sim.transit_sim.rail.route
	if route.is_empty():
		return
	var axis: Vector2i = route.axis
	var a := Grid.grid_to_world(Vector2(route.origin), Survey.W, Survey.W, w._rot_index)
	var b := Grid.grid_to_world(Vector2(route.origin + axis), Survey.W, Survey.W, w._rot_index)
	var nearest := -4096
	var farthest := 4096
	var bounds := Rect2(rail.parts[0].ground, Vector2.ZERO)
	for piece in rail.parts:
		var sprite: Sprite2D = piece.body
		bounds = bounds.merge(sprite.transform * sprite.get_rect())
		nearest = maxi(nearest, sprite.z_index)
		farthest = mini(farthest, sprite.z_index)
		if piece.has("slices"):
			for panel in piece.slices:
				nearest = maxi(nearest, panel.z_index)
				farthest = mini(farthest, panel.z_index)
	for body in rises:
		if not bounds.intersects(body.transform * body.get_rect()):
			continue
		var rail_y := a.y + (body.position.x - a.x) * (b.y - a.y) / (b.x - a.x)
		if body.position.y > rail_y:
			body.z_index = maxi(body.z_index, nearest + 1)
		else:
			body.z_index = mini(body.z_index, farthest - 1)
