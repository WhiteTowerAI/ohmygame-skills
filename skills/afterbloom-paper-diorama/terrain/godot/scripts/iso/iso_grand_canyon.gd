extends "res://scripts/iso/iso_atlantic_relief.gd"

const Survey := preload("res://scripts/sim/atlantic_grand_canyon.gd")


func _init(full: bool = false) -> void:
	if full:
		super(Atlas.Canyon, Vector2(1088, 700), Vector2(2176, 1344), "ColoradoReflection")
	else:
		super(Survey, Vector2(352, 316), Vector2(704, 512), "ColoradoReflection")
