extends RefCounted

## A European valley with vineyard terraces. The painted river and roads share
## these corners. The seven demonstration buildings belong to the review only.
const VERSION := 11
const CENTER := Vector2i(307, 115)
const DIR := "res://assets/iso/tiles/willow_vale/"
const AREA := Rect2i(286, 91, 43, 49)
const GREEN := Rect2i(292, 100, 31, 30)


static func profile() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))
