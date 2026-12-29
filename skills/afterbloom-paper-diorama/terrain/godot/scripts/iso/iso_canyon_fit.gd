extends RefCounted

## Choose terrain-only sites for the authored sand drift. The drawing's
## origin is the foot of the cut bank. Its six rows taper around that
## origin, with the same quarter turns as the map. The grid owns all
## movement, mining, construction and resource data.
const Config = preload("res://scripts/sim/city_config.gd")
const STOCK_MAP := "res://assets/data/continent_layout.json"
const ROWS := [
	Vector3i(-5, 1, 2), Vector3i(-4, 1, 2), Vector3i(-3, 0, 4),
	Vector3i(-2, -1, 4), Vector3i(-1, -2, 5), Vector3i(0, -3, 7),
]
const MAX_RELIEF := 3
const MAX_SITES := 9
const MAX_SMALL := 12

# Loading the stock terrain separately prevents river overlap on maps
# whose seeded terrain diverges from the hand-painted ground plates.
static var _stock: Dictionary = {}


static func _stock_layout(w: int, h: int) -> Dictionary:
	if _stock.is_empty():
		if not FileAccess.file_exists(STOCK_MAP):
			return {}
		var data = JSON.parse_string(FileAccess.get_file_as_string(STOCK_MAP))
		if not data is Dictionary or not data.get("terrain") is Array or not data.get("corner_heights") is Array:
			return {}
		_stock = {
			"w": int(data.get("grid_w", 0)), "h": int(data.get("grid_h", 0)),
			"floor": PackedStringArray(data.terrain), "level": PackedByteArray(data.corner_heights)
		}
	if _stock.w != w or _stock.h != h or _stock.floor.size() != w*h or _stock.level.size() != (w+1)*(h+1):
		return {}
	return _stock


static func _offsets(turn: int) -> Array[Vector2i]:
	var shape: Array[Vector2i] = []
	for row in ROWS:
		for x in range(row.y, row.z+1):
			var delta := Vector2i(x, row.x)
			for i in turn:
				delta = Vector2i(-delta.y, delta.x)
			shape.append(delta)
	return shape


static func _terrain(grid: CityGrid, stock: Dictionary) -> Dictionary:
	var cells := {}
	var seed_trees := {}
	for tree in grid.woodland_trees:
		seed_trees[Vector2i(tree.gx, tree.gz)] = true
	var w := grid.grid_w
	var vw := w + 1
	var levels: PackedByteArray = stock.level
	var floor_codes: PackedStringArray = stock.floor
	for z in grid.grid_h:
		for x in w:
			var i := z*w + x
			if grid.terrain[i] != CityGrid.TERRAIN_CANYON_ROCK or floor_codes[i] != "C":
				continue
			var p := Vector2i(x,z)
			if grid.hill_cells.has(p) or grid.fissure_cells.has(p) or grid.landmark_cells.has(p):
				continue
			if grid.deposits.has(p) or grid.surface_minerals.has(p) or seed_trees.has(p) or grid.tree_ids[i]>=0:
				continue
			if grid.wall_veins.has(p) and grid.wall_veins[p].kind != Config.MINERAL_COPPER:
				continue
			var v := z*vw+x
			var low := mini(mini(levels[v], levels[v+1]), mini(levels[v+vw], levels[v+vw+1]))
			low = mini(low,grid.elevation[i])
			if low < 1:
				continue
			var high := maxi(maxi(levels[v], levels[v+1]), maxi(levels[v+vw], levels[v+vw+1]))
			high = maxi(high,grid.get_cell_max_height(x,z))
			cells[p] = Vector2i(low,high)
	return cells


static func _fit(grid: CityGrid, available: Dictionary, anchor: Vector2i, turn: int, offsets: Array[Vector2i]) -> Dictionary:
	var low := 9
	var high := 0
	var rocks := 0
	var shore := grid.grid_w
	var copper := grid.wall_veins.has(anchor)
	for delta in offsets:
		var p := anchor + delta
		if not available.has(p):
			return {}
		# A buried wall needs its own exact survey pick mask. Any other
		# vein in the silhouette makes the whole candidate unsuitable.
		if p != anchor and grid.wall_veins.has(p):
			return {}
		if grid.rock_props.has(p):
			rocks += 1
			if rocks>1 or absi(delta.x)+absi(delta.y)<4:
				return {}
		var bounds: Vector2i = available[p]
		low = mini(low, bounds.x)
		high = maxi(high, bounds.y)
		if high - low > MAX_RELIEF:
			return {}
		shore = mini(shore,mini(grid.grid_w-1-p.x,p.y))
		if shore < 1:
			return {}
	var occupied: Array[Vector2i] = []
	for delta in offsets:
		occupied.append(anchor + delta)
	var relief := high - low
	var score := 1000 - 45*relief + 8*mini(shore,6) - 95*rocks
	if copper:
		score += 500
		if grid.wall_veins[anchor].face == "sw" and turn==0:
			score += 50
	# The source plate sits one tier higher at its crest. Lift the foot
	# only on taller sites to minimise vertical misregistration.
	var height := low + (1 if relief==3 else 0)
	return {"cell":anchor, "turn":turn, "cells":occupied, "height":height,
		"small":false, "copper":copper, "score":score, "rocks":rocks, "relief":relief}


static func _preferred(a: Dictionary, b: Dictionary) -> bool:
	if a.score != b.score:
		return a.score > b.score
	if a.cell.y != b.cell.y:
		return a.cell.y < b.cell.y
	if a.cell.x != b.cell.x:
		return a.cell.x < b.cell.x
	return a.turn < b.turn


# Fill the gaps between major ridges with short drifts. Both rotations of
# the 4x2 footprint are considered. Deterministic tie-breaking distributes
# the windward and leeward ends without consuming the simulation's RNG.
static func _small(grid: CityGrid, available: Dictionary, anchor: Vector2i, dims: Vector2i, reserved: Dictionary) -> Dictionary:
	var low := 9
	var high := 0
	var occupied: Array[Vector2i] = []
	for z in dims.y:
		for x in dims.x:
			var p := anchor + Vector2i(x,z)
			if not available.has(p) or reserved.has(p) or grid.wall_veins.has(p) or grid.rock_props.has(p):
				return {}
			var bounds: Vector2i = available[p]
			low = mini(low,bounds.x)
			high = maxi(high,bounds.y)
			if high-low>2:
				return {}
			occupied.append(p)
	var edge := mini(anchor.y,grid.grid_w-anchor.x-dims.x)
	var variation := posmod(anchor.x*73856093 ^ anchor.y*19349663 ^ grid.continent_seed*83492791, 1021)
	var score := 200 - 40*(high-low) + 9*mini(edge,5) + variation%37
	var turn := (0 if dims.x==4 else 1) + (2 if (variation & 1)==1 else 0)
	return {"cell":anchor, "turn":turn, "cells":occupied, "height":low+(1 if high-low==2 else 0),
		"small":true, "copper":false, "score":score, "rocks":0, "relief":high-low}


static func _choose(candidates: Array[Dictionary], selected: Array[Dictionary], reserved: Dictionary, limit: int, gap: int) -> void:
	candidates.sort_custom(_preferred)
	var accepted := 0
	for site in candidates:
		var clear := true
		for p in site.cells:
			if reserved.has(p):
				clear = false
				break
		if not clear:
			continue
		selected.append(site)
		accepted += 1
		for p in site.cells:
			for dx in range(-gap,gap+1):
				for dz in range(-gap,gap+1):
					reserved[p + Vector2i(dx,dz)] = true
		if accepted >= limit:
			return


static func select_sites(grid: CityGrid) -> Array[Dictionary]:
	var selected: Array[Dictionary] = []
	if grid == null or not grid.is_continent_mode():
		return selected
	var total := grid.grid_w*grid.grid_h
	if grid.terrain.size()!=total or grid.tree_ids.size()!=total or grid.elevation.size()!=total:
		return selected
	var stock := _stock_layout(grid.grid_w, grid.grid_h)
	if stock.is_empty():
		return selected
	var available := _terrain(grid, stock)
	var candidates: Array[Dictionary] = []
	for turn in 4:
		var offsets := _offsets(turn)
		# Reject a missing toe, tail or rear spur before walking all 34 cells.
		var rear := offsets.front() as Vector2i
		var toe := offsets[offsets.size()-11]
		var tail := offsets.back() as Vector2i
		for anchor: Vector2i in available:
			if not available.has(anchor+rear) or not available.has(anchor+toe) or not available.has(anchor+tail):
				continue
			var trial := _fit(grid, available, anchor, turn, offsets)
			if not trial.is_empty():
				candidates.append(trial)
	var reserved := {}
	_choose(candidates, selected, reserved, MAX_SITES, 1)
	candidates.clear()
	for dims: Vector2i in [Vector2i(4,2),Vector2i(2,4)]:
		var end := dims-Vector2i.ONE
		for anchor: Vector2i in available:
			if reserved.has(anchor) or not available.has(anchor+end) or reserved.has(anchor+end):
				continue
			var trial := _small(grid, available, anchor, dims, reserved)
			if not trial.is_empty():
				candidates.append(trial)
	_choose(candidates, selected, reserved, MAX_SMALL, 3)
	return selected
