extends RefCounted

## The two buildable valleys share corner, bank and grove placement rules.
## Each is applied only after the preceding survey has completed.
static func apply(grid, survey: Script) -> void:
	var data: Dictionary = survey.profile()
	for vertex in data.corners:
		grid.set_corner_height(int(vertex[0]), int(vertex[1]), int(vertex[2]))
	for z in range(survey.AREA.position.y, survey.AREA.end.y):
		for x in range(survey.AREA.position.x, survey.AREA.end.x):
			if grid.is_natural_landmark(x, z):
				continue
			var at: int = z * grid.grid_w + x
			var low: int = grid.get_cell_base_height(x, z)
			grid.elevation[at] = low
			if low == 0:
				grid.terrain[at] = grid.TERRAIN_RIVER if grid.get_cell_max_height(x, z) == 0 else grid.TERRAIN_BANK
			elif abs(x - survey.CENTER.x) < 21 and abs(z - survey.CENTER.y) < 17:
				grid.biomes[at] = grid.CityConfigRef.BIOME_PLAINS
	_replant(grid, survey, data.groves)


static func _free(grid, p: Vector2i, taken: Dictionary) -> bool:
	return not taken.has(p) and grid.is_buildable_terrain(p.x, p.y) \
		and not grid.is_natural_landmark(p.x, p.y) and not grid.has_deposit(p.x, p.y) \
		and not grid.has_rock_prop(p.x, p.y) and not grid.has_surface_mineral(p.x, p.y) \
		and not grid.wall_veins.has(p) and not grid.fissure_cells.has(p) \
		and not grid.has_biome_landmark(p.x, p.y) and p.distance_squared_to(grid.starting_hamlet_center) > 144


static func _replant(grid, survey: Script, groves: Array) -> void:
	# Keep the seed's tree order and count. Group trees around the shoulders
	# first, then spread the rest along the wooded margins outside the lots.
	var taken := {}
	var trees: Array[Dictionary] = []
	for tree in grid.woodland_trees:
		var p := Vector2i(tree.gx, tree.gz)
		if survey.GREEN.has_point(p) or (survey.AREA.has_point(p) and grid.get_cell_base_height(p.x, p.y) == 0):
			trees.append(tree)
		else:
			taken[p] = true
	var slots: Array[Vector2i] = []
	for xy in groves:
		var p: Vector2i = survey.CENTER + Vector2i(xy[0], xy[1])
		if _free(grid, p, taken):
			slots.append(p)
			taken[p] = true
	# Preserve the production lots and approach lanes reserved at the
	# edges of the valley by the earlier mineral survey.
	for seam in grid.deposits:
		if survey.AREA.grow(12).has_point(seam):
			for dx in range(-5, 6):
				for dz in range(-5, 6):
					taken[seam + Vector2i(dx, dz)] = true
	var first := slots.size()
	for z in range(survey.AREA.position.y - 6, survey.AREA.end.y):
		for x in range(survey.AREA.position.x - 5, survey.AREA.end.x + 4):
			var p := Vector2i(x, z)
			if (x + z) % 2 == 0 and not survey.GREEN.grow(1).has_point(p) and _free(grid, p, taken):
				slots.append(p)
	# Some densely wooded seeds exhaust the checkerboard of dry plots.
	# Keep the original fallback on earlier surveys to preserve save IDs.
	if slots.size() < trees.size():
		if grid.relief_version < 12:
			return
		for z in range(survey.AREA.position.y - 6, survey.AREA.end.y):
			for x in range(survey.AREA.position.x - 5, survey.AREA.end.x + 4):
				var p := Vector2i(x, z)
				if (x + z) % 2 != 0 and not survey.GREEN.grow(1).has_point(p) and _free(grid, p, taken):
					slots.append(p)
	if slots.size() < trees.size():
		push_error("Insufficient dry forest near " + str(survey.CENTER))
		return
	for i in trees.size():
		var index := i
		if i >= first:
			index = first + (i - first) * (slots.size() - first) / (trees.size() - first)
		trees[i].gx = slots[index].x
		trees[i].gz = slots[index].y
