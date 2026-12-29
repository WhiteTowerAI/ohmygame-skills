extends RefCounted
## Revision 5. The forested ledges and the river occupy the same footprint
## as the four terrain plates. Earlier towns keep the original jungle.
const VERSION := 5
const DIR := "res://assets/iso/tiles/iguazu/"
const CENTER := Vector2i(292, 286)
const RADIUS := 16


static func profile() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))
	if not data is Dictionary or not data.has("water") or data.get("pins", []).size() != 4:
		push_error("Missing Iguazú survey")
		return {}
	return data


static func inside(cell: Vector2i) -> bool:
	return cell.distance_squared_to(CENTER) <= RADIUS * RADIUS


static func apply(grid) -> void:
	var data := profile()
	if data.is_empty():
		return
	for c in data.corners:
		grid.set_corner_height(int(c[0]), int(c[1]), int(c[2]))
	var outcrop := {"id": "iguazu", "gx": CENTER.x, "gz": CENTER.y}
	for pair in data.rock:
		var p := CENTER + Vector2i(pair[0], pair[1])
		grid.hill_cells[p] = outcrop
		if grid.get_cell_base_height(p.x, p.y) == 0:
			grid.terrain[p.y * grid.grid_w + p.x] = grid.TERRAIN_BANK
	for pair in data.water:
		var p := CENTER + Vector2i(pair[0], pair[1])
		grid.terrain[p.y * grid.grid_w + p.x] = grid.TERRAIN_RIVER
	_replant(grid)


static func _replant(grid) -> void:
	# Preserve the seed order, tree IDs and harvestable timber. Use the same
	# checkerboard spacing as the original jungle. Leave the court apron free.
	var taken := {}
	var displaced: Array[Dictionary] = []
	for tree in grid.woodland_trees:
		var p := Vector2i(tree.gx, tree.gz)
		taken[p] = true
		if inside(p):
			displaced.append(tree)
	if displaced.is_empty():
		return
	var available: Array[Vector2i] = []
	for z in range(CENTER.y - 29, CENTER.y + 30):
		for x in range(CENTER.x - 29, CENTER.x + 30):
			var p := Vector2i(x, z)
			var d := p.distance_squared_to(CENTER)
			if (x + z) % 2 or d < 18 * 18 or d > 29 * 29 or taken.has(p):
				continue
			if grid.get_terrain(x, z) != grid.TERRAIN_JUNGLE_FLOOR or grid.has_deposit(x, z):
				continue
			if grid.has_canyon_hill(x, z) or grid.has_rock_prop(x, z) or grid.has_surface_mineral(x, z) or grid.has_wall_vein(x, z):
				continue
			var clear := true
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					if grid.has_biome_landmark(x + dx, z + dz) or grid.has_deposit(x + dx, z + dz):
						clear = false
			if clear:
				available.append(p)
	if available.size() < displaced.size():
		push_error("Iguazú forest has insufficient planting sites")
		return
	for i in displaced.size():
		var p := available[i * available.size() / displaced.size()]
		displaced[i].gx = p.x
		displaced[i].gz = p.y
