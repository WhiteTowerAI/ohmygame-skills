extends "res://scripts/iso/iso_animated_basin.gd"

## Thin current strands and slower eddies share the native river clock.
const Survey := preload("res://scripts/sim/atlantic_wonders.gd").Floodplain


func _init(west: bool = false) -> void:
	super(Atlas.River if west else Survey, Vector2(664, 432), "MississippiReflection", Rect2(-336, -212, 672, 396), 96)


func _populate(world, turn: int, center: Vector2, depth: int, pin: Dictionary) -> bool:
	var at := center + Vector2(pin.x, pin.y)
	var size_px := Vector2(pin.w, pin.h)
	var current := Assets.load_image_texture(Survey.DIR + "current%d.png" % turn)
	if not _layer(world, "MississippiCurrent", current, at, depth, 12, 8, size_px, 0.75):
		return false
	var rings := Assets.load_image_texture(Survey.DIR + "rings%d.png" % turn)
	return _layer(world, "MississippiRings", rings, at, depth, 8, 6, size_px, 0.61)


func _animate(frame: int, frozen: bool) -> void:
	super(frame, frozen)
	for layer in layers:
		layer.visible = not frozen
