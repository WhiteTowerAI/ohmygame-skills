extends RefCounted

## Native pixel tiles, indexed by projected road connections and the four
## corner heights. Reuse the terrain's diagonal split even on compound slopes.
const ATLAS := "res://assets/iso/tiles/graded_roads.png"
const Grid := preload("res://scripts/iso/iso_grid_math.gd")
const Assets := preload("res://scripts/iso/iso_asset_io.gd")
const SIZE := Vector2(32, 24)
var atlas: Texture2D


static func rotated(bits: int, turn: int) -> int:
	return ((bits << turn) | (bits >> (4 - turn))) & 15


static func grade(c: Vector4i) -> int:
	var low := mini(mini(c.x, c.y), mini(c.z, c.w))
	return (c.x - low) | ((c.y - low) << 1) | ((c.z - low) << 2) | ((c.w - low) << 3)


static func tile(era: int, turn: int, mask: int, corners: Vector4i, transit: bool, apron: bool) -> Rect2:
	var links := rotated(mask, turn)
	var col := links + 16 if transit else (36 if apron and links != 15 else links)
	var row := rotated(grade(corners), turn) + 15 * clampi(era - 1, 0, 4)
	return Rect2(Vector2(col * 32, row * 24), SIZE)


func paint(w, cell: Vector2i, origin: Vector2, era: int, transit: bool, bays: Dictionary) -> void:
	if atlas == null:
		atlas = Assets.load_image_texture(ATLAS)
		if atlas == null:
			push_error("Missing graded road atlas")
			return
	var turn: int = w._rot_index
	var corners := Vector4i.ONE
	var ground := origin
	if w.is_continent_mode():
		corners = w._chunk_renderer.get_active_cell_corners(cell.x, cell.y)
		var base := mini(mini(corners.x, corners.y), mini(corners.z, corners.w))
		ground.y -= Grid.SLOPE_STEP_PX * (base - 1)
	var mask: int = w.sim.grid.get_road_bitmask(cell.x, cell.y)
	var apron: bool = not transit and w._road_has_apron(cell, mask)
	var source := tile(era, turn, mask, corners, transit, apron)
	var dest := Rect2(ground - Vector2(16, 16), SIZE)
	w._terrain_node.draw_texture_rect_region(atlas, dest, source)
	if transit and bays.has(cell):
		for side in bays[cell]:
			source.position.x = (32 + ((int(side) + turn) & 3)) * 32
			w._terrain_node.draw_texture_rect_region(atlas, dest, source)
