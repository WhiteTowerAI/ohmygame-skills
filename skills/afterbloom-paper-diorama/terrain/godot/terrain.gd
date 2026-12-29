extends Node2D
## Standalone host for the original 2D terrain modules. No save or city scene.
const Grid = preload("res://scripts/iso/iso_grid_math.gd")
const Cam = preload("res://scripts/iso/iso_camera_rotation.gd")
const Assets = preload("res://scripts/iso/iso_asset_io.gd")
const Catalog = preload("res://sites.gd")
const Woodland = preload("res://woodland.gd")
const Grade = preload("res://shaders/iso/iso_diorama_grade.gdshader")
const Renderer = preload("res://scripts/iso/iso_chunk_renderer.gd")
const MASK_SIZE := Vector2i(512,288)
var sim := {"grid": CityGrid.new(), "state": CityState.new()}
var _rot_index := 0
var _chunk_renderer: IsoChunkRenderer
var _sorted_layer: Node2D
var _shadow_viewport := SubViewport.new()
var _shadow_world_origin := Vector2.ZERO
var _shadow_world_size := Vector2.ZERO
var _last_cull_rect := Rect2()
var _sim_anim_time_sec := 0.0
var _dusk_amount := 0.0
var _night_amount := 0.0
var _rain_amount := 0.0
var _last_snow_foliage_stage := 0
var _weather_caps_lookup := {}
var _tree_visuals := {}
var _bridge_visuals := {}
var _building_visuals := {}
var _reed_visuals := []
var _landmark_renderer: Node
var _river_mirror := preload("res://scripts/iso/iso_river_mirror.gd").new()
var _alpine := preload("res://scripts/iso/iso_alpine_view.gd").new()
var _fjord := preload("res://scripts/iso/iso_fjord_view.gd").new()
var _saltwind := preload("res://scripts/iso/iso_saltwind.gd").new()
var wind := preload("res://scripts/sim/wind_sim.gd").new()
var trees := Woodland.new()
var trail := IsoTrailCanvas.new()
var waves := IsoWaterWaveSim.new()
var camera := Camera2D.new()
var turn_input := Cam.new()
var shadow := Sprite2D.new()
var mask := Node2D.new()
var lights: Array[ShaderMaterial] = []
var paper := ShaderMaterial.new()
var shadow_material := ShaderMaterial.new()
var valley_water: ShaderMaterial
var valley_origin := Vector2.ZERO
var valley_rect := Rect2i()
var valley_draw: Node2D
var focus := Vector2.ZERO
var offset_y := 0.0
var current := 0
var layout := -1
var language := "en"
var frozen := false
var winter := false
var light := 0
var pending_drop := Vector2.INF
var hovered := Vector2i(-1,-1)

func option(key: String, fallback := "") -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--"+key+"="): return arg.get_slice("=",1)
	return fallback

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	if not FileAccess.file_exists("res://assets/iso/tiles/atlantic/continent_slab_manifest.json"):
		push_error("Terrain data missing. Run scripts/terrain.py with the Terrain-Data archive.")
		get_tree().quit(1)
		return
	var lang := option("lang",OS.get_locale_language())
	if lang == "zh": lang = "zh-CN"
	if Catalog.NAMES.has(lang): language = lang
	var args := OS.get_cmdline_user_args()
	var start := Catalog.index_of(option("site","iguazu"))
	if start < 0:
		push_error("Unknown terrain site")
		get_tree().quit(1)
		return
	_rot_index = posmod(int(option("turn","0")),4)
	light = clampi(int(option("light","0")),0,2)
	winter = "--winter" in args
	frozen = "--paused" in args
	add_child(camera)
	var backdrop := CanvasLayer.new()
	backdrop.layer = -10
	add_child(backdrop)
	var rect := ColorRect.new()
	backdrop.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.shader = preload("res://shaders/iso/iso_paper_backdrop.gdshader")
	rect.material = paper
	_shadow_viewport.transparent_bg = true
	_shadow_viewport.disable_3d = true
	_shadow_viewport.world_2d = World2D.new()
	_shadow_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_shadow_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_shadow_viewport)
	_shadow_viewport.add_child(mask)
	mask.draw.connect(_draw_shadows)
	shadow_material.shader = preload("res://shaders/iso/iso_shadow_composite.gdshader")
	shadow.centered = false
	shadow.material = shadow_material
	shadow.z_index = -14
	add_child(shadow)
	add_child(trail)
	add_child(waves)
	trail.configure(MASK_SIZE)
	waves.configure(MASK_SIZE)
	wind.reset_state(sim.state)
	wind.set_override(sim.state,true,0.65)
	trees.prepare()
	jump(start)

func _exit_tree() -> void:
	if is_instance_valid(_sorted_layer): _unmount()
	trees.release()

func is_continent_mode() -> bool:
	return layout in [1,2,3]

func is_water_reflection_paused_by_freeze() -> bool:
	return winter

func _is_cell_unlocked_for_visuals(cell: Vector2i) -> bool:
	return not is_continent_mode() or sim.grid.is_cell_unlocked(cell.x,cell.y)

func _load_iso_tex(path: String) -> Texture2D:
	var image := Assets.load_image_texture(path)
	if image == null: push_error("Missing terrain texture "+path)
	return image

func _get_shaded_material(_emit: String, normal: String, albedo := "") -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Grade
	if not normal.is_empty():
		mat.set_shader_parameter("normal_tex",_load_iso_tex(normal))
		mat.set_shader_parameter("has_normal",1.0)
	if _weather_caps_lookup.has(albedo):
		mat.set_shader_parameter("snow_map",_load_iso_tex(_weather_caps_lookup[albedo]))
		mat.set_shader_parameter("has_snow_map",1.0)
	_apply(mat)
	lights.append(mat)
	return mat

func _basins() -> Array:
	return [_chunk_renderer.falls,_chunk_renderer.andes,_chunk_renderer.shield,
		_chunk_renderer.amazon,_chunk_renderer.floodplain]

func _unmount() -> void:
	if is_instance_valid(_chunk_renderer):
		for obj in _basins():
			obj.clear()
			obj.release_mirror()
		_chunk_renderer.gorge.release_mirror()
	_saltwind.clear()
	_river_mirror.clear()
	_fjord = preload("res://scripts/iso/iso_fjord_view.gd").new()
	_alpine = preload("res://scripts/iso/iso_alpine_view.gd").new()
	trees.clear()
	_tree_visuals.clear()
	lights.clear()
	valley_water = null
	if is_instance_valid(valley_draw): valley_draw.free()
	if is_instance_valid(_sorted_layer): _sorted_layer.free()

func jump(index: int) -> void:
	current = posmod(index,Catalog.LIST.size())
	var site: Array = Catalog.LIST[current]
	focus = Vector2(site[2])
	offset_y = site[3]
	camera.zoom = Vector2.ONE*float(site[4])
	if layout != site[1]: _load_layout(site[1])
	_reframe()
	_title()

func _load_layout(mode: int) -> void:
	_unmount()
	if is_instance_valid(_chunk_renderer): _chunk_renderer.free()
	layout = mode
	if is_continent_mode():
		sim.grid.load_continent_layout(42096,false,mode)
		sim.grid.unlocked_sectors.fill(true)
		_chunk_renderer = Renderer.new()
		_chunk_renderer.z_index = -26
		add_child(_chunk_renderer)
		_chunk_renderer.setup(sim.grid,_rot_index)
	else:
		sim.grid.load_layout()
	_mount()

func _mount() -> void:
	trail.clear_canvas()
	waves.clear_waves()
	pending_drop = Vector2.INF
	_sorted_layer = Node2D.new()
	add_child(_sorted_layer)
	if layout == 3:
		_alpine.rebuild(self)
		_fjord.rebuild(self)
	if not is_continent_mode(): _valley()
	trees.build(self)
	_light()

func turn(steps: int) -> void:
	if steps == 0: return
	_unmount()
	_rot_index = posmod(_rot_index+steps,4)
	if is_continent_mode(): _chunk_renderer.set_diorama_rotation(_rot_index)
	_mount()
	_reframe()
	_title()

func _valley() -> void:
	var origin: Vector2i = {18:Vector2i(5,5),24:Vector2i(4,2),28:Vector2i.ZERO}[layout]
	valley_rect = Rect2i(origin,Vector2i.ONE*layout)
	valley_origin = {18:Vector2(-320,-176),24:Vector2(-416,-212),28:Vector2(-480,-256)}[layout]
	var suffix := "" if _rot_index==0 else "_r%d" % _rot_index
	var id := "valley_slab_%d" % layout+suffix
	var stem := "res://assets/iso/tiles/"+id
	var snow := "res://assets/iso/weather_maps/valley/"+id
	valley_draw = Node2D.new()
	valley_draw.position = valley_origin
	add_child(valley_draw)
	var surface := _load_iso_tex(stem+"_river_mask.png")
	valley_water = ShaderMaterial.new()
	valley_water.shader = preload("res://shaders/iso/iso_water_reflection.gdshader")
	valley_water.set_shader_parameter("river_mask",surface)
	valley_water.set_shader_parameter("canvas_size",surface.get_size())
	valley_water.set_shader_parameter("local_river_optics",true)
	valley_water.set_shader_parameter("ice_map",_load_iso_tex(snow+"_ice_map.png"))
	valley_water.set_shader_parameter("has_ice_map",1.0)
	var ground := _get_shaded_material("",stem+"_ground_n.png")
	ground.set_shader_parameter("ground_finish",true)
	ground.set_shader_parameter("snow_map",_load_iso_tex(snow+"_snow_map.png"))
	ground.set_shader_parameter("has_snow_map",1.0)
	lights.append(valley_water)
	for info in [["_river_bed",-32,_get_shaded_material("","")],["_river_mask",-28,valley_water],["_ground",-24,ground]]:
		var sp := Sprite2D.new()
		sp.texture = _load_iso_tex(stem+info[0]+".png")
		sp.centered = false
		sp.z_index = info[1]
		sp.material = info[2]
		valley_draw.add_child(sp)
	shadow_material.set_shader_parameter("island_clip_tex",_load_iso_tex(stem+"_island_clip.png"))

func project(cell: Vector2) -> Vector2:
	if is_continent_mode(): return _chunk_renderer.get_continuous_surface_world(cell.x,cell.y)
	return Grid.grid_to_world(cell-Vector2(valley_rect.position),layout,layout,_rot_index)

func _height(x: int,y: int) -> float:
	var c := _chunk_renderer.get_active_cell_corners(x,y)
	return (c.x+c.y+c.z+c.w)*0.25

func pick(wp: Vector2) -> Vector2i:
	if not is_continent_mode():
		return Grid.world_to_grid(wp,layout,layout,_rot_index)+valley_rect.position
	if layout == 3:
		for relief in _basins()+[_chunk_renderer.gorge]:
			var picked: Vector2i = relief.pick(sim.grid,_rot_index,wp)
			if picked.x>=0: return picked
	var p := Grid.world_to_grid_elevated(wp,_height,sim.grid.grid_w,sim.grid.grid_h,_rot_index)
	return _chunk_renderer.canyon.resolve(wp,p)

func _reframe() -> void:
	camera.position = (project(focus)+Vector2(0,offset_y)).round()
	camera.force_update_scroll()
	var extent := get_viewport_rect().size/camera.zoom
	_last_cull_rect = Rect2(camera.position-extent/2,extent)
	if is_continent_mode(): _chunk_renderer.update_frustum_culling(_last_cull_rect)
	_shadow_world_size = (extent+Vector2(260,260)).ceil() if is_continent_mode() else shadow_material.get_shader_parameter("island_clip_tex").get_size()
	_shadow_world_origin = (camera.position-_shadow_world_size/2).floor() if is_continent_mode() else valley_origin
	_shadow_viewport.size = Vector2i(_shadow_world_size)
	_shadow_viewport.canvas_transform = Transform2D(0,-_shadow_world_origin)
	shadow.texture = _shadow_viewport.get_texture()
	shadow.position = _shadow_world_origin
	shadow_material.set_shader_parameter("shadow_tex",shadow.texture)
	shadow_material.set_shader_parameter("use_island_clip",0.0 if is_continent_mode() else 1.0)
	shadow_material.set_shader_parameter("shadow_world_origin",_shadow_world_origin)
	shadow_material.set_shader_parameter("shadow_world_size",_shadow_world_size)
	shadow_material.set_shader_parameter("continent_grid_size",float(sim.grid.grid_w))
	_trigger_shadow_viewport_update()
	_river_mirror.dirty = true
	_step(0.0)

func _sun() -> Vector3:
	return Vector3([Vector3(-0.60,0.72,0.35),Vector3(-0.78,0.48,0.40),Vector3(0.42,0.72,0.55)][light]).normalized()

func _apply(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("sun_dir",_sun())
	mat.set_shader_parameter("dusk_amount",_dusk_amount)
	mat.set_shader_parameter("night_amount",_night_amount)
	mat.set_shader_parameter("season_winter",float(winter))
	mat.set_shader_parameter("winter_cool",float(winter))
	mat.set_shader_parameter("snow_stage",4 if winter else 0)
	mat.set_shader_parameter("freeze_amount",float(winter))
	mat.set_shader_parameter("ice_snow_stage",3 if winter else 0)

func _light() -> void:
	_dusk_amount = float(light==1)
	_night_amount = float(light==2)
	_last_snow_foliage_stage = 3 if winter else 0
	for mat in lights+[paper,shadow_material]: _apply(mat)
	if is_continent_mode():
		_chunk_renderer.set_atmosphere_weights(_dusk_amount,_night_amount,0,0,0,float(winter))
		_chunk_renderer.set_winter_weather_visuals(4 if winter else 0,_last_snow_foliage_stage,float(winter),3 if winter else 0,float(winter))
		_chunk_renderer.sync_point_lights(_sun(),PackedVector4Array(),0)
	trees.light(self,_sun())
	_trigger_shadow_viewport_update()
	_river_mirror.dirty = true

func _trigger_shadow_viewport_update() -> void:
	mask.queue_redraw()
	_shadow_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _draw_shadows() -> void:
	var axis := Vector2(0.76,0.36).lerp(Vector2(1.06,0.42),_dusk_amount)
	var area := Rect2(_shadow_world_origin,_shadow_world_size).grow(96)
	var tint := Color(0,0,0,1.0-_night_amount*0.6)
	for tree in trees.nodes:
		if area.has_point(tree.position):
			tree.draw_shadow_silhouette(mask,Transform2D(Vector2.RIGHT,-axis,tree.position+Vector2.DOWN),tint)
	mask.draw_set_transform_matrix(Transform2D.IDENTITY)
	_saltwind.shadows(mask,area,-axis,tint)

func _waves() -> void:
	var center := camera.position if pending_drop==Vector2.INF else pending_drop
	var origin := Vector2i(center)-MASK_SIZE/2
	var plates := _chunk_renderer.get_visible_water_plates_for_rect(Rect2(Vector2(origin),Vector2(MASK_SIZE)))
	waves.set_water_plates(plates,float(winter))
	if pending_drop!=Vector2.INF:
		trail.add_dot(pending_drop,Vector2(3,2),0.65)
		pending_drop = Vector2.INF
	trail.step_and_draw(origin)
	waves.step_waves(trail.get_trail_texture(),origin,plates.is_empty(),trail.has_fresh_impulse())
	_chunk_renderer.set_trail_and_wave_textures(trail.get_trail_texture(),origin,MASK_SIZE,waves.get_wave_texture(),origin,MASK_SIZE)

func _step(dt: float) -> void:
	_sim_anim_time_sec += dt
	paper.set_shader_parameter("time_sec",_sim_anim_time_sec)
	if dt>0:
		wind.step(sim.state,dt)
		if trees.step(self,dt): _trigger_shadow_viewport_update()
	if is_continent_mode():
		_chunk_renderer.set_paused(frozen)
		_chunk_renderer.set_water_time(_sim_anim_time_sec)
		if dt>0: _waves()
		if layout==3:
			_fjord.sync(self)
			for basin in _basins(): basin.sync(self)
			_saltwind.sync(self)
		_river_mirror.sync(self,dt)
	else:
		valley_water.set_shader_parameter("time_sec",_sim_anim_time_sec)
		trees.valley_echo(self)

func _process(delta: float) -> void:
	if layout<0: return
	_step(0.0 if frozen else minf(delta,0.1))

func _title() -> void:
	if get_viewport() != get_tree().root: return
	get_window().title = "%s   %d°   %d×     %s" % [Catalog.NAMES[language][current],90*_rot_index,roundi(camera.zoom.x),Catalog.HELP[language]]

func _unhandled_input(event: InputEvent) -> void:
	if layout<0: return
	if event is InputEventMouseButton:
		if turn_input.handle_mouse_button(event,true,true).consumed: return
		if not event.pressed: return
		if event.button_index==MOUSE_BUTTON_RIGHT: turn(-1 if event.alt_pressed else 1)
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			camera.zoom = Vector2.ONE*clampf(camera.zoom.x+(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1),1,4)
			_reframe()
			_title()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			var wp := get_global_mouse_position()
			hovered = pick(wp)
			if is_continent_mode() and not frozen and not winter: pending_drop=wp
			get_window().title = "%s   %d°   (%d,%d)" % [Catalog.NAMES[language][current],_rot_index*90,hovered.x,hovered.y]
	elif event is InputEventMouseMotion:
		var drag := turn_input.handle_mouse_motion(event,true,false,Vector2.ZERO,true)
		if drag.step_delta: turn(drag.step_delta)
		elif event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			var p: Vector2 = camera.position-event.relative/camera.zoom
			var n: int = sim.grid.grid_w
			focus = Cam.compute_focal_grid_f(p,is_continent_mode(),_chunk_renderer,_height,n,n,valley_rect,layout,_rot_index)
			var bounds := Rect2i(0,0,n,n) if is_continent_mode() else valley_rect
			focus = focus.clamp(Vector2(bounds.position),Vector2(bounds.end-Vector2i.ONE))
			offset_y = 0.0
			_reframe()
	elif event is InputEventKey and event.pressed and not event.echo and not event.is_command_or_control_pressed():
		match event.keycode:
			KEY_LEFT: jump(current-1)
			KEY_RIGHT: jump(current+1)
			KEY_HOME: jump(current)
			KEY_L:
				light = (light+1)%3
				_light()
			KEY_W:
				winter = not winter
				_light()
				_step(0.0)
			KEY_SPACE: frozen = not frozen
