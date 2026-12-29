extends RefCounted
const CityGridRef = preload("res://scripts/sim/city_grid.gd")
const CityConfigRef = preload("res://scripts/sim/city_config.gd")
const Iberia = preload("res://scripts/sim/atlantic_iberia.gd")
const Grid = preload("res://scripts/iso/iso_grid_math.gd")
var grove := IsoTreeWind.new()
var nodes := []
var sim: Dictionary
var reflection: SubViewport
var refresh := true

func prepare() -> void:
	if not grove.load_manifest(): push_error("The grove atlas is missing.")

func clear() -> void:
	nodes.clear()
	if is_instance_valid(reflection): reflection.free()
	reflection = null

func release() -> void:
	grove.detach_resources()

func build(w) -> void:
	sim = w.sim
	var grid: CityGrid = sim.grid
	var n: int = grid.grid_w if w.is_continent_mode() else w.layout
	var tid := 0
	if not w.is_continent_mode():
		reflection = SubViewport.new()
		reflection.transparent_bg = true
		reflection.disable_3d = true
		reflection.world_2d = World2D.new()
		reflection.size = Vector2i(w.valley_water.get_shader_parameter("canvas_size"))
		reflection.render_target_update_mode = SubViewport.UPDATE_ONCE
		w.add_child(reflection)
		reflection.canvas_transform = Transform2D(0,-w.valley_origin)
		w.valley_water.set_shader_parameter("reflection_tex",reflection.get_texture())
	for entry in grid.woodland_trees:
		tid += 1
		var cell := Vector2i(entry.gx,entry.gz)
		if not w.is_continent_mode() and not w.valley_rect.has_point(cell): continue
		if not grid.is_in_bounds(cell.x,cell.y): continue
		var point: Vector2 = w.project(Vector2(cell)).round()
		if w.layout==3:
			if grid.is_protected_basin(cell.x,cell.y): continue
			var blocked := false
			for site in w._basins()+[w._chunk_renderer.gorge]:
				if site.occludes(grid,w._rot_index,point):
					blocked = true
					break
			if blocked: continue
		var fjord: bool = w.layout==3 and w._fjord.has_pines(grid,cell)
		var shield: bool = w.layout==3 and w._chunk_renderer.shield.has_pines(grid,cell)
		var biome := grid.get_cell_biome(cell.x,cell.y) if w.is_continent_mode() else 0
		var sheet := "flora_trees"
		var slot := 0
		var variant := ""
		if biome!=0 and not fjord and not shield:
			sheet = "flora_biomes"
			slot = _resolve_biome_tree_col(biome,cell,tid)
		else:
			var record: Dictionary = entry.duplicate()
			record.id = tid
			slot = tid%2 if fjord else _resolve_tree_kind(record)
			if not fjord and not record.get("protected",false):
				var form := IsoTreeWind.Maples.pick(grid,cell,slot,shield)
				if form!="":
					slot = IsoTreeWind.Maples.OAK
					variant = IsoTreeWind.make_species_key(sheet,slot)+"/"+form
				elif shield: slot = tid%2
			if variant.is_empty():
				variant = grove.grove_key(sheet,slot,cell,"fjord" if fjord else ("shield" if shield else ""))
		var node := grove.create_clump_tree_node(sheet,slot,point,Vector2.ZERO,false,variant)
		if node==null:
			push_error("Missing tree slot "+sheet+str(slot))
			continue
		var local: Vector2i = cell if w.is_continent_mode() else cell-w.valley_rect.position
		node.z_index = Grid.cell_sort_y(Vector2(local),n,n,w._rot_index)+1
		w._sorted_layer.add_child(node)
		nodes.append(node)
		w._tree_visuals[tid] = {"wp":point,"node":node,"stage":"mature"}
		if reflection:
			var echo: Node2D = w._river_mirror.valley_canopy(node)
			echo.scale = Vector2(1,-1)
			echo.position = point+Vector2(0,9)
			reflection.add_child(echo)
	refresh = true

func light(w,sun: Vector3) -> void:
	for node in nodes: node.set_winter_bare(w.winter)
	grove.sync_atmosphere(w._dusk_amount,w._night_amount,0,0,0,float(w.winter),float(w.winter),
		w._last_snow_foliage_stage,sun,PackedVector4Array(),0)
	refresh = true

func step(w,dt: float) -> bool:
	var changed := IsoTreeWind.step_visible_trees(nodes,w._last_cull_rect.grow(140),dt,sim.state,w._rot_index)
	if changed: refresh = true
	return changed

func valley_echo(_w) -> void:
	if refresh and reflection:
		reflection.render_target_update_mode = SubViewport.UPDATE_ONCE
		refresh = false

func _resolve_tree_kind(tree_rec: Dictionary) -> int:
	if bool(tree_rec.get("protected", false)):
		return 5 # Founding Oak -> Ancient Mossy Broadleaf Tree!
	var gx: int = int(tree_rec.get("gx", 0))
	var gz: int = int(tree_rec.get("gz", 0))
	var h: int = posmod(gx * 73 + gz * 139 + int(tree_rec.get("id", 0)) * 29, 100)

	if sim.grid.relief_version >= Iberia.VERSION and Iberia.MEADOW.has_point(Vector2i(gx, gz)):
		if gz > Iberia.CENTER.y and h < 30:
			return 4
		return 1 if h < 15 or h > 82 else 5

	# Weeping Willows flourish near riverbanks
	var near_river: bool = false
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var t: String = sim.grid.get_terrain(gx + dx, gz + dz)
			if t == CityGridRef.TERRAIN_RIVER or t == CityGridRef.TERRAIN_BANK:
				near_river = true
				break
		if near_river:
			break
	if near_river and h < 52:
		return 4 # Riverbank Weeping Willow

	# Scenic Sakura blossoms & Broadleaf oaks near the central hamlet
	var center_tile: Vector2i = sim.grid.get_mayor_spawn_tile() if (sim != null and sim.grid != null) else Vector2i(12, 13)
	if absi(gx - center_tile.x) <= 6 and absi(gz - center_tile.y) <= 6:
		if h < 22:
			return 2 # Sakura A
		if h < 42:
			return 3 # Sakura B
		if h < 72:
			return 5 # Broadleaf Orchard
		return h % 2

	# Outer valley woodland: rich conifer + broadleaf + occasional cherry blossom
	if h < 34:
		return 0 # Old-Growth Pine
	if h < 66:
		return 1 # Compact Spruce
	if h < 84:
		return 5 # Broadleaf
	return 2 if (h % 2 == 0) else 3 # Sakura accent


func _resolve_biome_tree_col(biome_id: int, cell: Vector2i, tid: int) -> int:
	var h: int = posmod(cell.x * 59 + cell.y * 113 + tid * 17, 100)
	match biome_id:
		CityConfigRef.BIOME_JUNGLE:
			if h < 42:
				return 0 # Col 0: Jungle Giant Banyan
			if h < 76:
				return 3 # Col 3: Jungle Canopy Grove (Mahogany/Fig)
			return 1 # Col 1: Jungle Tropical Palm Cluster
		CityConfigRef.BIOME_CANYON:
			return 4 # Col 4: Canyon Twisted Scrub Pine
		CityConfigRef.BIOME_DELTA:
			return 6 # Col 6: Delta Weeping Cypress
		_:
			return 0
