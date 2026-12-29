extends RefCounted
## One off-screen image, shared by all visible portions of the same river.
## Match the shadow camera's padded world window, not the size of the map.
## Surface ripples run on the existing water clock between mirror updates.
const REFRESH := 0.10
var _buffer: SubViewport
var _window := Rect2()
var _sheets: Array[ShaderMaterial] = []
var _masks: Array[Dictionary] = []
var _local_masks: Array[Dictionary] = []
var _casts: Array[Cast] = []
var _first_plate := 0
var _elapsed := 0.0
var _light := Vector4(-1,-1,-1,-1)
var dirty := true
var renders := 0
var mounts := 0


class Cast:
	extends Node2D
	var source: Node2D
	var depth := 0.0
	var local := Vector2.ZERO
	var tree := false
	var shell := false
	var frame := Rect2()

	func _draw() -> void:
		if not is_instance_valid(source): return
		if tree and source.has_method("draw_reflection_silhouette"):
			source.draw_reflection_silhouette(self,Transform2D.IDENTITY)
			return
		var spr := source as Sprite2D
		if not spr or not spr.texture: return
		var rect := spr.get_rect()
		var src := spr.region_rect if spr.region_enabled else Rect2(Vector2.ZERO,spr.texture.get_size())
		frame = spr.region_rect
		if tree:
			if spr.flip_h: rect.size.x = -rect.size.x
			draw_texture_rect_region(spr.texture,rect,src)
			return
		# Reverse height about each wall's own base. A simple flip of the
		# whole image would invert the street perspective and show roof tops.
		var width := int(rect.size.x)
		for col in range(0,width,2):
			var dx := local.x+rect.position.x+col
			var side := floorf(absf(dx+1.0)*0.5)
			var toe := maxf(depth-side,0.0)
			var cut := maxf(0.0,roundf(depth*1.45)-side) if shell else 0.0
			var height := rect.size.y-cut
			if height<1.0: continue
			var top := roundf((rect.position.y+local.y+cut)*0.91-1.91*toe)
			var n := mini(2,width-col)
			var sx := width-col-n if spr.flip_h else col
			var area := Rect2(src.position.x+sx,src.position.y+cut,n,height)
			draw_texture_rect_region(spr.texture,Rect2(dx,top,-n if spr.flip_h else n,roundf(height*0.91)),area)

	func refresh() -> bool:
		if not is_instance_valid(source): return false
		visible = source.visible
		if material != source.material: material=source.material
		if tree or (source is Sprite2D and frame!=source.region_rect):
			queue_redraw()
		return true


# Each bridge tile shares a 16-pixel run and a seven-pixel half-width
# with the adjoining arch. Mirror its front masonry, never the deck top.
class BridgeCast extends Cast:
	var direction := 1
	var segment := "mid"
	var era := 2

	# The far lantern is behind the stonework. Its bead reflects through
	# an arch only where the nearer face leaves the water exposed.
	func _lantern(spr: Sprite2D, anchor: Vector2) -> void:
		var post := -9 if segment=="start" else (9 if segment=="end" else 0)
		var x := direction*(post+6)
		var foot := (post-6)*0.5
		var height := 11.4 if post==0 else 6.97
		var top := floori(foot-height+0.5)-8
		var src := Rect2(anchor.x+x-1,anchor.y+top,3,5)
		draw_texture_rect_region(spr.texture,Rect2(x-1,top-2.0*(foot+1.0),3,5),src)


	func _draw() -> void:
		var spr := source as Sprite2D
		if not is_instance_valid(spr) or not spr.texture: return
		var anchor := -spr.offset
		frame = spr.region_rect
		if era<5: _lantern(spr,anchor)
		var first := -10 if segment in ["start","single"] else -8
		var last := 10 if segment in ["end","single"] else 7
		# Local Y is inverted by the cast. Each column has a different
		# waterline, otherwise the arches meet as a row of sawteeth.
		for along in range(first,last+1):
			var x := direction*(along-7)
			var edge := floori((along+7)*0.5)+1
			var height := 12
			if era==5 and abs(along)==4:
				# The Era V rail has two lights along the near face.
				height=16
			elif (along<0 and segment in ["single","start"]) or (along>0 and segment in ["single","end"]):
				var run := float(abs(along))
				var ramp := run*0.1 if segment=="single" else maxf(0,(run-2)/12.0)
				height-=roundi(4.8*ramp*ramp)
			var area := Rect2(anchor.x+x,anchor.y+edge-height,1,height)
			draw_texture_rect_region(spr.texture,Rect2(x,-edge-height,1,height),area)


# Valley uses its own reflection viewport. Follow the source node's
# redraws so the normal, snow and leaf frames always share an atlas.
func valley_canopy(source: Node2D) -> Node2D:
	var echo := Cast.new()
	echo.source = source
	echo.tree = true
	echo.material = source.material
	source.draw.connect(echo.refresh)
	return echo


func _clear_casts() -> void:
	for part in _casts:
		if is_instance_valid(part): part.free()
	_casts.clear()


func clear() -> void:
	for mat in _sheets:
		mat.set_shader_parameter("reflection_tex",null)
		mat.set_shader_parameter("mirror_region",Vector4.ZERO)
		mat.set_shader_parameter("has_reflection",0.0)
	_sheets.clear()
	_masks.clear()
	_local_masks.clear()
	_first_plate=0
	_clear_casts()
	if is_instance_valid(_buffer):
		_buffer.queue_free()
	_buffer=null
	_window=Rect2()
	dirty=true


func _bind(w,plates: Array) -> void:
	if not is_instance_valid(_buffer):
		_buffer = SubViewport.new()
		_buffer.name = "RiverMirror"
		_buffer.disable_3d=true
		_buffer.transparent_bg=true
		_buffer.world_2d=World2D.new()
		_buffer.canvas_item_default_texture_filter=Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		_buffer.render_target_update_mode=SubViewport.UPDATE_DISABLED
		w.add_child(_buffer)
	_masks.clear()
	_local_masks.clear()
	_sheets.clear()
	_first_plate = plates[0].get_instance_id()
	for plate in plates:
		if not plate.water_mat or not plate.river_mask_tex: continue
		_sheets.append(plate.water_mat)
		_masks.append({"bounds":plate.world_bounds,"water":plate.water_sprite})
	dirty=true


# Coarse shoreline rejection before mounting draw commands. The shader's
# exact mask owns the final pixel edge, including bends and split channels.
func _over_water(bounds: Rect2) -> bool:
	var region := _window.intersection(bounds)
	if not region.has_area(): return false
	for m in _local_masks:
		var box: Rect2 = m.bounds.intersection(region)
		if not box.has_area(): continue
		var start := Vector2i(box.position-m.bounds.position)
		var end := Vector2i(box.end-m.bounds.position)
		var water: Sprite2D = m.water
		for y in range(start.y,end.y,6):
			for x in range(start.x,end.x,8):
				if water.is_pixel_opaque(Vector2(x,y)): return true
	return false


func _add(node: Node2D,at: Vector2,z: int,depth: float,local: Vector2,tree: bool,shell: bool) -> void:
	var echo := Cast.new()
	echo.tree=tree
	echo.shell=shell
	echo.source=node
	echo.depth=depth
	echo.local=local
	echo.z_index=z
	echo.material=node.material
	echo.position=at.round()
	echo.scale=Vector2(1,-0.96 if tree else -1.0)
	echo.visible=node.visible
	_buffer.add_child(echo)
	_casts.append(echo)


func _building(view: Dictionary) -> void:
	var root: Node2D = view.root
	if not is_instance_valid(root) or not root.visible: return
	var body: Sprite2D = view.get("body",view.get("sprite"))
	if not is_instance_valid(body) or not body.visible or not body.texture: return
	var center: Vector2 = view.spec.get("center_anchor",-body.offset)
	var foot: Vector2 = view.spec.get("bottom_anchor",center+Vector2(0,16))
	var depth := maxf(4.0,foot.y-center.y)
	var r := body.get_rect()
	var high := r.size.y+depth
	var stack: Dictionary = view.get("tower_stack",{})
	if not stack.is_empty(): high = maxf(high,depth*2.0-float(stack.top_y_offset))
	var at := root.position+Vector2(0,6)
	if not _over_water(Rect2(at+Vector2(r.position.x,0),Vector2(r.size.x,high))): return
	for spr in root.get_children():
		if not spr is Sprite2D or not spr.texture or spr==view.get("smoke"): continue
		_add(spr,at,root.z_index,depth,spr.position,false,spr==body and stack.is_empty())
		for sub in spr.get_children():
			if sub is Sprite2D and sub.texture:
				_add(sub,at,root.z_index,depth,spr.position+sub.position,false,false)


func _mount(w,region: Rect2) -> void:
	_clear_casts()
	mounts+=1
	_window=region
	var pixels: Vector2i = w._shadow_viewport.size
	if _buffer.size!=pixels: _buffer.size=pixels
	var density := Vector2(pixels)/region.size
	w._fjord.bind_mirror(w, _buffer)
	w._chunk_renderer.gorge.bind_mirror(w, _buffer, region)
	w._chunk_renderer.falls.bind_mirror(w, _buffer, region)
	w._chunk_renderer.shield.bind_mirror(w, _buffer, region)
	w._chunk_renderer.floodplain.bind_mirror(w, _buffer, region)
	w._chunk_renderer.andes.bind_mirror(w, _buffer, region)
	w._chunk_renderer.amazon.bind_mirror(w, _buffer, region)
	_buffer.canvas_transform=Transform2D(Vector2(density.x,0),Vector2(0,density.y),-region.position*density)
	var uv := Vector4(region.position.x,region.position.y,region.size.x,region.size.y)
	for mat in _sheets:
		mat.set_shader_parameter("mirror_region",uv)
		mat.set_shader_parameter("reflection_tex",_buffer.get_texture())
		mat.set_shader_parameter("has_reflection",1.0)
	# A moving camera can touch only part of the Atlantic sheet set. Keep
	# exact mask tests for every object close enough to cast into this window.
	_local_masks.clear()
	for mask in _masks:
		if region.intersects(mask.bounds):
			_local_masks.append(mask)
	var nearby := region.grow(72.0)
	for record in w._tree_visuals.values():
		if not nearby.has_point(record.wp): continue
		var tree: Node2D = record.node
		if not is_instance_valid(tree) or record.stage=="stump": continue
		var at: Vector2 = record.wp+Vector2(0,9)
		if _over_water(Rect2(at-Vector2(32,5),Vector2(64,65))):
			_add(tree,at,tree.z_index,0,Vector2.ZERO,true,false)
	# A bank segment can be narrower than the coarse shoreline test.
	# Cull by the padded camera and leave its pixel edge to the river mask.
	for piece in w._bridge_visuals.values():
		var spr: Sprite2D = piece.node
		if not is_instance_valid(spr) or not spr.visible or not nearby.has_point(spr.position): continue
		var echo := BridgeCast.new()
		echo.source=spr
		echo.direction=-1 if piece.is_ns else 1
		echo.segment=piece.segment
		echo.era=piece.spec.get("era_variant",2)
		echo.position=spr.position
		echo.scale=Vector2(1,-1)
		echo.z_index=spr.z_index
		echo.material=spr.material
		echo.modulate=Color(0.94,0.97,1.0)
		_buffer.add_child(echo)
		_casts.append(echo)
	for plant in w._saltwind.plants:
		if not plant.visible or not nearby.has_point(plant.position): continue
		var toe: Vector2 = plant.position + Vector2(0,3)
		if _over_water(Rect2(toe - Vector2(56,2),Vector2(112,82))):
			_add(plant,toe,plant.z_index,0.0,Vector2.ZERO,true,false)
	for reed in w._reed_visuals:
		if not is_instance_valid(reed) or not reed.visible: continue
		var at: Vector2 = reed.position + Vector2(0,3)
		if _over_water(Rect2(at - Vector2(14,2),Vector2(28,22))):
			_add(reed,at,reed.z_index,0.0,Vector2.ZERO,true,false)
	for view in w._building_visuals.values(): _building(view)
	if is_instance_valid(w._landmark_renderer):
		for view in w._landmark_renderer._landmark_visuals.values(): _building(view)
	dirty=false


func sync(w,dt: float) -> void:
	if not w.is_continent_mode() or not is_instance_valid(w._chunk_renderer):
		if _buffer!=null: clear()
		return
	var plates: Array = w._chunk_renderer._water_slab_plates
	if plates.is_empty():
		if _buffer!=null: clear()
		return
	if _first_plate!=plates[0].get_instance_id(): _bind(w,plates)
	var region := Rect2(w._shadow_world_origin,w._shadow_world_size)
	if not region.has_area(): return
	var moved: bool = region!=_window or _buffer.size!=w._shadow_viewport.size
	var lighting := Vector4(w._dusk_amount,w._night_amount,w._rain_amount,w._last_snow_foliage_stage)
	var relight := _light.distance_squared_to(lighting)>0.001
	var rebuild: bool = dirty or moved
	if not rebuild and w.is_water_reflection_paused_by_freeze(): return
	_elapsed+=dt
	if not rebuild and not relight and (_elapsed<REFRESH or _casts.is_empty() or dt<=0): return
	if rebuild:
		_mount(w,region)
	else:
		for part in _casts:
			if not part.refresh(): dirty=true
		if dirty: _mount(w,region)
	_light=lighting
	_elapsed=0.0
	_buffer.render_target_update_mode=SubViewport.UPDATE_ONCE
	renders+=1
