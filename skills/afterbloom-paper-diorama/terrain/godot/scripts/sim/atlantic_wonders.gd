extends RefCounted
## Revision 6 reserves full survey canvases. Earlier layouts continue to use
## their own placements and profiles. Coordinates increase along the two
## diagonals, so a square in the survey has a diamond footprint on the grid.
const VERSION := 6
const DIR := "res://assets/iso/tiles/wonders/"
const SHIELD := Vector2i(55, 193)
const CANYON := Vector2i(56, 318)
const FALLS := Vector2i(331, 331)
const AMAZON := Vector2i(332, 222)
const MISSISSIPPI := Vector2i(157, 286)
const ANDES := Vector2i(230, 333)
const CENTERS := [SHIELD, CANYON, FALLS, MISSISSIPPI, ANDES, AMAZON]
const TYPES := ["shield", "canyon", "iguazu", "mississippi", "andes", "amazon", "saltwind"]


class Headwaters:
	const CENTER := ANDES
	const DIR := "res://assets/iso/tiles/andes/"
	const VERSION := 8
	static func profile() -> Dictionary:
		return JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))


class River:
	const CENTER := MISSISSIPPI
	const DIR := "res://assets/iso/tiles/andes/mississippi/"
	const VERSION := 8
	static func profile() -> Dictionary:
		return JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))


class Floodplain:
	const CENTER := Vector2i(174, 302)
	const DIR := "res://assets/iso/tiles/mississippi/"
	const VERSION := 7
	static func profile() -> Dictionary:
		return JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))


class Channels:
	const CENTER := AMAZON
	const DIR := "res://assets/iso/tiles/amazon/"
	const VERSION := 9
	static func profile() -> Dictionary:
		return JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))


class SouthernFalls:
	const CENTER := FALLS
	const DIR := "res://assets/iso/tiles/amazon/iguazu/"
	const VERSION := 9
	static func profile() -> Dictionary:
		return JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))


class Falls:
	const CENTER := Vector2i(322, 264)
	const DIR := "res://assets/iso/tiles/wonders/iguazu/"
	const VERSION := 6
	static func profile() -> Dictionary:
		return JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))


class Canyon:
	const CENTER := CANYON
	const DIR := "res://assets/iso/tiles/wonders/canyon/"
	const VERSION := 6
	static func profile() -> Dictionary:
		return JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))


class Shield:
	const CENTER := SHIELD
	const DIR := "res://assets/iso/tiles/wonders/shield/"
	const VERSION := 6
	static func profile() -> Dictionary:
		return JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))


static func profile() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))


static func inside(p: Vector2i, center: Vector2i) -> bool:
	var delta := (p - center).abs()
	if center == AMAZON:
		return delta.x + delta.y <= 59 and delta.length_squared() <= 50 * 50
	if center == FALLS:
		return delta.x + delta.y <= 63 and delta.length_squared() <= 51 * 51
	if center == ANDES:
		return delta.x + delta.y <= 56 and delta.length_squared() <= 49 * 49
	return delta.x + delta.y <= 63 and delta.length_squared() <= 53 * 53


static func river_center(version: int) -> Vector2i:
	return MISSISSIPPI if version >= Headwaters.VERSION else Floodplain.CENTER


static func falls_center(version: int) -> Vector2i:
	return FALLS if version >= Channels.VERSION else Falls.CENTER


static func contains(p: Vector2i, version: int = Channels.VERSION) -> bool:
	return inside(p, SHIELD) or inside(p, CANYON) or inside(p, falls_center(version)) \
		or (version >= Floodplain.VERSION and inside(p, river_center(version))) \
		or (version >= Headwaters.VERSION and inside(p, ANDES)) \
		or (version >= Channels.VERSION and inside(p, AMAZON))


# A multi-cell outcrop may straddle a bank. Remove its old collision cells
# before stamping the new rock and water, including the portion on dry land.
static func _clear_outcrops(features: Array, occupied: Dictionary, version: int) -> void:
	for i in range(features.size() - 1, -1, -1):
		var cells: Array = features[i].cells
		if cells.any(func(p): return contains(p, version)):
			for p in cells:
				occupied.erase(p)
			features.remove_at(i)


static func apply(grid) -> void:
	if grid.relief_version >= Channels.VERSION:
		_clear_outcrops(grid.canyon_hills, grid.hill_cells, grid.relief_version)
		_clear_outcrops(grid.canyon_fissures, grid.fissure_cells, grid.relief_version)
	# Keep earlier surveys and their resource search order reproducible.
	var sites := [Shield, Canyon, SouthernFalls if grid.relief_version >= Channels.VERSION else Falls]
	if grid.relief_version >= Headwaters.VERSION:
		sites.append_array([River, Headwaters])
		if grid.relief_version >= Channels.VERSION:
			sites.append(Channels)
	elif grid.relief_version >= Floodplain.VERSION:
		sites.append(Floodplain)
	grid.basin_ids.resize(grid.grid_w * grid.grid_h)
	grid.basin_ids.fill(0)
	var centers: Array[Vector2i] = []
	for i in sites.size():
		var center: Vector2i = sites[i].CENTER
		centers.append(center)
		var key: String = TYPES[i]
		var data: Dictionary = sites[i].profile()
		if Vector2i(data.center[0], data.center[1]) != center:
			push_error("Terrain registration mismatch for " + key)
			return
		for v in data.corners:
			grid.corner_heights[int(v[1]) * (grid.grid_w + 1) + int(v[0])] = int(v[2])
		var outcrop := {"id":key, "gx":center.x, "gz":center.y}
		var soil: String = grid.TERRAIN_CANYON_ROCK if center == CANYON else grid.TERRAIN_JUNGLE_FLOOR
		if key == "mississippi":
			soil = grid.TERRAIN_MEADOW
		for pair in data.rock:
			var p := center + Vector2i(pair[0], pair[1])
			var at: int = p.y * grid.grid_w + p.x
			grid.basin_ids[at] = i + 1
			var level: int = grid.get_cell_base_height(p.x, p.y)
			grid.elevation[at] = level
			grid.terrain[at] = grid.TERRAIN_BANK if level == 0 else soil
			grid.hill_cells[p] = outcrop
		for pair in data.water:
			var p := center + Vector2i(pair[0], pair[1])
			var at: int = p.y * grid.grid_w + p.x
			grid.basin_ids[at] = i + 1
			grid.elevation[at] = 0
			grid.terrain[at] = grid.TERRAIN_RIVER
	# Applied inside load_continent_layout before its single navigation reset.
	_relocate(grid, centers)


static func _sites(grid, p: Vector2i, taken: Dictionary) -> bool:
	return grid.is_in_bounds(p.x, p.y) and grid.is_buildable_terrain(p.x, p.y) \
		and not taken.has(p) and not grid.is_protected_basin(p.x, p.y) and not grid.hill_cells.has(p) \
		and not grid.has_biome_landmark(p.x, p.y) and not grid.fissure_cells.has(p) \
		and not grid.rock_props.has(p) and not grid.surface_minerals.has(p) \
		and not grid.wall_veins.has(p) and not grid.deposits.has(p) \
		and p.distance_squared_to(grid.starting_hamlet_center) > 144


# Leave a 2x2 production footprint and road frontage beside each moved
# resource. These offsets keep the farthest rig within its three-tile range.
static func _frontage(p: Vector2i, step: Vector2i, flats: Dictionary, taken: Dictionary) -> Vector2i:
	for r in range(1, 4):
		for x in range(-r-1, r+1):
			for y in range(-r-1, r+1):
				if x > -r-1 and x < r and y > -r-1 and y < r:
					continue
				var start := p + Vector2i(x, y)
				var clear := true
				for i in 6:
					var tile := start + Vector2i(i % 2, i / 2)
					if tile == p or tile == p + step or not flats.has(tile) or taken.has(tile):
						clear = false
						break
				if clear:
					return start
	return Vector2i(-1, -1)


static func _relocate(grid, centers: Array[Vector2i]) -> void:
	var count := centers.size()
	# Preserve stocks and tree order. Reserve the original court approaches,
	# deposits and drill stands before looking for replacement planting sites.
	for p in grid.rock_props.keys():
		if grid.is_protected_basin(p.x, p.y):
			grid.rock_props.erase(p)
	var taken := {}
	var moved: Array[Dictionary] = []
	for tree in grid.woodland_trees:
		var p := Vector2i(tree.gx, tree.gz)
		if grid.is_protected_basin(p.x, p.y):
			moved.append(tree)
		else:
			taken[p] = true
	for p in grid.landmark_cells:
		for x in range(-2, 3):
			for y in range(-2, 3):
				taken[p + Vector2i(x, y)] = true
	for p in grid.wall_veins:
		taken[p + (Vector2i.DOWN if grid.wall_veins[p].face == "sw" else Vector2i.RIGHT)] = true

	# Candidates stay on the same continent. Prefer exposed slopes for drill
	# faces, with a clear, level approach immediately below each vein.
	var flats := {}
	var walls := {"sw":[], "se":[]}
	var groves := []
	for i in count:
		groves.append([])
	for y in range(2, grid.grid_h - 2):
		for x in range(2, grid.grid_w - 2):
			var p := Vector2i(x, y)
			if not _sites(grid, p, taken):
				continue
			var nearest := 0
			for k in range(1, count):
				if p.distance_squared_to(centers[k]) < p.distance_squared_to(centers[nearest]):
					nearest = k
			var distance := p.distance_squared_to(centers[nearest])
			if grid.is_cell_flat(x, y):
				if distance <= 108 * 108:
					flats[p] = true
			elif (x < 190 or grid.relief_version >= Channels.VERSION) and distance <= 102 * 102:
				for side in ["sw", "se"]:
					var foot := p + (Vector2i.DOWN if side == "sw" else Vector2i.RIGHT)
					if _sites(grid, foot, taken) and grid.is_cell_flat(foot.x, foot.y) and grid.get_cell_max_height(x, y) > grid.get_cell_base_height(foot.x, foot.y):
						walls[side].append(p)
			if (x + y) % 2 == 0 and distance <= 100 * 100 and distance >= 49 * 49:
				groves[nearest].append(p)

	var locations := flats.keys()
	for group in [grid.wall_veins, grid.surface_minerals, grid.deposits]:
		for p in group.keys():
			var rec: Dictionary = group[p]
			var side: String = str(rec.get("face", ""))
			var step := Vector2i.ZERO
			if not side.is_empty():
				step = Vector2i.DOWN if side == "sw" else Vector2i.RIGHT
			if not grid.is_protected_basin(p.x, p.y) and not grid.is_protected_basin(p.x + step.x, p.y + step.y):
				continue
			var pool: Array = walls[side] if not side.is_empty() else locations
			var best := Vector2i(-1, -1)
			var lot := Vector2i(-1, -1)
			# Test the nearest site first. A failed candidate cannot gain
			# frontage later, but its ground can still serve a nearby seam.
			var blocked := {}
			while true:
				var score := 10000000
				best = Vector2i(-1, -1)
				for candidate in pool:
					var q: Vector2i = candidate
					if (p.x < 190) != (q.x < 190) or taken.has(q) or taken.has(q + step) or blocked.has(q):
						continue
					var cost := q.distance_squared_to(p)
					if not side.is_empty() and grid.get_terrain(q.x, q.y) != grid.TERRAIN_CANYON_ROCK:
						cost += 10000
					if cost < score:
						best = q
						score = cost
				if best.x < 0:
					break
				lot = _frontage(best, step, flats, taken)
				if lot.x >= 0:
					break
				blocked[best] = true
			if best.x < 0:
				push_error("No clear site for resource at " + str(p))
				continue
			if rec.has("elev"):
				rec.elev = grid.get_cell_max_height(best.x, best.y)
			if rec.has("gx"):
				rec.gx = best.x
				rec.gz = best.y
			group.erase(p)
			group[best] = rec
			taken[best] = true
			taken[best + step] = true
			for i in 6:
				taken[lot + Vector2i(i % 2, i / 2)] = true
	for i in count:
		var slots: Array = groves[i].filter(func(q): return not taken.has(q))
		var pending: Array = moved.filter(func(tree): return inside(Vector2i(tree.gx, tree.gz), centers[i]))
		if pending.size() > slots.size():
			push_error("Insufficient tree sites near " + TYPES[i])
			continue
		for j in pending.size():
			var p: Vector2i = slots[j * slots.size() / pending.size()]
			pending[j].gx = p.x
			pending[j].gz = p.y
	if grid.relief_version >= Headwaters.VERSION:
		_replant_valley(grid, taken)


# Keep an open valley east of the new range, between the conservatory
# and the coast. Trees move with their original harvest and regrowth IDs.
static func _replant_valley(grid, taken: Dictionary) -> void:
	const VALLEY := Vector2i(287, 314)
	var displaced: Array[Dictionary] = []
	for tree in grid.woodland_trees:
		var p := Vector2i(tree.gx, tree.gz)
		taken[p] = true
		var radius := 26 + (p.x * 11 + p.y * 17) % 5
		if p.distance_squared_to(VALLEY) <= radius * radius and (p.x * 7 + p.y * 13) % 23 > 1:
			displaced.append(tree)
	if displaced.is_empty():
		return
	var sites: Array[Vector2i] = []
	for y in range(VALLEY.y - 100, grid.grid_h - 2):
		for x in range(VALLEY.x - 90, grid.grid_w - 2):
			var p := Vector2i(x, y)
			var distance := p.distance_squared_to(VALLEY)
			if distance < 31 * 31 or distance > 101 * 101 or (x + y) % 2:
				continue
			if _sites(grid, p, taken):
				sites.append(p)
	if sites.size() < displaced.size():
		push_error("Not enough open forest for valley trees")
		return
	for i in displaced.size():
		var target := sites[i * sites.size() / displaced.size()]
		displaced[i].gx = target.x
		displaced[i].gz = target.y
