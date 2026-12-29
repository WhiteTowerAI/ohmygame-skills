extends RefCounted
## A change of drawing on a mature woodland site. The choice depends on
## the existing species and unrotated terrain, independently of camera and buildings.
const Atlantic := preload("res://scripts/sim/atlantic_world.gd")
const Config := preload("res://scripts/sim/city_config.gd")
const Grid := preload("res://scripts/sim/city_grid.gd")
const GREEN := "lake_maple"
const COPPER := "copper_maple"
const OAK := 5
const FORMS := [GREEN, COPPER]

# Reuse the original geographic survey. Sea tiles carry the same terrain
# code as freshwater, including along both coasts of the Atlantic map.
static var _lakes := Atlantic._lines(Atlantic.WATER)


# The older continent has no survey polygons. A 5 x 5 window with at
# least 18 water cells admits coves, but excludes a three-tile channel.
static func _broad_water(grid: Grid, x: int, z: int) -> bool:
	var water := 0
	for row in range(maxi(0, z - 2), mini(grid.grid_h, z + 3)):
		for col in range(maxi(0, x - 2), mini(grid.grid_w, x + 3)):
			if grid.get_terrain(col, row) == Grid.TERRAIN_RIVER:
				water += 1
	return water >= 18


static func _shore(grid: Grid, cell: Vector2i) -> bool:
	for z in range(maxi(0, cell.y - 4), mini(grid.grid_h, cell.y + 5)):
		for x in range(maxi(0, cell.x - 4), mini(grid.grid_w, cell.x + 5)):
			if grid.terrain[z * grid.grid_w + x] != Grid.TERRAIN_RIVER or cell.distance_squared_to(Vector2i(x, z)) > 20:
				continue
			if grid.continent_layout == Atlantic.Sites.ATLANTIC:
				if Atlantic._inside(Atlantic._survey_point(x, z), _lakes):
					return true
			elif _broad_water(grid, x, z):
				return true
	return false


static func _hillside(grid: Grid, cell: Vector2i) -> bool:
	# Include the foot of a rise, but keep open flats and cliffs clear.
	for dz in [-3, 0, 3]:
		for dx in [-3, 0, 3]:
			var x: int = cell.x + dx
			var z: int = cell.y + dz
			var height := grid.get_cell_max_height(x, z)
			if height > 1 and height <= 5 and grid.get_cell_biome(x, z) == Config.BIOME_PLAINS and not grid.is_alpine_slope(x, z):
				return true
	return false


static func pick(grid: Grid, cell: Vector2i, original: int, shore_only: bool = false) -> String:
	if not grid.continent_mode or original not in [0, 1, 4, OAK]:
		return ""
	# A small minority of evergreens and willows, more of the oak sites.
	var roll := posmod(hash(cell), 100)
	var share := 55 if original == OAK else (32 if original == 4 else 36)
	if roll >= share or grid.get_cell_biome(cell.x, cell.y) != Config.BIOME_PLAINS:
		return ""
	if grid.is_protected_tile(cell.x, cell.y) or grid.get_cell_base_height(cell.x, cell.y) < 1:
		return ""
	if grid.is_protected_basin(cell.x, cell.y) or grid.is_alpine_slope(cell.x, cell.y):
		return ""
	# The Shield has its own painted interior and a wide pine belt.
	# Within that belt admit only dry lakeshore sites outside the basin.
	if (shore_only or not _hillside(grid, cell)) and not _shore(grid, cell):
		return ""
	# Stagger the smaller copper crowns in the two isometric diagonals.
	# Adjacent trees can differ without consulting a mutable neighbour.
	var across := (cell.x - cell.y) >> 1
	var along := (cell.x + cell.y) >> 2
	return COPPER if posmod(across - along, 3) == 1 else GREEN
