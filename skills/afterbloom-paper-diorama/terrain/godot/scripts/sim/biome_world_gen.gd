extends RefCounted
class_name BiomeWorldGen

const Atlantic = preload("res://scripts/sim/atlantic_world.gd")
const Sites = preload("res://scripts/sim/continent_sites.gd")
const CityConfigRef = preload("res://scripts/sim/city_config.gd")

## Pure deterministic 96x96 4-Biome Floating Continent world generator (Hybrid Ghibli Sloped Terrain).
## ZERO rendering, audio, or scene-tree dependencies (100% pure RefCounted).
##
## Continuous Corner-Height Vertex Mesh:
##   corner_heights is a (grid_w + 1) * (grid_h + 1) = 97 * 97 PackedByteArray (h in 0..8)
##   strictly obeying max(hN, hE, hS, hW) - min(hN, hE, hS, hW) <= 1 on EVERY tile so all
##   9,216 tiles map cleanly to the 15 canonical AoE2-style sloped shapes (0..14) with ZERO cubes.
##
## Quad Biome Geography (with organic curved borders around center 48, 48):
##   SW (x < ~48, z >= ~48): Sunlit Plains (BIOME_PLAINS, flat founding 32x32 + gentle outer knolls)
##   NW (x < ~48, z <  ~48): Deep Jungle   (BIOME_JUNGLE, rolling mossy hills h=1..3)
##   NE (x >= ~48, z <  ~48): Stone Canyon  (BIOME_CANYON, soaring irregular ridges h=1..8 + V-ravines)
##   SE (x >= ~48, z >= ~48): River Delta   (BIOME_DELTA,  flat h=0 braided channels + h=1 sandbanks)
##
## Wall Vein Sloped Escarpment Geometry (at rot_index == 0):
##   "sw" escarpment slopes down toward (gx, gz + 1) (bS==0 && bW==0 && (bN==1 || bE==1))
##   "se" escarpment slopes down toward (gx + 1, gz) (bS==0 && bE==0 && (bN==1 || bW==1))

const TERRAIN_MEADOW := "meadow"
const TERRAIN_BANK := "bank"
const TERRAIN_RIVER := "river"
const TERRAIN_JUNGLE_FLOOR := "jungle_floor"
const TERRAIN_CANYON_ROCK := "canyon_rock"
const TERRAIN_SAND := "sand"
const TERRAIN_CLIFF_RAMP := "cliff_ramp"
const TERRAIN_RAVINE := "ravine"

const ROCK_PROP_SPECS: Dictionary = {
	"spire": {"col": 0, "blocks_walk": true, "blocks_build": true},
	"crag": {"col": 1, "blocks_walk": true, "blocks_build": true},
	"ridge": {"col": 2, "blocks_walk": true, "blocks_build": true},
	"boulder": {"col": 3, "blocks_walk": true, "blocks_build": true},
	"arch": {"col": 4, "blocks_walk": true, "blocks_build": true},
	"shale_slab": {"col": 5, "blocks_walk": true, "blocks_build": true},
	"buttress": {"col": 6, "blocks_walk": true, "blocks_build": true},
	"gully_rim": {"col": 7, "blocks_walk": true, "blocks_build": true},
}

const SURFACE_MINERAL_COAL_COPPER := "coal_copper"
const SURFACE_MINERAL_CRYSTAL_GEODE := "crystal_geode"

const DEPOSIT_STONE := "stone"
const DEPOSIT_IRON := "iron"
const DEFAULT_DEPOSIT_AMOUNT: int = 999

const DEFAULT_SEED: int = 42096

const SECTOR_NAMES: Array[String] = [
	# sy = 0 (far north: NW Deep Jungle -> NE High Canyon)
	"Canopy Crown", "Fernmist Hollow", "Emerald Reach",
	"Northspire Gorge", "Sunspire Crag", "Cloudrim Pass",
	# sy = 1
	"Rootveil Woods", "Mosslight Glade", "Sylvan Crossing",
	"Ochre Terrace", "Amber Canyon", "Headwater Spring",
	# sy = 2
	"Bramble Grove", "Wildflower Verge", "Whispering Timber",
	"Gorge Overlook", "Crystal Ridge", "Mesas of Dawn",
	# sy = 3 (upper founding band: SW Sunlit Plains -> SE Delta North)
	"Westwind Meadow", "Sunlit Heartland", "Millstream Crossing",
	"Sandstone Foothills", "Reedbank Terrace", "Eastshore Spit",
	# sy = 4 (lower founding band: SW Sunlit Plains -> SE Delta Heart)
	"Clover Pastures", "Willow Bend", "Founders Vale",
	"Estuary Fork", "Heron Sandbank", "Tideglass Island",
	# sy = 5 (south coast: SW Plains Rim -> SE Delta Cove)
	"Southwind Downs", "Golden Fields", "Brookside Rim",
	"Saltmarsh Reach", "Lagoon Shoals", "Lantern Cove",
]


static func generate_continent(seed_val: int = DEFAULT_SEED, layout: int = Sites.CURRENT) -> Dictionary:
	if layout == Sites.ATLANTIC:
		return Atlantic.generate(seed_val, BiomeWorldGen)
	var w: int = CityConfigRef.CONTINENT_W
	var h: int = CityConfigRef.CONTINENT_H
	var total: int = w * h

	var biomes := PackedByteArray()
	biomes.resize(total)
	var elevation := PackedByteArray()
	elevation.resize(total)
	var terrain := PackedStringArray()
	terrain.resize(total)

	# 1. Organic curved quad biome borders around (48, 48)
	var pz1: float = _hash_f01(11, 17, seed_val) * TAU
	var pz2: float = _hash_f01(23, 31, seed_val) * TAU
	var px1: float = _hash_f01(41, 53, seed_val) * TAU
	var px2: float = _hash_f01(67, 79, seed_val) * TAU

	var split_z_by_x := PackedFloat32Array()
	split_z_by_x.resize(w)
	for gx in range(w):
		var raw_z: float = 47.0 \
			+ sin(float(gx) * 0.085 + pz1) * 3.1 \
			+ cos(float(gx) * 0.043 + pz2) * 1.9 \
			+ (_fbm2(float(gx) * 0.085, 3.7, seed_val + 101) - 0.5) * 4.0
		if gx >= 16 and gx <= 44:
			raw_z = clampf(raw_z, 43.5, 48.5)
		else:
			raw_z = clampf(raw_z, 41.0, 52.5)
		split_z_by_x[gx] = raw_z

	var split_x_by_z := PackedFloat32Array()
	split_x_by_z.resize(h)
	for gz in range(h):
		var raw_x: float = 48.0 \
			+ sin(float(gz) * 0.082 + px1) * 3.1 \
			+ cos(float(gz) * 0.045 + px2) * 1.9 \
			+ (_fbm2(7.3, float(gz) * 0.085, seed_val + 202) - 0.5) * 4.0
		if gz >= 50 and gz <= 76:
			raw_x = clampf(raw_x, 46.5, 51.5)
		else:
			raw_x = clampf(raw_x, 42.5, 53.5)
		split_x_by_z[gz] = raw_x

	for gz in range(h):
		var sx_line: float = split_x_by_z[gz]
		var row_off: int = gz * w
		for gx in range(w):
			var sz_line: float = split_z_by_x[gx]
			var is_east: bool = float(gx) >= sx_line
			var is_south: bool = float(gz) >= sz_line
			var b: int
			var t: String
			if not is_east and is_south:
				b = CityConfigRef.BIOME_PLAINS
				t = TERRAIN_MEADOW
			elif not is_east and not is_south:
				b = CityConfigRef.BIOME_JUNGLE
				t = TERRAIN_JUNGLE_FLOOR
			elif is_east and not is_south:
				b = CityConfigRef.BIOME_CANYON
				t = TERRAIN_CANYON_ROCK
			else:
				b = CityConfigRef.BIOME_DELTA
				t = TERRAIN_SAND
			var idx: int = row_off + gx
			biomes[idx] = b
			elevation[idx] = 1
			terrain[idx] = t

	# 2. Sweeping river network: NE Canyon Gorge -> SW Sunlit Plains -> SE Braided River Delta
	var river_mask := PackedByteArray()
	river_mask.resize(total)
	river_mask.fill(0)

	var j1: float = (_hash_f01(101, 203, seed_val) - 0.5) * 2.2
	var j2: float = (_hash_f01(307, 409, seed_val) - 0.5) * 2.0
	var j3: float = (_hash_f01(503, 601, seed_val) - 0.5) * 2.2

	# Main continuous river stem from NE Canyon headwater spring through Plains to SE Delta outlet
	var main_pts: Array[Vector2] = [
		Vector2(80.0, 9.0),
		Vector2(73.5 + j1 * 0.4, 15.5),
		Vector2(65.5 + j1 * 0.6, 23.5),
		Vector2(57.5 + j1 * 0.5, 33.0),
		Vector2(49.5 + j2 * 0.4, 43.5),
		Vector2(43.2 + j2 * 0.3, 52.5),
		Vector2(40.0, 59.5),
		Vector2(40.0, 64.5), # Clean narrow crossing (width <= 3) right east of founding hamlet
		Vector2(42.5 + j2 * 0.3, 71.0),
		Vector2(49.5, 75.5 + j3 * 0.3),
		Vector2(59.0, 76.0 + j3 * 0.3),
		Vector2(71.0, 77.0 + j3 * 0.4),
		Vector2(83.5, 79.0 + j3 * 0.3),
		Vector2(95.5, 80.5),
	]
	var main_hw: Array[float] = [
		1.75, 1.45, 1.45, 1.45, 1.45, 1.30, 1.15, 1.15, 1.40, 1.70, 1.95, 2.05, 2.25, 2.45,
	]
	_stamp_river_polyline(main_pts, main_hw, river_mask, w, h)

	# Delta Braid 2: Northern estuarine arm carving a scenic central sandy island
	var north_braid_pts: Array[Vector2] = [
		Vector2(58.0, 75.5 + j3 * 0.3),
		Vector2(65.0, 68.0 + j3 * 0.3),
		Vector2(75.0, 63.0 + j3 * 0.25),
		Vector2(85.5, 62.5 + j3 * 0.2),
		Vector2(95.5, 64.5),
	]
	var north_braid_hw: Array[float] = [1.55, 1.45, 1.55, 1.75, 1.95]
	_stamp_river_polyline(north_braid_pts, north_braid_hw, river_mask, w, h)

	# Delta Braid 3: Southern estuary arm opening through the SW cutaway rim
	var south_braid_pts: Array[Vector2] = [
		Vector2(59.5, 76.5 + j3 * 0.3),
		Vector2(63.5, 83.5),
		Vector2(67.5, 89.5),
		Vector2(70.0, 95.5),
	]
	var south_braid_hw: Array[float] = [1.55, 1.65, 1.85, 2.05]
	_stamp_river_polyline(south_braid_pts, south_braid_hw, river_mask, w, h)

	# Delta Waterfront Cove Spur: braids southern arm toward SE corner cove
	var cove_spur_pts: Array[Vector2] = [
		Vector2(66.5, 87.5),
		Vector2(77.0, 90.0),
		Vector2(87.0, 91.5),
		Vector2(95.5, 92.0),
	]
	var cove_spur_hw: Array[float] = [1.45, 1.60, 1.80, 1.95]
	_stamp_river_polyline(cove_spur_pts, cove_spur_hw, river_mask, w, h)

	# Enforce crisp narrow crossing (<= 3 river tiles wide) at z = 60..64 near founding hamlet
	for gz in range(60, 65):
		for gx in range(36, 45):
			var idx: int = gz * w + gx
			river_mask[idx] = 1 if (gx >= 39 and gx <= 41) else 0

	# Apply river cells (elev 0) and 4-adjacent bank rim (elev 1)
	var river_cells: Array[Vector2i] = []
	for gz in range(h):
		var row_off: int = gz * w
		for gx in range(w):
			var idx: int = row_off + gx
			if river_mask[idx] == 1:
				terrain[idx] = TERRAIN_RIVER
				elevation[idx] = 0
				river_cells.append(Vector2i(gx, gz))

	for gz in range(h):
		var row_off: int = gz * w
		for gx in range(w):
			var idx: int = row_off + gx
			if river_mask[idx] == 1:
				continue
			var touches_river: bool = false
			if gx > 0 and river_mask[idx - 1] == 1:
				touches_river = true
			elif gx + 1 < w and river_mask[idx + 1] == 1:
				touches_river = true
			elif gz > 0 and river_mask[idx - w] == 1:
				touches_river = true
			elif gz + 1 < h and river_mask[idx + w] == 1:
				touches_river = true
			if touches_river:
				terrain[idx] = TERRAIN_BANK
				elevation[idx] = 1

	# 3. Precompute Manhattan distance from river for smooth Canyon valley & riverbank sculpting
	var river_dist: PackedInt32Array = _compute_river_distance(river_mask, w, h)

	# 4. Carve winding, jagged, variable-width dry canyon ravines (TERRAIN_RAVINE, h=0 chasm floor)
	# Strictly clear of river (>= 4 tiles away) so ravines remain 100% dry V-shaped/U-shaped rocky gorges!
	var ravine_cells: Array[Vector2i] = _carve_sloped_canyon_ravines(biomes, terrain, river_dist, w, h, seed_val + 613)

	# 4b. Sculpt Continuous 97x97 Corner-Height Vertex Mesh (h in 0..8, ZERO 90-degree cube drops!):
	# - River & dry ravine floors locked to h=0
	# - Founding 32x32 Sunlit Plains & River Delta flat h=1
	# - Deep Jungle & outer Plains rolling knolls h=1..3
	# - Stone Canyon soaring wildly irregular asymmetric mountain ridges h=1..8 with flat benches h=2..4
	# - Enforces Golden Invariant: max(hN,hE,hS,hW) - min(hN,hE,hS,hW) <= 1 on EVERY tile!
	var corner_heights: PackedByteArray = _build_corner_height_mesh(
		biomes, terrain, river_mask, river_dist, ravine_cells, w, h, seed_val + 401
	)

	# Clean up any 1-tile dry land tip whose 4 corners were all locked to h=0 by touching river/ravine
	for gz in range(h):
		var row_off: int = gz * w
		for gx in range(w):
			var idx: int = row_off + gx
			var t_cur: String = terrain[idx]
			if t_cur == TERRAIN_RIVER or t_cur == TERRAIN_RAVINE:
				continue
			if _cell_max_h(corner_heights, gx, gz, w) == 0:
				var near_ravine: bool = (
					(gx > 0 and terrain[idx - 1] == TERRAIN_RAVINE)
					or (gx + 1 < w and terrain[idx + 1] == TERRAIN_RAVINE)
					or (gz > 0 and terrain[idx - w] == TERRAIN_RAVINE)
					or (gz + 1 < h and terrain[idx + w] == TERRAIN_RAVINE)
				)
				if near_ravine:
					terrain[idx] = TERRAIN_RAVINE
					ravine_cells.append(Vector2i(gx, gz))
				else:
					terrain[idx] = TERRAIN_RIVER
					river_mask[idx] = 1
					river_cells.append(Vector2i(gx, gz))

	# Plant the original landscape exactly once. In particular the old aqueduct
	# path can touch forest or delta tiles. Grading it first would seed new trees
	# across the border, or lose trees under the new bench.
	var original := _populate_land(seed_val, biomes, terrain, corner_heights, elevation,
		river_dist, river_cells, ravine_cells)
	if layout != Sites.CURRENT:
		return original
	var aqueduct := Sites.reserve_aqueduct(terrain, biomes, corner_heights)
	var result := _populate_land(seed_val, biomes, terrain, corner_heights, elevation,
		river_dist, river_cells, ravine_cells, aqueduct, original.trees_seed_cells)
	Sites.install(result, aqueduct)
	return result


static func _populate_land(
	seed_val: int, biomes: PackedByteArray, terrain: PackedStringArray,
	corner_heights: PackedByteArray, elevation: PackedByteArray, river_dist: PackedInt32Array,
	river_cells: Array[Vector2i], ravine_cells: Array[Vector2i],
	aqueduct: Rect2i = Rect2i(), woodland: Array[Dictionary] = []
) -> Dictionary:
	var w: int = CityConfigRef.CONTINENT_W
	var h: int = CityConfigRef.CONTINENT_H

	# Sync tile base_height into elevation PackedByteArray
	for gz in range(h):
		var row_off: int = gz * w
		for gx in range(w):
			elevation[row_off + gx] = _cell_base_h(corner_heights, gx, gz, w)

	# 5. Smooth corner-height sloped terrain is naturally walkable everywhere without cubic stairs
	var cliff_ramps: Dictionary = {}

	# 6. Place 39+ protruding Coal/Copper/Crystal mineral outcrops onto exposed south-facing sloped escarpments
	# with a flat (is_cell_flat) buildable walkable lower access cell directly down-slope!
	var wall_veins: Dictionary = _place_sloped_wall_veins(corner_heights, biomes, terrain, w, h, seed_val + 911, aqueduct)

	# 7. 6x6 Territory Sectors (36 sectors, starting 2x2 unlocked Plains heartland sx=1..2, sy=3..4)
	var sector_data: Dictionary = _build_sectors(biomes, elevation, wall_veins, w, h)
	var unlocked_sectors: PackedByteArray = sector_data["unlocked_sectors"]
	var sector_specs: Array[Dictionary] = sector_data["sector_specs"]

	# 8. Starting Hamlet Center (guaranteed flat sunlit Plains meadow inside unlocked 2x2 heartland)
	var starting_hamlet_center := Vector2i(28, 63)

	# 8b. Place LARGE irregular 2x2 sculpted cliff massifs & peak crowns (canyon_hills),
	# LARGE irregular 2x2 flat tectonic fissures (canyon_fissures), rocky geology props, and surface minerals
	var canyon_props: Dictionary = _place_canyon_rock_and_mineral_props(
		biomes, corner_heights, elevation, terrain, cliff_ramps, wall_veins, ravine_cells, starting_hamlet_center, w, h, seed_val + 1097, aqueduct
	)
	var canyon_hills: Array[Dictionary] = canyon_props["canyon_hills"]
	var hill_cells: Dictionary = canyon_props["hill_cells"]
	var canyon_fissures: Array[Dictionary] = canyon_props["canyon_fissures"]
	var fissure_cells: Dictionary = canyon_props["fissure_cells"]
	var rock_props: Dictionary = canyon_props["rock_props"]
	var surface_minerals: Dictionary = canyon_props["surface_minerals"]

	# 8c. Place 4 deterministic monumental 4x4 Dormant Biome Landmarks (Plains, Canyon, Jungle, Delta)
	var landmark_data: Dictionary = _place_biome_landmarks(
		biomes, corner_heights, elevation, terrain, river_dist, unlocked_sectors,
		wall_veins, hill_cells, fissure_cells, rock_props, surface_minerals,
		starting_hamlet_center, w, h
	)
	var biome_landmarks: Array[Dictionary] = landmark_data["biome_landmarks"]
	var landmark_reserved: Dictionary = landmark_data["landmark_reserved"]

	# 9. Trees & surface mineral deposit seeds (strictly clear of hamlet, vein access, ravines, hills, fissures, props, water, landmarks)
	var features: Dictionary = _seed_trees_and_deposits(
		biomes, corner_heights, elevation, terrain, cliff_ramps, wall_veins, hill_cells, fissure_cells, rock_props, surface_minerals, landmark_reserved, starting_hamlet_center, w, h, seed_val + 1213, woodland
	)

	return {
		"grid_w": w,
		"grid_h": h,
		"seed": seed_val,
		"biomes": biomes,
		"corner_heights": corner_heights,
		"elevation": elevation,
		"terrain": terrain,
		"unlocked_sectors": unlocked_sectors,
		"sector_specs": sector_specs,
		"wall_veins": wall_veins,
		"cliff_ramps": cliff_ramps,
		"ravine_cells": ravine_cells,
		"canyon_hills": canyon_hills,
		"hill_cells": hill_cells,
		"canyon_fissures": canyon_fissures,
		"fissure_cells": fissure_cells,
		"rock_props": rock_props,
		"surface_minerals": surface_minerals,
		"biome_landmarks": biome_landmarks,
		"starting_hamlet_center": starting_hamlet_center,
		"river_cells": river_cells,
		"trees_seed_cells": features["trees_seed_cells"],
		"deposits_seed_cells": features["deposits_seed_cells"],
	}


# ------------------------------------------------------------------------------
# Pure Deterministic Hashing & Value Noise
# ------------------------------------------------------------------------------

static func _hash_u32(x: int, y: int, seed_val: int) -> int:
	var h: int = (x * 374761393 + y * 668265263 + seed_val * 1442695041) & 0x7FFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
	return (h ^ (h >> 16)) & 0x7FFFFFFF


static func _hash_f01(x: int, y: int, seed_val: int) -> float:
	return float(_hash_u32(x, y, seed_val) & 0xFFFFFF) / 16777216.0


static func _value_noise(fx: float, fz: float, seed_val: int) -> float:
	var ix: int = int(floor(fx))
	var iz: int = int(floor(fz))
	var tx: float = fx - float(ix)
	var tz: float = fz - float(iz)
	var sx: float = tx * tx * (3.0 - 2.0 * tx)
	var sz: float = tz * tz * (3.0 - 2.0 * tz)
	var v00: float = _hash_f01(ix, iz, seed_val)
	var v10: float = _hash_f01(ix + 1, iz, seed_val)
	var v01: float = _hash_f01(ix, iz + 1, seed_val)
	var v11: float = _hash_f01(ix + 1, iz + 1, seed_val)
	var a: float = lerpf(v00, v10, sx)
	var b: float = lerpf(v01, v11, sx)
	return lerpf(a, b, sz)


static func _fbm2(fx: float, fz: float, seed_val: int) -> float:
	var o1: float = _value_noise(fx, fz, seed_val)
	var o2: float = _value_noise(fx * 2.07 + 13.1, fz * 2.07 + 7.9, seed_val + 73)
	return o1 * 0.67 + o2 * 0.33


# ------------------------------------------------------------------------------
# River Polyline Stamping & Distance Field
# ------------------------------------------------------------------------------

static func _stamp_river_polyline(
	pts: Array[Vector2],
	half_widths: Array[float],
	river_mask: PackedByteArray,
	w: int,
	h: int
) -> void:
	if pts.size() < 2:
		return
	var prev_cx: int = -1
	var prev_cz: int = -1
	for seg in range(pts.size() - 1):
		var a: Vector2 = pts[seg]
		var b: Vector2 = pts[seg + 1]
		var ha: float = half_widths[seg]
		var hb: float = half_widths[seg + 1]
		var dist: float = a.distance_to(b)
		var steps: int = maxi(4, int(ceil(dist * 3.5)))
		for s in range(steps + 1):
			var t: float = float(s) / float(steps)
			var px: float = lerpf(a.x, b.x, t)
			var pz: float = lerpf(a.y, b.y, t)
			var hw: float = lerpf(ha, hb, t)
			var hw_sq: float = hw * hw
			var min_x: int = maxi(0, int(floor(px - hw)))
			var max_x: int = mini(w - 1, int(ceil(px + hw)))
			var min_z: int = maxi(0, int(floor(pz - hw)))
			var max_z: int = mini(h - 1, int(ceil(pz + hw)))
			for gz in range(min_z, max_z + 1):
				var dz: float = float(gz) - pz
				var row_off: int = gz * w
				for gx in range(min_x, max_x + 1):
					var dx: float = float(gx) - px
					if dx * dx + dz * dz <= hw_sq:
						river_mask[row_off + gx] = 1
			var cx: int = clampi(int(round(px)), 0, w - 1)
			var cz: int = clampi(int(round(pz)), 0, h - 1)
			river_mask[cz * w + cx] = 1
			# Guarantee 4-connectivity along centerline
			if prev_cx >= 0 and prev_cx != cx and prev_cz != cz:
				river_mask[prev_cz * w + cx] = 1
			prev_cx = cx
			prev_cz = cz


static func _compute_river_distance(river_mask: PackedByteArray, w: int, h: int) -> PackedInt32Array:
	var total: int = w * h
	var dist := PackedInt32Array()
	dist.resize(total)
	dist.fill(999)
	var queue := PackedInt32Array()
	queue.resize(total)
	var q_head: int = 0
	var q_tail: int = 0
	for i in range(total):
		if river_mask[i] == 1:
			dist[i] = 0
			queue[q_tail] = i
			q_tail += 1
	while q_head < q_tail:
		var cur: int = queue[q_head]
		q_head += 1
		var nd: int = dist[cur] + 1
		if nd > 10:
			continue
		var cx: int = cur % w
		@warning_ignore("integer_division")
		var cz: int = cur / w
		if cx > 0 and dist[cur - 1] > nd:
			dist[cur - 1] = nd
			queue[q_tail] = cur - 1
			q_tail += 1
		if cx + 1 < w and dist[cur + 1] > nd:
			dist[cur + 1] = nd
			queue[q_tail] = cur + 1
			q_tail += 1
		if cz > 0 and dist[cur - w] > nd:
			dist[cur - w] = nd
			queue[q_tail] = cur - w
			q_tail += 1
		if cz + 1 < h and dist[cur + w] > nd:
			dist[cur + w] = nd
			queue[q_tail] = cur + w
			q_tail += 1
	return dist


# ------------------------------------------------------------------------------
# Canyon Terrace Morphological Helpers
# ------------------------------------------------------------------------------

static func _is_canyon_interior(biomes: PackedByteArray, gx: int, gz: int, w: int, h: int, pad: int) -> bool:
	for dz in range(-pad, pad + 1):
		var nz: int = gz + dz
		if nz < 0 or nz >= h:
			return false
		var row_off: int = nz * w
		for dx in range(-pad, pad + 1):
			var nx: int = gx + dx
			if nx < 0 or nx >= w:
				return false
			if biomes[row_off + nx] != CityConfigRef.BIOME_CANYON:
				return false
	return true


static func _cell_corners(ch: PackedByteArray, gx: int, gz: int, w: int) -> Vector4i:
	var vw: int = w + 1
	var r0: int = gz * vw + gx
	var r1: int = (gz + 1) * vw + gx
	return Vector4i(int(ch[r0]), int(ch[r0 + 1]), int(ch[r1 + 1]), int(ch[r1]))


static func _cell_base_h(ch: PackedByteArray, gx: int, gz: int, w: int) -> int:
	var c: Vector4i = _cell_corners(ch, gx, gz, w)
	return mini(mini(c.x, c.y), mini(c.z, c.w))


static func _cell_max_h(ch: PackedByteArray, gx: int, gz: int, w: int) -> int:
	var c: Vector4i = _cell_corners(ch, gx, gz, w)
	return maxi(maxi(c.x, c.y), maxi(c.z, c.w))


static func _cell_is_flat(ch: PackedByteArray, gx: int, gz: int, w: int) -> bool:
	var c: Vector4i = _cell_corners(ch, gx, gz, w)
	return c.x == c.y and c.y == c.z and c.z == c.w


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq <= 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _build_corner_height_mesh(
	biomes: PackedByteArray,
	terrain: PackedStringArray,
	river_mask: PackedByteArray,
	river_dist: PackedInt32Array,
	ravine_cells: Array[Vector2i],
	w: int,
	h: int,
	seed_val: int
) -> PackedByteArray:
	var vw: int = w + 1
	var vh: int = h + 1
	var vtotal: int = vw * vh
	var ch := PackedByteArray()
	ch.resize(vtotal)
	ch.fill(1)

	var locked_zero := PackedByteArray()
	locked_zero.resize(vtotal)
	locked_zero.fill(0)

	# Lock all 4 corners of every river cell & dry ravine cell to h = 0
	for gz in range(h):
		var row_off: int = gz * w
		for gx in range(w):
			var idx: int = row_off + gx
			if river_mask[idx] == 1 or terrain[idx] == TERRAIN_RAVINE:
				locked_zero[gz * vw + gx] = 1
				locked_zero[gz * vw + gx + 1] = 1
				locked_zero[(gz + 1) * vw + gx] = 1
				locked_zero[(gz + 1) * vw + gx + 1] = 1
	for rc in ravine_cells:
		if rc.x >= 0 and rc.x < w and rc.y >= 0 and rc.y < h:
			locked_zero[rc.y * vw + rc.x] = 1
			locked_zero[rc.y * vw + rc.x + 1] = 1
			locked_zero[(rc.y + 1) * vw + rc.x] = 1
			locked_zero[(rc.y + 1) * vw + rc.x + 1] = 1

	# Curved, forked, asymmetric Stone Canyon mountain spines (NO ovals or concentric circles!)
	var spines: Array[Array] = [
		# NW Sunspire Mountain Range (curved boomerang + eastern promontory + SW rocky spur)
		[Vector2(52.5, 19.5), Vector2(57.5, 11.0)],
		[Vector2(57.5, 11.0), Vector2(66.5, 9.0)],
		[Vector2(66.5, 9.0),  Vector2(65.5, 17.5)],
		[Vector2(59.0, 14.5), Vector2(55.5, 24.5)],
		# SE Crystalhorn Mountain Range (sweeping crescent + soaring eastern ridge + SW horn)
		[Vector2(71.5, 21.0), Vector2(78.5, 22.5)],
		[Vector2(78.5, 22.5), Vector2(87.5, 21.0)],
		[Vector2(87.5, 21.0), Vector2(88.0, 32.0)],
		[Vector2(88.0, 32.0), Vector2(79.5, 38.0)],
		[Vector2(79.5, 38.0), Vector2(70.5, 33.0)],
		[Vector2(70.5, 33.0), Vector2(73.5, 26.5)],
	]

	# Soaring off-center mountain peaks (rising smoothly to h = 7..8!)
	var peaks: Array[Dictionary] = [
		{"pos": Vector2(57.5, 11.5), "rad": 7.6, "ht": 8.0},
		{"pos": Vector2(65.8, 11.2), "rad": 6.2, "ht": 6.8},
		{"pos": Vector2(84.2, 23.0), "rad": 8.6, "ht": 8.5},
		{"pos": Vector2(82.5, 33.5), "rad": 7.8, "ht": 8.0},
		{"pos": Vector2(74.2, 28.0), "rad": 6.4, "ht": 6.6},
	]

	# Concave eroded amphitheater basins for dramatic curved mountain valleys & flat highland benches
	var bowls: Array[Dictionary] = [
		{"pos": Vector2(61.5, 21.0), "rad": 4.8, "depth": 2.4},
		{"pos": Vector2(79.5, 28.5), "rad": 5.0, "depth": 2.6},
	]

	# Natural flat highland benches carved into mid-slopes so players & fissure/vein-access have crisp level pads
	var benches: Array[Dictionary] = [
		{"pos": Vector2(61.0, 21.5), "rad": 3.4, "target_h": 2.0},
		{"pos": Vector2(56.5, 16.5), "rad": 3.2, "target_h": 3.0},
		{"pos": Vector2(73.5, 23.5), "rad": 3.6, "target_h": 2.0},
		{"pos": Vector2(79.5, 28.5), "rad": 3.8, "target_h": 3.0},
		{"pos": Vector2(81.5, 24.5), "rad": 3.2, "target_h": 4.0},
		{"pos": Vector2(66.0, 30.0), "rad": 3.2, "target_h": 2.0},
		{"pos": Vector2(84.5, 37.5), "rad": 3.2, "target_h": 2.0},
	]

	for vz in range(vh):
		var gz_s: int = clampi(vz, 0, h - 1)
		var row_off: int = vz * vw
		for vx in range(vw):
			var vidx: int = row_off + vx
			if locked_zero[vidx] == 1:
				ch[vidx] = 0
				continue

			var gx_s: int = clampi(vx, 0, w - 1)
			var cell_idx: int = gz_s * w + gx_s
			var b: int = int(biomes[cell_idx])
			var rdist: int = int(river_dist[cell_idx])

			# Keep outer continent rim sleek (h = 1 along edge) so cutaway skirt sits cleanly
			if vx <= 2 or vx >= w - 2 or vz <= 2 or vz >= h - 2:
				ch[vidx] = 1
				continue

			# Founding 32x32 Sunlit Plains heartland (sx in 1..2, sy in 3..4 -> 16..47, 48..79) stays flat h = 1
			if vx >= 15 and vx <= 49 and vz >= 47 and vz <= 81:
				ch[vidx] = 1
				continue

			# River Delta (SE) stays flat h = 1 on sandbanks (h = 0 in braided channels)
			if b == CityConfigRef.BIOME_DELTA:
				ch[vidx] = 1
				continue

			# Near riverbanks stay flat h = 1 so smooth 1->0 riverbanks descend gracefully into water
			if rdist <= 2:
				ch[vidx] = 1
				continue

			if b == CityConfigRef.BIOME_JUNGLE:
				# Gentle organic rolling mossy Jungle knolls (h = 1..3)
				var jn: float = _fbm2(float(vx) * 0.068, float(vz) * 0.068, seed_val + 311)
				var jn2: float = _fbm2(float(vx) * 0.13 + 7.1, float(vz) * 0.13 + 3.9, seed_val + 347)
				var jh: float = 1.0 + maxf(0.0, (jn * 0.72 + jn2 * 0.28 - 0.44) * 5.2)
				# Fade gently back to 1 near Jungle/Plains border
				var border_fade: float = clampf(float(46 - vz) / 6.0, 0.0, 1.0) * clampf(float(46 - vx) / 6.0, 0.0, 1.0)
				ch[vidx] = clampi(int(round(1.0 + (jh - 1.0) * border_fade)), 1, 3)
				continue

			if b == CityConfigRef.BIOME_PLAINS:
				# Gentle pastoral outer Plains rolling knolls (h = 1..2 outside the flat founding 32x32 heartland)
				var pn: float = _fbm2(float(vx) * 0.072, float(vz) * 0.072, seed_val + 389)
				var ph: float = 1.0 + maxf(0.0, (pn - 0.54) * 4.0)
				ch[vidx] = clampi(int(round(ph)), 1, 2)
				continue

			# Stone Canyon (NE): soaring wildly irregular asymmetric mountain ridges (h = 1..8)
			if rdist <= 3:
				ch[vidx] = 1
				continue

			var wx: float = float(vx) + (_fbm2(float(vx) * 0.088, float(vz) * 0.088, seed_val + 17) - 0.5) * 7.5
			var wz: float = float(vz) + (_fbm2(float(vx) * 0.088 + 29.3, float(vz) * 0.088 + 11.7, seed_val + 53) - 0.5) * 7.5
			var wp := Vector2(wx, wz)

			var min_d: float = 999.0
			for seg in spines:
				var d: float = _dist_to_segment(wp, seg[0] as Vector2, seg[1] as Vector2)
				if d < min_d:
					min_d = d

			var ridge_h: float = clampf(1.0 - min_d / 9.2, 0.0, 1.0) * 5.4

			var peak_h: float = 0.0
			for pk in peaks:
				var dp: float = Vector2(float(vx), float(vz)).distance_to(pk["pos"] as Vector2)
				var rad: float = float(pk["rad"])
				if dp < rad:
					var f: float = 1.0 - (dp / rad)
					var ph_val: float = (f * f * (3.0 - 2.0 * f)) * (float(pk["ht"]) - 1.0)
					if ph_val > peak_h:
						peak_h = ph_val

			var bowl_cut: float = 0.0
			for bw in bowls:
				var db: float = wp.distance_to(bw["pos"] as Vector2)
				var brad: float = float(bw["rad"])
				if db < brad:
					var bf: float = 1.0 - (db / brad)
					bowl_cut = maxf(bowl_cut, bf * bf * float(bw["depth"]))

			var n_crag: float = 1.0 - absf(_fbm2(float(vx) * 0.125, float(vz) * 0.125, seed_val + 109) * 2.0 - 1.0)
			var raw_h: float = 1.0 + maxf(ridge_h, peak_h) + (n_crag - 0.45) * 1.65 - bowl_cut

			# Blend flat buildable highland benches cleanly into mid-slopes
			for bn in benches:
				var d_bn: float = Vector2(float(vx), float(vz)).distance_to(bn["pos"] as Vector2)
				var b_rad: float = float(bn["rad"])
				if d_bn < b_rad:
					var bw_f: float = clampf((b_rad - d_bn) / 1.4, 0.0, 1.0)
					raw_h = lerpf(raw_h, float(bn["target_h"]), bw_f)

			# Soft edge fade near Canyon biome boundary so hills sweep naturally down into Jungle & Delta
			var canyon_pad: float = 1.0
			if not _is_canyon_interior(biomes, gx_s, gz_s, w, h, 2):
				canyon_pad = 0.0
			elif not _is_canyon_interior(biomes, gx_s, gz_s, w, h, 4):
				canyon_pad = 0.45
			raw_h = 1.0 + maxf(0.0, raw_h - 1.0) * canyon_pad

			ch[vidx] = clampi(int(round(raw_h)), 1, 8)

	# GOLDEN MATHEMATICAL INVARIANT RELAXATION:
	# Repeatedly clamp every 8-connected vertex pair (sharing any tile edge OR diagonal) so |h(a) - h(b)| <= 1.
	# Monotone downward clamping preserves locked h=0 water/ravines & flat h=1 founding Plains 100% untouched!
	var changed: bool = true
	var passes: int = 0
	while changed and passes < 16:
		changed = false
		passes += 1
		for vz in range(vh):
			var row_off: int = vz * vw
			for vx in range(vw):
				var vidx: int = row_off + vx
				var cur_h: int = int(ch[vidx])
				if cur_h <= 0:
					continue
				var min_nb: int = cur_h
				for dz in range(-1, 2):
					var nz: int = vz + dz
					if nz < 0 or nz >= vh:
						continue
					var n_row: int = nz * vw
					for dx in range(-1, 2):
						if dx == 0 and dz == 0:
							continue
						var nx: int = vx + dx
						if nx < 0 or nx >= vw:
							continue
						var nh: int = int(ch[n_row + nx])
						if nh < min_nb:
							min_nb = nh
				if cur_h > min_nb + 1:
					ch[vidx] = min_nb + 1
					changed = true

	return ch


# ------------------------------------------------------------------------------
# Wall-Mounted Sloped Escarpment Mineral Veins (Coal / Copper / Crystal)
# ------------------------------------------------------------------------------

static func _place_sloped_wall_veins(
	corner_heights: PackedByteArray,
	biomes: PackedByteArray,
	terrain: PackedStringArray,
	w: int,
	h: int,
	seed_val: int,
	aqueduct: Rect2i = Rect2i()
) -> Dictionary:
	var veins: Dictionary = {}

	var low_north_sw: Array[Dictionary] = []
	var low_north_se: Array[Dictionary] = []
	var low_south_sw: Array[Dictionary] = []
	var low_south_se: Array[Dictionary] = []
	var high_flat_sw: Array[Dictionary] = []
	var high_flat_se: Array[Dictionary] = []
	var high_slope_sw: Array[Dictionary] = []
	var high_slope_se: Array[Dictionary] = []

	for gz in range(2, h - 3):
		var row_off: int = gz * w
		for gx in range(44, w - 3):
			if aqueduct.has_area() and aqueduct.grow(1).has_point(Vector2i(gx, gz)):
				continue
			var idx: int = row_off + gx
			if biomes[idx] != CityConfigRef.BIOME_CANYON or terrain[idx] != TERRAIN_CANYON_ROCK:
				continue

			var c: Vector4i = _cell_corners(corner_heights, gx, gz, w)
			var base_h: int = mini(mini(c.x, c.y), mini(c.z, c.w))
			var max_h: int = maxi(maxi(c.x, c.y), maxi(c.z, c.w))
			if max_h <= base_h or base_h < 1:
				continue

			var bN: int = c.x - base_h
			var bE: int = c.y - base_h
			var bS: int = c.z - base_h
			var bW: int = c.w - base_h

			# Occlusion safety: ensure foreground south tiles (gx+1,gz+1) & (gx+2,gz+2) do not rise above this escarpment
			if _cell_max_h(corner_heights, gx + 1, gz + 1, w) > base_h:
				continue
			if _cell_max_h(corner_heights, gx + 2, gz + 2, w) > max_h:
				continue

			# Exposed SW-facing sloped escarpment: slopes down toward SW neighbor (gx, gz + 1)
			var sw_lower_idx: int = (gz + 1) * w + gx
			var sw_lower_base: int = _cell_base_h(corner_heights, gx, gz + 1, w)
			var sw_lower_flat: bool = _cell_is_flat(corner_heights, gx, gz + 1, w)
			var can_sw: bool = (
				bS == 0 and bW == 0 and (bN == 1 or bE == 1)
				and terrain[sw_lower_idx] == TERRAIN_CANYON_ROCK
				and sw_lower_base >= 1
				and max_h > sw_lower_base
				and (sw_lower_flat or base_h >= 2)
			)

			# Exposed SE-facing sloped escarpment: slopes down toward SE neighbor (gx + 1, gz)
			var se_lower_idx: int = gz * w + (gx + 1)
			var se_lower_base: int = _cell_base_h(corner_heights, gx + 1, gz, w)
			var se_lower_flat: bool = _cell_is_flat(corner_heights, gx + 1, gz, w)
			var can_se: bool = (
				bS == 0 and bE == 0 and (bN == 1 or bW == 1)
				and terrain[se_lower_idx] == TERRAIN_CANYON_ROCK
				and se_lower_base >= 1
				and max_h > se_lower_base
				and (se_lower_flat or base_h >= 2)
			)

			if can_sw and can_se:
				if (_hash_u32(gx, gz, seed_val + 13) & 1) == 0:
					can_se = false
				else:
					can_sw = false

			if can_sw:
				var rec_sw := {
					"cell": Vector2i(gx, gz),
					"face": "sw",
					"elev": base_h,
					"max_elev": max_h,
					"flat_access": sw_lower_flat,
					"sort_key": _hash_u32(gx, gz, seed_val + 29) - (max_h * 0x20000),
				}
				if base_h <= 1:
					if gz < 36:
						low_north_sw.append(rec_sw)
					else:
						low_south_sw.append(rec_sw)
				elif sw_lower_flat:
					high_flat_sw.append(rec_sw)
				else:
					high_slope_sw.append(rec_sw)
			if can_se:
				var rec_se := {
					"cell": Vector2i(gx, gz),
					"face": "se",
					"elev": base_h,
					"max_elev": max_h,
					"flat_access": se_lower_flat,
					"sort_key": _hash_u32(gx, gz, seed_val + 47) - (max_h * 0x20000),
				}
				if base_h <= 1:
					if gz < 36:
						low_north_se.append(rec_se)
					else:
						low_south_se.append(rec_se)
				elif se_lower_flat:
					high_flat_se.append(rec_se)
				else:
					high_slope_se.append(rec_se)

	_sort_vein_candidates(low_north_sw)
	_sort_vein_candidates(low_north_se)
	_sort_vein_candidates(low_south_sw)
	_sort_vein_candidates(low_south_se)
	_sort_vein_candidates(high_flat_sw)
	_sort_vein_candidates(high_flat_se)
	_sort_vein_candidates(high_slope_sw)
	_sort_vein_candidates(high_slope_se)

	var placed_cells: Array[Vector2i] = []
	var used_access: Dictionary = {}

	var low_north_pool: Array[Dictionary] = _interleave_pools(low_north_sw, low_north_se)
	var low_south_pool: Array[Dictionary] = _interleave_pools(low_south_sw, low_south_se)
	var high_flat_pool: Array[Dictionary] = _interleave_pools(high_flat_sw, high_flat_se)
	var high_slope_pool: Array[Dictionary] = _interleave_pools(high_slope_sw, high_slope_se)

	# Partition upper/mid hillside sloped candidates cleanly so Crystal prefers soaring peaks (h>=4)
	# while Coal & Copper scatter organically across mid/upper slopes (h=2..5) — ZERO riverbank conga lines!
	var crystal_slope_pool: Array[Dictionary] = []
	var mid_slope_pool: Array[Dictionary] = []
	for cand in high_slope_pool:
		if int(cand["elev"]) >= 4:
			crystal_slope_pool.append(cand)
		else:
			mid_slope_pool.append(cand)

	# 1. Rare Crystal veins (target 11): soaring high mountain benches & upper ridges (h=3..7)
	_select_veins_from_pool(veins, placed_cells, used_access, high_flat_pool, CityConfigRef.MINERAL_CRYSTAL, 5, 6, true)
	_select_veins_from_pool(veins, placed_cells, used_access, crystal_slope_pool, CityConfigRef.MINERAL_CRYSTAL, 6, 6, true)

	# 2. Verdigris Copper veins (target 14): scattered across mid/upper benches, hillside flanks & sparse foothills
	_select_veins_from_pool(veins, placed_cells, used_access, high_flat_pool, CityConfigRef.MINERAL_COPPER, 4, 5, true)
	_select_veins_from_pool(veins, placed_cells, used_access, mid_slope_pool, CityConfigRef.MINERAL_COPPER, 7, 5, true)
	_select_veins_from_pool(veins, placed_cells, used_access, low_north_pool, CityConfigRef.MINERAL_COPPER, 1, 9, true)
	_select_veins_from_pool(veins, placed_cells, used_access, low_south_pool, CityConfigRef.MINERAL_COPPER, 2, 9, true)

	# 3. Anthracite Coal veins (target 15): scattered across mid hillside slopes, highland benches & sparse foothills
	# Hard-cap north river bank (low_north) to <= 3 total veins & south foothill rim (low_south) to <= 4 total veins!
	_select_veins_from_pool(veins, placed_cells, used_access, high_flat_pool, CityConfigRef.MINERAL_COAL, 4, 5, true)
	_select_veins_from_pool(veins, placed_cells, used_access, mid_slope_pool, CityConfigRef.MINERAL_COAL, 7, 5, true)
	_select_veins_from_pool(veins, placed_cells, used_access, low_north_pool, CityConfigRef.MINERAL_COAL, 2, 9, true)
	_select_veins_from_pool(veins, placed_cells, used_access, low_south_pool, CityConfigRef.MINERAL_COAL, 2, 9, true)

	# Hillside-only organic fallback passes (NEVER dumps extra veins onto the riverbank conga line!)
	var counts := _count_veins_by_kind(veins)
	if int(counts.get("crystal", 0)) < 11:
		_select_veins_from_pool(veins, placed_cells, used_access, crystal_slope_pool, CityConfigRef.MINERAL_CRYSTAL, 11 - int(counts.get("crystal", 0)), 4, true)
		counts = _count_veins_by_kind(veins)
		if int(counts.get("crystal", 0)) < 11:
			_select_veins_from_pool(veins, placed_cells, used_access, high_slope_pool, CityConfigRef.MINERAL_CRYSTAL, 11 - int(counts.get("crystal", 0)), 4, false)
	counts = _count_veins_by_kind(veins)
	if int(counts.get("copper", 0)) < 14:
		_select_veins_from_pool(veins, placed_cells, used_access, mid_slope_pool, CityConfigRef.MINERAL_COPPER, 14 - int(counts.get("copper", 0)), 4, true)
		counts = _count_veins_by_kind(veins)
		if int(counts.get("copper", 0)) < 14:
			_select_veins_from_pool(veins, placed_cells, used_access, high_slope_pool, CityConfigRef.MINERAL_COPPER, 14 - int(counts.get("copper", 0)), 4, false)
	counts = _count_veins_by_kind(veins)
	if int(counts.get("coal", 0)) < 15:
		_select_veins_from_pool(veins, placed_cells, used_access, mid_slope_pool, CityConfigRef.MINERAL_COAL, 15 - int(counts.get("coal", 0)), 4, true)
		counts = _count_veins_by_kind(veins)
		if int(counts.get("coal", 0)) < 15:
			_select_veins_from_pool(veins, placed_cells, used_access, high_slope_pool, CityConfigRef.MINERAL_COAL, 15 - int(counts.get("coal", 0)), 4, false)
		counts = _count_veins_by_kind(veins)
		if int(counts.get("coal", 0)) < 15:
			_select_veins_from_pool(veins, placed_cells, used_access, high_flat_pool, CityConfigRef.MINERAL_COAL, 15 - int(counts.get("coal", 0)), 4, false)

	return veins


static func _sort_vein_candidates(arr: Array[Dictionary]) -> void:
	arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ka: int = int(a["sort_key"])
		var kb: int = int(b["sort_key"])
		if ka != kb:
			return ka < kb
		var ca: Vector2i = a["cell"] as Vector2i
		var cb: Vector2i = b["cell"] as Vector2i
		if ca.y != cb.y:
			return ca.y < cb.y
		return ca.x < cb.x
	)


static func _interleave_pools(a: Array[Dictionary], b: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n: int = maxi(a.size(), b.size())
	for i in range(n):
		if i < a.size():
			out.append(a[i])
		if i < b.size():
			out.append(b[i])
	return out


static func _select_veins_from_pool(
	veins: Dictionary,
	placed_cells: Array[Vector2i],
	used_access: Dictionary,
	pool: Array[Dictionary],
	kind: String,
	want: int,
	min_spacing: int,
	anti_line: bool = false
) -> void:
	if want <= 0:
		return
	var meta: Dictionary = CityConfigRef.get_wall_mineral_meta(kind)
	var max_amt: int = int(meta.get("default_vein_amount", 1000))
	var added: int = 0
	for cand in pool:
		if added >= want:
			break
		var cell: Vector2i = cand["cell"] as Vector2i
		if veins.has(cell):
			continue
		var face: String = str(cand["face"])
		var access := Vector2i(cell.x, cell.y + 1) if face == "sw" else Vector2i(cell.x + 1, cell.y)
		if used_access.has(access):
			continue
		var too_close: bool = false
		var cur_iso_y: int = cell.x + cell.y
		var cur_iso_x: int = cell.x - cell.y
		for p in placed_cells:
			var dx: int = absi(cell.x - p.x)
			var dz: int = absi(cell.y - p.y)
			if dx + dz < min_spacing:
				too_close = true
				break
			# Break up BOTH grid-aligned rows AND isometric horizontal screen-rows (gx + gz == const)!
			if anti_line:
				var d_iso_y: int = absi(cur_iso_y - (p.x + p.y))
				var d_iso_x: int = absi(cur_iso_x - (p.x - p.y))
				if (dz == 0 and dx <= 7) or (dx == 0 and dz <= 7) or (d_iso_y <= 1 and d_iso_x <= 10):
					too_close = true
					break
		if too_close:
			continue
		veins[cell] = {
			"kind": kind,
			"face": face,
			"elev": int(cand["elev"]),
			"remaining": max_amt,
			"max_amount": max_amt,
		}
		placed_cells.append(cell)
		used_access[access] = true
		added += 1


static func _count_veins_by_kind(veins: Dictionary) -> Dictionary:
	var counts: Dictionary = {"coal": 0, "copper": 0, "crystal": 0}
	for k in veins:
		var rec: Dictionary = veins[k]
		var kind: String = str(rec.get("kind", ""))
		counts[kind] = int(counts.get(kind, 0)) + 1
	return counts


# ------------------------------------------------------------------------------
# 6x6 Territory Sectors
# ------------------------------------------------------------------------------

static func _build_sectors(
	biomes: PackedByteArray,
	elevation: PackedByteArray,
	wall_veins: Dictionary,
	w: int,
	h: int,
	ssize: int = CityConfigRef.SECTOR_SIZE
) -> Dictionary:
	var cols: int = CityConfigRef.SECTOR_COLS
	var rows: int = CityConfigRef.SECTOR_ROWS
	var total_sectors: int = cols * rows

	var unlocked := PackedByteArray()
	unlocked.resize(total_sectors)
	unlocked.fill(0)

	var specs: Array[Dictionary] = []
	specs.resize(total_sectors)

	for sy in range(rows):
		for sx in range(cols):
			var s_idx: int = sy * cols + sx
			var is_default: bool = (sx == 1 or sx == 2) and (sy == 3 or sy == 4)
			unlocked[s_idx] = 1 if is_default else 0

			# Tally dominant biome, max elevation & vein count in this 16x16 sector
			var b_counts: Array[int] = [0, 0, 0, 0]
			var max_e: int = 0
			var vein_count: int = 0
			var x0: int = sx * ssize
			var z0: int = sy * ssize
			for gz in range(z0, mini(h, z0 + ssize)):
				var row_off: int = gz * w
				for gx in range(x0, mini(w, x0 + ssize)):
					var idx: int = row_off + gx
					var b: int = int(biomes[idx])
					if b >= 0 and b < 4:
						b_counts[b] += 1
					var e: int = int(elevation[idx])
					if e > max_e:
						max_e = e
					if wall_veins.has(Vector2i(gx, gz)):
						vein_count += 1

			var dom_biome: int = 0
			var dom_count: int = -1
			for bi in range(4):
				if b_counts[bi] > dom_count:
					dom_count = b_counts[bi]
					dom_biome = bi
			if is_default:
				dom_biome = CityConfigRef.BIOME_PLAINS

			# Distance from starting 2x2 box (sx in 1..2, sy in 3..4)
			var dx: int = maxi(0, maxi(1 - sx, sx - 2))
			var dy: int = maxi(0, maxi(3 - sy, sy - 4))
			var ring: int = maxi(dx, dy)
			var mdist: int = dx + dy

			var coin_cost: int = 0
			var min_era: int = 1
			if not is_default:
				if ring == 1:
					match dom_biome:
						CityConfigRef.BIOME_PLAINS:
							min_era = 1
							coin_cost = 80 + mdist * 25
						CityConfigRef.BIOME_DELTA:
							min_era = 1 if mdist == 1 else 2
							coin_cost = 105 + mdist * 30
						CityConfigRef.BIOME_JUNGLE:
							min_era = 1 if mdist == 1 else 2
							coin_cost = 110 + mdist * 30
						_:
							min_era = 2
							coin_cost = 175 + mdist * 35
				elif ring == 2:
					if dom_biome == CityConfigRef.BIOME_CANYON:
						min_era = 3 if max_e >= 3 else 2
						coin_cost = 250 + mdist * 50 + (40 if max_e >= 3 else 0)
					else:
						min_era = 2
						coin_cost = 175 + mdist * 40
				else:
					min_era = 3
					if dom_biome == CityConfigRef.BIOME_CANYON and max_e >= 3:
						coin_cost = 410 + mdist * 60
					else:
						coin_cost = 310 + mdist * 50

			var s_name: String = SECTOR_NAMES[s_idx] if s_idx < SECTOR_NAMES.size() else ("Sector %d-%d" % [sx, sy])
			specs[s_idx] = {
				"sx": sx,
				"sy": sy,
				"index": s_idx,
				"biome": dom_biome,
				"biome_name": CityConfigRef.get_biome_name(dom_biome),
				"name": s_name,
				"coin_cost": coin_cost,
				"min_era": min_era,
				"max_elev": max_e,
				"wall_vein_count": vein_count,
				"unlocked_by_default": is_default,
			}

	return {
		"unlocked_sectors": unlocked,
		"sector_specs": specs,
	}


# ------------------------------------------------------------------------------
# Trees & Surface Mineral Deposit Seeding
# ------------------------------------------------------------------------------

static func _seed_trees_and_deposits(
	biomes: PackedByteArray,
	corner_heights: PackedByteArray,
	elevation: PackedByteArray,
	terrain: PackedStringArray,
	cliff_ramps: Dictionary,
	wall_veins: Dictionary,
	hill_cells: Dictionary,
	fissure_cells: Dictionary,
	rock_props: Dictionary,
	surface_minerals: Dictionary,
	landmark_reserved: Dictionary,
	hamlet_center: Vector2i,
	w: int,
	h: int,
	seed_val: int,
	woodland: Array[Dictionary] = []
) -> Dictionary:
	var blocked: Dictionary = {}

	# Reserve generous founding hamlet meadow clearing
	for dz in range(-6, 7):
		for dx in range(-6, 7):
			blocked[Vector2i(hamlet_center.x + dx, hamlet_center.y + dz)] = true

	# Reserve ramps + 1-tile approaches
	for rk in cliff_ramps:
		var rv: Vector2i = rk as Vector2i
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				blocked[Vector2i(rv.x + dx, rv.y + dz)] = true

	# Reserve wall veins + lower-floor bore-rig access tiles + 1-tile clearance
	for vk in wall_veins:
		var vv: Vector2i = vk as Vector2i
		var rec: Dictionary = wall_veins[vk]
		var face: String = str(rec.get("face", ""))
		blocked[vv] = true
		var access := Vector2i(vv.x, vv.y + 1) if face == "sw" else Vector2i(vv.x + 1, vv.y)
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				blocked[Vector2i(access.x + dx, access.y + dz)] = true

	# Reserve large canyon hills, large canyon fissures, canyon rock props & surface mineral outcrops
	for hk in hill_cells:
		blocked[hk as Vector2i] = true
	for fk in fissure_cells:
		blocked[fk as Vector2i] = true
	for pk in rock_props:
		blocked[pk as Vector2i] = true
	for mk in surface_minerals:
		blocked[mk as Vector2i] = true
	for lmk in landmark_reserved:
		blocked[lmk as Vector2i] = true

	var trees: Array[Dictionary] = []
	var deposits: Array[Dictionary] = []

	# Protected Founding Oak right beside hamlet plaza
	var oak_cell := Vector2i(hamlet_center.x + 1, hamlet_center.y - 2)
	trees.append({
		"gx": oak_cell.x,
		"gz": oak_cell.y,
		"biome": CityConfigRef.BIOME_PLAINS,
		"scale": 1.0,
		"rot_deg": -18.0,
		"protected": true,
	})
	blocked[oak_cell] = true

	# Curated starter surface stone & iron seams in unlocked Plains heartland + across biomes
	var candidate_deposits: Array[Dictionary] = [
		{"cell": Vector2i(21, 54), "kind": DEPOSIT_STONE},
		{"cell": Vector2i(34, 72), "kind": DEPOSIT_STONE},
		{"cell": Vector2i(20, 74), "kind": DEPOSIT_IRON},
		{"cell": Vector2i(10, 62), "kind": DEPOSIT_STONE},
		{"cell": Vector2i(12, 82), "kind": DEPOSIT_IRON},
		{"cell": Vector2i(28, 34), "kind": DEPOSIT_STONE},
		{"cell": Vector2i(16, 20), "kind": DEPOSIT_IRON},
		{"cell": Vector2i(53, 46), "kind": DEPOSIT_STONE},
		{"cell": Vector2i(66, 36), "kind": DEPOSIT_IRON},
		{"cell": Vector2i(84, 52), "kind": DEPOSIT_STONE},
	]
	if w == Atlantic.W:
		candidate_deposits = Atlantic.seams(terrain, corner_heights, blocked)
	for dep in candidate_deposits:
		var c: Vector2i = dep["cell"] as Vector2i
		if c.x < 1 or c.x >= w - 1 or c.y < 1 or c.y >= h - 1:
			continue
		if blocked.has(c):
			continue
		var idx: int = c.y * w + c.x
		var t: String = terrain[idx]
		if t == TERRAIN_RIVER or t == TERRAIN_BANK or t == TERRAIN_CLIFF_RAMP or t == TERRAIN_RAVINE:
			continue
		if int(elevation[idx]) < 1:
			continue
		deposits.append({
			"gx": c.x,
			"gz": c.y,
			"kind": str(dep["kind"]),
			"remaining": DEFAULT_DEPOSIT_AMOUNT,
			"max_amount": DEFAULT_DEPOSIT_AMOUNT,
		})
		blocked[c] = true

	# Deposits follow the finished geology. Keep the native woodland, including
	# the original order, size, orientation and protection of each tree.
	if not woodland.is_empty():
		return {"trees_seed_cells": woodland, "deposits_seed_cells": deposits}

	# Natural woodland groves scaled by biome
	for gz in range(2, h - 2):
		var row_off: int = gz * w
		for gx in range(2, w - 2):
			var cell := Vector2i(gx, gz)
			if blocked.has(cell):
				continue
			var idx: int = row_off + gx
			var t: String = terrain[idx]
			if t == TERRAIN_RIVER or t == TERRAIN_BANK or t == TERRAIN_CLIFF_RAMP or t == TERRAIN_RAVINE:
				continue
			var e: int = int(elevation[idx])
			if e < 1:
				continue
			# On Stone Canyon keep trees sparse on flat lower benches; in rolling Jungle/Plains allow soft slopes
			var b: int = int(biomes[idx])
			if b == CityConfigRef.BIOME_CANYON and (not _cell_is_flat(corner_heights, gx, gz, w) or e > 2):
				continue
			# Checkerboard-soft spacing so groves never seal off 1-tile walking corridors
			var grove_n: float = _fbm2(float(gx) * 0.14, float(gz) * 0.14, seed_val + 61)
			var pick_r: float = _hash_f01(gx, gz, seed_val + 199)
			var place_tree: bool = false
			match b:
				CityConfigRef.BIOME_JUNGLE:
					if ((gx + gz) & 1) == 0 and grove_n > 0.36 and pick_r < 0.44:
						place_tree = true
				CityConfigRef.BIOME_PLAINS:
					if ((gx + gz) & 1) == 0 and grove_n > 0.54 and pick_r < 0.22:
						place_tree = true
				CityConfigRef.BIOME_DELTA:
					if ((gx + gz) & 1) == 0 and grove_n > 0.62 and pick_r < 0.14:
						place_tree = true
				CityConfigRef.BIOME_CANYON:
					if ((gx + gz) & 1) == 0 and grove_n > 0.72 and pick_r < 0.08:
						place_tree = true
			if place_tree:
				var h1: float = _hash_f01(gx, gz, seed_val + 311)
				var h2: float = _hash_f01(gx, gz, seed_val + 419)
				trees.append({
					"gx": gx,
					"gz": gz,
					"biome": b,
					"scale": lerpf(0.84, 1.12, h1),
					"rot_deg": h2 * 360.0,
					"protected": false,
				})

	return {
		"trees_seed_cells": trees,
		"deposits_seed_cells": deposits,
	}


# ------------------------------------------------------------------------------
# Dry Sloped V-Shaped Canyon Ravines (TERRAIN_RAVINE, h=0 chasm floor)
# ------------------------------------------------------------------------------

static func _carve_sloped_canyon_ravines(
	biomes: PackedByteArray,
	terrain: PackedStringArray,
	river_dist: PackedInt32Array,
	w: int,
	h: int,
	seed_val: int
) -> Array[Vector2i]:
	var carved_set: Dictionary = {}
	var carved_list: Array[Vector2i] = []

	var j_a: int = int(_hash_u32(19, 37, seed_val) % 3) - 1
	var j_b: int = int(_hash_u32(43, 71, seed_val) % 3) - 1
	var j_c: int = int(_hash_u32(83, 107, seed_val) % 3) - 1

	# Ravine 1: Ochre Dry Wash (NE canyon gorge; jagged variable-width 1->3->1 V-chasm with dead-end eastern fork)
	var r1_pts: Array[Vector2i] = [
		Vector2i(85 + j_b, 5),
		Vector2i(86 + j_b, 5),
		Vector2i(86 + j_b, 6),
		Vector2i(87 + j_b, 6),
		Vector2i(86 + j_b, 7),
		Vector2i(87 + j_b, 7),
		Vector2i(88 + j_b, 7),
		Vector2i(89 + j_b, 7),
		Vector2i(90 + j_b, 7),
		Vector2i(90 + j_b, 8),
		Vector2i(87 + j_b, 8),
		Vector2i(87 + j_b, 9),
		Vector2i(88 + j_b, 9),
		Vector2i(88 + j_b, 10),
		Vector2i(89 + j_b, 10),
		Vector2i(89 + j_b, 11),
		Vector2i(88 + j_b, 11),
		Vector2i(88 + j_b, 12),
		Vector2i(87 + j_b, 12),
		Vector2i(87 + j_b, 13),
	]
	_try_carve_sloped_ravine_stroke(r1_pts, biomes, terrain, river_dist, w, h, carved_set, carved_list)

	# Ravine 2: Crystal Saddle Chasm (winding irregular dry V-gorge slicing between northern gorge & Crystalhorn flank)
	var r2_pts: Array[Vector2i] = [
		Vector2i(73, 17 + j_a),
		Vector2i(74, 17 + j_a),
		Vector2i(74, 18 + j_a),
		Vector2i(75, 18 + j_a),
		Vector2i(76, 18 + j_a),
		Vector2i(75, 19 + j_a),
		Vector2i(76, 19 + j_a),
		Vector2i(77, 18 + j_a),
		Vector2i(78, 18 + j_a),
		Vector2i(78, 17 + j_a),
		Vector2i(79, 17 + j_a),
		Vector2i(79, 18 + j_a),
		Vector2i(80, 18 + j_a),
		Vector2i(80, 19 + j_a),
	]
	_try_carve_sloped_ravine_stroke(r2_pts, biomes, terrain, river_dist, w, h, carved_set, carved_list)

	# Ravine 3: West Gorge Dry Fault (uneven branching dry wash west of Canyon Gorge)
	var r3_pts: Array[Vector2i] = [
		Vector2i(50 + j_c, 28),
		Vector2i(51 + j_c, 28),
		Vector2i(51 + j_c, 29),
		Vector2i(52 + j_c, 29),
		Vector2i(53 + j_c, 29),
		Vector2i(51 + j_c, 30),
		Vector2i(52 + j_c, 30),
		Vector2i(52 + j_c, 31),
		Vector2i(53 + j_c, 31),
		Vector2i(54 + j_c, 31),
		Vector2i(54 + j_c, 32),
	]
	_try_carve_sloped_ravine_stroke(r3_pts, biomes, terrain, river_dist, w, h, carved_set, carved_list)

	return carved_list


static func _try_carve_sloped_ravine_stroke(
	pts: Array[Vector2i],
	biomes: PackedByteArray,
	terrain: PackedStringArray,
	river_dist: PackedInt32Array,
	w: int,
	h: int,
	carved_set: Dictionary,
	carved_list: Array[Vector2i]
) -> void:
	for p in pts:
		var gx: int = p.x
		var gz: int = p.y
		if gx < 4 or gx >= w - 4 or gz < 4 or gz >= h - 4:
			continue
		if carved_set.has(p):
			continue
		var idx: int = gz * w + gx
		if biomes[idx] != CityConfigRef.BIOME_CANYON:
			continue
		if terrain[idx] != TERRAIN_CANYON_ROCK:
			continue
		if river_dist[idx] < 4:
			continue
		terrain[idx] = TERRAIN_RAVINE
		carved_set[p] = true
		carved_list.append(p)


# ------------------------------------------------------------------------------
# First-Class Rocky Geology Props, Hills, Large Fissures & Protruding Surface Minerals
# ------------------------------------------------------------------------------

static func _place_canyon_rock_and_mineral_props(
	biomes: PackedByteArray,
	corner_heights: PackedByteArray,
	elevation: PackedByteArray,
	terrain: PackedStringArray,
	cliff_ramps: Dictionary,
	wall_veins: Dictionary,
	ravine_cells: Array[Vector2i],
	hamlet_center: Vector2i,
	w: int,
	h: int,
	seed_val: int,
	aqueduct: Rect2i = Rect2i()
) -> Dictionary:
	var canyon_hills: Array[Dictionary] = []
	var hill_cells: Dictionary = {}
	var canyon_fissures: Array[Dictionary] = []
	var fissure_cells: Dictionary = {}
	var rock_props: Dictionary = {}
	var surface_minerals: Dictionary = {}
	var reserved: Dictionary = {}
	if aqueduct.has_area():
		for tile in Sites._cells(aqueduct.grow(1)): reserved[tile] = true

	# Reserve founding hamlet
	for dz in range(-7, 8):
		for dx in range(-7, 8):
			reserved[Vector2i(hamlet_center.x + dx, hamlet_center.y + dz)] = true

	# Reserve ramps + generous 2-tile landings so stairs are never obstructed
	for rk in cliff_ramps:
		var rv: Vector2i = rk as Vector2i
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				reserved[Vector2i(rv.x + dx, rv.y + dz)] = true

	# Reserve wall veins + front visibility apron + lower-floor access clearance
	for vk in wall_veins:
		var vv: Vector2i = vk as Vector2i
		var rec: Dictionary = wall_veins[vk]
		var face: String = str(rec.get("face", ""))
		var access := Vector2i(vv.x, vv.y + 1) if face == "sw" else Vector2i(vv.x + 1, vv.y)
		# Keep the crest immediately uphill of buried copper free of
		# freestanding rocks. The opposite side stays clear for the rig.
		if aqueduct.has_area() and rec.kind == CityConfigRef.MINERAL_COPPER:
			reserved[vv - (access - vv) * 2] = true
		for dz in range(-1, 3):
			for dx in range(-1, 3):
				reserved[Vector2i(vv.x + dx, vv.y + dz)] = true
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				reserved[Vector2i(access.x + dx, access.y + dz)] = true

	# Reserve clean open buildable pockets on terraces & gorge floor
	var open_pockets: Array[Vector2i] = [
		Vector2i(58, 13), # Sunspire elev 3 buildable pocket
		Vector2i(62, 22), # Sunspire elev 2 buildable pocket
		Vector2i(78, 28), # Crystal Ridge elev 3 buildable pocket
		Vector2i(73, 24), # Crystal Ridge elev 2 buildable pocket
		Vector2i(63, 32), # Canyon gorge floor landing
	]
	for pc in open_pockets:
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				reserved[Vector2i(pc.x + dx, pc.y + dz)] = true

	# Reserve one flat single-sector 4x4 sanctuary terrace for the monumental Canyon Aqueduct landmark (AB-028)
	var aq_pad := _find_canyon_aqueduct_4x4_pad(biomes, corner_heights, elevation, terrain, reserved, w, h)
	if aq_pad.x >= 0:
		for dz in range(-1, 5):
			for dx in range(-1, 5):
				reserved[Vector2i(aq_pad.x + dx, aq_pad.y + dz)] = true

	# 0. Place 8 LARGE irregular multi-tile 2x2 tectonic canyon fissures (props_canyon_fissures.png cols 0..3)
	# Guaranteed flat same-elevation 2x2 footprints (with 1-tile flat sandstone collar so 64x64 sprites never
	# hang over cliff rims), featuring all 4 variants prominently in the primary Canyon hero area + across tiers.
	var next_fissure_id: int = 1
	var placed_fissure_origins: Array[Vector2i] = []
	var fissure_clearance_2: Dictionary = {} # 2-tile Chebyshev buffer (|dx|<=2,|dz|<=2) around every fissure cell
	var hero_fissure_targets: Array[Dictionary] = [
		{"target": Vector2i(76, 6),  "col": 0, "want_elev": 1}, # NE Canyon floor hero view (S-curve fault)
		{"target": Vector2i(83, 14), "col": 1, "want_elev": 1}, # East Canyon floor hero view (Y-branch split)
		{"target": Vector2i(79, 28), "col": 2, "want_elev": 3}, # Crystalhorn highland bench (Z-crevasse)
		{"target": Vector2i(73, 23), "col": 3, "want_elev": 2}, # Crystalhorn lower bench (star sink-rift)
		{"target": Vector2i(61, 21), "col": 2, "want_elev": 2}, # Sunspire amphitheater bench (Z-crevasse)
		{"target": Vector2i(66, 30), "col": 0, "want_elev": 2}, # Crystalhorn west bench (S-curve fault)
		{"target": Vector2i(84, 37), "col": 1, "want_elev": 2}, # Crystalhorn SE bench (Y-branch split)
		{"target": Vector2i(57, 36), "col": 3, "want_elev": 1}, # Lower Gorge Canyon floor (star sink-rift)
	]
	var f_jitter_x: int = int(_hash_u32(131, 257, seed_val) % 3) - 1
	var f_jitter_z: int = int(_hash_u32(313, 419, seed_val) % 3) - 1
	for spec in hero_fissure_targets:
		var base_t: Vector2i = spec["target"] as Vector2i
		var want_col: int = int(spec["col"])
		var want_e: int = int(spec["want_elev"])
		var best_origin := _find_flat_2x2_fissure_origin(
			Vector2i(base_t.x + f_jitter_x, base_t.y + f_jitter_z),
			want_e, 8, biomes, corner_heights, elevation, terrain, reserved, placed_fissure_origins, w, h
		)
		if best_origin.x < 0:
			best_origin = _find_flat_2x2_fissure_origin(
				base_t, -1, 14, biomes, corner_heights, elevation, terrain, reserved, placed_fissure_origins, w, h
			)
		if best_origin.x < 0:
			best_origin = _find_flat_2x2_fissure_origin(
				base_t, -1, 44, biomes, corner_heights, elevation, terrain, reserved, placed_fissure_origins, w, h
			)
		if best_origin.x >= 0:
			var fe: int = _cell_base_h(corner_heights, best_origin.x, best_origin.y, w)
			var fcells: Array[Vector2i] = [
				Vector2i(best_origin.x, best_origin.y),
				Vector2i(best_origin.x + 1, best_origin.y),
				Vector2i(best_origin.x, best_origin.y + 1),
				Vector2i(best_origin.x + 1, best_origin.y + 1),
			]
			var frec: Dictionary = {
				"id": next_fissure_id,
				"gx": best_origin.x,
				"gz": best_origin.y,
				"w": 2,
				"h": 2,
				"col": want_col,
				"elev": fe,
				"cells": fcells,
			}
			canyon_fissures.append(frec)
			for fc in fcells:
				fissure_cells[fc] = frec
			placed_fissure_origins.append(best_origin)
			next_fissure_id += 1
			# Reserve 1-tile sandstone collar around the 2x2 fissure for general props/minerals,
			# AND a strict 2-tile Chebyshev clearing (|dx|<=2, |dz|<=2 from every fissure cell) for canyon_hills & tall rock props!
			for dz in range(-1, 3):
				for dx in range(-1, 3):
					reserved[Vector2i(best_origin.x + dx, best_origin.y + dz)] = true
			for dz in range(-2, 4):
				for dx in range(-2, 4):
					fissure_clearance_2[Vector2i(best_origin.x + dx, best_origin.y + dz)] = true

	# 0b. Place 14..18 LARGE irregular 2x2 sculptural Mountain Peak Crowns (col 0 & 3) on soaring h=4..8
	# crests and Sweeping SW/SE Cliff Massif Buttresses (col 1 & 2) on steep mountain ridge flanks!
	var next_hill_id: int = 1
	var placed_hill_origins: Array[Vector2i] = []
	var summit_cands: Array[Dictionary] = []
	var buttress_sw_cands: Array[Dictionary] = []
	var buttress_se_cands: Array[Dictionary] = []

	for gz in range(4, h - 5):
		for gx in range(45, w - 5):
			var base_e: int = _cell_base_h(corner_heights, gx, gz, w)
			var max_e: int = _cell_max_h(corner_heights, gx, gz, w)
			if max_e < 2:
				continue
			# Verify all 4 footprint tiles are unobstructed BIOME_CANYON rock (smoothly sloped or flat, never ravine)
			var ok: bool = true
			var min_fp_h: int = 99
			var max_fp_h: int = 0
			for dz in range(2):
				var nz: int = gz + dz
				var row_off: int = nz * w
				for dx in range(2):
					var nx: int = gx + dx
					var nidx: int = row_off + nx
					var nc := Vector2i(nx, nz)
					if biomes[nidx] != CityConfigRef.BIOME_CANYON or terrain[nidx] != TERRAIN_CANYON_ROCK or reserved.has(nc) or fissure_cells.has(nc) or fissure_clearance_2.has(nc):
						ok = false
						break
					var cb: int = _cell_base_h(corner_heights, nx, nz, w)
					var cm: int = _cell_max_h(corner_heights, nx, nz, w)
					if cb < 1:
						ok = false
						break
					min_fp_h = mini(min_fp_h, cb)
					max_fp_h = maxi(max_fp_h, cm)
				if not ok:
					break
			if not ok:
				continue

			# Summit crown candidates on soaring mountain crests (h = 4..8, strongly preferring highest h=6..8 peaks!)
			if max_fp_h >= 4 and (max_fp_h - min_fp_h) <= 2:
				var skey: int = _hash_u32(gx, gz, seed_val + 701) - (max_fp_h * 0x100000)
				summit_cands.append({"cell": Vector2i(gx, gz), "elev": base_e, "sort_key": skey})

			# Sweeping SW sloped flank buttress candidates (col 1): tile slopes down toward SW (+z)
			var c0: Vector4i = _cell_corners(corner_heights, gx, gz, w)
			var bN0: int = c0.x - base_e
			var bE0: int = c0.y - base_e
			var bS0: int = c0.z - base_e
			var bW0: int = c0.w - base_e
			if max_fp_h >= 2 and bS0 == 0 and bW0 == 0 and (bN0 == 1 or bE0 == 1):
				buttress_sw_cands.append({"cell": Vector2i(gx, gz), "elev": base_e, "sort_key": _hash_u32(gx, gz, seed_val + 733) - (max_fp_h * 0x40000)})

			# Sweeping SE sloped flank buttress candidates (col 2): tile slopes down toward SE (+x)
			if max_fp_h >= 2 and bS0 == 0 and bE0 == 0 and (bN0 == 1 or bW0 == 1):
				buttress_se_cands.append({"cell": Vector2i(gx, gz), "elev": base_e, "sort_key": _hash_u32(gx, gz, seed_val + 761) - (max_fp_h * 0x40000)})

	_sort_vein_candidates(summit_cands)
	_sort_vein_candidates(buttress_sw_cands)
	_sort_vein_candidates(buttress_se_cands)

	# Place 8 soaring summit peaks (4x col 0 Jagged Peak Crown + 4x col 3 Monumental Twin-Crag Massif)
	var summits_placed: int = 0
	for cand in summit_cands:
		if summits_placed >= 8:
			break
		var origin: Vector2i = cand["cell"] as Vector2i
		if _is_within_manhattan(placed_hill_origins, origin, 4):
			continue
		if _hill_overlaps_reserved(origin, reserved):
			continue
		var hcol: int = 0 if (summits_placed & 1) == 0 else 3
		next_hill_id = _add_canyon_hill(canyon_hills, hill_cells, placed_hill_origins, reserved, next_hill_id, origin, hcol, int(cand["elev"]))
		summits_placed += 1

	# Place 5 sweeping SW cliff massif buttresses (col 1)
	var sw_buttresses: int = 0
	for cand in buttress_sw_cands:
		if sw_buttresses >= 5:
			break
		var origin: Vector2i = cand["cell"] as Vector2i
		if _is_within_manhattan(placed_hill_origins, origin, 4):
			continue
		if _hill_overlaps_reserved(origin, reserved):
			continue
		next_hill_id = _add_canyon_hill(canyon_hills, hill_cells, placed_hill_origins, reserved, next_hill_id, origin, 1, int(cand["elev"]))
		sw_buttresses += 1

	# Place 5 sweeping SE cliff massif buttresses (col 2)
	var se_buttresses: int = 0
	for cand in buttress_se_cands:
		if se_buttresses >= 5:
			break
		var origin: Vector2i = cand["cell"] as Vector2i
		if _is_within_manhattan(placed_hill_origins, origin, 4):
			continue
		if _hill_overlaps_reserved(origin, reserved):
			continue
		next_hill_id = _add_canyon_hill(canyon_hills, hill_cells, placed_hill_origins, reserved, next_hill_id, origin, 2, int(cand["elev"]))
		se_buttresses += 1

	var next_mineral_id: int = 1
	var next_rock_id: int = 1

	# Collect clean flat interior Canyon candidates by elevation for surface mineral outcrops
	var sm_e12_cands: Array[Dictionary] = []
	var sm_e23_cands: Array[Dictionary] = []
	for gz in range(4, h - 4):
		var row_off: int = gz * w
		for gx in range(44, w - 4):
			var idx: int = row_off + gx
			if biomes[idx] != CityConfigRef.BIOME_CANYON:
				continue
			if terrain[idx] != TERRAIN_CANYON_ROCK:
				continue
			var e: int = int(elevation[idx])
			if e < 1:
				continue
			var cell := Vector2i(gx, gz)
			if reserved.has(cell):
				continue
			# Require >= 3 cardinal same-elevation rock neighbors and single connected ring arc so standalone
			# surface minerals stand cleanly on solid sandstone & mathematically NEVER pinch a narrow pass
			if not _is_safe_surface_mineral_pad(gx, gz, e, elevation, terrain, hill_cells, fissure_cells, w):
				continue
			var cand := {"cell": cell, "elev": e, "sort_key": _hash_u32(gx, gz, seed_val + 41)}
			if e == 1 or e == 2:
				sm_e12_cands.append(cand)
			if e >= 2:
				sm_e23_cands.append(cand)

	_sort_vein_candidates(sm_e12_cands)
	_sort_vein_candidates(sm_e23_cands)

	# Prefer elev 3 crystal geodes first, then elev 2 crystal geodes
	sm_e23_cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ea: int = int(a["elev"])
		var eb: int = int(b["elev"])
		if ea != eb:
			return ea > eb
		return int(a["sort_key"]) < int(b["sort_key"])
	)

	var placed_minerals: Array[Vector2i] = []

	# 1a. Place 6 standalone Rare Crystal Geode Spires (col 7) on high canyon mesas (elev 4, 3 & 2)
	for cand in sm_e23_cands:
		if placed_minerals.size() >= 6:
			break
		var cell: Vector2i = cand["cell"] as Vector2i
		if reserved.has(cell) or _is_within_manhattan(placed_minerals, cell, 4):
			continue
		if _would_choke_walkway(cell, terrain, elevation, hill_cells, fissure_cells, rock_props, surface_minerals, w, h):
			continue
		surface_minerals[cell] = {
			"id": next_mineral_id,
			"gx": cell.x,
			"gz": cell.y,
			"kind": SURFACE_MINERAL_CRYSTAL_GEODE,
			"col": 7,
			"elev": int(cand["elev"]),
			"remaining": 500,
			"max_amount": 500,
		}
		next_mineral_id += 1
		placed_minerals.append(cell)
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				reserved[Vector2i(cell.x + dx, cell.y + dz)] = true

	# 1b. Place 8 standalone Surface Coal & Copper Boulder Outcrops (col 6) on canyon floor & mid-terraces
	var cc_added: int = 0
	for cand in sm_e12_cands:
		if cc_added >= 8:
			break
		var cell: Vector2i = cand["cell"] as Vector2i
		if reserved.has(cell) or _is_within_manhattan(placed_minerals, cell, 5):
			continue
		if _would_choke_walkway(cell, terrain, elevation, hill_cells, fissure_cells, rock_props, surface_minerals, w, h):
			continue
		surface_minerals[cell] = {
			"id": next_mineral_id,
			"gx": cell.x,
			"gz": cell.y,
			"kind": SURFACE_MINERAL_COAL_COPPER,
			"col": 6,
			"elev": int(cand["elev"]),
			"remaining": 900,
			"max_amount": 900,
		}
		next_mineral_id += 1
		cc_added += 1
		placed_minerals.append(cell)
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				reserved[Vector2i(cell.x + dx, cell.y + dz)] = true

	var placed_rocks: Array[Vector2i] = []

	# 2a. Ravine rim overhangs (gully_rim, col 7) framing edges immediately beside sunken ravines
	var gully_cands: Array[Dictionary] = []
	var gully_seen: Dictionary = {}
	for rc in ravine_cells:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nc: Vector2i = rc + d
			if nc.x < 4 or nc.x >= w - 4 or nc.y < 4 or nc.y >= h - 4:
				continue
			if gully_seen.has(nc) or reserved.has(nc):
				continue
			var nidx: int = nc.y * w + nc.x
			if biomes[nidx] != CityConfigRef.BIOME_CANYON or terrain[nidx] != TERRAIN_CANYON_ROCK:
				continue
			if _cell_max_h(corner_heights, nc.x, nc.y, w) < 1:
				continue
			gully_seen[nc] = true
			gully_cands.append({"cell": nc, "elev": int(elevation[nidx]), "sort_key": _hash_u32(nc.x, nc.y, seed_val + 101)})
	_sort_vein_candidates(gully_cands)

	var gully_added: int = 0
	for cand in gully_cands:
		if gully_added >= 14:
			break
		var cell: Vector2i = cand["cell"] as Vector2i
		if _is_within_manhattan(placed_rocks, cell, 2):
			continue
		if _would_choke_walkway(cell, terrain, elevation, hill_cells, fissure_cells, rock_props, surface_minerals, w, h):
			continue
		next_rock_id = _add_rock_prop(rock_props, placed_rocks, next_rock_id, cell, "gully_rim", int(cand["elev"]))
		gully_added += 1

	# 2b. Irregular weathered rocky outcrops (shale_slab col 5 & buttress col 6) replacing old tiny pill slits
	var shale_cands: Array[Dictionary] = []
	for gz in range(5, h - 5):
		var row_off: int = gz * w
		for gx in range(45, w - 4):
			var idx: int = row_off + gx
			if biomes[idx] != CityConfigRef.BIOME_CANYON or terrain[idx] != TERRAIN_CANYON_ROCK:
				continue
			var e: int = int(elevation[idx])
			if e < 1:
				continue
			var cell := Vector2i(gx, gz)
			if reserved.has(cell) or rock_props.has(cell) or fissure_clearance_2.has(cell):
				continue
			shale_cands.append({"cell": cell, "elev": e, "sort_key": _hash_u32(gx, gz, seed_val + 211)})
	_sort_vein_candidates(shale_cands)

	var shale_added: int = 0
	for cand in shale_cands:
		if shale_added >= 16:
			break
		var cell: Vector2i = cand["cell"] as Vector2i
		if _is_within_manhattan(placed_rocks, cell, 3):
			continue
		if _would_choke_walkway(cell, terrain, elevation, hill_cells, fissure_cells, rock_props, surface_minerals, w, h):
			continue
		var skind: String = "shale_slab" if (shale_added & 1) == 0 else "buttress"
		next_rock_id = _add_rock_prop(rock_props, placed_rocks, next_rock_id, cell, skind, int(cand["elev"]))
		shale_added += 1

	# 2c. Hero sculptural rock outcrop formations (spire/crag/ridge/arch) + companion boulder talus clusters
	var outcrop_cands: Array[Dictionary] = []
	for gz in range(4, h - 4):
		var row_off: int = gz * w
		for gx in range(45, w - 4):
			var idx: int = row_off + gx
			if biomes[idx] != CityConfigRef.BIOME_CANYON or terrain[idx] != TERRAIN_CANYON_ROCK:
				continue
			var e: int = int(elevation[idx])
			if e < 1:
				continue
			var cell := Vector2i(gx, gz)
			if reserved.has(cell) or rock_props.has(cell) or fissure_clearance_2.has(cell):
				continue
			# Keep walking corridors navigable via checkerboard parity on tight alleys
			var n_val: float = _fbm2(float(gx) * 0.16, float(gz) * 0.16, seed_val + 307)
			if n_val < 0.34:
				continue
			outcrop_cands.append({"cell": cell, "elev": e, "sort_key": _hash_u32(gx, gz, seed_val + 409)})
	_sort_vein_candidates(outcrop_cands)

	var hero_kinds: Array[String] = ["spire", "crag", "ridge", "arch"]
	var hero_added: int = 0
	var hero_centers: Array[Vector2i] = []
	for cand in outcrop_cands:
		if hero_added >= 40:
			break
		var cell: Vector2i = cand["cell"] as Vector2i
		if _is_within_manhattan(placed_rocks, cell, 3):
			continue
		if _would_choke_walkway(cell, terrain, elevation, hill_cells, fissure_cells, rock_props, surface_minerals, w, h):
			continue
		var kind: String = hero_kinds[hero_added % hero_kinds.size()]
		next_rock_id = _add_rock_prop(rock_props, placed_rocks, next_rock_id, cell, kind, int(cand["elev"]))
		hero_centers.append(cell)
		hero_added += 1

	# 2d. Companion boulder & talus clusters (col 3) nestled naturally beside hero spires/crags
	var boulder_added: int = 0
	var talus_offsets: Array[Vector2i] = [
		Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2),
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
	]
	for hc_idx in range(hero_centers.size()):
		if boulder_added >= 24:
			break
		var hc_pos: Vector2i = hero_centers[hc_idx]
		var base_e: int = int(elevation[hc_pos.y * w + hc_pos.x])
		var start_off: int = int(_hash_u32(hc_pos.x, hc_pos.y, seed_val + 521) % talus_offsets.size())
		for k in range(talus_offsets.size()):
			var off: Vector2i = talus_offsets[(start_off + k) % talus_offsets.size()]
			var bc: Vector2i = hc_pos + off
			if bc.x < 4 or bc.x >= w - 4 or bc.y < 4 or bc.y >= h - 4:
				continue
			if reserved.has(bc) or rock_props.has(bc):
				continue
			var bidx: int = bc.y * w + bc.x
			if biomes[bidx] != CityConfigRef.BIOME_CANYON or terrain[bidx] != TERRAIN_CANYON_ROCK:
				continue
			if int(elevation[bidx]) != base_e:
				continue
			if _is_within_manhattan(placed_rocks, bc, 2):
				continue
			if _would_choke_walkway(bc, terrain, elevation, hill_cells, fissure_cells, rock_props, surface_minerals, w, h):
				continue
			next_rock_id = _add_rock_prop(rock_props, placed_rocks, next_rock_id, bc, "boulder", base_e)
			boulder_added += 1
			break

	return {
		"canyon_hills": canyon_hills,
		"hill_cells": hill_cells,
		"canyon_fissures": canyon_fissures,
		"fissure_cells": fissure_cells,
		"rock_props": rock_props,
		"surface_minerals": surface_minerals,
	}


static func _is_safe_surface_mineral_pad(
	gx: int,
	gz: int,
	e: int,
	elevation: PackedByteArray,
	terrain: PackedStringArray,
	hill_cells: Dictionary,
	fissure_cells: Dictionary,
	w: int
) -> bool:
	# Check clockwise 8-ring around (gx, gz): require >= 3 cardinal walkable same-elev neighbors
	# and at most 1 contiguous walkable arc (<= 1 blocked->walkable transition) so placing here
	# can NEVER disconnect any path across a ridge.
	var ring: Array[Vector2i] = [
		Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
		Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1),
	]
	var ok_ring: Array[bool] = []
	ok_ring.resize(8)
	var cardinal_ok: int = 0
	for i in range(8):
		var nx: int = gx + ring[i].x
		var nz: int = gz + ring[i].y
		var nidx: int = nz * w + nx
		var nc := Vector2i(nx, nz)
		var walkable_same: bool = (
			absi(int(elevation[nidx]) - e) <= 1
			and terrain[nidx] == TERRAIN_CANYON_ROCK
			and not hill_cells.has(nc)
			and not fissure_cells.has(nc)
		)
		ok_ring[i] = walkable_same
		if walkable_same and (i & 1) == 0:
			cardinal_ok += 1
	if cardinal_ok < 3:
		return false
	var transitions: int = 0
	for i in range(8):
		if not ok_ring[i] and ok_ring[(i + 1) & 7]:
			transitions += 1
	return transitions <= 1


static func _hill_pinches_band(gx: int, gz: int, base_e: int, elevation: PackedByteArray, w: int) -> bool:
	# Avoid pinching a 2-tile-wide terrace shelf between a higher cliff on one side and a drop on the opposite side
	var diff_n: bool = int(elevation[(gz - 1) * w + gx]) != base_e or int(elevation[(gz - 1) * w + (gx + 1)]) != base_e
	var diff_s: bool = int(elevation[(gz + 2) * w + gx]) != base_e or int(elevation[(gz + 2) * w + (gx + 1)]) != base_e
	if diff_n and diff_s:
		return true
	var diff_w: bool = int(elevation[gz * w + (gx - 1)]) != base_e or int(elevation[(gz + 1) * w + (gx - 1)]) != base_e
	var diff_e: bool = int(elevation[gz * w + (gx + 2)]) != base_e or int(elevation[(gz + 1) * w + (gx + 2)]) != base_e
	return diff_w and diff_e


static func _hill_overlaps_reserved(origin: Vector2i, reserved: Dictionary) -> bool:
	for dz in range(2):
		for dx in range(2):
			if reserved.has(Vector2i(origin.x + dx, origin.y + dz)):
				return true
	return false


static func _add_canyon_hill(
	canyon_hills: Array[Dictionary],
	hill_cells: Dictionary,
	placed_origins: Array[Vector2i],
	reserved: Dictionary,
	next_id: int,
	origin: Vector2i,
	col: int,
	elev_val: int
) -> int:
	var hcells: Array[Vector2i] = [
		Vector2i(origin.x, origin.y),
		Vector2i(origin.x + 1, origin.y),
		Vector2i(origin.x, origin.y + 1),
		Vector2i(origin.x + 1, origin.y + 1),
	]
	var rec: Dictionary = {
		"id": next_id,
		"gx": origin.x,
		"gz": origin.y,
		"w": 2,
		"h": 2,
		"col": col,
		"elev": elev_val,
		"cells": hcells,
	}
	canyon_hills.append(rec)
	for hc_cell in hcells:
		hill_cells[hc_cell] = rec
	placed_origins.append(origin)
	for dz in range(-1, 3):
		for dx in range(-1, 3):
			reserved[Vector2i(origin.x + dx, origin.y + dz)] = true
	return next_id + 1


static func _find_flat_2x2_fissure_origin(
	target: Vector2i,
	want_elev: int,
	search_radius: int,
	biomes: PackedByteArray,
	corner_heights: PackedByteArray,
	elevation: PackedByteArray,
	terrain: PackedStringArray,
	reserved: Dictionary,
	placed_origins: Array[Vector2i],
	w: int,
	h: int
) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_dist_sq: int = 999999
	var min_x: int = maxi(46, target.x - search_radius)
	var max_x: int = mini(w - 5, target.x + search_radius)
	var min_z: int = maxi(4, target.y - search_radius)
	var max_z: int = mini(h - 5, target.y + search_radius)
	for gz in range(min_z, max_z + 1):
		for gx in range(min_x, max_x + 1):
			var origin := Vector2i(gx, gz)
			if _is_within_manhattan(placed_origins, origin, 5):
				continue
			if not _cell_is_flat(corner_heights, gx, gz, w):
				continue
			var base_e: int = _cell_base_h(corner_heights, gx, gz, w)
			if base_e < 1:
				continue
			if want_elev >= 1 and base_e != want_elev:
				continue
			# Require all 4 footprint tiles strictly FLAT (is_cell_flat) at identical base_e + flat sandstone collar
			var ok: bool = true
			for dz in range(-1, 3):
				var nz: int = gz + dz
				var row_off: int = nz * w
				for dx in range(-1, 3):
					var nx: int = gx + dx
					var nidx: int = row_off + nx
					if biomes[nidx] != CityConfigRef.BIOME_CANYON or terrain[nidx] != TERRAIN_CANYON_ROCK:
						ok = false
						break
					if dx >= 0 and dx <= 1 and dz >= 0 and dz <= 1:
						if not _cell_is_flat(corner_heights, nx, nz, w) or int(elevation[nidx]) != base_e or reserved.has(Vector2i(nx, nz)):
							ok = false
							break
					else:
						if absi(int(elevation[nidx]) - base_e) > 1:
							ok = false
							break
				if not ok:
					break
			if not ok:
				continue
			var ddx: int = gx - target.x
			var ddz: int = gz - target.y
			var dsq: int = ddx * ddx + ddz * ddz
			if dsq < best_dist_sq:
				best_dist_sq = dsq
				best = origin
	return best


static func _add_rock_prop(
	rock_props: Dictionary,
	placed_rocks: Array[Vector2i],
	next_id: int,
	cell: Vector2i,
	kind: String,
	elev_val: int
) -> int:
	var spec: Dictionary = ROCK_PROP_SPECS.get(kind, {"col": 3, "blocks_walk": true, "blocks_build": true})
	rock_props[cell] = {
		"id": next_id,
		"gx": cell.x,
		"gz": cell.y,
		"kind": kind,
		"col": int(spec["col"]),
		"elev": elev_val,
		"blocks_walk": bool(spec["blocks_walk"]),
		"blocks_build": bool(spec["blocks_build"]),
	}
	placed_rocks.append(cell)
	return next_id + 1


static func _is_within_manhattan(cells: Array[Vector2i], target: Vector2i, min_dist: int) -> bool:
	for c in cells:
		if absi(c.x - target.x) + absi(c.y - target.y) < min_dist:
			return true
	return false


static func _would_choke_walkway(
	cell: Vector2i,
	terrain: PackedStringArray,
	elevation: PackedByteArray,
	hill_cells: Dictionary,
	fissure_cells: Dictionary,
	rock_props: Dictionary,
	surface_minerals: Dictionary,
	w: int,
	h: int
) -> bool:
	# Reject placement if >= 2 of the 4 cardinal neighbors are already non-walkable or different elev
	# so rock props never seal off a 1-tile walking passage.
	var my_e: int = int(elevation[cell.y * w + cell.x])
	var blocked_cardinals: int = 0
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = cell.x + d.x
		var nz: int = cell.y + d.y
		if nx < 0 or nx >= w or nz < 0 or nz >= h:
			blocked_cardinals += 1
			continue
		var nidx: int = nz * w + nx
		var nt: String = terrain[nidx]
		var nc := Vector2i(nx, nz)
		if nt == TERRAIN_RIVER or nt == TERRAIN_BANK or nt == TERRAIN_RAVINE \
				or absi(int(elevation[nidx]) - my_e) > 1 \
				or hill_cells.has(nc) or fissure_cells.has(nc) or rock_props.has(nc) or surface_minerals.has(nc):
			blocked_cardinals += 1
	return blocked_cardinals >= 2


# ------------------------------------------------------------------------------
# Deterministic 4-Biome Ancient Landmark Placement (Step 15C)
# ------------------------------------------------------------------------------

static func _place_biome_landmarks(
	biomes: PackedByteArray,
	corner_heights: PackedByteArray,
	elevation: PackedByteArray,
	terrain: PackedStringArray,
	river_dist: PackedInt32Array,
	unlocked_sectors: PackedByteArray,
	wall_veins: Dictionary,
	hill_cells: Dictionary,
	fissure_cells: Dictionary,
	rock_props: Dictionary,
	surface_minerals: Dictionary,
	hamlet_center: Vector2i,
	w: int,
	h: int
) -> Dictionary:
	var biome_landmarks: Array[Dictionary] = []
	var landmark_reserved: Dictionary = {}
	var vein_blocked: Dictionary = {}
	for vk in wall_veins:
		var vv: Vector2i = vk as Vector2i
		var rec: Dictionary = wall_veins[vk]
		var face: String = str(rec.get("face", ""))
		vein_blocked[vv] = true
		var access := Vector2i(vv.x, vv.y + 1) if face == "sw" else Vector2i(vv.x + 1, vv.y)
		vein_blocked[access] = true

	var hamlet_blocked: Dictionary = {}
	for dz in range(-7, 8):
		for dx in range(-7, 8):
			hamlet_blocked[Vector2i(hamlet_center.x + dx, hamlet_center.y + dz)] = true
	# Keep starter deposits & existing continent test probe clear
	for keep_c in [Vector2i(22, 60), Vector2i(23, 60), Vector2i(22, 61), Vector2i(23, 61), Vector2i(21, 54), Vector2i(34, 72), Vector2i(20, 74)]:
		hamlet_blocked[keep_c] = true

	var specs: Array[Dictionary] = [
		{
			"id": "shrine_plains",
			"biome": CityConfigRef.BIOME_PLAINS,
			"biome_name": "plains",
			"biome_label": "Sunlit Plains",
			"terrain": TERRAIN_MEADOW,
			"dormant_title": "Withered Sakura Shrine",
			"bloomed_title": "Blooming Sakura Shrine",
			"stamp_index": 0,
			"anchor": Vector2i(19, 58),
		},
		{
			"id": "aqueduct_canyon",
			"biome": CityConfigRef.BIOME_CANYON,
			"biome_name": "canyon",
			"biome_label": "Stone Canyon",
			"terrain": TERRAIN_CANYON_ROCK,
			"dormant_title": "Dry Stone Aqueduct Arch",
			"bloomed_title": "Cascading Aqueduct Arch",
			"stamp_index": 1,
			"anchor": Vector2i(61, 34),
		},
		{
			"id": "conservatory_jungle",
			"biome": CityConfigRef.BIOME_JUNGLE,
			"biome_name": "jungle",
			"biome_label": "Deep Jungle",
			"terrain": TERRAIN_JUNGLE_FLOOR,
			"dormant_title": "Overgrown Canopy Conservatory",
			"bloomed_title": "Radiant Canopy Conservatory",
			"stamp_index": 2,
			"anchor": Vector2i(26, 34),
		},
		{
			"id": "pavilion_delta",
			"biome": CityConfigRef.BIOME_DELTA,
			"biome_name": "delta",
			"biome_label": "River Delta",
			"terrain": TERRAIN_SAND,
			"dormant_title": "Sunken Tide Pavilion",
			"bloomed_title": "Lotus Tide Pavilion",
			"stamp_index": 3,
			"anchor": Vector2i(55, 80),
		},
	]

	var s_size: int = CityConfigRef.SECTOR_SIZE
	var s_cols: int = CityConfigRef.SECTOR_COLS
	for sp in specs:
		var lm_id: String = str(sp["id"])
		var origin := _find_landmark_origin(
			lm_id,
			int(sp["biome"]),
			str(sp["terrain"]),
			sp["anchor"] as Vector2i,
			false,
			biomes, corner_heights, elevation, terrain, river_dist, unlocked_sectors,
			vein_blocked, hill_cells, fissure_cells, rock_props, surface_minerals,
			hamlet_blocked, landmark_reserved, hamlet_center, w, h
		)
		if origin.x < 0:
			origin = _find_landmark_origin(
				lm_id,
				int(sp["biome"]),
				str(sp["terrain"]),
				sp["anchor"] as Vector2i,
				true,
				biomes, corner_heights, elevation, terrain, river_dist, unlocked_sectors,
				vein_blocked, hill_cells, fissure_cells, rock_props, surface_minerals,
				hamlet_blocked, landmark_reserved, hamlet_center, w, h
			)
		if origin.x < 0:
			continue

		var elev_val: int = _cell_base_h(corner_heights, origin.x, origin.y, w)
		@warning_ignore("integer_division")
		var sx: int = origin.x / s_size
		@warning_ignore("integer_division")
		var sy: int = origin.y / s_size
		var cells: Array[Vector2i] = []
		for dz in range(4):
			for dx in range(4):
				cells.append(Vector2i(origin.x + dx, origin.y + dz))
		# Clear trees, rock props, surface minerals & deposits inside 4x4 footprint + 1-tile walkway apron (6x6)
		for cdz in range(-1, 5):
			for cdx in range(-1, 5):
				var cc := Vector2i(origin.x + cdx, origin.y + cdz)
				if cc.x < 1 or cc.x >= w - 1 or cc.y < 1 or cc.y >= h - 1:
					continue
				var in_fp := (cdx >= 0 and cdx < 4 and cdz >= 0 and cdz < 4)
				var near_hamlet_core := (absi(cc.x - hamlet_center.x) <= 5 and absi(cc.y - hamlet_center.y) <= 5)
				if in_fp or (not vein_blocked.has(cc) and not near_hamlet_core):
					rock_props.erase(cc)
					surface_minerals.erase(cc)
					landmark_reserved[cc] = true
		if lm_id == "conservatory_jungle":
			# Give the monumental 4x4 Canopy Conservatory a sunlit Jungle clearing (2-tile margin around footprint)
			for cdz in range(-2, 6):
				for cdx in range(-2, 6):
					var cc := Vector2i(origin.x + cdx, origin.y + cdz)
					if cc.x >= 1 and cc.x < w - 1 and cc.y >= 1 and cc.y < h - 1 and not vein_blocked.has(cc):
						landmark_reserved[cc] = true

		biome_landmarks.append({
			"id": lm_id,
			"biome": int(sp["biome"]),
			"biome_name": str(sp["biome_name"]),
			"biome_label": str(sp["biome_label"]),
			"dormant_title": str(sp["dormant_title"]),
			"bloomed_title": str(sp["bloomed_title"]),
			"origin": origin,
			"footprint": Vector2i(4, 4),
			"elev": elev_val,
			"sx": sx,
			"sy": sy,
			"sector_idx": sy * s_cols + sx,
			"stamp_index": int(sp["stamp_index"]),
			"cells": cells,
		})

	return {
		"biome_landmarks": biome_landmarks,
		"landmark_reserved": landmark_reserved,
	}


static func _find_landmark_origin(
	lm_id: String,
	target_biome: int,
	target_terrain: String,
	anchor: Vector2i,
	allow_clear_props: bool,
	biomes: PackedByteArray,
	corner_heights: PackedByteArray,
	elevation: PackedByteArray,
	terrain: PackedStringArray,
	river_dist: PackedInt32Array,
	unlocked_sectors: PackedByteArray,
	vein_blocked: Dictionary,
	hill_cells: Dictionary,
	fissure_cells: Dictionary,
	rock_props: Dictionary,
	surface_minerals: Dictionary,
	hamlet_blocked: Dictionary,
	landmark_reserved: Dictionary,
	hamlet_center: Vector2i,
	w: int,
	h: int
) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_score: int = 1073741823
	var s_size: int = CityConfigRef.SECTOR_SIZE
	var s_cols: int = CityConfigRef.SECTOR_COLS

	for gz in range(3, h - 6):
		if lm_id == "aqueduct_canyon" and not allow_clear_props and gz < 24:
			continue
		@warning_ignore("integer_division")
		var sy0: int = gz / s_size
		@warning_ignore("integer_division")
		var sy1: int = (gz + 3) / s_size
		if sy0 != sy1:
			continue
		for gx in range(3, w - 6):
			@warning_ignore("integer_division")
			var sx0: int = gx / s_size
			@warning_ignore("integer_division")
			var sx1: int = (gx + 3) / s_size
			if sx0 != sx1:
				continue
			var s_idx: int = sy0 * s_cols + sx0
			if lm_id == "shrine_plains":
				if s_idx < 0 or s_idx >= unlocked_sectors.size() or unlocked_sectors[s_idx] != 1:
					continue
				var mdist: int = absi(gx + 2 - hamlet_center.x) + absi(gz + 2 - hamlet_center.y)
				if mdist < 9 or mdist > (20 if allow_clear_props else 17):
					continue
				var cdx: float = float(gx + 2 - hamlet_center.x)
				var cdz: float = float(gz + 2 - hamlet_center.y)
				var edist_sq: float = cdx * cdx + cdz * cdz
				if edist_sq < 81.0 or edist_sq > (400.0 if allow_clear_props else 289.0):
					continue

			if not _cell_is_flat(corner_heights, gx, gz, w):
				continue
			var base_e: int = _cell_base_h(corner_heights, gx, gz, w)
			if base_e < 1:
				continue

			var fp_ok: bool = true
			var min_rdist: int = 999
			for dz in range(4):
				var tz: int = gz + dz
				var row_off: int = tz * w
				for dx in range(4):
					var tx: int = gx + dx
					var idx: int = row_off + tx
					var cell := Vector2i(tx, tz)
					if biomes[idx] != target_biome or terrain[idx] != target_terrain:
						fp_ok = false
						break
					if not _cell_is_flat(corner_heights, tx, tz, w) or _cell_base_h(corner_heights, tx, tz, w) != base_e:
						fp_ok = false
						break
					if vein_blocked.has(cell) or hill_cells.has(cell) or fissure_cells.has(cell) or landmark_reserved.has(cell):
						fp_ok = false
						break
					if lm_id == "shrine_plains" and hamlet_blocked.has(cell):
						fp_ok = false
						break
					if not allow_clear_props and (rock_props.has(cell) or surface_minerals.has(cell)):
						fp_ok = false
						break
					var rd: int = int(river_dist[idx])
					if rd < min_rdist:
						min_rdist = rd
				if not fp_ok:
					break
			if not fp_ok:
				continue

			if lm_id == "pavilion_delta":
				if min_rdist > (4 if allow_clear_props else 3):
					continue
				# Stay off the water-locked central Delta island (z ~ 64..77, x >= 60) so A* reaches the pavilion cleanly
				if not allow_clear_props and gz >= 62 and gz <= 78 and gx >= 56:
					continue

			# Verify 1-tile perimeter walkway around the 4x4 footprint has clean road-connectable access
			var perimeter_ok: int = 0
			var se_ok: int = 0
			for pdz in range(-1, 5):
				for pdx in range(-1, 5):
					if pdx >= 0 and pdx < 4 and pdz >= 0 and pdz < 4:
						continue
					var is_corner := (pdx == -1 or pdx == 4) and (pdz == -1 or pdz == 4)
					if is_corner:
						continue
					var ac := Vector2i(gx + pdx, gz + pdz)
					if ac.x < 1 or ac.x >= w - 1 or ac.y < 1 or ac.y >= h - 1:
						continue
					var aidx: int = ac.y * w + ac.x
					var at: String = terrain[aidx]
					var ae: int = int(elevation[aidx])
					var walkable_a: bool = (
						at != TERRAIN_RIVER and at != TERRAIN_BANK and at != TERRAIN_RAVINE
						and ae >= 1 and absi(ae - base_e) <= 1
						and not vein_blocked.has(ac) and not hill_cells.has(ac) and not fissure_cells.has(ac)
					)
					if not allow_clear_props and (rock_props.has(ac) or surface_minerals.has(ac)):
						walkable_a = false
					if walkable_a:
						perimeter_ok += 1
						if pdx == 4 or pdz == 4:
							se_ok += 1
			if lm_id == "pavilion_delta":
				if perimeter_ok < 5 or se_ok < 2:
					continue
			elif lm_id == "aqueduct_canyon":
				if perimeter_ok < (6 if allow_clear_props else 8) or se_ok < (2 if allow_clear_props else 4):
					continue
			else:
				if perimeter_ok < (10 if allow_clear_props else 12) or se_ok < (5 if allow_clear_props else 6):
					continue

			var ddx: int = gx - anchor.x
			var ddz: int = gz - anchor.y
			var score: int = ddx * ddx + ddz * ddz
			if lm_id == "pavilion_delta" and min_rdist > 2:
				score += 25
			if score < best_score:
				best_score = score
				best = Vector2i(gx, gz)

	return best


static func _find_canyon_aqueduct_4x4_pad(
	biomes: PackedByteArray,
	corner_heights: PackedByteArray,
	elevation: PackedByteArray,
	terrain: PackedStringArray,
	reserved: Dictionary,
	w: int,
	h: int
) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_score: int = 1073741823
	var anchor := Vector2i(60, 41)
	var s_size: int = CityConfigRef.SECTOR_SIZE
	for gz in range(3, h - 6):
		@warning_ignore("integer_division")
		if gz / s_size != (gz + 3) / s_size:
			continue
		for gx in range(44, w - 6):
			@warning_ignore("integer_division")
			if gx / s_size != (gx + 3) / s_size:
				continue
			if not _cell_is_flat(corner_heights, gx, gz, w):
				continue
			var base_e: int = _cell_base_h(corner_heights, gx, gz, w)
			if base_e < 1:
				continue
			var ok: bool = true
			for dz in range(4):
				var tz: int = gz + dz
				var row_off: int = tz * w
				for dx in range(4):
					var tx: int = gx + dx
					var idx: int = row_off + tx
					var c := Vector2i(tx, tz)
					if biomes[idx] != CityConfigRef.BIOME_CANYON or terrain[idx] != TERRAIN_CANYON_ROCK:
						ok = false
						break
					if not _cell_is_flat(corner_heights, tx, tz, w) or _cell_base_h(corner_heights, tx, tz, w) != base_e:
						ok = false
						break
					if reserved.has(c):
						ok = false
						break
				if not ok:
					break
			if not ok:
				continue
			var peri_ok: int = 0
			var se_ok: int = 0
			for pdz in range(-1, 5):
				for pdx in range(-1, 5):
					if (pdx >= 0 and pdx < 4 and pdz >= 0 and pdz < 4) or ((pdx == -1 or pdx == 4) and (pdz == -1 or pdz == 4)):
						continue
					var ac := Vector2i(gx + pdx, gz + pdz)
					if ac.x < 1 or ac.x >= w - 1 or ac.y < 1 or ac.y >= h - 1:
						continue
					var aidx: int = ac.y * w + ac.x
					var at: String = terrain[aidx]
					var ae: int = int(elevation[aidx])
					if at != TERRAIN_RIVER and at != TERRAIN_BANK and at != TERRAIN_RAVINE and ae >= 1 and absi(ae - base_e) <= 1:
						peri_ok += 1
						if pdx == 4 or pdz == 4:
							se_ok += 1
			if peri_ok < 8 or se_ok < 3:
				continue
			var score: int = (gx - anchor.x) * (gx - anchor.x) + (gz - anchor.y) * (gz - anchor.y)
			if score < best_score:
				best_score = score
				best = Vector2i(gx, gz)
	return best


# ------------------------------------------------------------------------------
# Pure JSON Layout Export for Offline Painterly Slab Baking
# ------------------------------------------------------------------------------

static func build_continent_layout_export_dict(seed_val: int = DEFAULT_SEED, layout: int = Sites.LEGACY) -> Dictionary:
	# The shared base plates are also the background for legacy saves.
	var data: Dictionary = generate_continent(seed_val, layout)
	var w: int = int(data.get("grid_w", CityConfigRef.CONTINENT_W))
	var h: int = int(data.get("grid_h", CityConfigRef.CONTINENT_H))
	var total: int = w * h
	var biomes_raw: PackedByteArray = data.get("biomes", PackedByteArray())
	var terrain_raw: PackedStringArray = data.get("terrain", PackedStringArray())
	var corners_raw: PackedByteArray = data.get("corner_heights", PackedByteArray())

	var biomes_out: Array[int] = []
	biomes_out.resize(total)
	var terrain_out: Array[String] = []
	terrain_out.resize(total)
	for i in range(total):
		var b: int = int(biomes_raw[i])
		biomes_out[i] = b
		var t: String = terrain_raw[i]
		if t == TERRAIN_RIVER:
			terrain_out[i] = "W"
		elif t == TERRAIN_RAVINE:
			terrain_out[i] = "V"
		elif t == TERRAIN_MEADOW:
			terrain_out[i] = "M"
		elif t == TERRAIN_JUNGLE_FLOOR:
			terrain_out[i] = "J"
		elif t == TERRAIN_CANYON_ROCK:
			terrain_out[i] = "C"
		elif t == TERRAIN_SAND:
			terrain_out[i] = "S"
		else:
			if b == CityConfigRef.BIOME_JUNGLE:
				terrain_out[i] = "J"
			elif b == CityConfigRef.BIOME_CANYON:
				terrain_out[i] = "C"
			elif b == CityConfigRef.BIOME_DELTA:
				terrain_out[i] = "S"
			else:
				terrain_out[i] = "M"

	var vtotal: int = (w + 1) * (h + 1)
	var corners_out: Array[int] = []
	corners_out.resize(vtotal)
	for vi in range(vtotal):
		corners_out[vi] = int(corners_raw[vi])

	return {
		"grid_w": w,
		"grid_h": h,
		"seed": seed_val,
		"biomes": biomes_out,
		"terrain": terrain_out,
		"corner_heights": corners_out,
	}


static func export_continent_layout_json(
	seed_val: int = DEFAULT_SEED,
	out_path: String = "res://assets/data/continent_layout.json"
) -> bool:
	var payload: Dictionary = build_continent_layout_export_dict(seed_val)
	var abs_path: String = ProjectSettings.globalize_path(out_path)
	var parent_dir: String = abs_path.get_base_dir()
	if not parent_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(parent_dir)
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload))
	f.close()
	return true
