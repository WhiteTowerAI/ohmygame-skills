extends Node2D

## The four directions are independent native drawings. The grid continues to
## own heights, walls, stock and building permits. This layer only owns sand
## and the survey targets, separate from the visible mineral prop atlas.
const Fit = preload("res://scripts/iso/iso_canyon_fit.gd")
const Assets = preload("res://scripts/iso/iso_asset_io.gd")
const GridMath = preload("res://scripts/iso/iso_grid_math.gd")
const Config = preload("res://scripts/sim/city_config.gd")
const WorldGen = preload("res://scripts/sim/biome_world_gen.gd")
const ICONS := "res://assets/iso/ui/ui_continent_icons.png"
const BASE := "res://assets/iso/sprites/"
const ANCHOR := Vector2(128, 124)
const SMALL_ANCHOR := Vector2(64, 64)
const NONE := Vector2i(-1,-1)

var sites: Array[Dictionary] = []
var deposits: Dictionary = {}
var _grid: CityGrid
var _maps: Dictionary = {}
var _anchors: Dictionary = {}
var _icons: Texture2D
var _revision := -1
var _rotation := 0
var visible_marks := 0


static func is_buried(kind: String, biome: int) -> bool:
	return biome == Config.BIOME_CANYON and (kind == Config.MINERAL_COPPER or kind == WorldGen.SURFACE_MINERAL_COAL_COPPER)


func reset() -> void:
	for sprite in get_children():
		sprite.free()
	sites.clear()
	deposits.clear()
	_maps.clear()
	_anchors.clear()
	_grid = null
	_icons = null
	_revision = -1
	visible_marks = 0


func _load_view(name_stem: String, small: bool, template: ShaderMaterial) -> Dictionary:
	var path := BASE + name_stem
	var day := Assets.load_texture(path + ".png")
	var normal := Assets.load_texture(path + "_n.png")
	var expected := Vector2(128,96) if small else Vector2(256,192)
	if day == null or normal == null or day.get_size() != expected or normal.get_size() != expected:
		push_error("Missing or mismatched sand maps for " + path)
		return {}
	var mat := template.duplicate() as ShaderMaterial
	mat.set_shader_parameter("normal_tex", normal)
	mat.set_shader_parameter("has_normal", 1.0)
	mat.set_shader_parameter("has_trail", 0.0)
	mat.set_shader_parameter("snow_world_remap", 0.0)
	var cap_path := "res://assets/iso/weather_maps/caps/" + name_stem + "_cap_map.png"
	if Assets.asset_exists(cap_path):
		mat.set_shader_parameter("snow_map", Assets.load_texture(cap_path))
		mat.set_shader_parameter("has_snow_map", 1.0)
	var view := {"texture":day, "mat":mat, "stem":name_stem}
	if small:
		return view
	# Keep the high-contrast data map in CPU memory. It never becomes a sprite.
	var image := Assets.load_rgba_image(path + "_pick.png")
	if image == null or image.get_size() != Vector2i(expected):
		push_error("Missing canyon survey mask for " + path)
		return {}
	var mask := BitMap.new()
	mask.create_from_image_alpha(image,0.5)
	var box := image.get_used_rect()
	var point := NONE
	var best := INF
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			if not mask.get_bit(x,y):
				continue
			var p := Vector2i(x,y)
			var dist := p.distance_squared_to(box.get_center())
			if dist < best:
				point = p
				best = dist
	if point == NONE:
		push_error("Empty canyon survey mask for " + path)
		return {}
	view["mask"] = mask
	view["point"] = Vector2(point) + Vector2(0.5,0.5) - ANCHOR
	return view


func setup(grid: CityGrid, rot: int, template: ShaderMaterial, grades: Array[ShaderMaterial]) -> void:
	reset()
	if grid == null or not grid.is_continent_mode():
		return
	_grid = grid
	_icons = Assets.load_texture(ICONS)
	for sources in [grid.wall_veins,grid.surface_minerals]:
		for tile in sources:
			if is_buried(sources[tile].kind,grid.get_cell_biome(tile.x,tile.y)):
				deposits[tile] = sources[tile].kind
	sites = Fit.select_sites(grid)
	for site in sites:
		var small: bool = site.get("small",false)
		var prefix := "drift_r" if small else "dune_cut_r"
		if not _maps.has(prefix):
			var variants: Array[Dictionary] = []
			for i in 4:
				var view := _load_view(prefix+str(i),small,template)
				if view.is_empty():
					reset()
					return
				variants.append(view)
				grades.append(view.mat)
			_maps[prefix] = variants
		var sp := Sprite2D.new()
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.centered = false
		sp.offset = -(SMALL_ANCHOR if small else ANCHOR)
		add_child(sp)
		site["sprite"] = sp
		site["prefix"] = prefix
		if not small and deposits.has(site.cell):
			_anchors[site.cell] = site
	set_turn(rot)


func set_turn(rot: int) -> void:
	if _grid == null:
		return
	_rotation = rot
	for site in sites:
		var view: Dictionary = _maps[site.prefix][posmod(rot+int(site.turn),4)]
		var sp: Sprite2D = site.sprite
		var fp := Vector2i.ONE
		if site.get("small",false):
			fp = Vector2i(4,2) if int(site.turn)%2 == 0 else Vector2i(2,4)
		var center := GridMath.footprint_center_world(site.cell,fp,_grid.grid_w,_grid.grid_h,rot)
		sp.position = center + Vector2(0,GridMath.elevation_offset_y(site.height))
		sp.texture = view.texture
		sp.material = view.mat
		site["view"] = view
	_revision = -1
	refresh()


func refresh() -> void:
	if _grid == null or _revision == _grid._version:
		return
	_revision = _grid._version
	for site in sites:
		var open := true
		for tile in site.cells:
			if _grid.has_road(tile.x,tile.y) or _grid.has_bridge(tile.x,tile.y) or _grid.get_building_id(tile.x,tile.y) != -1 or _grid.get_tree_id(tile.x,tile.y) != -1 or _grid.has_biome_landmark(tile.x,tile.y):
				open = false
				break
		site.sprite.visible = open


func set_snow(stage: int) -> void:
	for maps in _maps.values():
		for variant in maps:
			variant.mat.set_shader_parameter("snow_stage",stage)


func survey_point(tile: Vector2i) -> Vector2:
	if _anchors.has(tile):
		var site: Dictionary = _anchors[tile]
		if site.sprite.visible:
			return site.sprite.position + site.view.point
	return GridMath.get_cell_surface_center_world(tile,_grid.get_cell_corner_heights(tile.x,tile.y),
		_grid.grid_w,_grid.grid_h,_rotation)


func resolve(wp: Vector2, original: Vector2i) -> Vector2i:
	if _grid == null or not wp.is_finite():
		return original
	refresh()
	if deposits.has(original):
		return original if _grid.is_cell_unlocked(original.x,original.y) else NONE
	if _grid.is_in_bounds(original.x, original.y) and (
		_grid.has_road(original.x,original.y) or _grid.has_bridge(original.x,original.y)
		or _grid.get_building_id(original.x,original.y) != -1 or _grid.has_biome_landmark(original.x,original.y)
		or _grid.wall_veins.has(original) or _grid.surface_minerals.has(original)
		or _grid.deposits.has(original)):
		return original
	# A raised dune can put the projected seam above its original cell.
	for tile in _anchors:
		var site: Dictionary = _anchors[tile]
		if not site.sprite.visible or not _grid.is_cell_unlocked(tile.x,tile.y):
			continue
		var px := Vector2i((wp - site.sprite.position + ANCHOR).floor())
		if Rect2i(0,0,256,192).has_point(px) and site.view.mask.get_bitv(px):
			return tile
	# The ray hits the foremost slope. Retain a small guaranteed target for
	# the buried centre when the adjacent elevated tile overlaps the cell.
	for tile in deposits:
		if _grid.is_cell_unlocked(tile.x,tile.y) and wp.distance_squared_to(survey_point(tile)) < 16.0:
			return tile
	return original


func draw_survey(canvas: CanvasItem, enabled: bool) -> void:
	visible_marks = 0
	if not enabled or _grid == null or _icons == null:
		return
	refresh()
	for tile in deposits:
		if not _grid.is_cell_unlocked(tile.x,tile.y):
			continue
		var center := survey_point(tile).round()
		var mixed: bool = deposits[tile] == WorldGen.SURFACE_MINERAL_COAL_COPPER
		var pos := center - Vector2(8,16)
		if mixed:
			canvas.draw_texture_rect_region(_icons,Rect2(pos-Vector2(6,0),Vector2(16,16)),Rect2(0,0,16,16))
			pos.x += 6
		canvas.draw_texture_rect_region(_icons,Rect2(pos,Vector2(16,16)),Rect2(16,0,16,16))
		visible_marks += 1


func stats() -> Dictionary:
	refresh()
	var broad := 0
	var small := 0
	var mixed := 0
	for site in sites:
		if site.sprite.visible:
			if site.get("small",false): small += 1
			else: broad += 1
	for kind in deposits.values():
		if kind == WorldGen.SURFACE_MINERAL_COAL_COPPER: mixed += 1
	return {"large":broad,"small":small,"hidden_wall":deposits.size()-mixed,
		"hidden_mixed":mixed,"survey_targets":visible_marks}
