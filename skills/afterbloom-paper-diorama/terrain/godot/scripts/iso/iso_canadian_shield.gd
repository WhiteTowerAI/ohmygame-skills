extends "res://scripts/iso/iso_animated_basin.gd"

const Survey := preload("res://scripts/sim/atlantic_wonders.gd").Shield
const MIST := [Vector2(74, -172), Vector2(-159, -34), Vector2(17, 168)]
const OPACITY := [0.145, 0.10, 0.092]
const OFFSET := [17, 49, 78]


func _init() -> void:
	super(Survey, Vector2(664, 432), "ShieldReflection", Rect2(-292, -232, 584, 400), 96)


func has_pines(grid, cell: Vector2i) -> bool:
	return grid.relief_version >= Survey.VERSION and cell.distance_squared_to(Survey.CENTER) <= 70 * 70


func _populate(world, turn: int, center: Vector2, depth: int, pin: Dictionary) -> bool:
	var glints := Assets.load_image_texture(Survey.DIR + "glints%d.png" % turn)
	if not _layer(world, "LakeGlints", glints, center - Vector2(336, 216), depth, 8, 6, Vector2(672, 388), 0.74):
		return false
	var bird := Assets.load_image_texture(Survey.DIR + "dive%d.png" % turn)
	if not _layer(world, "Loon", bird, center + Vector2(pin.x, pin.y), depth, 12, 8, Vector2(192, 128)):
		return false
	var mist := Assets.load_image_texture(Survey.DIR + "mist.png")
	for i in MIST.size():
		var u: Vector2 = MIST[i]
		for k in turn:
			u = Vector2(-u.y, u.x)
		var at := center + Vector2(u.x, floorf(u.y * 0.5)) - Vector2(96, 27)
		if not _layer(world, "Mist%d" % i, mist, at, depth, 12, 8, Vector2(192, 36), OPACITY[i], OFFSET[i]):
			return false
		layers.back().flip_h = turn == 1 or turn == 2
	return true


func _animate(frame: int, frozen: bool) -> void:
	super(frame, frozen)
	for layer in layers:
		layer.visible = not frozen
