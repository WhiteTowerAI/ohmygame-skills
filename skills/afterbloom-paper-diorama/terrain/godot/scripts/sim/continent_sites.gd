extends RefCounted

## The layout revision is part of the map, independent of the save schema.
## Preserve the original placement algorithm for towns built on the 4x4 map.
const Config = preload("res://scripts/sim/city_config.gd")
const LEGACY := 1
const CURRENT := 2
const ATLANTIC := 3
const WIDTH := Config.CONTINENT_W
const HEIGHT := Config.CONTINENT_H
const STRIDE := WIDTH + 1
const SECTOR := Config.SECTOR_SIZE
const HYDROGRAPHY := "res://assets/iso/tiles/floodplain/waterways.json"
const SIZES := {
	"shrine_plains": Vector2i(8,8), "aqueduct_canyon": Vector2i(10,6),
	"conservatory_jungle": Vector2i(8,8), "pavilion_delta": Vector2i(8,8),
}
const APPROACH := {
	"shrine_plains": 4, "aqueduct_canyon": 3, "conservatory_jungle": 4, "pavilion_delta": 4,
}
const TARGETS := {
	"shrine_plains": Vector2i(16,64), "aqueduct_canyon": Vector2i(64,42),
	"conservatory_jungle": Vector2i(37,39), "pavilion_delta": Vector2i(52,82),
}
const SOILS := ["meadow","jungle_floor","canyon_rock","sand"]
const CARDINAL := [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]
static var _chart: Dictionary = {}


static func waterways() -> Dictionary:
	if _chart.is_empty():
		var raw = JSON.parse_string(FileAccess.get_file_as_string(HYDROGRAPHY))
		if raw is Dictionary and raw.has("channels") and raw.has("margins") and raw.has("views"):
			_chart = raw
		else:
			push_error("Invalid forest waterways")
	return _chart


static func _index(p: Vector2i) -> int:
	return p.y * WIDTH + p.x


static func _cells(box: Rect2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for z in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			result.append(Vector2i(x,z))
	return result


static func _flat(box: Rect2i, corners: PackedByteArray) -> bool:
	var h := corners[box.position.y * STRIDE + box.position.x]
	if h == 0: return false
	for y in range(box.position.y,box.end.y+1):
		for x in range(box.position.x,box.end.x+1):
			if corners[y*STRIDE+x] != h: return false
	return true


## The aqueduct needs a level bench before veins or 2x2 rock formations
## are placed. Choose the smallest cut first. Taper only the neighbouring
## vertices that would otherwise leave a height difference over one step.
static func reserve_aqueduct(terrain: PackedStringArray, biomes: PackedByteArray, corners: PackedByteArray) -> Rect2i:
	var size: Vector2i = SIZES.aqueduct_canyon
	var best_cost := 2147483647
	var best := Rect2i()
	var level := 1
	for z in range(4, 44):
		if z % SECTOR + size.y > SECTOR: continue
		for x in range(51, WIDTH-size.x-1):
			if x % SECTOR + size.x > SECTOR: continue
			var p := Vector2i(x,z)
			var box := Rect2i(p,size)
			var ok := true
			for j in range(z,box.end.y):
				for i in range(x,box.end.x):
					var k := j*WIDTH+i
					if biomes[k]!=Config.BIOME_CANYON or terrain[k]!="canyon_rock":
						ok=false
						break
				if not ok: break
			if not ok: continue
			var gate := p+Vector2i(APPROACH.aqueduct_canyon,size.y)
			if terrain[_index(gate)] not in SOILS or box.grow(1).has_point(Vector2i(66,36)): continue
			var lo := 9
			var hi := 0
			var total := 0
			for j in range(z,box.end.y+1):
				for i in range(x,box.end.x+1):
					var h := corners[j*STRIDE+i]
					lo=mini(lo,h)
					hi=maxi(hi,h)
					total+=h
			if lo<1: continue
			var height := roundi(float(total)/((size.x+1)*(size.y+1)))
			var score := 80*(hi-lo)+roundi(p.distance_to(TARGETS.aqueduct_canyon)*3)+height*2
			if score>=best_cost: continue
			# Never raise water, ravines or the margin of the continent.
			if hi!=lo and not _can_grade(box,corners,height): continue
			best_cost=score
			best=box
			level=height
	if best.has_area(): _grade(best,corners,level)
	return best


static func _distance(box: Rect2i, x: int, z: int) -> int:
	return maxi(0,maxi(maxi(box.position.x-x,x-box.end.x),maxi(box.position.y-z,z-box.end.y)))


static func _can_grade(box: Rect2i, corners: PackedByteArray, height: int) -> bool:
	for z in range(maxi(0,box.position.y-height),mini(HEIGHT,box.end.y+height)+1):
		for x in range(maxi(0,box.position.x-height),mini(WIDTH,box.end.x+height)+1):
			if corners[z*STRIDE+x]==0 and _distance(box,x,z)<height: return false
	return true


static func _grade(box: Rect2i, corners: PackedByteArray, height: int) -> void:
	for z in range(maxi(0,box.position.y-8),mini(HEIGHT,box.end.y+8)+1):
		for x in range(maxi(0,box.position.x-8),mini(WIDTH,box.end.x+8)+1):
			var dist := _distance(box,x,z)
			var i := z*STRIDE+x
			corners[i]=clampi(corners[i],height-dist,height+dist)


## New river reaches are connected by orthogonal tiles. Disconnected oxbows
## and partial tiles are shallow banks. Keep the underlying soil so planting
## is independent of the water change and no extra reeds are scattered.
static func _flood(data: Dictionary, trees: Dictionary, blocked: Dictionary) -> Dictionary:
	var orig := {}
	var wet := {}
	var queue: Array[Vector2i] = []
	var chart := waterways()
	var terrain: PackedStringArray = data.terrain
	for name in ["channels","margins"]:
		for value in chart.get(name,[]):
			var i := int(value)
			var p := Vector2i(i%WIDTH,floori(float(i)/WIDTH))
			if terrain[i] not in ["jungle_floor","canyon_rock","meadow","bank"] or blocked.has(p):
				continue
			orig[i]=terrain[i]
			terrain[i]="bank"
			if not trees.has(p): wet[p]=true
	for p: Vector2i in wet:
		for dir: Vector2i in CARDINAL:
			if terrain[_index(p+dir)]=="river":
				queue.append(p)
				break
	var head := 0
	while head<queue.size():
		var tile := queue[head]
		head+=1
		if not wet.erase(tile): continue
		terrain[_index(tile)]="river"
		data.river_cells.append(tile)
		for dir: Vector2i in CARDINAL:
			if wet.get(tile+dir,false): queue.append(tile+dir)
	data.terrain=terrain
	return orig


# A dry plot can be on an island. Trace the mainland before considering
# sites so that a chartered landmark never depends on a mandatory bridge.
static func _mainland(data: Dictionary, trees: Dictionary) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(WIDTH*HEIGHT)
	var ground: PackedStringArray = data.terrain
	var start := _index(data.starting_hamlet_center)
	var queue := PackedInt32Array([start])
	var head := 0
	var shut := PackedByteArray()
	shut.resize(WIDTH*HEIGHT)
	for group in [trees,data.hill_cells,data.fissure_cells,data.rock_props,data.surface_minerals]:
		for p in group: shut[_index(p)] = 1
	var steps := [-1,1,-WIDTH,WIDTH]
	seen[start]=1
	while head < queue.size():
		var at := queue[head]
		head+=1
		for step: int in steps:
			var n := at+step
			if n<0 or n>=seen.size() or seen[n] or shut[n]: continue
			if absi(step)==1 and absi(at%WIDTH-n%WIDTH)>1: continue
			if ground[n] not in SOILS: continue
			seen[n]=1
			queue.append(n)
	return seen


# A plot may close the only route to its own gate. Keep a dry walking
# path back to the founding crossroads when choosing among valid plots.
static func _route(plot: Rect2i, entrance: Vector2i, mainland: PackedByteArray, goal: Vector2i) -> PackedInt32Array:
	var walk := mainland.duplicate()
	for t in _cells(plot): walk[_index(t)] = 0
	var start := _index(entrance)
	var finish := _index(goal)
	var prev := PackedInt32Array()
	prev.resize(mainland.size())
	prev.fill(-1)
	var queue := PackedInt32Array([start])
	walk[start] = 0
	var head := 0
	var steps := [WIDTH,-1,1,-WIDTH]
	while head<queue.size():
		var at := queue[head]
		head+=1
		for step: int in steps:
			var n := at+step
			if n<0 or n>=walk.size() or not walk[n]: continue
			if absi(step)==1 and absi(n%WIDTH-at%WIDTH)>1: continue
			walk[n]=0
			prev[n]=at
			if n==finish:
				var path := PackedInt32Array()
				while n>=0:
					path.append(n)
					n=prev[n]
				return path
			queue.append(n)
	return PackedInt32Array()


# Check both projected diagonals. Two footprints can be disjoint in plan
# while a tall roof covers a corner of the other site after a quarter turn.
static func _clearance_cost(box: Rect2i, landmarks: Array) -> int:
	var penalty := 0
	for other in landmarks:
		if other.footprint==Vector2i(4,4): continue
		var offset := (box.get_center()-Rect2i(other.origin,other.footprint).get_center()).abs()
		var near := absi(offset.x-offset.y)
		var far := offset.x+offset.y
		if near<18 and far<32:
			penalty+=min(18-near,32-far)*120
	return penalty


static func _plot(site: Dictionary, data: Dictionary, blocked: Dictionary, trees: Dictionary, mainland: PackedByteArray) -> Rect2i:
	var size: Vector2i = SIZES[site.id]
	var target: Vector2i = TARGETS[site.id]
	var biome: int = site.biome
	var score := 2147483647
	var chosen := Rect2i()
	var corners: PackedByteArray = data.corner_heights
	for z in range(2,HEIGHT-size.y-1):
		if z%SECTOR+size.y>SECTOR: continue
		for x in range(2,WIDTH-size.x-1):
			if x%SECTOR+size.x>SECTOR or data.biomes[z*WIDTH+x]!=biome: continue
			if biome==Config.BIOME_PLAINS and (x<16 or x>39 or z<48 or z>71): continue
			var point := Vector2i(x,z)
			var plot := Rect2i(point,size)
			var distance := roundi(point.distance_to(target))
			if distance>=score: continue
			var level := _flat(plot,corners)
			if not level and (biome!=Config.BIOME_JUNGLE or not _low_knoll(plot,corners)): continue
			var gate := point+Vector2i(int(APPROACH[site.id]),size.y)
			if not mainland[_index(gate)] or blocked.has(gate): continue
			if not mainland[_index(gate+Vector2i.DOWN)] and not mainland[_index(gate+Vector2i.RIGHT)] and not mainland[_index(gate+Vector2i.LEFT)]: continue
			var cost := distance + _clearance_cost(plot, data.biome_landmarks)
			if biome==Config.BIOME_PLAINS and z<64: cost+=160
			if cost>=score: continue
			# Leave enough background for the roof at town zoom. A clearing
			# on the very rim pushes tall structures into the paper border.
			var margin := mini(mini(x,z),mini(WIDTH-plot.end.x,HEIGHT-plot.end.y))
			if biome==Config.BIOME_JUNGLE:
				cost+=maxi(0,8-margin)*52
				if not level: cost+=18
				for j in range(1,4):
					for k in range(-1,3):
						if trees.has(gate+Vector2i(k,j)): cost+=9
			if biome==Config.BIOME_DELTA:
				var near := 9
				for q: Vector2i in data.river_cells:
					near=mini(near,_distance(plot,q.x,q.y))
					if near==0: break
				cost+=near*17
			for row in range(z,plot.end.y):
				for col in range(x,plot.end.x):
					var i := row*WIDTH+col
					var p := Vector2i(col,row)
					if data.biomes[i]!=biome or data.terrain[i]!=SOILS[biome] or blocked.has(p):
						cost=2147483647
						break
					if trees.has(p): cost+=36
				if cost>=score: break
			if cost<score:
				score=cost
				chosen=plot
	return chosen


# One-step forest knolls can be terraced without disturbing surrounding
# trees. Reject all plots close to open water or a higher ridge.
static func _low_knoll(box: Rect2i, corners: PackedByteArray) -> bool:
	for z in range(box.position.y-1,box.end.y+2):
		for x in range(box.position.x-1,box.end.x+2):
			var height := corners[z*STRIDE+x]
			if height<1 or height>2: return false
	return true


static func _terrace(box: Rect2i, data: Dictionary) -> void:
	# The lowered forest floor and the adjacent gentle slopes all have
	# minimum height one. No vertex outside the site is changed.
	var corners: PackedByteArray = data.corner_heights
	var heights: PackedByteArray = data.elevation
	for z in range(box.position.y,box.end.y+1):
		for x in range(box.position.x,box.end.x+1):
			corners[z*STRIDE+x]=1
	for p in _cells(box.grow(1)): heights[_index(p)] = 1
	data.corner_heights=corners
	data.elevation=heights


static func flower_seed(x: int, z: int, seed_value: int) -> bool:
	if ((x + z) & 1) != 0: return false
	return absi((x * 73856093) ^ (z * 19349663) ^ (seed_value * 83492791)) % 100 < 11


# Preserve the meadow pattern when the shrine grows. Only move patches
# within its new walls. Roads can cover the new verge just like any meadow.
static func restore_verge(grid, shrine: Dictionary, patches: Array[Vector2i]) -> void:
	var displaced: Array = shrine.get("displaced_flowers", [])
	if displaced.is_empty(): return
	var box := Rect2i(shrine.origin, shrine.footprint)
	var gate := box.position + Vector2i(APPROACH.shrine_plains, box.size.y)
	var taken := {}
	for p in patches: taken[p] = true
	for origin: Vector2i in displaced:
		var best := Vector2i(-1,-1)
		var distance := 2147483647
		for radius in range(1,7):
			for p in _cells(box.grow(radius)):
				if box.has_point(p) or taken.has(p) or p.distance_squared_to(gate) < 3: continue
				if ((p.x+p.y)&1)!=0 or p.distance_squared_to(origin)>=distance: continue
				if not grid.is_in_bounds(p.x,p.y) or grid.get_cell_biome(p.x,p.y)!=Config.BIOME_PLAINS: continue
				if grid.get_terrain(p.x,p.y)!="meadow" or not grid.is_cell_flat(p.x,p.y): continue
				if grid.has_road(p.x,p.y) or grid.get_building_id(p.x,p.y)!=-1 or grid.get_tree_id(p.x,p.y)!=-1: continue
				if grid.has_deposit(p.x,p.y) or grid.has_biome_landmark(p.x,p.y): continue
				distance=p.distance_squared_to(origin)
				best=p
			if best.x>=0: break
		if best.x>=0:
			taken[best]=true
			patches.append(best)


static func _transplant(data: Dictionary, occupied: Dictionary, trees: Dictionary, origin: Vector2i) -> void:
	var tree: Dictionary = trees[origin]
	var biome: int = data.biomes[_index(origin)]
	for r in range(2,WIDTH):
		for z in range(maxi(origin.y-r,1),mini(origin.y+r,HEIGHT-2)+1):
			for x in range(maxi(origin.x-r,1),mini(origin.x+r,WIDTH-2)+1):
				if maxi(absi(z-origin.y),absi(x-origin.x))!=r: continue
				var p := Vector2i(x,z)
				if occupied.has(p) or trees.has(p): continue
				if data.biomes[_index(p)]!=biome or data.terrain[_index(p)]!=SOILS[biome]: continue
				if biome==Config.BIOME_PLAINS and flower_seed(x,z,data.seed): continue
				if biome==Config.BIOME_CANYON and data.elevation[_index(p)]>2: continue
				if not _flat(Rect2i(p,Vector2i.ONE),data.corner_heights): continue
				tree.gx=x
				tree.gz=z
				trees.erase(origin)
				trees[p]=tree
				return
	push_error("No dry verge for tree at "+str(origin))


static func install(data: Dictionary, aqueduct: Rect2i) -> void:
	var blocked := {}
	for p in _cells(Rect2i(24,58,10,11)): blocked[p]=true
	for p in [Vector2i(22,60),Vector2i(23,60),Vector2i(22,61),Vector2i(23,61),Vector2i(20,74),Vector2i(34,72)]:
		blocked[p]=true
	for k in ["hill_cells","fissure_cells","rock_props","surface_minerals"]:
		for tile in data[k]: blocked[tile]=true
	for tile: Vector2i in data.wall_veins:
		blocked[tile]=true
		blocked[tile+(Vector2i.DOWN if data.wall_veins[tile].face=="sw" else Vector2i.RIGHT)]=true
	for deposit in data.deposits_seed_cells: blocked[Vector2i(deposit.gx,deposit.gz)]=true
	var trees := {}
	var move := {}
	for t in data.trees_seed_cells:
		var p := Vector2i(t.gx,t.gz)
		trees[p] = t
		if t.protected: continue
		# The new canyon cut can put a rock, mineral or slope under an old tree.
		if blocked.has(p) or (t.biome == Config.BIOME_CANYON and (
				data.elevation[_index(p)] > 2 or not _flat(Rect2i(p,Vector2i.ONE),data.corner_heights))):
			move[p] = true
	data.floodplain_soils=_flood(data,trees,blocked)
	var mainland := _mainland(data,trees)
	var pathways := {}
	for site in data.biome_landmarks:
		var box := aqueduct if site.id=="aqueduct_canyon" else _plot(site,data,blocked,trees,mainland)
		var entry := Vector2i(APPROACH[site.id],box.size.y)
		while box.has_area():
			var path := _route(box,box.position+entry,mainland,data.starting_hamlet_center)
			if not path.is_empty():
				for i in path: pathways[Vector2i(i%WIDTH,floori(float(i)/WIDTH))] = true
				break
			if site.id=="aqueduct_canyon": break
			blocked[box.position+entry]=true
			box=_plot(site,data,blocked,trees,mainland)
		if not box.has_area():
			push_error("No room for %s on seed %s"%[site.id,data.seed])
			continue
		if site.id=="conservatory_jungle" and not _flat(box,data.corner_heights): _terrace(box,data)
		if site.id=="shrine_plains":
			var former := Rect2i(site.origin,site.footprint)
			site.former_plot=former
			site.displaced_flowers=[]
			for p in _cells(box):
				if not former.has_point(p) and not trees.has(p) and flower_seed(p.x,p.y,data.seed):
					site.displaced_flowers.append(p)
		site.origin=box.position
		site.footprint=box.size
		site.cells=_cells(box)
		site.sx=floori(float(box.position.x)/SECTOR)
		site.sy=floori(float(box.position.y)/SECTOR)
		site.sector_idx=site.sy*Config.SECTOR_COLS+site.sx
		site.elev=data.elevation[_index(box.position)]
		var gate := box.position+Vector2i(int(APPROACH[site.id]),box.size.y)
		for dir: Vector2i in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]:
			blocked[gate+dir]=true
		if trees.has(gate): move[gate] = true
		for p in site.cells:
			mainland[_index(p)]=0
			blocked[p]=true
			if trees.has(p): move[p] = true
	blocked.merge(pathways)
	for p: Vector2i in move: _transplant(data,blocked,trees,p)
