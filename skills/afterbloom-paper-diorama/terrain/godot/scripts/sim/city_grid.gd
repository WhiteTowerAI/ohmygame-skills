extends RefCounted
class_name CityGrid

const CityConfigRef = preload("res://scripts/sim/city_config.gd")
const BiomeWorldGenRef = preload("res://scripts/sim/biome_world_gen.gd")

## Pure decoupled tile grid simulation model (28x28 valley default, 96x96 4-biome continent mode).
## ZERO Node3D, Mesh, Shader, or rendering imports.
## Owns terrain mask (meadow / bank / river / jungle_floor / canyon_rock / sand / cliff_ramp),
## elevation & biome grids, 6x6 territory sectors, wall-mounted veins, road occupancy + 4-bit auto-tiling,
## building registry & placement permits, per-tree regrowth stages (MATURE / STUMP / SAPLING),
## and preview treasury for Part 1B (cleanly bridged to Part 1C CityState/CitySim).

signal roads_changed(changed_tiles: Array[Vector2i])
signal bridges_changed(changed_tiles: Array[Vector2i])
signal buildings_changed(changed_tiles: Array[Vector2i])
signal trees_changed(changed_tiles: Array[Vector2i])
signal resources_changed(coins: int, timber: int)
signal sector_unlocked(sx: int, sy: int)
signal grid_reloaded

const TERRAIN_MEADOW := "meadow"
const TERRAIN_BANK := "bank"
const TERRAIN_RIVER := "river"
const TERRAIN_JUNGLE_FLOOR := "jungle_floor"
const TERRAIN_CANYON_ROCK := "canyon_rock"
const TERRAIN_SAND := "sand"
const TERRAIN_CLIFF_RAMP := "cliff_ramp"
const TERRAIN_RAVINE := "ravine"

const TREE_STAGE_MATURE := "MATURE"
const TREE_STAGE_STUMP := "STUMP"
const TREE_STAGE_SAPLING := "SAPLING"

const DEPOSIT_STONE := "stone"
const DEPOSIT_IRON := "iron"
const DEFAULT_DEPOSIT_AMOUNT: int = 999

# Deterministic valley mineral seams (verified clear of founding landmarks, trees & test sites)
# Stone: 2 in Era I 18x18 West Bank, 1 on East Bank in 24x24, 1 in outer 28x28 meadow
const STONE_DEPOSIT_COORDS: Array[Vector2i] = [
	Vector2i(6, 7),
	Vector2i(15, 19),
	Vector2i(26, 9),
	Vector2i(3, 21),
]

# Iron: 1 on northern 18x18/24x24 ridge, 1 on East Bank in 24x24, 1 on outer 28x28 ridge
const IRON_DEPOSIT_COORDS: Array[Vector2i] = [
	Vector2i(17, 6),
	Vector2i(26, 19),
	Vector2i(2, 4),
]

# 22 curated open meadow wildflower patches across West Bank, riverbank clearings & East Bank
const WILDFLOWER_COORDS: Array[Vector2i] = [
	Vector2i(9, 12), Vector2i(13, 12), Vector2i(14, 16), Vector2i(15, 16),
	Vector2i(16, 16), Vector2i(9, 17), Vector2i(14, 18), Vector2i(6, 12),
	Vector2i(13, 9), Vector2i(17, 9), Vector2i(18, 11), Vector2i(9, 10),
	Vector2i(5, 15), Vector2i(11, 21), Vector2i(13, 21), Vector2i(26, 7),
	Vector2i(26, 17), Vector2i(25, 23), Vector2i(3, 5), Vector2i(2, 16),
	Vector2i(8, 25), Vector2i(27, 11),
]

const LAYOUT_JSON_PATH := "res://assets/data/valley_layout.json"

## Verified 16-entry road bitmask lookup table (Godot right-handed +Y up):
##   N = 1 (-Z), E = 2 (+X), S = 4 (+Z), W = 8 (-X)
const ROAD_BITMASK_TABLE: Array[Dictionary] = [
	{"variant": "road_isolated", "rot_y_deg": 0.0},    # 0:  none
	{"variant": "road_end",      "rot_y_deg": 0.0},    # 1:  N
	{"variant": "road_end",      "rot_y_deg": -90.0},  # 2:  E
	{"variant": "road_corner",   "rot_y_deg": 0.0},    # 3:  N, E
	{"variant": "road_end",      "rot_y_deg": 180.0},  # 4:  S
	{"variant": "road_straight", "rot_y_deg": 0.0},    # 5:  N, S
	{"variant": "road_corner",   "rot_y_deg": -90.0},  # 6:  E, S
	{"variant": "road_tee",      "rot_y_deg": 0.0},    # 7:  N, E, S
	{"variant": "road_end",      "rot_y_deg": 90.0},   # 8:  W
	{"variant": "road_corner",   "rot_y_deg": 90.0},   # 9:  N, W
	{"variant": "road_straight", "rot_y_deg": 90.0},   # 10: E, W
	{"variant": "road_tee",      "rot_y_deg": 90.0},   # 11: N, E, W
	{"variant": "road_corner",   "rot_y_deg": 180.0},  # 12: S, W
	{"variant": "road_tee",      "rot_y_deg": 180.0},  # 13: N, S, W
	{"variant": "road_tee",      "rot_y_deg": -90.0},  # 14: E, S, W
	{"variant": "road_cross",    "rot_y_deg": 0.0},    # 15: N, E, S, W
]

var grid_w: int = CityConfigRef.GRID_W
var grid_h: int = CityConfigRef.GRID_H
var tile_size: float = CityConfigRef.TILE_SIZE
var origin_x: float = CityConfigRef.ORIGIN_X
var origin_z: float = CityConfigRef.ORIGIN_Z
var plateau_y: float = CityConfigRef.PLATEAU_Y
var water_y: float = CityConfigRef.WATER_Y

var terrain: PackedStringArray = PackedStringArray()
var roads: PackedByteArray = PackedByteArray()
var bridges: PackedByteArray = PackedByteArray()
var building_ids: PackedInt32Array = PackedInt32Array()
var tree_ids: PackedInt32Array = PackedInt32Array()
var protected_tiles: PackedByteArray = PackedByteArray()

var buildings: Dictionary = {} # bldg_id: int -> Dictionary
var trees: Dictionary = {}     # tree_id: int -> Dictionary
var deposits: Dictionary = {}  # Vector2i -> {kind: "stone"|"iron", remaining: int, max_amount: int}
var wildflower_tiles: Array[Vector2i] = []
var _next_building_id: int = 1
var _next_tree_id: int = 1
var _version: int = 0
var _road_count: int = 0
var _bridge_count: int = 0

# Part 1B preview treasury (starting 120g, 16w; synced cleanly to HUD)
var coins: int = CityConfigRef.STARTING_COINS
var timber: int = CityConfigRef.STARTING_TIMBER

var founding: Dictionary = {}
var woodland_trees: Array[Dictionary] = []
var loaded_from_json: bool = false

# 96x96 4-Biome Floating Continent state (Step 9A; inactive in default 28x28 valley mode)
var sector_size: int = CityConfigRef.SECTOR_SIZE
var continent_mode: bool = false
var continent_seed: int = BiomeWorldGenRef.DEFAULT_SEED
var continent_layout: int = BiomeWorldGenRef.Sites.LEGACY
var relief_version: int = 0
# One-based indices into Atlantic.Wonders.TYPES, including submerged cells.
# Derived per layout. Never serialize these or reuse them on another town.
var basin_ids := PackedByteArray()
var floodplain_soils: Dictionary = {}
var biomes: PackedByteArray = PackedByteArray()
var elevation: PackedByteArray = PackedByteArray()
var corner_heights: PackedByteArray = PackedByteArray() # (grid_w + 1) * (grid_h + 1), heights 0..8
var unlocked_sectors: PackedByteArray = PackedByteArray()
var sector_specs: Array[Dictionary] = []
var wall_veins: Dictionary = {}        # Vector2i -> {kind, face, elev, remaining, max_amount}
var cliff_ramps: Dictionary = {}       # Vector2i -> "sw" | "se"
var canyon_hills: Array[Dictionary] = []    # [{id, gx, gz, w, h, col, elev, cells}]
var hill_cells: Dictionary = {}        # Vector2i -> hill Dictionary
var canyon_fissures: Array[Dictionary] = [] # [{id, gx, gz, w, h, col, elev, cells}]
var fissure_cells: Dictionary = {}     # Vector2i -> fissure Dictionary
var rock_props: Dictionary = {}        # Vector2i -> {id, gx, gz, kind, col, elev, blocks_walk, blocks_build}
var surface_minerals: Dictionary = {}  # Vector2i -> {id, gx, gz, kind, col, elev, remaining, max_amount}
var biome_landmarks: Array[Dictionary] = [] # [{id, biome, origin, footprint, elev, sector_idx, stamp_index, cells, ...}]
var landmark_cells: Dictionary = {}    # Vector2i -> landmark Dictionary
var starting_hamlet_center: Vector2i = Vector2i(12, 13)

# Lazy native C++ AStar2D graph cache for fast <0.5ms 96x96 continent pathfinding (pure RefCounted)
const NAV_FLAG_TERRAIN_PASSABLE: int = 1
const NAV_FLAG_SLOPED: int = 2
const NAV_FLAG_CLIFF_RAMP: int = 4

var _nav_astar: AStar2D = null
var _nav_astar_version: int = -1
var _nav_dirty_all: bool = true
var _nav_dirty_cells: Array[Vector2i] = []
var _nav_graph_rev: int = 0
var _nav_comp_id: PackedInt32Array = PackedInt32Array()
var _nav_comp_rev: int = -1
var _nav_comp_next_id: int = 1
var _terrain_ver: int = 0
var _nav_cell_flags: PackedByteArray = PackedByteArray()
var _nav_flags_terrain_ver: int = -1
var _nav_flags_props_sig: int = -1


func _init() -> void:
	_allocate_arrays()


func _allocate_arrays() -> void:
	var count := grid_w * grid_h
	terrain.resize(count)
	roads.resize(count)
	bridges.resize(count)
	building_ids.resize(count)
	tree_ids.resize(count)
	protected_tiles.resize(count)
	for i in range(count):
		terrain[i] = TERRAIN_MEADOW
		roads[i] = 0
		bridges[i] = 0
		building_ids[i] = -1
		tree_ids[i] = -1
		protected_tiles[i] = 0
	buildings.clear()
	trees.clear()
	deposits.clear()
	wildflower_tiles.clear()
	founding.clear()
	woodland_trees.clear()
	sector_size = CityConfigRef.SECTOR_SIZE
	continent_mode = false
	continent_seed = BiomeWorldGenRef.DEFAULT_SEED
	continent_layout = BiomeWorldGenRef.Sites.LEGACY
	relief_version = 0
	basin_ids.clear()
	floodplain_soils.clear()
	biomes.clear()
	elevation.clear()
	corner_heights.clear()
	unlocked_sectors.clear()
	sector_specs.clear()
	wall_veins.clear()
	cliff_ramps.clear()
	canyon_hills.clear()
	hill_cells.clear()
	canyon_fissures.clear()
	fissure_cells.clear()
	rock_props.clear()
	surface_minerals.clear()
	biome_landmarks.clear()
	landmark_cells.clear()
	starting_hamlet_center = Vector2i(12, 13)
	_nav_astar = null
	_nav_astar_version = -1
	_nav_dirty_all = true
	_nav_dirty_cells.clear()
	_nav_graph_rev += 1
	_nav_comp_id.clear()
	_nav_comp_rev = -1
	_nav_comp_next_id = 1
	_terrain_ver += 1
	_nav_cell_flags.clear()
	_nav_flags_terrain_ver = -1
	_nav_flags_props_sig = -1
	_next_building_id = 1
	_next_tree_id = 1
	_road_count = 0
	_bridge_count = 0
	_version += 1
	coins = CityConfigRef.STARTING_COINS
	timber = CityConfigRef.STARTING_TIMBER


func load_continent_layout(seed_val: int = BiomeWorldGenRef.DEFAULT_SEED, emit_reload_signal: bool = true,
		layout: int = BiomeWorldGenRef.Sites.CURRENT, relief: int = BiomeWorldGenRef.Atlantic.RELIEF_VERSION) -> void:
	loaded_from_json = false
	var data: Dictionary = BiomeWorldGenRef.generate_continent(seed_val, layout)
	grid_w = int(data.get("grid_w", CityConfigRef.CONTINENT_W))
	grid_h = int(data.get("grid_h", CityConfigRef.CONTINENT_H))
	tile_size = CityConfigRef.TILE_SIZE
	origin_x = -float(grid_w) * tile_size * 0.5
	origin_z = -float(grid_h) * tile_size * 0.5
	plateau_y = CityConfigRef.PLATEAU_Y
	water_y = CityConfigRef.WATER_Y

	_allocate_arrays()
	continent_mode = true
	continent_seed = int(data.get("seed", seed_val))
	continent_layout = layout
	relief_version = relief if layout == BiomeWorldGenRef.Sites.ATLANTIC else 0
	sector_size = int(data.get("sector_size", CityConfigRef.SECTOR_SIZE))
	floodplain_soils = data.get("floodplain_soils", {})

	var gen_terrain: PackedStringArray = data.get("terrain", PackedStringArray())
	if gen_terrain.size() == grid_w * grid_h:
		terrain = gen_terrain.duplicate()

	var gen_biomes: PackedByteArray = data.get("biomes", PackedByteArray())
	if gen_biomes.size() == grid_w * grid_h:
		biomes = gen_biomes.duplicate()
	else:
		biomes.resize(grid_w * grid_h)
		biomes.fill(CityConfigRef.BIOME_PLAINS)

	var gen_elev: PackedByteArray = data.get("elevation", PackedByteArray())
	if gen_elev.size() == grid_w * grid_h:
		elevation = gen_elev.duplicate()
	else:
		elevation.resize(grid_w * grid_h)
		elevation.fill(1)

	var vcount: int = (grid_w + 1) * (grid_h + 1)
	var gen_corners: PackedByteArray = data.get("corner_heights", PackedByteArray())
	if gen_corners.size() == vcount:
		corner_heights = gen_corners.duplicate()
	else:
		corner_heights.resize(vcount)
		corner_heights.fill(1)

	var gen_unlocked: PackedByteArray = data.get("unlocked_sectors", PackedByteArray())
	if gen_unlocked.size() == CityConfigRef.SECTOR_COUNT:
		unlocked_sectors = gen_unlocked.duplicate()
	else:
		unlocked_sectors.resize(CityConfigRef.SECTOR_COUNT)
		unlocked_sectors.fill(0)

	sector_specs.clear()
	var raw_specs: Variant = data.get("sector_specs", [])
	if raw_specs is Array:
		for s_item in (raw_specs as Array):
			if s_item is Dictionary:
				sector_specs.append((s_item as Dictionary).duplicate(true))

	var raw_veins: Variant = data.get("wall_veins", {})
	wall_veins = (raw_veins as Dictionary).duplicate(true) if raw_veins is Dictionary else {}

	var raw_ramps: Variant = data.get("cliff_ramps", {})
	cliff_ramps = (raw_ramps as Dictionary).duplicate(true) if raw_ramps is Dictionary else {}

	canyon_hills.clear()
	hill_cells.clear()
	var raw_hills: Variant = data.get("canyon_hills", [])
	if raw_hills is Array:
		for h_item in (raw_hills as Array):
			if h_item is Dictionary:
				var hcopy: Dictionary = (h_item as Dictionary).duplicate(true)
				canyon_hills.append(hcopy)
				var hcells: Variant = hcopy.get("cells", [])
				if hcells is Array:
					for hc_v in (hcells as Array):
						if hc_v is Vector2i:
							hill_cells[hc_v as Vector2i] = hcopy

	canyon_fissures.clear()
	fissure_cells.clear()
	var raw_fissures: Variant = data.get("canyon_fissures", [])
	if raw_fissures is Array:
		for f_item in (raw_fissures as Array):
			if f_item is Dictionary:
				var fcopy: Dictionary = (f_item as Dictionary).duplicate(true)
				canyon_fissures.append(fcopy)
				var fcells: Variant = fcopy.get("cells", [])
				if fcells is Array:
					for fc_v in (fcells as Array):
						if fc_v is Vector2i:
							fissure_cells[fc_v as Vector2i] = fcopy

	var raw_rocks: Variant = data.get("rock_props", {})
	rock_props = (raw_rocks as Dictionary).duplicate(true) if raw_rocks is Dictionary else {}

	var raw_surface_minerals: Variant = data.get("surface_minerals", {})
	surface_minerals = (raw_surface_minerals as Dictionary).duplicate(true) if raw_surface_minerals is Dictionary else {}

	biome_landmarks.clear()
	landmark_cells.clear()
	var raw_landmarks: Variant = data.get("biome_landmarks", [])
	if raw_landmarks is Array:
		for lm_item in (raw_landmarks as Array):
			if lm_item is Dictionary:
				var lmcopy: Dictionary = (lm_item as Dictionary).duplicate(true)
				biome_landmarks.append(lmcopy)
				var lm_cells: Variant = lmcopy.get("cells", [])
				if lm_cells is Array and not (lm_cells as Array).is_empty():
					for lmc_v in (lm_cells as Array):
						if lmc_v is Vector2i:
							landmark_cells[lmc_v as Vector2i] = lmcopy
				else:
					var lmo: Vector2i = lmcopy.get("origin", Vector2i(-1, -1))
					var lmfp: Vector2i = lmcopy.get("footprint", Vector2i(4, 4))
					for ldz in range(lmfp.y):
						for ldx in range(lmfp.x):
							var lc := Vector2i(lmo.x + ldx, lmo.y + ldz)
							if is_in_bounds(lc.x, lc.y):
								landmark_cells[lc] = lmcopy

	var hc: Variant = data.get("starting_hamlet_center", Vector2i(28, 63))
	starting_hamlet_center = hc as Vector2i if hc is Vector2i else Vector2i(28, 63)

	var cx: int = starting_hamlet_center.x
	var cz: int = starting_hamlet_center.y
	founding = {
		"waystation_origin": [cx - 2, cz - 2],
		"waystation_rot": 0,
		"founding_oak_tile": [cx + 1, cz - 2],
		"starter_cottage_origin": [cx - 2, cz + 2],
		"starter_cottage_rot": 2,
		"mayor_spawn_tile": [cx, cz],
		"starter_roads": [
			[cx - 3, cz], [cx - 2, cz], [cx - 1, cz], [cx, cz],
			[cx + 1, cz], [cx + 2, cz], [cx + 3, cz], [cx + 4, cz],
			[cx, cz - 2], [cx, cz - 1], [cx, cz + 1], [cx, cz + 2],
		],
	}

	woodland_trees.clear()
	var raw_trees: Variant = data.get("trees_seed_cells", [])
	if raw_trees is Array:
		for t_item in (raw_trees as Array):
			if t_item is Dictionary:
				woodland_trees.append((t_item as Dictionary).duplicate(true))

	deposits.clear()
	var raw_deps: Variant = data.get("deposits_seed_cells", [])
	if raw_deps is Array:
		for d_item in (raw_deps as Array):
			if d_item is Dictionary:
				var dd := d_item as Dictionary
				var dgx := int(dd.get("gx", -1))
				var dgz := int(dd.get("gz", -1))
				if is_in_bounds(dgx, dgz):
					deposits[Vector2i(dgx, dgz)] = {
						"kind": str(dd.get("kind", DEPOSIT_STONE)),
						"remaining": int(dd.get("remaining", DEFAULT_DEPOSIT_AMOUNT)),
						"max_amount": int(dd.get("max_amount", DEFAULT_DEPOSIT_AMOUNT)),
					}

	if relief_version > 0:
		BiomeWorldGenRef.Atlantic.apply_relief(self)
	_version += 1
	_terrain_ver += 1
	_nav_flags_terrain_ver = -1
	_nav_dirty_all = true
	_nav_dirty_cells.clear()
	_nav_graph_rev += 1
	_nav_comp_rev = -1
	_nav_comp_next_id = 1
	if emit_reload_signal:
		grid_reloaded.emit()
	resources_changed.emit(coins, timber)


func load_layout(json_path: String = LAYOUT_JSON_PATH, emit_reload_signal: bool = true) -> bool:
	loaded_from_json = false
	if FileAccess.file_exists(json_path):
		var file := FileAccess.open(json_path, FileAccess.READ)
		if file != null:
			var raw := file.get_as_text()
			file.close()
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary and _apply_layout_dict(parsed as Dictionary):
				loaded_from_json = true
				if emit_reload_signal:
					grid_reloaded.emit()
				resources_changed.emit(coins, timber)
				return true
			else:
				push_warning("[CityGrid] Failed to parse valley layout JSON cleanly at %s; using deterministic fallback." % json_path)

	_build_deterministic_fallback_layout()
	if emit_reload_signal:
		grid_reloaded.emit()
	resources_changed.emit(coins, timber)
	return false


func set_resources(new_coins: int, new_timber: int) -> void:
	coins = maxi(0, new_coins)
	timber = maxi(0, new_timber)
	resources_changed.emit(coins, timber)


func _apply_layout_dict(data: Dictionary) -> bool:
	grid_w = int(data.get("grid_w", CityConfigRef.GRID_W))
	grid_h = int(data.get("grid_h", CityConfigRef.GRID_H))
	tile_size = float(data.get("tile_size", CityConfigRef.TILE_SIZE))
	origin_x = float(data.get("origin_x", CityConfigRef.ORIGIN_X))
	origin_z = float(data.get("origin_z", CityConfigRef.ORIGIN_Z))
	plateau_y = float(data.get("plateau_y", CityConfigRef.PLATEAU_Y))
	water_y = float(data.get("water_y", CityConfigRef.WATER_Y))

	_allocate_arrays()

	var rows: Variant = data.get("tiles", null)
	if not (rows is Array) or (rows as Array).size() != grid_h:
		return false

	var rows_arr := rows as Array
	for gz in range(grid_h):
		var row_v: Variant = rows_arr[gz]
		if not (row_v is Array) or (row_v as Array).size() != grid_w:
			return false
		var row_arr := row_v as Array
		for gx in range(grid_w):
			var t_str := str(row_arr[gx])
			if t_str != TERRAIN_MEADOW and t_str != TERRAIN_BANK and t_str != TERRAIN_RIVER:
				t_str = TERRAIN_MEADOW
			terrain[_idx(gx, gz)] = t_str

	var f_raw: Variant = data.get("founding", {})
	founding = (f_raw as Dictionary).duplicate(true) if f_raw is Dictionary else _default_founding_dict()
	starting_hamlet_center = get_mayor_spawn_tile()

	woodland_trees.clear()
	var trees_raw: Variant = data.get("woodland_trees", [])
	if trees_raw is Array:
		for item in (trees_raw as Array):
			if item is Dictionary:
				var d := item as Dictionary
				var gx := int(d.get("gx", -1))
				var gz := int(d.get("gz", -1))
				if is_in_bounds(gx, gz) and get_terrain(gx, gz) == TERRAIN_MEADOW:
					woodland_trees.append({
						"gx": gx,
						"gz": gz,
						"scale": float(d.get("scale", 1.0)),
						"rot_deg": float(d.get("rot_deg", 0.0)),
						"protected": bool(d.get("protected", false)),
					})
	derive_default_deposits_and_wildflowers()
	_terrain_ver += 1
	_nav_flags_terrain_ver = -1
	return true


func _default_founding_dict() -> Dictionary:
	return {
		"waystation_origin": [10, 11],
		"waystation_rot": 0,
		"founding_oak_tile": [13, 11],
		"starter_cottage_origin": [10, 15],
		"starter_cottage_rot": 2,
		"mayor_spawn_tile": [12, 13],
		"starter_roads": [
			[9, 13], [10, 13], [11, 13], [12, 13],
			[13, 13], [14, 13], [15, 13], [16, 13],
			[12, 11], [12, 12], [12, 14], [12, 15],
		],
	}


func _build_deterministic_fallback_layout() -> void:
	grid_w = CityConfigRef.GRID_W
	grid_h = CityConfigRef.GRID_H
	tile_size = CityConfigRef.TILE_SIZE
	origin_x = CityConfigRef.ORIGIN_X
	origin_z = CityConfigRef.ORIGIN_Z
	plateau_y = CityConfigRef.PLATEAU_Y
	water_y = CityConfigRef.WATER_Y
	_allocate_arrays()

	for gz in range(grid_h):
		var z_norm := float(gz) / float(grid_h - 1)
		var river_cx := 21.8 - z_norm * 2.2 + sin(z_norm * PI * 1.45 + 0.35) * 1.65
		for gx in range(grid_w):
			var d := absf(float(gx) + 0.5 - river_cx)
			var t := TERRAIN_MEADOW
			if d < 1.85:
				t = TERRAIN_RIVER
			elif d < 3.15:
				t = TERRAIN_BANK
			terrain[_idx(gx, gz)] = t

	founding = _default_founding_dict()
	starting_hamlet_center = get_mayor_spawn_tile()

	woodland_trees.clear()
	woodland_trees.append({
		"gx": 13,
		"gz": 11,
		"scale": 1.0,
		"rot_deg": -18.0,
		"protected": true,
	})

	var reserved: Dictionary = {}
	for z in range(10, 18):
		for x in range(8, 18):
			reserved[Vector2i(x, z)] = true

	var candidate_groves: Array[Vector2i] = [
		Vector2i(3, 2), Vector2i(5, 2), Vector2i(7, 3), Vector2i(9, 2), Vector2i(11, 3),
		Vector2i(13, 2), Vector2i(15, 3), Vector2i(17, 2), Vector2i(4, 4), Vector2i(6, 5),
		Vector2i(8, 5), Vector2i(10, 6), Vector2i(13, 5), Vector2i(15, 6), Vector2i(16, 4),
		Vector2i(2, 6), Vector2i(3, 8), Vector2i(5, 8), Vector2i(2, 10), Vector2i(4, 11),
		Vector2i(6, 10), Vector2i(2, 13), Vector2i(4, 14), Vector2i(6, 13), Vector2i(3, 16),
		Vector2i(5, 17), Vector2i(2, 19), Vector2i(4, 20), Vector2i(6, 19), Vector2i(3, 22),
		Vector2i(5, 23), Vector2i(7, 22), Vector2i(9, 24), Vector2i(11, 22), Vector2i(13, 24),
		Vector2i(15, 22), Vector2i(8, 20), Vector2i(10, 20), Vector2i(12, 20), Vector2i(14, 20),
		Vector2i(7, 25), Vector2i(11, 25), Vector2i(14, 25),
		Vector2i(25, 6), Vector2i(26, 11), Vector2i(25, 16), Vector2i(25, 22),
	]

	for tile in candidate_groves:
		if reserved.has(tile) or not is_in_bounds(tile.x, tile.y):
			continue
		if get_terrain(tile.x, tile.y) != TERRAIN_MEADOW:
			continue
		var h1 := fposmod(sin(float(tile.x * 91 + tile.y * 233)) * 43758.5453, 1.0)
		var h2 := fposmod(sin(float(tile.x * 173 + tile.y * 57)) * 21943.1337, 1.0)
		woodland_trees.append({
			"gx": tile.x,
			"gz": tile.y,
			"scale": lerpf(0.86, 1.05, h1),
			"rot_deg": h2 * 360.0,
			"protected": false,
		})
	derive_default_deposits_and_wildflowers()
	_terrain_ver += 1
	_nav_flags_terrain_ver = -1


func _idx(gx: int, gz: int) -> int:
	return gz * grid_w + gx


func is_in_bounds(gx: int, gz: int) -> bool:
	return gx >= 0 and gx < grid_w and gz >= 0 and gz < grid_h


func grid_to_world(gx: int, gz: int, y_override: float = NAN) -> Vector3:
	var wy := plateau_y if is_nan(y_override) else y_override
	return Vector3(
		origin_x + (float(gx) + 0.5) * tile_size,
		wy,
		origin_z + (float(gz) + 0.5) * tile_size
	)


func footprint_to_world(gx: int, gz: int, fw: int, fh: int, y_override: float = NAN) -> Vector3:
	var wy := plateau_y if is_nan(y_override) else y_override
	return Vector3(
		origin_x + (float(gx) + float(fw) * 0.5) * tile_size,
		wy,
		origin_z + (float(gz) + float(fh) * 0.5) * tile_size
	)


func world_to_grid(world_pos: Vector3) -> Vector2i:
	return Vector2i(
		int(floor((world_pos.x - origin_x) / tile_size)),
		int(floor((world_pos.z - origin_z) / tile_size))
	)


## Waterways change permits and navigation. Planting keeps its original ground.
func get_planting_terrain(gx: int, gz: int) -> String:
	if not floodplain_soils.is_empty() and is_in_bounds(gx,gz):
		var i := _idx(gx,gz)
		if floodplain_soils.has(i): return String(floodplain_soils[i])
	return get_terrain(gx,gz)


func get_terrain(gx: int, gz: int) -> String:
	if not is_in_bounds(gx, gz):
		return TERRAIN_RIVER
	return terrain[_idx(gx, gz)]


func is_buildable_terrain(gx: int, gz: int) -> bool:
	if not is_in_bounds(gx, gz):
		return false
	var t := terrain[_idx(gx, gz)]
	if t == TERRAIN_MEADOW:
		return true
	if continent_mode:
		return t == TERRAIN_JUNGLE_FLOOR or t == TERRAIN_CANYON_ROCK or t == TERRAIN_SAND
	return false


# ------------------------------------------------------------------------------
# Continent Mode Queries & Territory Sectors (Step 9A)
# ------------------------------------------------------------------------------

func is_continent_mode() -> bool:
	return continent_mode


func invalidate_nav_cache() -> void:
	_version += 1
	_terrain_ver += 1
	_nav_flags_terrain_ver = -1
	_nav_dirty_all = true
	_nav_dirty_cells.clear()
	_nav_graph_rev += 1
	_nav_comp_rev = -1


func get_nav_props_sig() -> int:
	return (
		rock_props.size() * 1009
		+ surface_minerals.size() * 1013
		+ hill_cells.size() * 1019
		+ fissure_cells.size() * 1021
		+ landmark_cells.size() * 1031
	)


func get_nav_cell_flags() -> PackedByteArray:
	var total: int = grid_w * grid_h
	var psig: int = get_nav_props_sig() if continent_mode else 0
	if _nav_flags_terrain_ver == _terrain_ver and _nav_flags_props_sig == psig and _nav_cell_flags.size() == total:
		return _nav_cell_flags
	if _nav_cell_flags.size() != total:
		_nav_cell_flags.resize(total)
	var flags := _nav_cell_flags
	var terr := terrain
	if continent_mode:
		var river := TERRAIN_RIVER
		var bank := TERRAIN_BANK
		var ravine := TERRAIN_RAVINE
		var ramp := TERRAIN_CLIFF_RAMP
		var elev := elevation
		var has_elev: bool = elev.size() == total
		var corners := corner_heights
		var vw: int = grid_w + 1
		var has_corners: bool = corners.size() == vw * (grid_h + 1)
		var gw: int = grid_w
		var gh: int = grid_h
		for gz in range(gh):
			var row_off: int = gz * gw
			var vrow0: int = gz * vw
			var vrow1: int = vrow0 + vw
			for gx in range(gw):
				var idx: int = row_off + gx
				var f: int = 0
				var max_h: int = int(elev[idx]) if has_elev else 1
				if has_corners:
					var h0: int = int(corners[vrow0 + gx])
					var h1: int = int(corners[vrow0 + gx + 1])
					var h2: int = int(corners[vrow1 + gx + 1])
					var h3: int = int(corners[vrow1 + gx])
					if not (h0 == h1 and h1 == h2 and h2 == h3):
						f |= NAV_FLAG_SLOPED
						max_h = maxi(maxi(h0, h1), maxi(h2, h3))
				var t: String = terr[idx]
				if t == ramp:
					f |= NAV_FLAG_CLIFF_RAMP
				if t != river and t != bank and t != ravine and (not has_elev or max_h >= 1):
					f |= NAV_FLAG_TERRAIN_PASSABLE
				flags[idx] = f
		var clear_pass := ~NAV_FLAG_TERRAIN_PASSABLE
		for hc_v in hill_cells:
			var hc: Vector2i = hc_v as Vector2i
			if hc.x >= 0 and hc.x < gw and hc.y >= 0 and hc.y < gh:
				flags[hc.y * gw + hc.x] &= clear_pass
		for fc_v in fissure_cells:
			var fc: Vector2i = fc_v as Vector2i
			if fc.x >= 0 and fc.x < gw and fc.y >= 0 and fc.y < gh:
				flags[fc.y * gw + fc.x] &= clear_pass
		for rc_v in rock_props:
			var rrec: Dictionary = rock_props[rc_v]
			if bool(rrec.get("blocks_walk", true)):
				var rc: Vector2i = rc_v as Vector2i
				if rc.x >= 0 and rc.x < gw and rc.y >= 0 and rc.y < gh:
					flags[rc.y * gw + rc.x] &= clear_pass
		for sc_v in surface_minerals:
			var sc: Vector2i = sc_v as Vector2i
			if sc.x >= 0 and sc.x < gw and sc.y >= 0 and sc.y < gh:
				flags[sc.y * gw + sc.x] &= clear_pass
	else:
		var meadow := TERRAIN_MEADOW
		for idx in range(total):
			flags[idx] = NAV_FLAG_TERRAIN_PASSABLE if terr[idx] == meadow else 0
	if not landmark_cells.is_empty():
		var clear_lm_pass := ~NAV_FLAG_TERRAIN_PASSABLE
		var lmw: int = grid_w
		var lmh: int = grid_h
		for lc_v in landmark_cells:
			var lc: Vector2i = lc_v as Vector2i
			if lc.x >= 0 and lc.x < lmw and lc.y >= 0 and lc.y < lmh:
				flags[lc.y * lmw + lc.x] &= clear_lm_pass
	_nav_cell_flags = flags
	_nav_flags_terrain_ver = _terrain_ver
	_nav_flags_props_sig = psig
	return _nav_cell_flags


func mark_nav_cell_dirty(gx: int, gz: int) -> void:
	if not continent_mode or _nav_dirty_all or not is_in_bounds(gx, gz):
		return
	_nav_dirty_cells.append(Vector2i(gx, gz))
	_nav_comp_rev = -1


func set_cell_terrain_and_elevation(gx: int, gz: int, new_terrain: String, new_elev: int) -> void:
	if not is_in_bounds(gx, gz):
		return
	var idx: int = _idx(gx, gz)
	terrain[idx] = new_terrain
	if continent_mode and elevation.size() == grid_w * grid_h:
		elevation[idx] = clampi(new_elev, 0, 8)
	_version += 1
	_terrain_ver += 1
	mark_nav_cell_dirty(gx, gz)


func _has_corner_heights() -> bool:
	return continent_mode and corner_heights.size() == (grid_w + 1) * (grid_h + 1)


func get_corner_height(vx: int, vz: int) -> int:
	if vx < 0 or vx > grid_w or vz < 0 or vz > grid_h:
		return 0
	if _has_corner_heights():
		return int(corner_heights[vz * (grid_w + 1) + vx])
	return get_cell_elevation(clampi(vx, 0, grid_w - 1), clampi(vz, 0, grid_h - 1))


func set_corner_height(vx: int, vz: int, h: int) -> void:
	if not _has_corner_heights() or vx < 0 or vx > grid_w or vz < 0 or vz > grid_h:
		return
	var vw: int = grid_w + 1
	corner_heights[vz * vw + vx] = clampi(h, 0, 8)
	for dz in range(-1, 1):
		for dx in range(-1, 1):
			var cx: int = vx + dx
			var cz: int = vz + dz
			if is_in_bounds(cx, cz):
				var base_h: int = get_cell_base_height(cx, cz)
				if elevation.size() == grid_w * grid_h:
					elevation[_idx(cx, cz)] = base_h
				mark_nav_cell_dirty(cx, cz)
	_version += 1
	_terrain_ver += 1


## Logical corner heights for tile (gx, gz) ordered (hN, hE, hS, hW):
##   hN = (gx, gz), hE = (gx+1, gz), hS = (gx+1, gz+1), hW = (gx, gz+1).
func get_cell_corner_heights(gx: int, gz: int) -> Vector4i:
	if not is_in_bounds(gx, gz):
		return Vector4i.ZERO
	if not _has_corner_heights():
		var e: int = get_cell_elevation(gx, gz)
		return Vector4i(e, e, e, e)
	var vw: int = grid_w + 1
	var r0: int = gz * vw + gx
	var r1: int = r0 + vw
	return Vector4i(
		int(corner_heights[r0]),
		int(corner_heights[r0 + 1]),
		int(corner_heights[r1 + 1]),
		int(corner_heights[r1])
	)


func get_cell_base_height(gx: int, gz: int) -> int:
	if gx < 0 or gx >= grid_w or gz < 0 or gz >= grid_h:
		return 0
	var vw: int = grid_w + 1
	if not continent_mode or corner_heights.size() != vw * (grid_h + 1):
		return get_cell_elevation(gx, gz)
	var r0: int = gz * vw + gx
	var r1: int = r0 + vw
	return mini(
		mini(int(corner_heights[r0]), int(corner_heights[r0 + 1])),
		mini(int(corner_heights[r1 + 1]), int(corner_heights[r1]))
	)


func get_cell_max_height(gx: int, gz: int) -> int:
	if gx < 0 or gx >= grid_w or gz < 0 or gz >= grid_h:
		return 0
	var vw: int = grid_w + 1
	if not continent_mode or corner_heights.size() != vw * (grid_h + 1):
		return get_cell_elevation(gx, gz)
	var r0: int = gz * vw + gx
	var r1: int = r0 + vw
	return maxi(
		maxi(int(corner_heights[r0]), int(corner_heights[r0 + 1])),
		maxi(int(corner_heights[r1 + 1]), int(corner_heights[r1]))
	)


func is_cell_flat(gx: int, gz: int) -> bool:
	if gx < 0 or gx >= grid_w or gz < 0 or gz >= grid_h:
		return false
	var vw: int = grid_w + 1
	if not continent_mode or corner_heights.size() != vw * (grid_h + 1):
		return true
	var r0: int = gz * vw + gx
	var r1: int = r0 + vw
	var h0: int = int(corner_heights[r0])
	return h0 == int(corner_heights[r0 + 1]) and h0 == int(corner_heights[r1 + 1]) and h0 == int(corner_heights[r1])


## Screen-space 4-bit slope mask (0..14) for tile (gx, gz) under diorama rotation rot_index (0..3).
## Bit layout: N=1 (bit 0), E=2 (bit 1), S=4 (bit 2), W=8 (bit 3) relative to base = min(sN,sE,sS,sW).
## Matches IsoGridMath.logical_to_rotated (CW 90 deg steps):
##   rot 0: (sN, sE, sS, sW) = (hN, hE, hS, hW)
##   rot 1: (sN, sE, sS, sW) = (hW, hN, hE, hS)
##   rot 2: (sN, sE, sS, sW) = (hS, hW, hN, hE)
##   rot 3: (sN, sE, sS, sW) = (hE, hS, hW, hN)
func get_cell_slope_mask(gx: int, gz: int, rot_index: int = 0) -> int:
	if not is_in_bounds(gx, gz) or not _has_corner_heights():
		return 0
	var c := get_cell_corner_heights(gx, gz)
	var sN: int = c.x
	var sE: int = c.y
	var sS: int = c.z
	var sW: int = c.w
	var r: int = posmod(rot_index, 4)
	if r == 1:
		sN = c.w
		sE = c.x
		sS = c.y
		sW = c.z
	elif r == 2:
		sN = c.z
		sE = c.w
		sS = c.x
		sW = c.y
	elif r == 3:
		sN = c.y
		sE = c.z
		sS = c.w
		sW = c.x
	var base: int = mini(mini(sN, sE), mini(sS, sW))
	var bN: int = 1 if sN > base else 0
	var bE: int = 1 if sE > base else 0
	var bS: int = 1 if sS > base else 0
	var bW: int = 1 if sW > base else 0
	return bN | (bE << 1) | (bS << 2) | (bW << 3)


func get_cell_biome(gx: int, gz: int) -> int:
	if not is_in_bounds(gx, gz):
		return CityConfigRef.BIOME_PLAINS
	if not continent_mode or biomes.size() != grid_w * grid_h:
		return CityConfigRef.BIOME_PLAINS
	return int(biomes[_idx(gx, gz)])


func get_cell_elevation(gx: int, gz: int) -> int:
	if not is_in_bounds(gx, gz):
		return 0
	if not continent_mode or elevation.size() != grid_w * grid_h:
		return 0 if terrain[_idx(gx, gz)] == TERRAIN_RIVER else 1
	return int(elevation[_idx(gx, gz)])


func get_cell_ramp_face(gx: int, gz: int) -> String:
	if not continent_mode or not is_in_bounds(gx, gz):
		return ""
	return str(cliff_ramps.get(Vector2i(gx, gz), ""))


func get_sector_coords(gx: int, gz: int) -> Vector2i:
	if not is_in_bounds(gx, gz):
		return Vector2i(-1, -1)
	@warning_ignore("integer_division")
	var sx: int = gx / sector_size
	@warning_ignore("integer_division")
	var sy: int = gz / sector_size
	return Vector2i(sx, sy)


func is_sector_unlocked(sx: int, sy: int) -> bool:
	if not continent_mode:
		return true
	if sx < 0 or sx >= CityConfigRef.SECTOR_COLS or sy < 0 or sy >= CityConfigRef.SECTOR_ROWS:
		return false
	var idx: int = sy * CityConfigRef.SECTOR_COLS + sx
	if idx < 0 or idx >= unlocked_sectors.size():
		return false
	return unlocked_sectors[idx] == 1


func is_cell_unlocked(gx: int, gz: int) -> bool:
	if not is_in_bounds(gx, gz):
		return false
	if not continent_mode:
		return true
	var sc := get_sector_coords(gx, gz)
	return is_sector_unlocked(sc.x, sc.y)


func is_tile_in_unlocked_sector(gx: int, gz: int) -> bool:
	return is_cell_unlocked(gx, gz)


func unlock_sector(sx: int, sy: int) -> bool:
	if not continent_mode:
		return false
	if sx < 0 or sx >= CityConfigRef.SECTOR_COLS or sy < 0 or sy >= CityConfigRef.SECTOR_ROWS:
		return false
	var idx: int = sy * CityConfigRef.SECTOR_COLS + sx
	if idx < 0 or idx >= unlocked_sectors.size():
		return false
	if unlocked_sectors[idx] == 1:
		return false
	unlocked_sectors[idx] = 1
	_version += 1
	sector_unlocked.emit(sx, sy)
	return true


func get_sector_spec(sx: int, sy: int) -> Dictionary:
	if sx < 0 or sx >= CityConfigRef.SECTOR_COLS or sy < 0 or sy >= CityConfigRef.SECTOR_ROWS:
		return {}
	var idx: int = sy * CityConfigRef.SECTOR_COLS + sx
	if idx < 0 or idx >= sector_specs.size():
		return {}
	return (sector_specs[idx] as Dictionary).duplicate(true)


func is_sector_adjacent_to_unlocked(sx: int, sy: int) -> bool:
	if not continent_mode:
		return false
	if sx < 0 or sx >= CityConfigRef.SECTOR_COLS or sy < 0 or sy >= CityConfigRef.SECTOR_ROWS:
		return false
	if is_sector_unlocked(sx, sy):
		return false
	return (
		is_sector_unlocked(sx - 1, sy)
		or is_sector_unlocked(sx + 1, sy)
		or is_sector_unlocked(sx, sy - 1)
		or is_sector_unlocked(sx, sy + 1)
	)


func get_sector_info(sx: int, sy: int) -> Dictionary:
	var spec := get_sector_spec(sx, sy)
	if spec.is_empty():
		return {}
	var unl := is_sector_unlocked(sx, sy)
	var adj := is_sector_adjacent_to_unlocked(sx, sy)
	spec["unlocked"] = unl
	spec["adjacent"] = adj
	spec["cost_coins"] = int(spec.get("coin_cost", 0))
	spec["required_era"] = int(spec.get("min_era", 1))
	spec["biome_label"] = CityConfigRef.get_biome_label(int(spec.get("biome", 0)))
	return spec


func find_veins_in_range(
	origin: Vector2i,
	fp: Vector2i,
	max_chebyshev: int = CityConfigRef.CLIFF_DRILLER_VEIN_RANGE_TILES,
	require_unlocked: bool = true
) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if max_chebyshev < 1:
		return found
	var gate_unlock := continent_mode and require_unlocked

	# 1. Directly adjacent cliff wall veins via get_cliff_wall_vein_adjacent (highest priority)
	var seen_wall: Dictionary = {}
	for dz in range(fp.y):
		for dx in range(fp.x):
			var tx := origin.x + dx
			var tz := origin.y + dz
			var adj := get_cliff_wall_vein_adjacent(tx, tz, require_unlocked)
			if not adj.is_empty():
				var wcell: Vector2i = adj.get("wall_cell", Vector2i(-1, -1))
				if gate_unlock and not is_cell_unlocked(wcell.x, wcell.y):
					continue
				if wcell.x >= 0 and not seen_wall.has(wcell) and int(adj.get("remaining", 0)) > 0:
					seen_wall[wcell] = true
					found.append({
						"source": "wall_vein",
						"tile": wcell,
						"kind": str(adj.get("kind", CityConfigRef.MINERAL_COAL)),
						"alt_kind": "",
						"dist": 1,
						"priority": 0,
						"remaining": int(adj.get("remaining", 0)),
						"max_amount": int(adj.get("max_amount", 1000)),
					})

	# 2. Any wall_vein within Chebyshev distance <= max_chebyshev of any footprint tile
	for vk in wall_veins:
		var vc: Vector2i = vk as Vector2i
		if seen_wall.has(vc):
			continue
		if gate_unlock and not is_cell_unlocked(vc.x, vc.y):
			continue
		var vrec: Dictionary = wall_veins[vk]
		if int(vrec.get("remaining", 0)) <= 0:
			continue
		var best_d := 999
		for dz in range(fp.y):
			for dx in range(fp.x):
				var d := maxi(absi(vc.x - (origin.x + dx)), absi(vc.y - (origin.y + dz)))
				if d < best_d:
					best_d = d
		if best_d <= max_chebyshev:
			seen_wall[vc] = true
			found.append({
				"source": "wall_vein",
				"tile": vc,
				"kind": str(vrec.get("kind", CityConfigRef.MINERAL_COAL)),
				"alt_kind": "",
				"dist": best_d,
				"priority": 1,
				"remaining": int(vrec.get("remaining", 0)),
				"max_amount": int(vrec.get("max_amount", 1000)),
			})

	# 3. Any surface_mineral outcrop within Chebyshev distance <= max_chebyshev of any footprint tile
	for sk in surface_minerals:
		var sc: Vector2i = sk as Vector2i
		if gate_unlock and not is_cell_unlocked(sc.x, sc.y):
			continue
		var srec: Dictionary = surface_minerals[sk]
		if int(srec.get("remaining", 0)) <= 0:
			continue
		var best_d := 999
		for dz in range(fp.y):
			for dx in range(fp.x):
				var d := maxi(absi(sc.x - (origin.x + dx)), absi(sc.y - (origin.y + dz)))
				if d < best_d:
					best_d = d
		if best_d <= max_chebyshev:
			var raw_kind := str(srec.get("kind", ""))
			var primary_kind := CityConfigRef.MINERAL_CRYSTAL if raw_kind == BiomeWorldGenRef.SURFACE_MINERAL_CRYSTAL_GEODE else (CityConfigRef.MINERAL_COAL if ((sc.x + sc.y) & 1) == 0 else CityConfigRef.MINERAL_COPPER)
			var alt_kind := "" if raw_kind == BiomeWorldGenRef.SURFACE_MINERAL_CRYSTAL_GEODE else (CityConfigRef.MINERAL_COPPER if primary_kind == CityConfigRef.MINERAL_COAL else CityConfigRef.MINERAL_COAL)
			found.append({
				"source": "surface_mineral",
				"tile": sc,
				"kind": primary_kind,
				"alt_kind": alt_kind,
				"dist": best_d,
				"priority": 2,
				"remaining": int(srec.get("remaining", 0)),
				"max_amount": int(srec.get("max_amount", 500)),
			})

	if found.size() > 1:
		found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var da := int(a["dist"])
			var db := int(b["dist"])
			if da != db:
				return da < db
			var pa := int(a["priority"])
			var pb := int(b["priority"])
			if pa != pb:
				return pa < pb
			var ta: Vector2i = a["tile"] as Vector2i
			var tb: Vector2i = b["tile"] as Vector2i
			if ta.y != tb.y:
				return ta.y < tb.y
			return ta.x < tb.x
		)
	return found


func extract_from_vein(tile: Vector2i, source: String, amount: int = 1) -> int:
	if amount <= 0:
		return 0
	if continent_mode and not is_cell_unlocked(tile.x, tile.y):
		return 0
	if source == "wall_vein" and wall_veins.has(tile):
		var rec: Dictionary = wall_veins[tile]
		var max_amt := maxi(1, int(rec.get("max_amount", 1000)))
		var rem := int(rec.get("remaining", max_amt)) - amount
		if rem <= 0:
			# Deep mountain seam auto-replenishes so cozy cities never brick
			rem = max_amt
		rec["remaining"] = rem
		wall_veins[tile] = rec
		return rem
	if source == "surface_mineral" and surface_minerals.has(tile):
		var rec2: Dictionary = surface_minerals[tile]
		var max_amt2 := maxi(1, int(rec2.get("max_amount", 500)))
		var rem2 := int(rec2.get("remaining", max_amt2)) - amount
		if rem2 <= 0:
			rem2 = max_amt2
		rec2["remaining"] = rem2
		surface_minerals[tile] = rec2
		return rem2
	return 0


func has_wall_vein(gx: int, gz: int) -> bool:
	return wall_veins.has(Vector2i(gx, gz))


func get_wall_vein(gx: int, gz: int) -> Dictionary:
	var key := Vector2i(gx, gz)
	if not wall_veins.has(key):
		return {}
	return (wall_veins[key] as Dictionary).duplicate(true)


func get_cliff_wall_vein_adjacent(gx: int, gz: int, require_unlocked: bool = false) -> Dictionary:
	if not continent_mode or not is_in_bounds(gx, gz):
		return {}
	var my_elev: int = get_cell_elevation(gx, gz)
	# SW escarpment on (gx, gz - 1) faces down-left toward lower bench (gx, gz)
	var sw_wall := Vector2i(gx, gz - 1)
	if wall_veins.has(sw_wall) and (not require_unlocked or is_cell_unlocked(sw_wall.x, sw_wall.y)):
		var rec_sw: Dictionary = wall_veins[sw_wall]
		if str(rec_sw.get("face", "")) == "sw" and get_cell_max_height(sw_wall.x, sw_wall.y) > my_elev:
			var out_sw: Dictionary = rec_sw.duplicate(true)
			out_sw["wall_cell"] = sw_wall
			return out_sw
	# SE escarpment on (gx - 1, gz) faces down-right toward lower bench (gx, gz)
	var se_wall := Vector2i(gx - 1, gz)
	if wall_veins.has(se_wall) and (not require_unlocked or is_cell_unlocked(se_wall.x, se_wall.y)):
		var rec_se: Dictionary = wall_veins[se_wall]
		if str(rec_se.get("face", "")) == "se" and get_cell_max_height(se_wall.x, se_wall.y) > my_elev:
			var out_se: Dictionary = rec_se.duplicate(true)
			out_se["wall_cell"] = se_wall
			return out_se
	return {}


func has_rock_prop(gx: int, gz: int) -> bool:
	return rock_props.has(Vector2i(gx, gz))


func get_rock_prop(gx: int, gz: int) -> Dictionary:
	var key := Vector2i(gx, gz)
	if not rock_props.has(key):
		return {}
	return (rock_props[key] as Dictionary).duplicate(true)


func is_rock_prop_blocking_walk(gx: int, gz: int) -> bool:
	var key := Vector2i(gx, gz)
	if not rock_props.has(key):
		return false
	return bool((rock_props[key] as Dictionary).get("blocks_walk", true))


func is_rock_prop_blocking_build(gx: int, gz: int) -> bool:
	var key := Vector2i(gx, gz)
	if not rock_props.has(key):
		return false
	return bool((rock_props[key] as Dictionary).get("blocks_build", true))


func get_all_rock_props() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in rock_props:
		out.append((rock_props[k] as Dictionary).duplicate(true))
	return out


func has_surface_mineral(gx: int, gz: int) -> bool:
	return surface_minerals.has(Vector2i(gx, gz))


func get_surface_mineral(gx: int, gz: int) -> Dictionary:
	var key := Vector2i(gx, gz)
	if not surface_minerals.has(key):
		return {}
	return (surface_minerals[key] as Dictionary).duplicate(true)


func get_all_surface_minerals() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in surface_minerals:
		out.append((surface_minerals[k] as Dictionary).duplicate(true))
	return out


func get_all_canyon_hills() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rec in canyon_hills:
		out.append(rec.duplicate(true))
	return out


func is_alpine_slope(gx: int, gz: int) -> bool:
	return relief_version > 0 and BiomeWorldGenRef.Atlantic.on_relief(self, gx, gz)


func is_grand_canyon(gx: int, gz: int) -> bool:
	if relief_version >= BiomeWorldGenRef.Atlantic.Wonders.VERSION:
		return BiomeWorldGenRef.Atlantic.Wonders.inside(Vector2i(gx, gz), BiomeWorldGenRef.Atlantic.Wonders.CANYON)
	return BiomeWorldGenRef.Atlantic.GrandCanyon.applies(self, Vector2i(gx, gz))


func is_iguazu(gx: int, gz: int) -> bool:
	if relief_version >= BiomeWorldGenRef.Atlantic.Wonders.VERSION:
		return BiomeWorldGenRef.Atlantic.Wonders.inside(Vector2i(gx, gz), BiomeWorldGenRef.Atlantic.Wonders.falls_center(relief_version))
	return relief_version >= BiomeWorldGenRef.Atlantic.Iguazu.VERSION and BiomeWorldGenRef.Atlantic.Iguazu.inside(Vector2i(gx, gz))


func is_canadian_shield(gx: int, gz: int) -> bool:
	if relief_version >= BiomeWorldGenRef.Atlantic.Wonders.VERSION:
		return BiomeWorldGenRef.Atlantic.Wonders.inside(Vector2i(gx, gz), BiomeWorldGenRef.Atlantic.Wonders.SHIELD)
	return false


func is_mississippi(gx: int, gz: int) -> bool:
	const Basin := BiomeWorldGenRef.Atlantic.Wonders
	return relief_version >= Basin.Floodplain.VERSION and Basin.inside(Vector2i(gx, gz), Basin.river_center(relief_version))


func is_andean(gx: int, gz: int) -> bool:
	const Basin := BiomeWorldGenRef.Atlantic.Wonders
	return relief_version >= Basin.Headwaters.VERSION and Basin.inside(Vector2i(gx, gz), Basin.ANDES)


func is_amazon(gx: int, gz: int) -> bool:
	const Basin := BiomeWorldGenRef.Atlantic.Wonders
	return relief_version >= Basin.Channels.VERSION and Basin.inside(Vector2i(gx, gz), Basin.AMAZON)


func is_protected_basin(gx: int, gz: int) -> bool:
	if not basin_ids.is_empty():
		return is_in_bounds(gx, gz) and basin_ids[_idx(gx, gz)] != 0
	return is_grand_canyon(gx, gz) or is_iguazu(gx, gz)


func is_natural_landmark(gx: int, gz: int) -> bool:
	return relief_version > 0 and (is_protected_basin(gx, gz) or is_fjord_wall(gx, gz) or is_alpine_slope(gx, gz))


func is_fjord_wall(gx: int, gz: int) -> bool:
	return relief_version >= BiomeWorldGenRef.Atlantic.Fjord.VERSION and has_canyon_hill(gx, gz) \
			and BiomeWorldGenRef.Atlantic.Fjord.AREA.has_point(Vector2i(gx, gz))


func has_canyon_hill(gx: int, gz: int) -> bool:
	return hill_cells.has(Vector2i(gx, gz))


func get_canyon_hill_at(gx: int, gz: int) -> Dictionary:
	var key := Vector2i(gx, gz)
	if not hill_cells.has(key):
		return {}
	return (hill_cells[key] as Dictionary).duplicate(true)


func get_all_canyon_fissures() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rec in canyon_fissures:
		out.append(rec.duplicate(true))
	return out


func has_canyon_fissure(gx: int, gz: int) -> bool:
	return fissure_cells.has(Vector2i(gx, gz))


func get_canyon_fissure_at(gx: int, gz: int) -> Dictionary:
	var key := Vector2i(gx, gz)
	if not fissure_cells.has(key):
		return {}
	return (fissure_cells[key] as Dictionary).duplicate(true)


func get_all_biome_landmarks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rec in biome_landmarks:
		out.append(rec.duplicate(true))
	return out


func has_biome_landmark(gx: int, gz: int) -> bool:
	return landmark_cells.has(Vector2i(gx, gz))


func is_landmark_footprint(origin: Vector2i, fp: Vector2i = Vector2i(4, 4)) -> bool:
	if landmark_cells.is_empty():
		return false
	for dz in range(maxi(1, fp.y)):
		for dx in range(maxi(1, fp.x)):
			if landmark_cells.has(Vector2i(origin.x + dx, origin.y + dz)):
				return true
	return false


func get_biome_landmark_at(gx: int, gz: int) -> Dictionary:
	var key := Vector2i(gx, gz)
	if not landmark_cells.has(key):
		return {}
	return (landmark_cells[key] as Dictionary).duplicate(true)


func get_biome_landmark_by_id(landmark_id: String) -> Dictionary:
	for rec in biome_landmarks:
		if str(rec.get("id", "")) == landmark_id:
			return rec.duplicate(true)
	return {}


func has_road(gx: int, gz: int) -> bool:
	if not is_in_bounds(gx, gz):
		return false
	return roads[_idx(gx, gz)] == 1


func has_bridge(gx: int, gz: int) -> bool:
	if not is_in_bounds(gx, gz):
		return false
	return bridges[_idx(gx, gz)] == 1


func is_walkable_road_or_bridge(gx: int, gz: int) -> bool:
	return has_road(gx, gz) or has_bridge(gx, gz)


func get_building_id(gx: int, gz: int) -> int:
	if not is_in_bounds(gx, gz):
		return -1
	return building_ids[_idx(gx, gz)]


func get_building_at(gx: int, gz: int) -> Dictionary:
	var bid := get_building_id(gx, gz)
	if bid == -1:
		return {}
	return buildings.get(bid, {})


func get_tree_id(gx: int, gz: int) -> int:
	if not is_in_bounds(gx, gz):
		return -1
	return tree_ids[_idx(gx, gz)]


func get_tree_at(gx: int, gz: int) -> Dictionary:
	var tid := get_tree_id(gx, gz)
	if tid == -1:
		return {}
	return trees.get(tid, {})


func is_protected_tile(gx: int, gz: int) -> bool:
	if not is_in_bounds(gx, gz):
		return false
	return protected_tiles[_idx(gx, gz)] == 1 or has_biome_landmark(gx, gz)


# ------------------------------------------------------------------------------
# Mineral Deposits & Wildflower Habitats
# ------------------------------------------------------------------------------

func derive_default_deposits_and_wildflowers() -> void:
	deposits.clear()
	wildflower_tiles.clear()

	var reserved: Dictionary = {}
	var ws_o := get_founding_waystation_origin()
	var ws_fp := CityConfigRef.get_rotated_footprint("waystation", get_founding_waystation_rot())
	for dz in range(ws_fp.y):
		for dx in range(ws_fp.x):
			reserved[Vector2i(ws_o.x + dx, ws_o.y + dz)] = true

	var cot_o := get_founding_starter_cottage_origin()
	var cot_fp := CityConfigRef.get_rotated_footprint("cottage", get_founding_starter_cottage_rot())
	for dz in range(cot_fp.y):
		for dx in range(cot_fp.x):
			reserved[Vector2i(cot_o.x + dx, cot_o.y + dz)] = true

	reserved[get_founding_oak_tile()] = true

	var starter_roads: Variant = founding.get("starter_roads", [])
	if starter_roads is Array:
		for item in (starter_roads as Array):
			if item is Array and (item as Array).size() >= 2:
				reserved[Vector2i(int((item as Array)[0]), int((item as Array)[1]))] = true

	for entry in woodland_trees:
		reserved[Vector2i(int(entry.get("gx", -1)), int(entry.get("gz", -1)))] = true

	for st_tile in STONE_DEPOSIT_COORDS:
		if _can_seed_natural_feature(st_tile, reserved):
			deposits[st_tile] = {
				"kind": DEPOSIT_STONE,
				"remaining": DEFAULT_DEPOSIT_AMOUNT,
				"max_amount": DEFAULT_DEPOSIT_AMOUNT,
			}

	for ir_tile in IRON_DEPOSIT_COORDS:
		if _can_seed_natural_feature(ir_tile, reserved) and not deposits.has(ir_tile):
			deposits[ir_tile] = {
				"kind": DEPOSIT_IRON,
				"remaining": DEFAULT_DEPOSIT_AMOUNT,
				"max_amount": DEFAULT_DEPOSIT_AMOUNT,
			}

	for wf_tile in WILDFLOWER_COORDS:
		if _can_seed_natural_feature(wf_tile, reserved) and not deposits.has(wf_tile):
			wildflower_tiles.append(wf_tile)
	_version += 1


func _can_seed_natural_feature(tile: Vector2i, reserved: Dictionary) -> bool:
	if not is_in_bounds(tile.x, tile.y):
		return false
	if get_terrain(tile.x, tile.y) != TERRAIN_MEADOW:
		return false
	if reserved.has(tile):
		return false
	if has_road(tile.x, tile.y) or get_building_id(tile.x, tile.y) != -1 or get_tree_id(tile.x, tile.y) != -1:
		return false
	return true


func has_deposit(gx: int, gz: int) -> bool:
	return deposits.has(Vector2i(gx, gz))


func get_deposit_at(gx: int, gz: int) -> Dictionary:
	var key := Vector2i(gx, gz)
	if not deposits.has(key):
		return {}
	return (deposits[key] as Dictionary).duplicate(true)


func get_all_deposits() -> Dictionary:
	return deposits.duplicate(true)


func set_deposit(gx: int, gz: int, kind: String, remaining: int = DEFAULT_DEPOSIT_AMOUNT, max_amount: int = DEFAULT_DEPOSIT_AMOUNT) -> void:
	if not is_in_bounds(gx, gz):
		return
	var norm_kind := DEPOSIT_IRON if kind == DEPOSIT_IRON else DEPOSIT_STONE
	var norm_max := maxi(1, max_amount)
	var norm_rem := clampi(remaining, 0, norm_max)
	deposits[Vector2i(gx, gz)] = {
		"kind": norm_kind,
		"remaining": norm_rem,
		"max_amount": norm_max,
	}
	_version += 1


func has_deposit_within_radius(origin: Vector2i, fp: Vector2i, kind: String, radius_tiles: int) -> bool:
	var max_dist_sq := float(radius_tiles * radius_tiles) + 0.01
	for pos_v in deposits:
		var rec: Dictionary = deposits[pos_v]
		if str(rec.get("kind", "")) != kind:
			continue
		if int(rec.get("remaining", 0)) <= 0:
			continue
		var dpos: Vector2i = pos_v as Vector2i
		for dz in range(fp.y):
			for dx in range(fp.x):
				var cx := origin.x + dx
				var cz := origin.y + dz
				var ddx := float(dpos.x - cx)
				var ddz := float(dpos.y - cz)
				if ddx * ddx + ddz * ddz <= max_dist_sq:
					return true
	return false


func get_active_wildflower_tiles() -> Array[Vector2i]:
	var active: Array[Vector2i] = []
	for t in wildflower_tiles:
		if not is_in_bounds(t.x, t.y):
			continue
		if get_terrain(t.x, t.y) != TERRAIN_MEADOW:
			continue
		if is_natural_landmark(t.x, t.y):
			continue
		if has_road(t.x, t.y) or get_building_id(t.x, t.y) != -1 or get_tree_id(t.x, t.y) != -1 or has_deposit(t.x, t.y):
			continue
		active.append(t)
	return active


# ------------------------------------------------------------------------------
# Roads
# ------------------------------------------------------------------------------

func can_place_road(gx: int, gz: int, check_coins: int = -1) -> Dictionary:
	if not is_in_bounds(gx, gz):
		return {"ok": false, "reason": "Outside valley grid"}
	if continent_mode:
		if not is_cell_unlocked(gx, gz):
			return {"ok": false, "reason": "Territory sector is locked"}
		var eff_h: int = get_cell_elevation(gx, gz) if is_cell_flat(gx, gz) else get_cell_max_height(gx, gz)
		if eff_h < 1:
			return {"ok": false, "reason": "Cannot build below ground elevation"}
		if get_terrain(gx, gz) == TERRAIN_RAVINE:
			return {"ok": false, "reason": "Cannot build over canyon ravine"}
		if has_canyon_hill(gx, gz):
			return {"ok": false, "reason": "Space occupied by canyon mountain massif"}
		if has_canyon_fissure(gx, gz):
			return {"ok": false, "reason": "Cannot build over canyon fissure"}
		if is_rock_prop_blocking_build(gx, gz):
			return {"ok": false, "reason": "Tile occupied by rock outcrop"}
		if has_surface_mineral(gx, gz):
			return {"ok": false, "reason": "Tile occupied by mineral outcrop"}
	if has_wall_vein(gx, gz):
		return {"ok": false, "reason": "Tile occupied by canyon mineral vein"}
	if has_biome_landmark(gx, gz):
		return {"ok": false, "reason": "Space occupied by ancient landmark"}
	var t := get_terrain(gx, gz)
	if t == TERRAIN_RIVER:
		return {"ok": false, "reason": "Cannot build on river"}
	if t == TERRAIN_BANK:
		return {"ok": false, "reason": "Riverbank is too steep"}
	if get_building_id(gx, gz) != -1:
		return {"ok": false, "reason": "Tile occupied by building"}
	if get_tree_id(gx, gz) != -1:
		return {"ok": false, "reason": "Tile occupied by oak tree"}
	if has_deposit(gx, gz):
		return {"ok": false, "reason": "Tile occupied by mineral seam"}
	if has_road(gx, gz):
		return {"ok": false, "reason": "Road already paved"}
	if check_coins >= 0:
		var road_entry := CityConfigRef.get_entry("road")
		var cost_g := int(road_entry.get("cost_coins", 2))
		if check_coins < cost_g:
			return {"ok": false, "reason": "Need %d coins" % cost_g}
	return {"ok": true, "reason": ""}


func place_road(gx: int, gz: int, emit_signal: bool = true, charge_cost: bool = false) -> bool:
	var check := can_place_road(gx, gz, coins if charge_cost else -1)
	if not bool(check.get("ok", false)):
		return false
	var idx := _idx(gx, gz)
	if roads[idx] == 0:
		roads[idx] = 1
		_road_count += 1
		_version += 1
		mark_nav_cell_dirty(gx, gz)
	if charge_cost:
		var road_entry := CityConfigRef.get_entry("road")
		coins = maxi(0, coins - int(road_entry.get("cost_coins", 2)))
		resources_changed.emit(coins, timber)
	if emit_signal:
		roads_changed.emit(_collect_tile_and_neighbors(gx, gz))
	return true


func remove_road(gx: int, gz: int, emit_signal: bool = true, refund_cost: bool = false) -> bool:
	if not has_road(gx, gz):
		return false
	var idx := _idx(gx, gz)
	if roads[idx] == 1:
		roads[idx] = 0
		_road_count = maxi(0, _road_count - 1)
		_version += 1
		mark_nav_cell_dirty(gx, gz)
	if refund_cost:
		var road_entry := CityConfigRef.get_entry("road")
		coins += int(road_entry.get("cost_coins", 2))
		resources_changed.emit(coins, timber)
	if emit_signal:
		roads_changed.emit(_collect_tile_and_neighbors(gx, gz))
	return true


func get_road_bitmask(gx: int, gz: int) -> int:
	var mask := 0
	if is_walkable_road_or_bridge(gx, gz - 1):
		mask |= CityConfigRef.BIT_N
	if is_walkable_road_or_bridge(gx + 1, gz):
		mask |= CityConfigRef.BIT_E
	if is_walkable_road_or_bridge(gx, gz + 1):
		mask |= CityConfigRef.BIT_S
	if is_walkable_road_or_bridge(gx - 1, gz):
		mask |= CityConfigRef.BIT_W
	return mask


# ------------------------------------------------------------------------------
# Modular Stone River Bridges (Era 2)
# ------------------------------------------------------------------------------

func can_place_bridge(
	gx: int,
	gz: int,
	check_coins: int = -1,
	check_timber: int = -1,
	era_level: int = 4
) -> Dictionary:
	if era_level < 2:
		return {"ok": false, "reason": "Unlock Era II"}
	if not is_in_bounds(gx, gz):
		return {"ok": false, "reason": "Outside valley grid"}
	if continent_mode and not is_cell_unlocked(gx, gz):
		return {"ok": false, "reason": "Territory sector is locked"}
	var t := get_terrain(gx, gz)
	if t != TERRAIN_BANK and t != TERRAIN_RIVER:
		return {"ok": false, "reason": "Place bridges on river or bank"}
	if is_fjord_wall(gx, gz) or is_protected_basin(gx, gz):
		return {"ok": false, "reason": "Space occupied by mountain"}
	if has_bridge(gx, gz):
		return {"ok": false, "reason": "Bridge already built"}
	if has_road(gx, gz) or get_building_id(gx, gz) != -1 or get_tree_id(gx, gz) != -1 or has_biome_landmark(gx, gz):
		return {"ok": false, "reason": "Tile occupied"}
	var entry := CityConfigRef.get_entry("bridge")
	var cost_g := int(entry.get("cost_coins", 6))
	var cost_w := int(entry.get("cost_timber", 2))
	if check_coins >= 0 and check_coins < cost_g:
		return {"ok": false, "reason": "Need %d coins" % cost_g}
	if check_timber >= 0 and check_timber < cost_w:
		return {"ok": false, "reason": "Need %d timber" % cost_w}
	return {"ok": true, "reason": ""}


func set_bridge(gx: int, gz: int, emit_sig: bool = true) -> bool:
	if not is_in_bounds(gx, gz):
		return false
	var t := get_terrain(gx, gz)
	if t != TERRAIN_BANK and t != TERRAIN_RIVER:
		return false
	if is_protected_basin(gx, gz) or is_fjord_wall(gx, gz) or has_bridge(gx, gz):
		return false
	var idx := _idx(gx, gz)
	if bridges[idx] == 0:
		bridges[idx] = 1
		_bridge_count += 1
		_version += 1
		mark_nav_cell_dirty(gx, gz)
	if emit_sig:
		var ch := _collect_tile_and_neighbors(gx, gz)
		bridges_changed.emit(ch)
		roads_changed.emit(ch)
	return true


func clear_bridge(gx: int, gz: int, emit_sig: bool = true) -> bool:
	if not has_bridge(gx, gz):
		return false
	var idx := _idx(gx, gz)
	if bridges[idx] == 1:
		bridges[idx] = 0
		_bridge_count = maxi(0, _bridge_count - 1)
		_version += 1
		mark_nav_cell_dirty(gx, gz)
	if emit_sig:
		var ch := _collect_tile_and_neighbors(gx, gz)
		bridges_changed.emit(ch)
		roads_changed.emit(ch)
	return true


# Render and save callers need the same row-major order. Searching the
# packed flags avoids a script call for each of 147,456 cells on Atlantic maps.
func _marked_cells(flags: PackedByteArray) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var i := flags.find(1)
	while i != -1:
		@warning_ignore("integer_division")
		out.append(Vector2i(i % grid_w, i / grid_w))
		i = flags.find(1, i + 1)
	return out


func get_all_bridge_tiles() -> Array[Vector2i]:
	return _marked_cells(bridges)


func get_bridge_count() -> int:
	return _bridge_count


func recount_roads_and_bridges() -> void:
	var rc := 0
	for i in range(roads.size()):
		if roads[i] == 1:
			rc += 1
	_road_count = rc
	var bc := 0
	for i in range(bridges.size()):
		if bridges[i] == 1:
			bc += 1
	_bridge_count = bc
	_version += 1
	_nav_dirty_all = true
	_nav_dirty_cells.clear()
	_nav_graph_rev += 1
	_nav_comp_rev = -1


func _has_bridge_or_virtual(gx: int, gz: int, virtual_cell: Vector2i) -> bool:
	if not is_in_bounds(gx, gz):
		return false
	if virtual_cell.x == gx and virtual_cell.y == gz:
		return true
	return bridges[_idx(gx, gz)] == 1


func _is_walkable_or_virtual_bridge(gx: int, gz: int, virtual_cell: Vector2i) -> bool:
	return is_walkable_road_or_bridge(gx, gz) or _has_bridge_or_virtual(gx, gz, virtual_cell)


func _is_bridge_land_approach(gx: int, gz: int) -> bool:
	if not is_in_bounds(gx, gz):
		return false
	var t := get_terrain(gx, gz)
	if continent_mode:
		return t != TERRAIN_RIVER and t != TERRAIN_BANK and t != TERRAIN_RAVINE and not is_fjord_wall(gx, gz) and not is_protected_basin(gx, gz)
	return t == TERRAIN_MEADOW


func _compute_bridge_base_piece(gx: int, gz: int, virtual_cell: Vector2i = Vector2i(-1, -1)) -> Dictionary:
	var t := get_terrain(gx, gz)
	var has_w_meadow := _is_bridge_land_approach(gx - 1, gz)
	var has_e_meadow := _is_bridge_land_approach(gx + 1, gz)
	var has_n_meadow := _is_bridge_land_approach(gx, gz - 1)
	var has_s_meadow := _is_bridge_land_approach(gx, gz + 1)

	if t == TERRAIN_BANK:
		if has_w_meadow and not has_e_meadow:
			return {"kind": "abutment", "rot_y_deg": 0.0}
		if has_e_meadow and not has_w_meadow:
			return {"kind": "abutment", "rot_y_deg": 180.0}
		if has_n_meadow and not has_s_meadow:
			return {"kind": "abutment", "rot_y_deg": -90.0}
		if has_s_meadow and not has_n_meadow:
			return {"kind": "abutment", "rot_y_deg": 90.0}
		# Interior bank tile not directly touching meadow renders as a seamless arch_span
		# so multi-tile riverbanks never stack two abutments back-to-back.
		var bank_ew := _is_walkable_or_virtual_bridge(gx - 1, gz, virtual_cell) or _is_walkable_or_virtual_bridge(gx + 1, gz, virtual_cell)
		var bank_ns := _is_walkable_or_virtual_bridge(gx, gz - 1, virtual_cell) or _is_walkable_or_virtual_bridge(gx, gz + 1, virtual_cell)
		var bank_rot := 90.0 if (bank_ns and not bank_ew) else 0.0
		return {"kind": "arch_span", "rot_y_deg": bank_rot}

	# River / interior arch span: align E-W (0 deg) by default, or N-S (90 deg) if purely vertical run
	var ew_conn := _is_walkable_or_virtual_bridge(gx - 1, gz, virtual_cell) or _is_walkable_or_virtual_bridge(gx + 1, gz, virtual_cell)
	var ns_conn := _is_walkable_or_virtual_bridge(gx, gz - 1, virtual_cell) or _is_walkable_or_virtual_bridge(gx, gz + 1, virtual_cell)
	var rot_deg := 90.0 if (ns_conn and not ew_conn) else 0.0
	return {"kind": "arch_span", "rot_y_deg": rot_deg}


func _count_bridge_steps(gx: int, gz: int, dx: int, dz: int, virtual_cell: Vector2i) -> int:
	var n := 0
	var cx := gx + dx
	var cz := gz + dz
	while n < 24 and _has_bridge_or_virtual(cx, cz, virtual_cell):
		n += 1
		cx += dx
		cz += dz
	return n


func _bridge_run_approach_score(gx: int, gz: int, is_ns: bool, neg_steps: int, pos_steps: int) -> int:
	var score := 0
	var p_neg := Vector2i(gx, gz - neg_steps - 1) if is_ns else Vector2i(gx - neg_steps - 1, gz)
	var p_pos := Vector2i(gx, gz + pos_steps + 1) if is_ns else Vector2i(gx + pos_steps + 1, gz)
	for p in [p_neg, p_pos]:
		if not is_in_bounds(p.x, p.y):
			continue
		if has_road(p.x, p.y):
			score += 2
		elif _is_bridge_land_approach(p.x, p.y):
			score += 1
	return score


func _resolve_bridge_raw_axis(gx: int, gz: int, virtual_cell: Vector2i = Vector2i(-1, -1)) -> String:
	var ew_neg := _count_bridge_steps(gx, gz, -1, 0, virtual_cell)
	var ew_pos := _count_bridge_steps(gx, gz, 1, 0, virtual_cell)
	var ns_neg := _count_bridge_steps(gx, gz, 0, -1, virtual_cell)
	var ns_pos := _count_bridge_steps(gx, gz, 0, 1, virtual_cell)
	var has_br_ew := (ew_neg + ew_pos) > 0
	var has_br_ns := (ns_neg + ns_pos) > 0
	if has_br_ew and not has_br_ns:
		return "ew"
	if has_br_ns and not has_br_ew:
		return "ns"
	if has_br_ew and has_br_ns:
		var ew_run := 1 + ew_neg + ew_pos
		var ns_run := 1 + ns_neg + ns_pos
		if ew_run > ns_run:
			return "ew"
		if ns_run > ew_run:
			return "ns"
		var ew_app := _bridge_run_approach_score(gx, gz, false, ew_neg, ew_pos)
		var ns_app := _bridge_run_approach_score(gx, gz, true, ns_neg, ns_pos)
		if ew_app > ns_app:
			return "ew"
		if ns_app > ew_app:
			return "ns"
	var base := _compute_bridge_base_piece(gx, gz, virtual_cell)
	var rot_y_deg: float = float(base.get("rot_y_deg", 0.0))
	return "ns" if (absf(rot_y_deg) > 45.0 and absf(rot_y_deg) < 135.0) else "ew"


func _resolve_bridge_axis(gx: int, gz: int, virtual_cell: Vector2i = Vector2i(-1, -1)) -> String:
	var raw_axis := _resolve_bridge_raw_axis(gx, gz, virtual_cell)
	var same_on_raw := false
	if raw_axis == "ns":
		same_on_raw = (
			(_has_bridge_or_virtual(gx, gz - 1, virtual_cell) and _resolve_bridge_raw_axis(gx, gz - 1, virtual_cell) == "ns")
			or (_has_bridge_or_virtual(gx, gz + 1, virtual_cell) and _resolve_bridge_raw_axis(gx, gz + 1, virtual_cell) == "ns")
		)
	else:
		same_on_raw = (
			(_has_bridge_or_virtual(gx - 1, gz, virtual_cell) and _resolve_bridge_raw_axis(gx - 1, gz, virtual_cell) == "ew")
			or (_has_bridge_or_virtual(gx + 1, gz, virtual_cell) and _resolve_bridge_raw_axis(gx + 1, gz, virtual_cell) == "ew")
		)
	if same_on_raw:
		return raw_axis

	# Prevent severed perpendicular "single" stubs on 2-wide/curving bank corners by
	# aligning with an adjacent perpendicular-axis run when the raw axis has no peer.
	if raw_axis == "ns":
		var alt_ew := (
			(_has_bridge_or_virtual(gx - 1, gz, virtual_cell) and _resolve_bridge_raw_axis(gx - 1, gz, virtual_cell) == "ew")
			or (_has_bridge_or_virtual(gx + 1, gz, virtual_cell) and _resolve_bridge_raw_axis(gx + 1, gz, virtual_cell) == "ew")
		)
		if alt_ew:
			return "ew"
	else:
		var alt_ns := (
			(_has_bridge_or_virtual(gx, gz - 1, virtual_cell) and _resolve_bridge_raw_axis(gx, gz - 1, virtual_cell) == "ns")
			or (_has_bridge_or_virtual(gx, gz + 1, virtual_cell) and _resolve_bridge_raw_axis(gx, gz + 1, virtual_cell) == "ns")
		)
		if alt_ns:
			return "ns"
	return raw_axis


## Resolves whether a bridge tile renders as an abutment (on bank adjacent to meadow,
## oriented so local -X faces meadow approach & +X connects into arch_span) or an arch_span,
## plus continuous multi-tile viaduct merge axis & segment ("single" | "start" | "mid" | "end").
func get_bridge_piece_spec(gx: int, gz: int, assume_bridge: bool = false) -> Dictionary:
	var virtual_cell := Vector2i(gx, gz) if assume_bridge else Vector2i(-1, -1)
	var base := _compute_bridge_base_piece(gx, gz, virtual_cell)
	var axis := _resolve_bridge_axis(gx, gz, virtual_cell)
	var has_neg := false
	var has_pos := false
	if axis == "ns":
		has_neg = _has_bridge_or_virtual(gx, gz - 1, virtual_cell)
		has_pos = _has_bridge_or_virtual(gx, gz + 1, virtual_cell)
	else:
		has_neg = _has_bridge_or_virtual(gx - 1, gz, virtual_cell)
		has_pos = _has_bridge_or_virtual(gx + 1, gz, virtual_cell)

	var segment := "single"
	if has_neg and has_pos:
		segment = "mid"
	elif has_pos:
		segment = "start"
	elif has_neg:
		segment = "end"

	return {
		"kind": str(base["kind"]),
		"rot_y_deg": float(base["rot_y_deg"]),
		"axis": axis,
		"has_neg": has_neg,
		"has_pos": has_pos,
		"segment": segment,
	}


func get_bridge_piece_spec_with_virtual(gx: int, gz: int) -> Dictionary:
	return get_bridge_piece_spec(gx, gz, true)


static func resolve_road_tile(mask: int) -> Dictionary:
	return ROAD_BITMASK_TABLE[clampi(mask, 0, 15)]


func get_all_road_tiles() -> Array[Vector2i]:
	return _marked_cells(roads)


func get_road_count() -> int:
	return _road_count


func apply_founding_starter_roads() -> void:
	var starter: Variant = founding.get("starter_roads", [])
	var changed: Array[Vector2i] = []
	if starter is Array:
		for item in (starter as Array):
			if item is Array and (item as Array).size() >= 2:
				var gx := int((item as Array)[0])
				var gz := int((item as Array)[1])
				if place_road(gx, gz, false, false):
					changed.append(Vector2i(gx, gz))
	if not changed.is_empty():
		roads_changed.emit(changed)


# ------------------------------------------------------------------------------
# Buildings (Part 1B Registry + Placement Permits)
# ------------------------------------------------------------------------------

func can_place_building(
	item_id: String,
	origin: Vector2i,
	rot_steps: int,
	check_coins: int = -1,
	check_timber: int = -1,
	era_level: int = CityConfigRef.MAX_ERA_LEVEL,
	check_stone: int = -1,
	check_iron: int = -1
) -> Dictionary:
	var entry := CityConfigRef.get_entry(item_id)
	if entry.is_empty():
		return {"ok": false, "reason": "Unknown building type", "road_adjacent": false, "footprint": Vector2i(1, 1)}

	var fp := CityConfigRef.get_rotated_footprint(item_id, rot_steps)
	var road_adj := is_footprint_road_adjacent(origin, fp)
	var req_era := int(entry.get("era_required", 1))
	if era_level < req_era:
		return {"ok": false, "reason": "Unlock Era %s" % CityConfigRef.era_to_roman(req_era), "road_adjacent": road_adj, "footprint": fp}

	var base_elev: int = -1
	for dz in range(fp.y):
		for dx in range(fp.x):
			var tx := origin.x + dx
			var tz := origin.y + dz
			if not is_in_bounds(tx, tz):
				return {"ok": false, "reason": "Outside valley grid", "road_adjacent": road_adj, "footprint": fp}
			var t := get_terrain(tx, tz)
			if continent_mode:
				if not is_cell_unlocked(tx, tz):
					return {"ok": false, "reason": "Territory sector is locked", "road_adjacent": road_adj, "footprint": fp}
				if t == TERRAIN_CLIFF_RAMP:
					return {"ok": false, "reason": "Cannot build on stepped cliff ramp", "road_adjacent": road_adj, "footprint": fp}
				if t == TERRAIN_RAVINE:
					return {"ok": false, "reason": "Cannot build over canyon ravine", "road_adjacent": road_adj, "footprint": fp}
				if has_canyon_hill(tx, tz):
					return {"ok": false, "reason": "Space occupied by canyon mountain massif", "road_adjacent": road_adj, "footprint": fp}
				if has_canyon_fissure(tx, tz):
					return {"ok": false, "reason": "Cannot build over canyon fissure", "road_adjacent": road_adj, "footprint": fp}
				if is_rock_prop_blocking_build(tx, tz):
					return {"ok": false, "reason": "Space occupied by rock outcrop", "road_adjacent": road_adj, "footprint": fp}
				if has_surface_mineral(tx, tz):
					return {"ok": false, "reason": "Space occupied by mineral outcrop", "road_adjacent": road_adj, "footprint": fp}
				if not is_cell_flat(tx, tz):
					return {"ok": false, "reason": "Ground must be flat", "road_adjacent": road_adj, "footprint": fp}
				var elev := get_cell_elevation(tx, tz)
				if elev < 1:
					return {"ok": false, "reason": "Cannot build below ground elevation", "road_adjacent": road_adj, "footprint": fp}
				if base_elev == -1:
					base_elev = elev
				elif elev != base_elev:
					return {"ok": false, "reason": "Ground must be level across footprint", "road_adjacent": road_adj, "footprint": fp}
			if t == TERRAIN_RIVER:
				return {"ok": false, "reason": "Cannot build on river", "road_adjacent": road_adj, "footprint": fp}
			if t == TERRAIN_BANK:
				return {"ok": false, "reason": "Riverbank is too steep", "road_adjacent": road_adj, "footprint": fp}
			if get_building_id(tx, tz) != -1:
				return {"ok": false, "reason": "Space occupied by building", "road_adjacent": road_adj, "footprint": fp}
			if has_biome_landmark(tx, tz):
				return {"ok": false, "reason": "Space occupied by ancient landmark", "road_adjacent": road_adj, "footprint": fp}
			if get_tree_id(tx, tz) != -1:
				return {"ok": false, "reason": "Space occupied by oak tree", "road_adjacent": road_adj, "footprint": fp}
			if has_deposit(tx, tz):
				return {"ok": false, "reason": "Space occupied by mineral seam", "road_adjacent": road_adj, "footprint": fp}
			if has_road(tx, tz):
				return {"ok": false, "reason": "Space occupied by road", "road_adjacent": road_adj, "footprint": fp}

	var target_vein_kind := ""
	var target_vein_tile := Vector2i(-1, -1)
	if item_id == "cliff_driller":
		var vein_range := int(entry.get("vein_range_tiles", CityConfigRef.CLIFF_DRILLER_VEIN_RANGE_TILES))
		var near_veins := find_veins_in_range(origin, fp, vein_range)
		if near_veins.is_empty():
			return {
				"ok": false,
				"reason": "Place within %d tiles of a Coal, Copper, or Crystal vein" % vein_range,
				"road_adjacent": road_adj,
				"footprint": fp,
			}
		target_vein_kind = str((near_veins[0] as Dictionary).get("kind", CityConfigRef.MINERAL_COAL))
		target_vein_tile = (near_veins[0] as Dictionary).get("tile", Vector2i(-1, -1)) as Vector2i

	var cost_g := int(entry.get("cost_coins", 0))
	var cost_w := int(entry.get("cost_timber", 0))
	var cost_s := int(entry.get("cost_stone", 0))
	var cost_ir := int(entry.get("cost_iron", 0))
	if check_coins >= 0 and check_coins < cost_g:
		return {"ok": false, "reason": "Need %d coins" % cost_g, "road_adjacent": road_adj, "footprint": fp}
	if check_timber >= 0 and check_timber < cost_w:
		return {"ok": false, "reason": "Need %d timber" % cost_w, "road_adjacent": road_adj, "footprint": fp}
	if cost_s > 0 and check_stone >= 0 and check_stone < cost_s:
		return {"ok": false, "reason": "Need %d stone" % cost_s, "road_adjacent": road_adj, "footprint": fp}
	if cost_ir > 0 and check_iron >= 0 and check_iron < cost_ir:
		return {"ok": false, "reason": "Need %d iron" % cost_ir, "road_adjacent": road_adj, "footprint": fp}

	var ok_res := {"ok": true, "reason": "", "road_adjacent": road_adj, "footprint": fp}
	if item_id == "cliff_driller":
		ok_res["target_vein_kind"] = target_vein_kind
		ok_res["target_vein_tile"] = target_vein_tile
	return ok_res


func is_footprint_road_adjacent(origin: Vector2i, fp: Vector2i) -> bool:
	for dx in range(fp.x):
		if is_walkable_road_or_bridge(origin.x + dx, origin.y - 1) or is_walkable_road_or_bridge(origin.x + dx, origin.y + fp.y):
			return true
	for dz in range(fp.y):
		if is_walkable_road_or_bridge(origin.x - 1, origin.y + dz) or is_walkable_road_or_bridge(origin.x + fp.x, origin.y + dz):
			return true
	return false


func place_building(item_id: String, origin: Vector2i, rot_steps: int, is_protected: bool = false, charge_cost: bool = true, emit_signal: bool = true) -> int:
	var check := can_place_building(
		item_id,
		origin,
		rot_steps,
		coins if charge_cost else -1,
		timber if charge_cost else -1
	)
	if not bool(check.get("ok", false)):
		return -1

	var fp: Vector2i = check.get("footprint", Vector2i(2, 2))
	var bldg_id := _next_building_id
	_next_building_id += 1

	var norm_rot := posmod(rot_steps, 4)
	var record := {
		"id": bldg_id,
		"type": item_id,
		"origin": origin,
		"rot_steps": norm_rot,
		"footprint": fp,
		"protected": is_protected,
		"road_adjacent": bool(check.get("road_adjacent", false)),
		"build_state": CityConfigRef.BUILD_STATE_COMPLETE,
		"build_progress": 1.0,
		"build_stage": 3,
	}
	buildings[bldg_id] = record
	set_building_occupancy(origin.x, origin.y, fp.x, fp.y, bldg_id, is_protected)
	_version += 1

	if charge_cost:
		var entry := CityConfigRef.get_entry(item_id)
		coins = maxi(0, coins - int(entry.get("cost_coins", 0)))
		timber = maxi(0, timber - int(entry.get("cost_timber", 0)))
		resources_changed.emit(coins, timber)

	if emit_signal:
		buildings_changed.emit(_collect_footprint_tiles(origin, fp))
	return bldg_id


func remove_building_at(gx: int, gz: int, refund_cost: bool = true, emit_signal: bool = true) -> Dictionary:
	var bid := get_building_id(gx, gz)
	if bid == -1 or not buildings.has(bid):
		return {"ok": false, "reason": "No building here", "removed_id": -1}

	var rec: Dictionary = buildings[bid]
	if bool(rec.get("protected", false)):
		var item_name := str(CityConfigRef.get_entry(str(rec.get("type", ""))).get("name", "Landmark"))
		return {"ok": false, "reason": "Cannot clear %s" % item_name, "removed_id": -1}

	var origin: Vector2i = rec.get("origin", Vector2i(gx, gz))
	var fp: Vector2i = rec.get("footprint", Vector2i(2, 2))
	var item_id := str(rec.get("type", ""))

	clear_building_occupancy(bid)
	buildings.erase(bid)
	_version += 1

	if refund_cost:
		var entry := CityConfigRef.get_entry(item_id)
		coins += int(entry.get("cost_coins", 0))
		timber += int(entry.get("cost_timber", 0))
		resources_changed.emit(coins, timber)

	if emit_signal:
		buildings_changed.emit(_collect_footprint_tiles(origin, fp))
	return {"ok": true, "reason": "", "removed_id": bid}


func set_building_occupancy(gx: int, gz: int, fw: int, fh: int, bldg_id: int, is_protected: bool = false) -> void:
	for dz in range(fh):
		for dx in range(fw):
			var tx := gx + dx
			var tz := gz + dz
			if is_in_bounds(tx, tz):
				var i := _idx(tx, tz)
				building_ids[i] = bldg_id
				if is_protected:
					protected_tiles[i] = 1
				mark_nav_cell_dirty(tx, tz)
	_version += 1


func clear_building_occupancy(bldg_id: int) -> void:
	if buildings.has(bldg_id):
		var rec: Dictionary = buildings[bldg_id]
		var orig: Vector2i = rec.get("origin", Vector2i(-1, -1))
		var fp: Vector2i = rec.get("footprint", Vector2i.ZERO)
		if orig.x >= 0 and fp.x > 0 and fp.y > 0:
			for dz in range(fp.y):
				for dx in range(fp.x):
					var tx := orig.x + dx
					var tz := orig.y + dz
					if is_in_bounds(tx, tz):
						var i := _idx(tx, tz)
						if building_ids[i] == bldg_id:
							building_ids[i] = -1
							protected_tiles[i] = 0
							mark_nav_cell_dirty(tx, tz)
			_version += 1
			return
	for i in range(building_ids.size()):
		if building_ids[i] == bldg_id:
			building_ids[i] = -1
			protected_tiles[i] = 0
			@warning_ignore("integer_division")
			mark_nav_cell_dirty(i % grid_w, i / grid_w)
	_version += 1


func clear_dynamic_occupancy() -> void:
	var count := grid_w * grid_h
	for i in range(count):
		roads[i] = 0
		bridges[i] = 0
		building_ids[i] = -1
		tree_ids[i] = -1
		protected_tiles[i] = 0
	buildings.clear()
	trees.clear()
	_next_building_id = 1
	_next_tree_id = 1
	_road_count = 0
	_bridge_count = 0
	_version += 1
	_nav_dirty_all = true
	_nav_dirty_cells.clear()
	_nav_graph_rev += 1
	_nav_comp_rev = -1
	_nav_comp_next_id = 1


func set_next_ids(next_bid: int, next_tid: int) -> void:
	_next_building_id = maxi(1, next_bid)
	_next_tree_id = maxi(1, next_tid)


func set_building_build_meta(bldg_id: int, build_state: String, build_progress: float, build_stage: int) -> void:
	if buildings.has(bldg_id):
		var rec: Dictionary = buildings[bldg_id]
		rec["build_state"] = build_state
		rec["build_progress"] = build_progress
		rec["build_stage"] = build_stage
		buildings[bldg_id] = rec
		_version += 1


func restore_building_with_id(
	bldg_id: int,
	item_id: String,
	origin: Vector2i,
	rot_steps: int,
	fp: Vector2i,
	is_protected: bool,
	road_adj: bool,
	build_state: String = CityConfigRef.BUILD_STATE_COMPLETE,
	build_progress: float = 1.0,
	build_stage: int = 3
) -> void:
	var norm_rot := posmod(rot_steps, 4)
	buildings[bldg_id] = {
		"id": bldg_id,
		"type": item_id,
		"origin": origin,
		"rot_steps": norm_rot,
		"footprint": fp,
		"protected": is_protected,
		"road_adjacent": road_adj,
		"build_state": build_state,
		"build_progress": build_progress,
		"build_stage": build_stage,
	}
	set_building_occupancy(origin.x, origin.y, fp.x, fp.y, bldg_id, is_protected)
	_version += 1
	if bldg_id >= _next_building_id:
		_next_building_id = bldg_id + 1


func restore_tree_with_id(tid: int, gx: int, gz: int, sc: float, rot_deg: float, is_protected: bool, stage: String) -> void:
	var norm_stage := stage if (stage == TREE_STAGE_MATURE or stage == TREE_STAGE_STUMP or stage == TREE_STAGE_SAPLING) else TREE_STAGE_MATURE
	trees[tid] = {
		"id": tid,
		"gx": gx,
		"gz": gz,
		"scale": clampf(sc, 0.72, 1.25),
		"rot_deg": rot_deg,
		"protected": is_protected,
		"stage": norm_stage,
	}
	set_tree_occupancy(gx, gz, tid, is_protected)
	_version += 1
	if tid >= _next_tree_id:
		_next_tree_id = tid + 1


# ------------------------------------------------------------------------------
# Trees & Regrowth Stages (MATURE / STUMP / SAPLING)
# ------------------------------------------------------------------------------

func register_tree(gx: int, gz: int, sc: float, rot_deg: float, is_protected: bool = false, stage: String = TREE_STAGE_MATURE, emit_signal: bool = false, natural: bool = false) -> int:
	if not is_in_bounds(gx, gz):
		return -1
	# Consume the original seed slot even when the inlet replaced its soil.
	if is_protected_basin(gx, gz) or BiomeWorldGenRef.Atlantic.Fjord.holds_tree_slot(self, gx, gz) or \
			BiomeWorldGenRef.Atlantic.Iberia.holds_tree_slot(self, gx, gz):
		if natural:
			_next_tree_id += 1
		return -1
	# Native trees on flooded ground retain their IDs and regrowth cycles.
	# Player construction and planting still use the dry-terrain permit.
	var on_margin := natural and get_terrain(gx,gz) == TERRAIN_BANK and floodplain_soils.has(_idx(gx,gz))
	if not on_margin and not is_buildable_terrain(gx, gz):
		return -1
	if get_building_id(gx, gz) != -1 or get_tree_id(gx, gz) != -1 or has_biome_landmark(gx, gz):
		return -1

	if is_alpine_slope(gx, gz):
		# The ridge carries its own treeline. Keep later tree IDs and their
		# species stable when the original woodland crossed this outcrop.
		if natural:
			_next_tree_id += 1
		return -1
	var tid := _next_tree_id
	_next_tree_id += 1
	var norm_stage := stage if (stage == TREE_STAGE_MATURE or stage == TREE_STAGE_STUMP or stage == TREE_STAGE_SAPLING) else TREE_STAGE_MATURE
	trees[tid] = {
		"id": tid,
		"gx": gx,
		"gz": gz,
		"scale": clampf(sc, 0.72, 1.25),
		"rot_deg": rot_deg,
		"protected": is_protected,
		"stage": norm_stage,
	}
	set_tree_occupancy(gx, gz, tid, is_protected)
	_version += 1
	if emit_signal:
		var changed: Array[Vector2i] = [Vector2i(gx, gz)]
		trees_changed.emit(changed)
	return tid


func set_tree_stage(gx: int, gz: int, stage: String, emit_signal: bool = true) -> bool:
	if stage != TREE_STAGE_MATURE and stage != TREE_STAGE_STUMP and stage != TREE_STAGE_SAPLING:
		return false
	var tid := get_tree_id(gx, gz)
	if tid == -1 or not trees.has(tid):
		return false
	var rec: Dictionary = trees[tid]
	if bool(rec.get("protected", false)) and stage != TREE_STAGE_MATURE:
		return false
	if str(rec.get("stage", TREE_STAGE_MATURE)) == stage:
		return true
	rec["stage"] = stage
	trees[tid] = rec
	_version += 1
	if emit_signal:
		var changed: Array[Vector2i] = [Vector2i(gx, gz)]
		trees_changed.emit(changed)
	return true


func remove_tree_at(gx: int, gz: int, emit_signal: bool = true) -> int:
	if not is_in_bounds(gx, gz):
		return -1
	var tid := get_tree_id(gx, gz)
	if tid == -1 or not trees.has(tid):
		return -1
	var rec: Dictionary = trees[tid]
	if bool(rec.get("protected", false)):
		return -1
	trees.erase(tid)
	tree_ids[_idx(gx, gz)] = -1
	_version += 1
	mark_nav_cell_dirty(gx, gz)
	if emit_signal:
		var changed: Array[Vector2i] = [Vector2i(gx, gz)]
		trees_changed.emit(changed)
	return tid


## Completely removes a non-protected tree or stump from (gx, gz) and restores open buildable meadow.
func remove_tree_tile(gx: int, gz: int, emit_signal: bool = false) -> bool:
	if not is_in_bounds(gx, gz):
		return false
	var idx := _idx(gx, gz)
	var tid := tree_ids[idx]
	if tid != -1 and trees.has(tid):
		var rec: Dictionary = trees[tid]
		if bool(rec.get("protected", false)):
			return false
		trees.erase(tid)
	elif tid == -1:
		return false
	tree_ids[idx] = -1
	protected_tiles[idx] = 0
	if not continent_mode and terrain[idx] != TERRAIN_RIVER and terrain[idx] != TERRAIN_BANK:
		if terrain[idx] != TERRAIN_MEADOW:
			terrain[idx] = TERRAIN_MEADOW
			_terrain_ver += 1
	_version += 1
	mark_nav_cell_dirty(gx, gz)
	if emit_signal:
		var changed: Array[Vector2i] = [Vector2i(gx, gz)]
		trees_changed.emit(changed)
	return true


func get_all_trees() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for tid in trees:
		out.append(trees[tid])
	return out


func set_tree_occupancy(gx: int, gz: int, tree_id: int, is_protected: bool = false) -> void:
	if is_in_bounds(gx, gz):
		var i := _idx(gx, gz)
		tree_ids[i] = tree_id
		if is_protected:
			protected_tiles[i] = 1
		_version += 1
		mark_nav_cell_dirty(gx, gz)


func clear_tree_occupancy(gx: int, gz: int) -> void:
	if is_in_bounds(gx, gz):
		var i := _idx(gx, gz)
		var tid := tree_ids[i]
		tree_ids[i] = -1
		protected_tiles[i] = 0
		if tid != -1 and trees.has(tid):
			trees.erase(tid)
		_version += 1
		mark_nav_cell_dirty(gx, gz)


# ------------------------------------------------------------------------------
# Founding Helpers & Walkability
# ------------------------------------------------------------------------------

func get_founding_waystation_origin() -> Vector2i:
	var arr: Variant = founding.get("waystation_origin", [10, 11])
	if arr is Array and (arr as Array).size() >= 2:
		return Vector2i(int((arr as Array)[0]), int((arr as Array)[1]))
	return Vector2i(10, 11)


func get_founding_waystation_rot() -> int:
	return int(founding.get("waystation_rot", 0))


func get_founding_starter_cottage_origin() -> Vector2i:
	var arr: Variant = founding.get("starter_cottage_origin", [10, 15])
	if arr is Array and (arr as Array).size() >= 2:
		return Vector2i(int((arr as Array)[0]), int((arr as Array)[1]))
	return Vector2i(10, 15)


func get_founding_starter_cottage_rot() -> int:
	return int(founding.get("starter_cottage_rot", 2))


func get_founding_oak_tile() -> Vector2i:
	var arr: Variant = founding.get("founding_oak_tile", [13, 11])
	if arr is Array and (arr as Array).size() >= 2:
		return Vector2i(int((arr as Array)[0]), int((arr as Array)[1]))
	return Vector2i(13, 11)


func get_mayor_spawn_tile() -> Vector2i:
	var arr: Variant = founding.get("mayor_spawn_tile", [12, 13])
	if arr is Array and (arr as Array).size() >= 2:
		return Vector2i(int((arr as Array)[0]), int((arr as Array)[1]))
	return Vector2i(12, 13)


func is_walkable_tile(gx: int, gz: int) -> bool:
	if gx < 0 or gx >= grid_w or gz < 0 or gz >= grid_h:
		return false
	var idx: int = gz * grid_w + gx
	if bridges[idx] == 1:
		return true
	if building_ids[idx] != -1 or tree_ids[idx] != -1:
		return false
	return (get_nav_cell_flags()[idx] & NAV_FLAG_TERRAIN_PASSABLE) != 0


func find_nearest_walkable_world_pos(world_pos: Vector3) -> Vector3:
	var start := world_to_grid(world_pos)
	if is_walkable_tile(start.x, start.y) and (not continent_mode or is_tile_in_unlocked_sector(start.x, start.y)):
		return Vector3(world_pos.x, plateau_y, world_pos.z)

	var nav_flags := get_nav_cell_flags()
	var cx: int = clampi(start.x, 0, grid_w - 1)
	var cz: int = clampi(start.y, 0, grid_h - 1)
	var max_r: int = maxi(maxi(cx, grid_w - 1 - cx), maxi(cz, grid_h - 1 - cz))
	var best_tile := get_mayor_spawn_tile()
	var best_dist_sq := INF
	var ts := tile_size
	var ox := origin_x
	var oz := origin_z
	var gw := grid_w
	var gh := grid_h
	var wx := world_pos.x
	var wz := world_pos.z
	var is_cont := continent_mode

	for r in range(1, max_r + 1):
		if best_dist_sq < INF:
			var min_ring_d := maxf(0.0, (float(r) - 1.5) * ts)
			if min_ring_d * min_ring_d * 0.85 > best_dist_sq:
				break
		var z0 := maxi(0, cz - r)
		var z1 := mini(gh - 1, cz + r)
		var x0 := maxi(0, cx - r)
		var x1 := mini(gw - 1, cx + r)
		for gz in range(z0, z1 + 1):
			var row_off := gz * gw
			var is_border_z := (gz == cz - r or gz == cz + r)
			var dz := (oz + (float(gz) + 0.5) * ts) - wz
			var dz2 := dz * dz
			if is_border_z:
				for gx in range(x0, x1 + 1):
					if is_cont and not is_tile_in_unlocked_sector(gx, gz):
						continue
					var idx := row_off + gx
					if bridges[idx] != 1 and (building_ids[idx] != -1 or tree_ids[idx] != -1 or (nav_flags[idx] & NAV_FLAG_TERRAIN_PASSABLE) == 0):
						continue
					var dx := (ox + (float(gx) + 0.5) * ts) - wx
					var d_sq := dx * dx + dz2
					if roads[idx] == 1:
						d_sq *= 0.85
					if d_sq < best_dist_sq:
						best_dist_sq = d_sq
						best_tile = Vector2i(gx, gz)
			else:
				if cx - r >= 0:
					var gx_l := cx - r
					if not is_cont or is_tile_in_unlocked_sector(gx_l, gz):
						var idx_l := row_off + gx_l
						if bridges[idx_l] == 1 or (building_ids[idx_l] == -1 and tree_ids[idx_l] == -1 and (nav_flags[idx_l] & NAV_FLAG_TERRAIN_PASSABLE) != 0):
							var dx_l := (ox + (float(gx_l) + 0.5) * ts) - wx
							var d_sq_l := dx_l * dx_l + dz2
							if roads[idx_l] == 1:
								d_sq_l *= 0.85
							if d_sq_l < best_dist_sq:
								best_dist_sq = d_sq_l
								best_tile = Vector2i(gx_l, gz)
				if cx + r < gw:
					var gx_r := cx + r
					if not is_cont or is_tile_in_unlocked_sector(gx_r, gz):
						var idx_r := row_off + gx_r
						if bridges[idx_r] == 1 or (building_ids[idx_r] == -1 and tree_ids[idx_r] == -1 and (nav_flags[idx_r] & NAV_FLAG_TERRAIN_PASSABLE) != 0):
							var dx_r := (ox + (float(gx_r) + 0.5) * ts) - wx
							var d_sq_r := dx_r * dx_r + dz2
							if roads[idx_r] == 1:
								d_sq_r *= 0.85
							if d_sq_r < best_dist_sq:
								best_dist_sq = d_sq_r
								best_tile = Vector2i(gx_r, gz)
	return grid_to_world(best_tile.x, best_tile.y)


const CARDINAL_OFFSETS: Array[Vector2i] = [
	Vector2i(0, -1),
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 0),
]

func _collect_tile_and_neighbors(gx: int, gz: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = [Vector2i(gx, gz)]
	for d in CARDINAL_OFFSETS:
		var nx := gx + d.x
		var nz := gz + d.y
		if is_in_bounds(nx, nz):
			out.append(Vector2i(nx, nz))
	return out


func _collect_footprint_tiles(origin: Vector2i, fp: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dz in range(fp.y):
		for dx in range(fp.x):
			var tx := origin.x + dx
			var tz := origin.y + dz
			if is_in_bounds(tx, tz):
				out.append(Vector2i(tx, tz))
	return out
