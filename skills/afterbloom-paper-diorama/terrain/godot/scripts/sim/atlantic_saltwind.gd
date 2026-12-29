extends RefCounted

## The exposed spit, marsh fingers and water between them share the same
## footprint as the approved shore. The inland meadow stays buildable.
const VERSION := 12
const CENTER := Vector2i(201, 105)
const AREA := Rect2i(177, 89, 49, 33)
const DIR := "res://assets/iso/tiles/saltwind/"
const PLANT_AREA := Rect2i(183, 94, 39, 24)
const BASIN_ID := 7


static func profile() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))


static func apply(grid) -> void:
	var data := profile()
	for v in data.corners:
		grid.set_corner_height(int(v[0]), int(v[1]), int(v[2]))
	var bank := {"id": "saltwind", "gx": CENTER.x, "gz": CENTER.y}
	for xy in data.footprint:
		var p := Vector2i(xy[0], xy[1])
		var at: int = p.y * grid.grid_w + p.x
		grid.basin_ids[at] = BASIN_ID
		var low: int = grid.get_cell_base_height(p.x, p.y)
		grid.elevation[at] = low
		if grid.get_cell_max_height(p.x, p.y) == 0:
			grid.terrain[at] = grid.TERRAIN_RIVER
		else:
			grid.terrain[at] = grid.TERRAIN_BANK if low == 0 else grid.TERRAIN_MEADOW
			grid.biomes[at] = grid.CityConfigRef.BIOME_PLAINS
			grid.hill_cells[p] = bank
		grid.rock_props.erase(p)
	_relocate(grid)


static func _clear(grid, p: Vector2i, taken: Dictionary) -> bool:
	return not taken.has(p) and grid.is_buildable_terrain(p.x, p.y) \
		and not grid.is_natural_landmark(p.x, p.y) and not grid.has_biome_landmark(p.x, p.y) \
		and not grid.has_deposit(p.x, p.y) and not grid.has_rock_prop(p.x, p.y) \
		and not grid.hill_cells.has(p) and not grid.fissure_cells.has(p) \
		and not grid.surface_minerals.has(p) and not grid.wall_veins.has(p)


static func _relocate(grid) -> void:
	# Keep the tree records in their original order. Reserve a real, flat
	# two-by-two production site and a road before finding new tree sites.
	var displaced: Array[Dictionary] = []
	var taken := {}
	for tree in grid.woodland_trees:
		var p := Vector2i(tree.gx, tree.gz)
		if grid.is_protected_basin(p.x, p.y):
			displaced.append(tree)
		else:
			taken[p] = true
	var flats := {}
	var forest: Array[Vector2i] = []
	for z in range(118, 148):
		for x in range(178, 217):
			var p := Vector2i(x, z)
			if not _clear(grid, p, taken):
				continue
			if grid.is_cell_flat(x, z):
				flats[p] = true
			if (x + z) % 2 == 0 and z >= 122:
				forest.append(p)
	const Atlas := preload("res://scripts/sim/atlantic_wonders.gd")
	for p in grid.deposits.keys():
		if not grid.is_protected_basin(p.x, p.y):
			continue
		var site := Vector2i(-1, -1)
		var lot := Vector2i(-1, -1)
		var distance := 1000000
		for q in flats:
			if taken.has(q):
				continue
			var cost: int = q.distance_squared_to(Vector2i(p.x, 126))
			if cost >= distance:
				continue
			var stand := Atlas._frontage(q, Vector2i.ZERO, flats, taken)
			if stand.x >= 0:
				distance = cost
				site = q
				lot = stand
		if site.x < 0:
			push_error("No mineral approach above Saltwind Inlet")
			return
		grid.deposits[site] = grid.deposits[p]
		grid.deposits.erase(p)
		taken[site] = true
		for i in 6:
			taken[lot + Vector2i(i % 2, i / 2)] = true
	forest = forest.filter(func(q): return not taken.has(q))
	if forest.size() < displaced.size():
		push_error("No dry woodland above Saltwind Inlet")
		return
	for i in displaced.size():
		var p := forest[i * forest.size() / displaced.size()]
		displaced[i].gx = p.x
		displaced[i].gz = p.y
