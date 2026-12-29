extends RefCounted

## The same logical concentration grid drives the Valley and the Continent.
## One scalar per tile. The shader samples only the existing open-water mask.
var _field: ImageTexture
var _revision := -1
var _source := 0
var _rotation := -1
var _layer := 0
var _on := false


func clear() -> void:
	_field=null
	_source=0
	_layer=0
	_on=false
	_revision=-1


func sync(w) -> void:
	var state=w.sim.state
	var lake=state.planet
	var live: bool=state.era_level>=5 and lake.wet and lake.width==w.sim.grid.grid_w
	if not live and not _on: return
	var continent: bool=w.is_continent_mode()
	var plates: Array=[]
	var token:=0
	if continent:
		if not is_instance_valid(w._chunk_renderer):return
		plates=w._chunk_renderer._water_slab_plates
		if not plates.is_empty() and plates[0].water_mat!=null: token=plates[0].water_mat.get_instance_id()
	elif w._mat_water_refl!=null:token=w._mat_water_refl.get_instance_id()
	var link: bool=live!=_on or token!=_layer or _rotation!=w._rot_index or _source!=lake.get_instance_id()
	if live and (_source!=lake.get_instance_id() or _revision!=lake.water_revision):
		var values:=Image.create_from_data(lake.width,lake.height,false,Image.FORMAT_RF,lake.sediment.to_byte_array())
		if _field==null or _field.get_size()!=Vector2(values.get_size()):
			_field=ImageTexture.create_from_image(values)
			link=true
		else:
			_field.update(values)
		_revision=lake.water_revision
	if not link:return
	_rotation=w._rot_index
	_source=lake.get_instance_id()
	_layer=token
	_on=live
	if continent:
		for plate in plates: _bind(plate.water_mat,8.0)
		_bind(w._chunk_renderer.get_rotated_water_material(),8.0)
	else:
		_bind(w._mat_water_refl,0.0)


func _bind(mat: ShaderMaterial,lift: float) -> void:
	if mat==null:return
	mat.set_shader_parameter("has_sediment",_on)
	mat.set_shader_parameter("sediment_rotation",_rotation)
	mat.set_shader_parameter("sediment_lift",lift)
	mat.set_shader_parameter("sediment_tex",_field if _on else null)
