extends RefCounted
## Atlantic basin in the two diagonals of the city grid. One survey drives
## the simulation, the Aseprite terrain plates and the hemisphere camera.
const Config := preload("res://scripts/sim/city_config.gd")
const Sites := preload("res://scripts/sim/continent_sites.gd")
const SCALE := 4
const W := Config.CONTINENT_W * SCALE
const SECTOR := Config.SECTOR_SIZE * SCALE
const START := Vector2i(114, 249)
const Fjord := preload("res://scripts/sim/atlantic_fjord.gd")
const Iberia := preload("res://scripts/sim/atlantic_iberia.gd")
const GrandCanyon := preload("res://scripts/sim/atlantic_grand_canyon.gd")
const Iguazu := preload("res://scripts/sim/atlantic_iguazu.gd")
const Wonders := preload("res://scripts/sim/atlantic_wonders.gd")
const Brook := preload("res://scripts/sim/atlantic_brook.gd")
const Vale := preload("res://scripts/sim/atlantic_willow_vale.gd")
const Valley := preload("res://scripts/sim/atlantic_valley.gd")
const Saltwind := preload("res://scripts/sim/atlantic_saltwind.gd")
const RELIEF_VERSION := Saltwind.VERSION
const PEAK := Vector2i(257, 123)
const SPUR := PEAK + Vector2i(-3, 10)
const ALPINE_DIR := "res://assets/iso/tiles/alpine/"

# East and south are survey coordinates. Keep site footprints in city tiles.
# The continents have deliberately exaggerated headlands at settlement scale.
const WEST := [
	# Pacific northwest, Canadian shield, Hudson Bay, Labrador and Nova Scotia
	[13,87, 21,78, 28,75, 25,79, 33,74, 39,61, 47,55, 52,56, 55,47, 59,46, 60,41, 67,37, 73,40, 68,51, 63,53,
	 62,64, 68,68, 73,62, 74,55, 79,48, 84,52, 83,56, 91,63, 87,69,
	 75,72, 85,73, 80,78, 76,79, 72,84, 75,86, 72,89, 72,93, 67,98, 72,108,
	 70,111, 65,103, 59,103, 54,106, 51,110, 54,115, 61,112, 61,116, 67,119,
	 # Central America, the Amazon basin, Andes and southern cape
	 73,114, 84,116, 92,120, 96,125, 108,128, 112,133, 108,139, 106,146, 100,149,
	 99,156, 94,161, 96,169, 91,179, 85,172, 82,155, 80,149, 72,143,
	 67,133, 68,126, 60,123, 52,118, 46,119, 39,114, 31,100, 27,97,
	 33,109, 30,108, 24,98, 24,92, 18,90],
	[78,36, 84,23, 95,19, 104,24, 102,31, 94,41, 90,49, 85,45, 87,38],
	[85,73, 89,68, 93,70, 90,75],
	[68,113, 76,109, 84,112, 78,113],
]
const EAST := [
	# Galicia and the Bay of Biscay, Channel coast, Denmark, Baltic and Finland
	[99,100, 105,99, 116,100, 115,95, 110,93, 109,90, 115,90, 114,87, 119,89, 125,83, 132,82,
	 131,75, 135,72, 138,81, 144,80, 148,75, 142,72, 146,67, 141,63, 140,58,
	 137,56, 132,65, 131,72, 126,76, 124,70, 119,71, 116,66, 119,64, 116,63, 120,59, 119,57, 123,49,
	 130,42, 136,44, 145,55, 147,59, 143,60, 154,67, 161,76, 159,82,
	 172,87, 179,96, 168,99, 162,105, 158,101, 151,100, 148,105,
	 # Aegean, Adriatic, Italian boot, Provence and Iberia
	 156,106, 154,110, 148,109, 146,114, 151,120, 147,119, 146,122, 142,119, 141,113, 133,104,
	 131,105, 136,112, 142,116, 141,118, 137,116, 138,120, 134,124, 132,123, 135,119, 125,106,
	 120,108, 121,111, 116,115, 116,120, 109,123, 101,120, 102,111, 100,105],
	[107,65, 113,62, 111,67, 114,68, 112,71, 116,76, 119,78, 117,83, 110,83, 105,86, 109,80, 106,76, 110,75, 108,71],
	[100,74, 104,71, 105,78, 99,81],
	[100,55, 106,51, 111,55, 106,59, 101,58],
	[123,111, 125,109, 125,113, 123,114],
	[122,115, 125,115, 125,120, 122,119],
	[128,127, 135,126, 134,131],
]
const WATER := [
	[47,69, 54,67, 61,71, 56,74, 52,72],
	[54,75, 57,75, 56,83, 54,81],
	[59,73, 64,75, 62,78, 59,77],
	[61,80, 65,78, 63,81, 60,82],
]
const STREAMS := [
	[43,70, 47,77, 46,82, 50,87, 50,93, 56,98, 58,104],
	[71,133, 76,131, 81,134, 88,132, 91,133, 95,130, 100,126],
	[124,103, 125,98, 122,94, 124,85],
	[138,92, 145,95, 150,99, 156,101],
]

static func _lines(shapes: Array) -> Array[PackedVector2Array]:
	var paths: Array[PackedVector2Array] = []
	for shape in shapes:
		var path := PackedVector2Array()
		for i in range(0, shape.size(), 2):
			path.append(Vector2(shape[i], shape[i+1]))
		paths.append(path)
	return paths

static func _inside(point: Vector2, shapes: Array[PackedVector2Array]) -> bool:
	for shape in shapes:
		if Geometry2D.is_point_in_polygon(point, shape):
			return true
	return false

static func _river(point: Vector2, streams: Array[PackedVector2Array]) -> bool:
	for stream in streams:
		for i in range(1, stream.size()):
			if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, stream[i-1], stream[i])) < 0.38:
				return true
	return false

static func _climate(p: Vector2) -> int:
	var u := p.x
	var v := p.y + 2.8 * sin(u * 0.26)
	if u < 97:
		if v > 118 and v < 157 and u > 65:
			return Config.BIOME_JUNGLE
		if (u < 40 and v > 73) or (v > 154 and u > 79):
			return Config.BIOME_CANYON
		if v > 104:
			return Config.BIOME_DELTA
		if v < 61:
			return Config.BIOME_JUNGLE
	else:
		if v < 71:
			return Config.BIOME_JUNGLE
		if v > 112 or (u < 119 and v > 101):
			return Config.BIOME_DELTA
		if u > 135 and v > 76 and v < 94:
			return Config.BIOME_CANYON
	return Config.BIOME_PLAINS

# Use the same warped survey coordinates for land and architectural styles.
# A straight east/west split would put Greenland and part of Brazil in Europe.
static func _survey_point(x: int, z: int) -> Vector2:
	var point := Vector2(95, 95) + Vector2(x - z, x + z + 1 - W) / SCALE
	return point + Vector2(0.56 * sin(point.y * 1.25) + 0.24 * sin(point.x * 3.0), 0.55 * cos(point.x * 1.7))

static var _europe := _lines(EAST)

static func is_europe(cell: Vector2i) -> bool:
	return _inside(_survey_point(cell.x, cell.y), _europe)

static func survey() -> Dictionary:
	var west := _lines(WEST)
	var east := _europe
	var lakes := _lines(WATER)
	var streams := _lines(STREAMS)
	var biomes := PackedByteArray()
	var water := PackedByteArray()
	for z in W:
		for x in W:
			var point := _survey_point(x, z)
			var dry := (_inside(point, west) or _inside(point, east)) and not _inside(point, lakes)
			biomes.append(_climate(point))
			water.append(0 if dry and not _river(point, streams) else 1)
	return {"biomes": biomes, "water": water}

const COURTS := [
	["shrine_plains", Vector2i(102, 163), "Withered Sakura Shrine", "Blooming Sakura Shrine"],
	["conservatory_jungle", Vector2i(272, 299), "Overgrown Canopy Conservatory", "Radiant Canopy Conservatory"],
	["aqueduct_canyon", Vector2i(282, 51), "Dry Stone Aqueduct Arch", "Cascading Aqueduct Arch"],
	["pavilion_delta", Vector2i(235, 174), "Sunken Tide Pavilion", "Lotus Tide Pavilion"],
]
const STAMPS := [0, 2, 1, 3]
const REGIONS := [
	"Kalaallit", "Greenland Sea", "Norwegian Sea", "Nordland", "Baltic Coast", "White Sea",
	"Baffin Bay", "Labrador Sea", "Iceland", "North Sea", "Danube Valley", "Black Sea",
	"Canadian Shield", "St Lawrence", "Grand Banks", "British Isles", "Alpine Lakes", "Adriatic",
	"Pacific Northwest", "Great Lakes", "New England", "Biscay", "Western Isles", "Ionian Sea",
	"Painted Desert", "Mississippi", "Gulf Stream", "Atlantic Ridge", "Amazon", "Brazilian Coast",
	"Baja", "Yucatan", "Caribbean", "Andes", "Pampas", "Patagonia",
]

static func _reserve(chart: Dictionary) -> Dictionary:
	var reserved := {}
	for k in COURTS.size():
		var site: Array = COURTS[k]
		var plot := Rect2i(site[1], Sites.SIZES[site[0]])
		for p in Sites._cells(plot.grow(1)):
			chart.water[p.y * W + p.x] = 0
			chart.biomes[p.y * W + p.x] = k
			reserved[p] = true
	for p in Sites._cells(Rect2i(START - Vector2i(5, 5), Vector2i(12, 11))):
		chart.water[p.y * W + p.x] = 0
		chart.biomes[p.y * W + p.x] = Config.BIOME_PLAINS
	return reserved

static func _heights(chart: Dictionary, reserved: Dictionary) -> PackedByteArray:
	# Start with a coastal terrace. Raise one contour at a time, keeping
	# all eight neighbouring vertices within a single step of each other.
	var heights := PackedByteArray()
	var goal := PackedByteArray()
	var pitch := W + 1
	for z in pitch:
		for x in pitch:
			var limit := 1
			var p := Vector2i(x,z)
			var u := 95.0 + float(x - z) / SCALE
			var v := 95.0 + float(x + z - W) / SCALE
			var r := sin(u * 0.46 + v * 0.23) + 0.55 * cos(v * 0.79 - u * 0.22) + 0.25 * sin(x * 0.48 + z * 0.22)
			var biome := _climate(Vector2(u,v))
			if biome == Config.BIOME_CANYON:
				limit = clampi(roundi(3.4 + 2.6*r), 1, 7)
			elif biome == Config.BIOME_JUNGLE:
				limit = clampi(roundi(1.2 + r), 1, 3)
			if p.distance_squared_to(START) < 110:
				limit = 1
			for q in [p, p - Vector2i.ONE, p - Vector2i.RIGHT, p - Vector2i.DOWN]:
				if reserved.has(q):
					limit = 1
				if q.x < 0 or q.x >= W or q.y < 0 or q.y >= W or chart.water[q.y * W + q.x]:
					limit = 0
					break
			goal.append(limit)
			heights.append(mini(1, limit))
	for level in range(2, 8):
		for i in heights.size():
			if goal[i] < level or heights[i] < level - 1:
				continue
			var safe := true
			for offset in [-pitch-1, -pitch, -pitch+1, -1, 1, pitch-1, pitch, pitch+1]:
				if heights[i + offset] < level - 1:
					safe = false
					break
			if safe:
				heights[i] = level
	return heights

# Guarantee stone and iron near the crossroads, then scatter pairs of seams
# in the interior of each settled area. Never reserve a stream, slope or court.
static func seams(terrain: PackedStringArray, heights: PackedByteArray, blocked: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var used := {}
	for offset in [Vector2i(-8, -4), Vector2i(8, 5), Vector2i(-3, 9)]:
		var tile: Vector2i = START + offset
		result.append({"cell": tile, "kind": "iron" if offset.y == 9 else "stone"})
		used[tile] = true
	for z in range(0, W, 32):
		for x in range(0, W, 32):
			for k in 2:
				for j in 32:
					var v := x * 37 + z * 97 + j * 181 + k * 271
					var tile := Vector2i(x + 4 + v % 24, z + 4 + (v * 47 >> 5) % 24)
					if used.has(tile) or blocked.has(tile) or terrain[tile.y * W + tile.x] not in Sites.SOILS:
						continue
					var i := tile.y * (W + 1) + tile.x
					var h := heights[i]
					if h < 1 or heights[i + 1] != h or heights[i + W + 1] != h or heights[i + W + 2] != h:
						continue
					result.append({"cell": tile, "kind": "stone" if k == 0 else "iron"})
					used[tile] = true
					break
	return result


# Apply the survey after placing resources. Re-running the global seeding
# algorithm on different slopes would move ore and woodland across the map.
static func apply_relief(grid) -> void:
	var profile: Variant = JSON.parse_string(FileAccess.get_file_as_string(ALPINE_DIR + "profile.json"))
	if not profile is Dictionary or not profile.has("corners") or not profile.has("rock"):
		push_error("Missing Alpine terrain profile")
		return
	for vertex in profile.corners:
		var point := PEAK + Vector2i(vertex[0], vertex[1])
		grid.set_corner_height(point.x, point.y, int(vertex[2]))
	# The terrain mesh carries the foothills. Reserve the taller outcrops
	# using the same occupancy and pathfinding rules as natural rock.
	var ridge := {"id": "alpine_ridge", "gx": PEAK.x, "gz": PEAK.y}
	var spur := {"id": "alpine_spur", "gx": SPUR.x, "gz": SPUR.y}
	for xy in profile.rock:
		var cell := PEAK + Vector2i(xy[0], xy[1])
		grid.hill_cells[cell] = spur if cell.y >= SPUR.y - 1 else ridge
	if grid.relief_version >= Fjord.VERSION:
		Fjord.apply(grid)
	if grid.relief_version >= Iberia.VERSION:
		Iberia.apply(grid)
	if grid.relief_version >= Wonders.VERSION:
		Wonders.apply(grid)
		if grid.relief_version >= Brook.VERSION:
			Valley.apply(grid, Brook)
		if grid.relief_version >= Vale.VERSION:
			Valley.apply(grid, Vale)
		if grid.relief_version >= Saltwind.VERSION:
			Saltwind.apply(grid)
		return
	if grid.relief_version >= GrandCanyon.VERSION:
		GrandCanyon.apply(grid)
	if grid.relief_version >= Iguazu.VERSION:
		Iguazu.apply(grid)


static func on_relief(grid, x: int, z: int) -> bool:
	if abs(x - PEAK.x) > 10 or abs(z - PEAK.y) > 12:
		return false
	return grid.has_canyon_hill(x, z) or grid.get_cell_max_height(x, z) > 1


static func generate(seed_val: int, generator: Script) -> Dictionary:
	var chart := survey()
	var reserved := _reserve(chart)
	var heights := _heights(chart, reserved)
	var terrain := PackedStringArray()
	var elev := PackedByteArray()
	var sea: Array[Vector2i] = []
	var landmarks: Array[Dictionary] = []
	var ravines: Array[Vector2i] = []
	for z in W:
		for x in W:
			var i := z * W + x
			var low: int = generator._cell_base_h(heights, x, z, W)
			elev.append(low)
			if chart.water[i] or generator._cell_max_h(heights, x, z, W) == 0:
				terrain.append("river")
				sea.append(Vector2i(x,z))
			else:
				terrain.append("bank" if low == 0 else Sites.SOILS[chart.biomes[i]])
	for k in COURTS.size():
		var site: Array = COURTS[k]
		var plot := Rect2i(site[1], Sites.SIZES[site[0]])
		var sector := plot.position / SECTOR
		landmarks.append({
			"id": site[0], "biome": k, "biome_name": Config.get_biome_name(k),
			"biome_label": Config.get_biome_label(k), "stamp_index": STAMPS[k],
			"dormant_title": site[2], "bloomed_title": site[3], "origin": plot.position,
			"footprint": plot.size, "elev": 1, "cells": Sites._cells(plot),
			"sx": sector.x, "sy": sector.y, "sector_idx": sector.y * Config.SECTOR_COLS + sector.x,
		})
	var bench := Rect2i(COURTS[2][1], Sites.SIZES.aqueduct_canyon)
	var veins: Dictionary = generator._place_sloped_wall_veins(heights, chart.biomes, terrain, W, W, seed_val + 911, bench)
	var props: Dictionary = generator._place_canyon_rock_and_mineral_props(chart.biomes, heights,
			elev, terrain, {}, veins, ravines, START, W, W, seed_val + 1097, bench)
	var groves: Dictionary = generator._seed_trees_and_deposits(chart.biomes, heights, elev, terrain,
			{}, veins, props.hill_cells, props.fissure_cells, props.rock_props, props.surface_minerals,
			reserved, START, W, W, seed_val + 1213)
	var sectors: Dictionary = generator._build_sectors(chart.biomes, elev, veins, W, W, SECTOR)
	for sector in sectors.sector_specs:
		sector.name = REGIONS[sector.index]
	var result := {
		"grid_w": W, "grid_h": W, "sector_size": SECTOR, "seed": seed_val, "biomes": chart.biomes, "corner_heights": heights,
		"elevation": elev, "terrain": terrain, "wall_veins": veins, "cliff_ramps": {},
		"ravine_cells": ravines, "river_cells": sea, "biome_landmarks": landmarks,
		"starting_hamlet_center": START,
	}
	result.merge(sectors)
	result.merge(props)
	result.merge(groves)
	return result
