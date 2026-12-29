extends "res://scripts/iso/iso_animated_basin.gd"

const Survey := preload("res://scripts/sim/atlantic_iguazu.gd")
const LAYERS := ["current", "spindrift", "veil"]
const OPACITY := [255, 154, 74]


func _init(site: Script = Survey) -> void:
	super(site, Vector2(664, 460), "IguazuReflection", Rect2(-384, -328, 768, 522), 32)


func _populate(world, turn: int, center: Vector2, depth: int, pin: Dictionary) -> bool:
	var directory: String = Atlas.Falls.DIR if survey == Atlas.SouthernFalls else survey.DIR
	for i in LAYERS.size():
		var path: String = directory + LAYERS[i] + str(turn) + ".png"
		if not _layer(world, "Iguazu_" + LAYERS[i], Assets.load_image_texture(path),
				center + Vector2(pin.x, pin.y), depth, 8, 4, Vector2(pin.w, pin.h), OPACITY[i] / 255.0):
			return false
	return true
