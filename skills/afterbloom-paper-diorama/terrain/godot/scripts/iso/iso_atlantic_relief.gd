extends RefCounted

## The foreground rim can obscure several cells. Use the nearest visible
## surface from the Aseprite depth pass for mouse and hemisphere selection.
const Atlas := preload("res://scripts/sim/atlantic_wonders.gd")
var survey: Script
const Grid := preload("res://scripts/iso/iso_grid_math.gd")
const Assets := preload("res://scripts/iso/iso_asset_io.gd")
var anchor: Vector2
var size: Vector2
var mirror_name: String
const MISS := Vector2i(-1, -1)
var _pick: Image
var _turn := -1
var _mirror: Sprite2D


func _init(site: Script, pin: Vector2, dimensions: Vector2, label: String) -> void:
	survey = site
	anchor = pin
	size = dimensions
	mirror_name = label


func origin(grid, turn: int) -> Vector2:
	return Grid.grid_to_world(Vector2(survey.CENTER), grid.grid_w, grid.grid_h, turn) - anchor


func pick(grid, turn: int, wp: Vector2) -> Vector2i:
	if grid.relief_version < survey.VERSION:
		return MISS
	var point := wp - origin(grid, turn)
	if not Rect2(Vector2.ZERO, size).has_point(point):
		return MISS
	if _turn != turn or _pick == null:
		_pick = Assets.load_rgba_image(survey.DIR + "pick%d.png" % turn)
		_turn = turn
	if _pick == null:
		return MISS
	var pixel := _pick.get_pixelv(Vector2i(point))
	if pixel.a8 == 0:
		return MISS
	if survey.VERSION >= Atlas.VERSION:
		var cell: Vector2i = survey.CENTER + Vector2i(pixel.r8 - 64, pixel.g8 - 64)
		return cell if Atlas.inside(cell, survey.CENTER) else MISS
	var p: Vector2i = survey.CENTER + Vector2i(pixel.r8 - 32, pixel.g8 - 32)
	return p if survey.inside(p) else MISS


func occludes(grid, turn: int, point: Vector2) -> bool:
	if grid.relief_version < survey.VERSION:
		return false
	# A prop behind a tall face must not sit on the painted skyline.
	for offset in [Vector2.ZERO, Vector2(-10, 5), Vector2(10, 5), Vector2(0, 10)]:
		if pick(grid, turn, point + offset) != MISS:
			return true
	return false


func release_mirror() -> void:
	if is_instance_valid(_mirror):
		_mirror.free()
	_mirror = null


func bind_mirror(world, buffer: SubViewport, region: Rect2) -> void:
	var grid = world.sim.grid
	var turn: int = world._rot_index
	var at := origin(grid, turn)
	if grid.relief_version < survey.VERSION or not region.intersects(Rect2(at, size)):
		if is_instance_valid(_mirror):
			_mirror.free()
		_mirror = null
		return
	if not is_instance_valid(_mirror):
		_mirror = Sprite2D.new()
		_mirror.name = mirror_name
		_mirror.centered = false
		_mirror.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		buffer.add_child(_mirror)
	_mirror.position = at
	_mirror.texture = world._load_iso_tex(survey.DIR + "mirror%d.png" % turn)
