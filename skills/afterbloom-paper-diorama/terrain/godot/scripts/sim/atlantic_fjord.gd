extends RefCounted

## Revision 2 adds one inlet after the original woodland and ore surveys.
## Ground plates, winter masks and rock occupancy use this same profile.
const VERSION := 2
const DIR := "res://assets/iso/tiles/fjord/"
const CENTER := Vector2i(167, 32)
const WEST := 153
const AREA := Rect2i(WEST, 15, 31, 34)
const FOREST := Rect2i(137, 4, 60, 59)


static func profile() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))
	if not data is Dictionary or data.get("north", []).size() != 30 or data.get("south", []).size() != 30:
		push_error("Missing Norwegian fjord survey")
		return {}
	return data


static func apply(grid) -> void:
	var survey := profile()
	if survey.is_empty():
		return
	for vertex in survey.corners:
		grid.set_corner_height(int(vertex[0]), int(vertex[1]), int(vertex[2]))

	# A submerged cell has four sea-level corners. Mixed cells are bank.
	# Retain native soil on high ground so regrowth and planting agree.
	var ridge := {"id": "fjord", "gx": CENTER.x, "gz": CENTER.y}
	for x in range(AREA.position.x, AREA.end.x):
		var i := x - WEST
		var wall := mini(9, mini(i - 1, 29 - i)) if i >= 3 and i <= 27 else 0
		for z in range(AREA.position.y, AREA.end.y):
			var idx: int = z * grid.grid_w + x
			if grid.get_cell_max_height(x, z) == 0:
				grid.terrain[idx] = grid.TERRAIN_RIVER
				continue
			if grid.get_cell_base_height(x, z) == 0:
				grid.terrain[idx] = grid.TERRAIN_BANK
			if wall == 0 or grid.has_deposit(x, z):
				continue
			var depth := maxi(int(survey.north[i]) - z, z - int(survey.south[i]))
			if depth > 0 and depth <= wall:
				grid.hill_cells[Vector2i(x, z)] = ridge


static func holds_tree_slot(grid, x: int, z: int) -> bool:
	if grid.relief_version < VERSION or not AREA.has_point(Vector2i(x, z)):
		return false
	return grid.has_canyon_hill(x, z) or not grid.is_buildable_terrain(x, z)
