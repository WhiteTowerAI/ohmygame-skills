extends Node2D
## Small fixed-camera exercise with the original art, projection and five shaders.
## L cycles light. 1..5 select a building era. Space freezes water and leaf poses.
const Grid = preload("res://scripts/iso/iso_grid_math.gd")
const ORIGIN := Vector2(-256, -144)
const SIZE := Vector2i(512, 320)
const TILES := "tiles/diorama_"
const GROVE := "weather_maps/trees/grove/"
const HOME := "buildings/bldg_"
const VIEWS := ["day", "dusk", "night"]
const SITES := [Vector2i(1,2), Vector2i(4,0), Vector2i(7,1), Vector2i(11,6),
	Vector2i(4,10), Vector2i(7,10)]
const WOOD := {
	Vector2i(0,2): "spire",
	Vector2i(0,9): "shield_tall", Vector2i(0,10): "crown", Vector2i(1,12): "blush",
	Vector2i(2,13): "lee", Vector2i(1,4): "willow", Vector2i(10,0): "sweep",
	Vector2i(12,1): "spire", Vector2i(13,4): "lake_maple", Vector2i(12,11): "copper_maple",
	Vector2i(2,8): "oak", Vector2i(13,10): "slope", Vector2i(5,13): "shield_short"
}
const Motion = preload("res://motion.gd")
var traffic := Motion.new()
var motion_on := false
var clock_s := 0.0
var frozen := false
var light := 0
var era := 1
var shadow: SubViewport
var mirror: SubViewport
var world: Node2D
var layers: Array[ShaderMaterial] = []
var timed: Array[ShaderMaterial] = []
var casters: Array[Dictionary] = []
var leaves: Array[Dictionary] = []
var lights := PackedVector4Array()
var shared_count := 0
var previous_pose := -1
var textures := {}

func _tex(key: String) -> Texture2D:
	if not textures.has(key):
		var path := "res://assets/iso/" + key + ".png"
		# Also works before PNG import or without editor caches.
		var img := Image.new()
		var result := img.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
		assert(result == OK, "Missing or invalid PNG " + key)
		textures[key] = ImageTexture.create_from_image(img)
	return textures[key]

func _shader(key: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/iso/iso_" + key + ".gdshader")
	layers.append(m)
	if key in ["paper_backdrop","water_reflection","atmosphere_overlay"]: timed.append(m)
	return m

func _grade(key: String, finish: String, emit := false) -> ShaderMaterial:
	var m := _shader("diorama_grade")
	m.set_shader_parameter(finish + "_finish",true)
	if key != "":
		m.set_shader_parameter("normal_tex",_tex(key + "_n"))
		m.set_shader_parameter("has_normal",1.0)
	if emit:
		m.set_shader_parameter("emit_tex",_tex(key + "_emit"))
		m.set_shader_parameter("has_emit",1.0)
	return m

func _sheet(parent: Node, key: String, pos: Vector2, z: int, mat: Material) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = _tex(key)
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = pos
	s.z_index = z
	s.material = mat
	parent.add_child(s)
	return s

func _surface(label: String) -> SubViewport:
	var v := SubViewport.new()
	v.name = label
	v.size = SIZE
	v.disable_3d = true
	v.transparent_bg = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(v)
	v.canvas_transform = Transform2D(0, -ORIGIN)
	return v

func _ready() -> void:
	var camera := Camera2D.new()
	camera.zoom = Vector2(2,2)
	camera.position = Vector2(0,-8)
	add_child(camera)
	var paper := ColorRect.new()
	var backdrop := CanvasLayer.new()
	backdrop.layer = -10
	add_child(backdrop)
	backdrop.add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.z_index = -100
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.material = _shader("paper_backdrop")
	shadow = _surface("Silhouette")
	mirror = _surface("BankMirror")
	_sheet(self,TILES+"river_bed",ORIGIN,-32,_grade("","ground"))
	var water := _shader("water_reflection")
	water.set_shader_parameter("reflection_tex",mirror.get_texture())
	water.set_shader_parameter("river_mask",_tex(TILES+"river_mask"))
	water.set_shader_parameter("local_river_optics",true)
	_sheet(self,TILES+"river_mask",ORIGIN,-28,water)
	_sheet(self,TILES+"ground_day",ORIGIN,-24,_grade(TILES+"ground","ground"))
	var shade := _shader("shadow_composite")
	shade.set_shader_parameter("shadow_tex",shadow.get_texture())
	shade.set_shader_parameter("island_clip_tex",_tex(TILES+"island_clip"))
	_sheet(self,TILES+"island_clip",ORIGIN,-14,shade)
	_sheet(self,TILES+"island_clip",ORIGIN,2020,_shader("atmosphere_overlay"))
	shared_count = layers.size()
	motion_on = "--motion" in OS.get_cmdline_user_args()
	_set_era(1)
	if "--proof" in OS.get_cmdline_user_args():
		frozen = true
		_proof.call_deferred()

func _set_era(number: int) -> void:
	era = number
	if world:
		world.free()
		for v in [shadow,mirror]:
			for n in v.get_children(): n.free()
		layers.resize(shared_count)
		leaves.clear()
		casters.clear()
	world = Node2D.new()
	add_child(world)
	lights.clear()
	for i in SITES.size():
		var coast := "algarve" if i%2 == 0 else "new_england"
		var plan := "return_e%d_cottage_" % era if era > 1 or i in [2,3] else "cottage_"
		var foot := Grid.footprint_bottom_world(SITES[i],Vector2i(2,2))
		var z := Grid.footprint_sort_y(SITES[i],Vector2i(2,2))
		var key := HOME+plan+coast
		_object(key,foot,Vector2(40,74),z,_grade(key,"architectural",true))
		lights.append(Vector4(foot.x-5,foot.y-15,48,1.0))
	var crossing := Vector2i(5,5)
	var post := Grid.footprint_bottom_world(crossing,Vector2i(2,2))
	_object(HOME+"bridge",post,Vector2(48,46),Grid.footprint_sort_y(crossing,Vector2i(2,2)),
		_grade(HOME+"bridge","architectural",true))
	for side in [-1,1]: lights.append(Vector4(post.x+side*19,post.y-24-side*9,31,0.8))
	for cell in WOOD:
		var foot := Grid.grid_to_world(Vector2(cell))
		var z := Grid.cell_sort_y(Vector2(cell))
		var key := GROVE + String(WOOD[cell])
		var paint := _grade(key,"foliage")
		for slot in [1,0]+range(2,_tex(key).get_width() >> 6):
			_object(key,foot,Vector2(32,56),z,paint,slot,z >> 3)
	previous_pose = -1
	if motion_on: traffic.mount(self)
	else: traffic.parts.clear()
	lighting(light)
	pose(int(clock_s*4))

func _object(key: String, foot: Vector2, anchor: Vector2, z: int, paint: Material,
		slot := -1, phase := 0) -> void:
	var front := _sheet(world,key,foot,z,paint)
	var cast := _sheet(shadow,key,foot,z,null)
	var echo := _sheet(mirror,key,foot,z,paint)
	# The fixed study uses a simple compressed reflection at the foot.
	echo.transform = Transform2D(Vector2.RIGHT,Vector2(0,-0.82),foot+Vector2(0,4))
	for s in [front,cast,echo]:
		s.offset = -anchor
		if slot >= 0:
			s.region_enabled = true
			s.region_rect = Rect2(slot*64,0,64,64)
	casters.append({"node":cast,"foot":foot,"tree":slot>=0})
	if slot >= 2:
		leaves.append({"copies":[front,cast,echo],"slot":slot,"phase":phase})

func refresh() -> void:
	for v in [shadow,mirror]: v.render_target_update_mode = SubViewport.UPDATE_ONCE

func lighting(index: int) -> void:
	light = index
	var dusk := 1.0 if index == 1 else 0.0
	var night := 1.0 if index == 2 else 0.0
	var sun: Vector3 = [Vector3(-0.60,0.72,0.35),Vector3(-0.78,0.48,0.40),Vector3(0.42,0.72,0.55)][index]
	var lamps := lights.duplicate()
	for i in lamps.size(): lamps[i].w *= 0.48*dusk+night
	for m in layers:
		m.set_shader_parameter("night_amount",night)
		m.set_shader_parameter("dusk_amount",dusk)
		m.set_shader_parameter("sun_dir",sun.normalized())
		m.set_shader_parameter("point_lights",lamps)
		m.set_shader_parameter("point_light_count",lamps.size())
	for part in casters:
		var foot: Vector2 = part.foot
		var sweep := Vector2(0.76,0.36).lerp(Vector2(1.06,0.42),dusk)
		if night > 0:
			var best := INF
			for lamp in lamps:
				var delta := foot-Vector2(lamp.x,lamp.y)
				if delta.length_squared() < best:
					best = delta.length_squared()
					sweep = delta.normalized()*Vector2(0.6,0.32)
		var base := foot + Vector2(0,1 if part.tree else -6)
		part.node.transform = Transform2D(Vector2.RIGHT,-sweep,base)
	if motion_on: traffic.sample(self,clock_s)
	refresh()

func pose(frame: int) -> void:
	var tick := frame % 16
	if tick == previous_pose: return
	previous_pose = tick
	for leaf in leaves:
		var row := 0
		if tick%8 in [2,3,4,5]:
			row = 1 + int(tick>=8)*2 + (tick+leaf.phase+leaf.slot)%2
		for copy in leaf.copies:
			copy.region_rect = Rect2(leaf.slot*64,row*64,64,64)
	refresh()

func _process(delta: float) -> void:
	if frozen: return
	clock_s += delta
	pose(int(clock_s*4))
	_time(clock_s)
	if motion_on: traffic.sample(self,clock_s)

func _time(t: float) -> void:
	for m in timed:
		m.set_shader_parameter("time_sec",t)

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo): return
	if event.is_command_or_control_pressed() or event.alt_pressed: return
	match event.keycode:
		KEY_M:
			motion_on = not motion_on
			_set_era(era)
		KEY_L: lighting((light+1)%3)
		KEY_SPACE: frozen = not frozen
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5: _set_era(event.keycode-KEY_0)

func _proof() -> void:
	for i in VIEWS.size():
		lighting(i)
		pose(0)
		_time(0.0)
		for frame in 4: await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img == null or img.is_empty() or img.save_png("res://"+VIEWS[i]+".png") != OK:
			push_error("Cannot capture a proof")
			get_tree().quit(1)
			return
	print("Native views saved: day dusk night")
	get_tree().quit()
