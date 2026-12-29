extends "res://scripts/iso/iso_animated_basin.gd"

## The same water clock drives the current, step pools and thin saddle mist.
const Survey := preload("res://scripts/sim/atlantic_wonders.gd").Headwaters
const SADDLES := [Vector3(-118, -96, 100), Vector3(143, 181, 51), Vector3(-209, 82, 96)]
const PHASES := [31, 65, 88]


func _init() -> void:
	super(Survey, Vector2(664, 432), "AndeanReflection", Rect2(-336, -212, 672, 396), 96)


func _populate(world, turn: int, center: Vector2, depth: int, pin: Dictionary) -> bool:
	var at := center + Vector2(pin.x, pin.y)
	var size_px := Vector2(pin.w, pin.h)
	var current := Assets.load_image_texture(Survey.DIR + "current%d.png" % turn)
	if not _layer(world, "Headwaters", current, at, depth, 12, 8, size_px, 0.82):
		return false
	var rapids := Assets.load_image_texture(Survey.DIR + "rapids%d.png" % turn)
	if not _layer(world, "StepPools", rapids, at, depth, 8, 6, size_px, 0.94):
		return false
	var mist := Assets.load_image_texture(Atlas.Shield.DIR + "mist.png")
	for i in SADDLES.size():
		var point: Vector3 = SADDLES[i]
		var ground := Vector2(point.x, point.y)
		for k in turn:
			ground = Vector2(-ground.y, ground.x)
		var pos := center + Vector2(ground.x - 96, floorf(ground.y / 2) - point.z - 18)
		if not _layer(world, "SaddleMist%d" % i, mist, pos, depth, 12, 8, Vector2(192, 36), 0.136, PHASES[i]):
			return false
	return true


func _animate(frame: int, frozen: bool) -> void:
	super(frame, frozen)
	for layer in layers:
		layer.visible = not frozen
