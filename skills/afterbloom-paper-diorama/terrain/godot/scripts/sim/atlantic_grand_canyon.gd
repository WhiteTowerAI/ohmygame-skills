extends RefCounted
## The high gorge is a protected outcrop like the Alpine horn. Its real
## river and the lower walk mesh share the survey used by the four plates.
const VERSION := 4
const CENTER := Vector2i(39, 295)
const RADIUS := 14
const DIR := "res://assets/iso/tiles/grand_canyon/"


static func profile() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))
	if not data is Dictionary or not data.has("water") or not data.has("plates"):
		push_error("Missing Colorado River survey")
		return {}
	return data


static func inside(cell: Vector2i) -> bool:
	return cell.distance_squared_to(CENTER) <= RADIUS * RADIUS


static func applies(grid, cell: Vector2i) -> bool:
	return grid.relief_version >= VERSION and inside(cell)


static func apply(grid) -> void:
	var data := profile()
	if data.is_empty():
		return
	for c in data.corners:
		grid.set_corner_height(int(c[0]), int(c[1]), int(c[2]))
	var rock := {"id":"grand_canyon", "gx":CENTER.x, "gz":CENTER.y}
	for pair in data.rock:
		var p := CENTER + Vector2i(pair[0], pair[1])
		grid.hill_cells[p] = rock
		if grid.get_cell_base_height(p.x, p.y) == 0:
			grid.terrain[p.y * grid.grid_w + p.x] = grid.TERRAIN_BANK
	for pair in data.water:
		var p := CENTER + Vector2i(pair[0], pair[1])
		grid.terrain[p.y * grid.grid_w + p.x] = grid.TERRAIN_RIVER
	for cell in grid.rock_props.keys():
		if inside(cell):
			grid.rock_props.erase(cell)
	# Fixed deposits are outside the gorge. A custom seed may choose a
	# mineral or its drill face here. Preserve its stock on the adjacent rim.
	for cell in grid.wall_veins.keys():
		var vein: Dictionary = grid.wall_veins[cell]
		var step := Vector2i.DOWN if vein.face == "sw" else Vector2i.RIGHT
		if inside(cell) or inside(cell + step):
			_move_resource(grid, grid.wall_veins, cell, step)
	for cell in grid.surface_minerals.keys():
		if inside(cell):
			_move_resource(grid, grid.surface_minerals, cell, Vector2i.ZERO)


static func _free(grid, p: Vector2i) -> bool:
	return not inside(p) and grid.is_in_bounds(p.x, p.y) and grid.is_buildable_terrain(p.x, p.y) \
		and not grid.has_canyon_hill(p.x, p.y) and not grid.has_biome_landmark(p.x, p.y) \
		and not grid.has_deposit(p.x, p.y) and not grid.rock_props.has(p) \
		and not grid.wall_veins.has(p) and not grid.surface_minerals.has(p)


static func _move_resource(grid, resources: Dictionary, cell: Vector2i, step: Vector2i) -> void:
	for radius in range(RADIUS + 1, RADIUS + 28):
		for delta in range(-radius, radius + 1):
			for offset in [Vector2i(delta, radius), Vector2i(radius, delta),
					Vector2i(delta, -radius), Vector2i(-radius, delta)]:
				var p: Vector2i = CENTER + offset
				var access: Vector2i = p + step
				if not _free(grid, p) or not _free(grid, access):
					continue
				if grid.get_terrain(p.x, p.y) != grid.TERRAIN_CANYON_ROCK or not grid.is_cell_flat(access.x, access.y):
					continue
				if step != Vector2i.ZERO and (grid.is_cell_flat(p.x, p.y) or
						grid.get_cell_max_height(p.x, p.y) <= grid.get_cell_base_height(access.x, access.y)):
					continue
				var rec: Dictionary = resources[cell]
				rec.elev = grid.get_cell_max_height(p.x, p.y)
				if step == Vector2i.ZERO:
					rec.gx = p.x
					rec.gz = p.y
				resources.erase(cell)
				resources[p] = rec
				return
	push_error("No suitable mineral site on the canyon rim")
