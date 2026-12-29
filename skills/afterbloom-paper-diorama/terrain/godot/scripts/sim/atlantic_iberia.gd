extends RefCounted

## The river and its slopes share the corner survey used by the terrain plates.
## Run after the original deposit and vegetation survey to preserve seed order.
const VERSION := 3
const DIR := "res://assets/iso/tiles/iberia/"
const CENTER := Vector2i(245, 195)
const AREA := Rect2i(214, 170, 62, 51)
const MEADOW := Rect2i(225, 179, 41, 33)


static func profile() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))
	if not data is Dictionary or not data.has("corners") or not data.has("plates"):
		push_error("Missing Iberian relief survey")
		return {}
	return data


static func apply(grid) -> void:
	var survey := profile()
	if survey.is_empty():
		return
	for vertex in survey.corners:
		grid.set_corner_height(int(vertex[0]), int(vertex[1]), int(vertex[2]))
	for z in range(AREA.position.y, AREA.end.y):
		for x in range(AREA.position.x, AREA.end.x):
			var index: int = z * grid.grid_w + x
			if grid.get_cell_max_height(x, z) == 0:
				grid.terrain[index] = grid.TERRAIN_RIVER
			elif grid.get_cell_base_height(x, z) == 0:
				grid.terrain[index] = grid.TERRAIN_BANK
			elif MEADOW.has_point(Vector2i(x,z)) and not grid.has_biome_landmark(x,z):
				grid.biomes[index] = grid.CityConfigRef.BIOME_PLAINS
	for point in grid.wildflower_tiles.duplicate():
		if AREA.has_point(point) and grid.get_cell_base_height(point.x, point.y) == 0:
			grid.wildflower_tiles.erase(point)


static func holds_tree_slot(grid, x: int, z: int) -> bool:
	return grid.relief_version >= VERSION and AREA.has_point(Vector2i(x, z)) and not grid.is_buildable_terrain(x, z)
