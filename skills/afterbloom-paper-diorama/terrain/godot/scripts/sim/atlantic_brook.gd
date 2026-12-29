extends RefCounted

## A buildable valley in New England. The painted river and roads share
## these corners. The six demonstration buildings belong to the review only.
const VERSION := 10
const CENTER := Vector2i(114, 225)
const DIR := "res://assets/iso/tiles/alder_brook/"
const AREA := Rect2i(92, 206, 45, 39)
const GREEN := Rect2i(102, 209, 25, 28)


static func profile() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))
