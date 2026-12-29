extends RefCounted

# Replace references before the threaded plate loader prepares each batch.
# The caller passes a shallow copy so older towns retain the base manifest.
static func select_plates(plates: Array, weather: Dictionary, rotation: int, survey: Script, district: String) -> void:
	var keys: Array = survey.profile().plates[str(rotation)]
	for index in plates.size():
		var tile: Dictionary = plates[index]
		var key := "c%d_%d" % [tile.tx, tile.ty]
		if not key in keys:
			continue
		var stem := "r%d_%s" % [rotation, key]
		var replacement := tile.duplicate()
		replacement.has_water = true
		for layer in ["ground", "ground_n", "river_bed", "river_mask"]:
			replacement[layer] = survey.DIR + "plates/" + stem + "_" + layer + ".png"
		plates[index] = replacement
		var sky: Dictionary = weather[key].duplicate()
		sky.snow_map = "res://assets/iso/weather_maps/" + district + "/" + stem + "_snow.png"
		sky.ice_map = "res://assets/iso/weather_maps/" + district + "/" + stem + "_ice.png"
		weather[key] = sky
