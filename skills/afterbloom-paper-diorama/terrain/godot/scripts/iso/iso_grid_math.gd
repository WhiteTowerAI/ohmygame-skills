class_name IsoGridMath
extends RefCounted

## Pure 2D 2:1 isometric coordinate projection, 90-degree diorama rotation,
## footprint bounds, and painter's depth ordering for configurable floating slabs.
##
## Tile diamond size: 32 x 16 px (HALF_W = 16, HALF_H = 8).
## Supports any grid_w x grid_h (default 14x14, expandable to 20x20, 28x28, etc.).
##
## Rotated coordinate convention (top-down 2:1 projection):
##   +rx moves SE (+HALF_W, +HALF_H)
##   +rz moves SW (-HALF_W, +HALF_H)
##   (0, 0) is the North (top) tile; (rot_w - 1, rot_h - 1) is the South (front) tile.
##   The center of the floating diamond slab sits cleanly at world (0.0, 0.0).

const TILE_W: float = 32.0
const TILE_H: float = 16.0
const HALF_W: float = 16.0
const HALF_H: float = 8.0
const SLOPE_STEP_PX: float = 8.0
const ELEV_STEP_PX: float = 8.0
const DEFAULT_GRID_W: int = 14
const DEFAULT_GRID_H: int = 14


## Vertical screen-space lift (pixels) for integer corner height tiers:
## h == 0 -> +8.0 (recessed river / V-ravine), h == 1 -> 0.0 (meadow), h == 2..8 -> -8.0..-56.0.
static func elevation_offset_y(elev: int) -> float:
	var h: int = maxi(0, elev)
	if h == 1:
		return 0.0
	return -float(h - 1) * SLOPE_STEP_PX


static func normalize_rot(rot_index: int) -> int:
	return posmod(rot_index, 4)


static func rotated_grid_size(grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> Vector2i:
	var r: int = normalize_rot(rot_index)
	if r == 1 or r == 3:
		return Vector2i(grid_h, grid_w)
	return Vector2i(grid_w, grid_h)


static func is_in_bounds(cell: Vector2i, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < grid_w and cell.y < grid_h


## Rotates an integer logical grid cell by rot_index * 90 degrees clockwise.
static func logical_to_rotated(cell: Vector2i, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> Vector2i:
	var r: int = normalize_rot(rot_index)
	match r:
		0:
			return cell
		1:
			return Vector2i(grid_h - 1 - cell.y, cell.x)
		2:
			return Vector2i(grid_w - 1 - cell.x, grid_h - 1 - cell.y)
		3:
			return Vector2i(cell.y, grid_w - 1 - cell.x)
	return cell


## Exact inverse of logical_to_rotated.
static func rotated_to_logical(rcell: Vector2i, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> Vector2i:
	var r: int = normalize_rot(rot_index)
	match r:
		0:
			return rcell
		1:
			return Vector2i(rcell.y, grid_h - 1 - rcell.x)
		2:
			return Vector2i(grid_w - 1 - rcell.x, grid_h - 1 - rcell.y)
		3:
			return Vector2i(grid_w - 1 - rcell.y, rcell.x)
	return rcell


## Continuous (float) 90-degree CW rotation around the slab center for smooth actors and footprints.
static func logical_to_rotated_f(cell: Vector2, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> Vector2:
	var r: int = normalize_rot(rot_index)
	match r:
		0:
			return cell
		1:
			return Vector2(float(grid_h - 1) - cell.y, cell.x)
		2:
			return Vector2(float(grid_w - 1) - cell.x, float(grid_h - 1) - cell.y)
		3:
			return Vector2(cell.y, float(grid_w - 1) - cell.x)
	return cell


## Continuous (float) exact inverse of logical_to_rotated_f.
static func rotated_to_logical_f(rcell: Vector2, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> Vector2:
	var r: int = normalize_rot(rot_index)
	match r:
		0:
			return rcell
		1:
			return Vector2(rcell.y, float(grid_h - 1) - rcell.x)
		2:
			return Vector2(float(grid_w - 1) - rcell.x, float(grid_h - 1) - rcell.y)
		3:
			return Vector2(float(grid_w - 1) - rcell.y, rcell.x)
	return rcell


## Maps a rotated tile coordinate (rx, rz) to centered 2D world pixels where the
## diamond slab center sits cleanly at (0.0, 0.0).
## grid_w and grid_h are the rotated slab dimensions (identical to logical dims for square slabs).
static func rotated_to_world(rcell: Vector2, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H) -> Vector2:
	var cx: float = float(grid_w - 1) * 0.5
	var cz: float = float(grid_h - 1) * 0.5
	var dx: float = rcell.x - cx
	var dz: float = rcell.y - cz
	return Vector2((dx - dz) * HALF_W, (dx + dz) * HALF_H)


## Exact continuous inverse of rotated_to_world.
static func world_to_rotated_f(world_pos: Vector2, rot_w: int = DEFAULT_GRID_W, rot_h: int = DEFAULT_GRID_H) -> Vector2:
	var u: float = world_pos.x / HALF_W
	var v: float = world_pos.y / HALF_H
	var dx: float = 0.5 * (v + u)
	var dz: float = 0.5 * (v - u)
	var cx: float = float(rot_w - 1) * 0.5
	var cz: float = float(rot_h - 1) * 0.5
	return Vector2(dx + cx, dz + cz)


## Maps a logical grid coordinate (integer tile center or continuous actor position)
## to centered 2D world pixels under the given 90-degree rotation.
static func grid_to_world(cell: Vector2, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> Vector2:
	var rcell: Vector2 = logical_to_rotated_f(cell, grid_w, grid_h, rot_index)
	var rsize: Vector2i = rotated_grid_size(grid_w, grid_h, rot_index)
	return rotated_to_world(rcell, rsize.x, rsize.y)


## Maps continuous logical grid coordinates (gx, gz) to centered 2D world pixels.
static func grid_to_world_f(gx: float, gz: float, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> Vector2:
	return grid_to_world(Vector2(gx, gz), grid_w, grid_h, rot_index)


## Maps an integer logical tile coordinate with discrete elevation tier (0..3) to world pixels.
static func grid_to_world_elevated(cell: Vector2i, elev: int, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> Vector2:
	return grid_to_world(Vector2(cell), grid_w, grid_h, rot_index) + Vector2(0.0, elevation_offset_y(elev))


## Maps continuous logical coordinates (gx, gz) and continuous elevation to world pixels.
static func grid_to_world_f_elevated(gx: float, gz: float, elev: float, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> Vector2:
	var lift_y: float = -(maxf(0.0, elev) - 1.0) * SLOPE_STEP_PX
	return grid_to_world_f(gx, gz, grid_w, grid_h, rot_index) + Vector2(0.0, lift_y)


## Maps a sloped tile's surface center using its 4 corner heights (hN, hE, hS, hW) so props sit dead-flush.
static func get_cell_surface_center_world(cell: Vector2i, corners: Vector4i, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> Vector2:
	var avg_h: float = 0.25 * float(corners.x + corners.y + corners.z + corners.w)
	var lift_y: float = -(maxf(0.0, avg_h) - 1.0) * SLOPE_STEP_PX
	return grid_to_world(Vector2(cell), grid_w, grid_h, rot_index) + Vector2(0.0, lift_y)


## Continuous inverse of grid_to_world (returns fractional logical tile coordinates).
static func world_to_grid_f(world_pos: Vector2, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> Vector2:
	var rsize: Vector2i = rotated_grid_size(grid_w, grid_h, rot_index)
	var rcell_f: Vector2 = world_to_rotated_f(world_pos, rsize.x, rsize.y)
	return rotated_to_logical_f(rcell_f, grid_w, grid_h, rot_index)


## Exact inverse of grid_to_world returning the integer logical tile containing world_pos.
## Every point inside a tile's 32x16 diamond maps cleanly back to that tile's Vector2i.
static func world_to_grid(world_pos: Vector2, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> Vector2i:
	var rsize: Vector2i = rotated_grid_size(grid_w, grid_h, rot_index)
	var rcell_f: Vector2 = world_to_rotated_f(world_pos, rsize.x, rsize.y)
	var rcell_i := Vector2i(floori(rcell_f.x + 0.5), floori(rcell_f.y + 0.5))
	return rotated_to_logical(rcell_i, grid_w, grid_h, rot_index)


## Elevation-aware top-down raymarch picking across half-step height planes 8.0 down to 0.0.
## Higher hills take occlusion precedence over lower tiles behind them, while half-step planes
## cover sloped tiles' full rendered diamond band without an 8 px dead zone or vertical overhang.
static func world_to_grid_elevated(world_pos: Vector2, elev_lookup: Callable, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> Vector2i:
	if elev_lookup.is_valid():
		for step in range(16, -1, -1):
			var plane: float = float(step) * 0.5
			var test_pos: Vector2 = world_pos - Vector2(0.0, elevation_offset_y(plane))
			var cell: Vector2i = world_to_grid(test_pos, grid_w, grid_h, rot_index)
			if not is_in_bounds(cell, grid_w, grid_h):
				continue
			var actual_h: float = float(elev_lookup.call(cell.x, cell.y))
			if absf(actual_h - plane) > 0.75:
				continue
			var exact_pos: Vector2 = world_pos - Vector2(0.0, elevation_offset_y(actual_h))
			if world_to_grid(exact_pos, grid_w, grid_h, rot_index) == cell:
				return cell
	return world_to_grid(world_pos, grid_w, grid_h, rot_index)


## Returns the rotated bounding box Rect2i(rx_min, rz_min, rw, rh) of a logical footprint.
static func footprint_rotated_bounds(origin: Vector2i, footprint: Vector2i, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> Rect2i:
	var fp := Vector2i(maxi(1, footprint.x), maxi(1, footprint.y))
	var c0: Vector2i = logical_to_rotated(origin, grid_w, grid_h, rot_index)
	var c1: Vector2i = logical_to_rotated(origin + fp - Vector2i.ONE, grid_w, grid_h, rot_index)
	var rx_min: int = mini(c0.x, c1.x)
	var rx_max: int = maxi(c0.x, c1.x)
	var rz_min: int = mini(c0.y, c1.y)
	var rz_max: int = maxi(c0.y, c1.y)
	return Rect2i(rx_min, rz_min, rx_max - rx_min + 1, rz_max - rz_min + 1)


## Returns the centered 2D world position of a multi-tile footprint (1x1, 2x1, 2x2, 3x2, etc.).
static func footprint_center_world(origin: Vector2i, footprint: Vector2i, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> Vector2:
	var fp := Vector2(maxi(1, footprint.x), maxi(1, footprint.y))
	var center_logical: Vector2 = Vector2(origin) + (fp - Vector2.ONE) * 0.5
	return grid_to_world(center_logical, grid_w, grid_h, rot_index)


## Returns the world position of the front-most (South) diamond tip of a footprint.
## Useful for anchoring bottom-tip building sprites (such as 2x2 cottages/chapels).
static func footprint_bottom_world(origin: Vector2i, footprint: Vector2i, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> Vector2:
	var bounds: Rect2i = footprint_rotated_bounds(origin, footprint, grid_w, grid_h, rot_index)
	var rsize: Vector2i = rotated_grid_size(grid_w, grid_h, rot_index)
	var south_cell := Vector2(float(bounds.position.x + bounds.size.x - 1), float(bounds.position.y + bounds.size.y - 1))
	return rotated_to_world(south_cell, rsize.x, rsize.y) + Vector2(0.0, HALF_H)


## Exact back-to-front painter's depth key for 1x1, 2x1, 1x2, 2x2, 3x2, and 2x3 footprints.
## Keep dynamic actors below the foreground UI and within CanvasItem's
## depth limit on large maps. One diagonal is still four distinct layers.
static func sort_stride(grid_w: int, grid_h: int) -> int:
	return 4 if grid_w + grid_h > 416 else 8


## Strictly greater for tiles in front of the footprint, strictly smaller for tiles behind it,
## and aligned with cell_sort_y() so moving actors and multi-tile buildings sort on one scale.
static func footprint_sort_y(origin: Vector2i, footprint: Vector2i, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> int:
	var bounds: Rect2i = footprint_rotated_bounds(origin, footprint, grid_w, grid_h, rot_index)
	var rx_min: int = bounds.position.x
	var rx_max: int = bounds.position.x + bounds.size.x - 1
	var rz_min: int = bounds.position.y
	var rz_max: int = bounds.position.y + bounds.size.y - 1
	return (rx_min + rx_max + rz_min + rz_max) * (sort_stride(grid_w, grid_h) >> 1)


## Continuous painter's depth key for villagers, ducks, and props on the exact same scale
## as footprint_sort_y().
static func cell_sort_y(cell: Vector2, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> int:
	var rcell: Vector2 = logical_to_rotated_f(cell, grid_w, grid_h, rot_index)
	return roundi((rcell.x + rcell.y) * sort_stride(grid_w, grid_h))


## Exact 32x16 diamond vertices (Top, Right, Bottom, Left) centered on center.
static func tile_diamond_points(center: Vector2) -> PackedVector2Array:
	return PackedVector2Array([
		center + Vector2(0.0, -HALF_H),
		center + Vector2(HALF_W, 0.0),
		center + Vector2(0.0, HALF_H),
		center + Vector2(-HALF_W, 0.0),
	])


## Exact outer 2:1 diamond vertices (North, East, South, West) for a full floating slab.
static func slab_diamond_points(grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H) -> PackedVector2Array:
	var north: Vector2 = rotated_to_world(Vector2(0.0, 0.0), grid_w, grid_h) + Vector2(0.0, -HALF_H)
	var east: Vector2 = rotated_to_world(Vector2(float(grid_w - 1), 0.0), grid_w, grid_h) + Vector2(HALF_W, 0.0)
	var south: Vector2 = rotated_to_world(Vector2(float(grid_w - 1), float(grid_h - 1)), grid_w, grid_h) + Vector2(0.0, HALF_H)
	var west: Vector2 = rotated_to_world(Vector2(0.0, float(grid_h - 1)), grid_w, grid_h) + Vector2(-HALF_W, 0.0)
	return PackedVector2Array([north, east, south, west])


## Exact outer 2:1 diamond/parallelogram vertices (North, East, South, West) for a building footprint.
static func footprint_diamond_points(origin: Vector2i, footprint: Vector2i, grid_w: int = DEFAULT_GRID_W, grid_h: int = DEFAULT_GRID_H, rot_index: int = 0) -> PackedVector2Array:
	var bounds: Rect2i = footprint_rotated_bounds(origin, footprint, grid_w, grid_h, rot_index)
	var rsize: Vector2i = rotated_grid_size(grid_w, grid_h, rot_index)
	var rx0: float = float(bounds.position.x)
	var rx1: float = float(bounds.position.x + bounds.size.x - 1)
	var rz0: float = float(bounds.position.y)
	var rz1: float = float(bounds.position.y + bounds.size.y - 1)
	var north: Vector2 = rotated_to_world(Vector2(rx0, rz0), rsize.x, rsize.y) + Vector2(0.0, -HALF_H)
	var east: Vector2 = rotated_to_world(Vector2(rx1, rz0), rsize.x, rsize.y) + Vector2(HALF_W, 0.0)
	var south: Vector2 = rotated_to_world(Vector2(rx1, rz1), rsize.x, rsize.y) + Vector2(0.0, HALF_H)
	var west: Vector2 = rotated_to_world(Vector2(rx0, rz1), rsize.x, rsize.y) + Vector2(-HALF_W, 0.0)
	return PackedVector2Array([north, east, south, west])


## Exact 2:1 isometric projection of a Euclidean circle of radius_tiles centered at center_world.
## Because rotated_to_world maps (dx, dz) -> ((dx - dz) * 16, (dx + dz) * 8), a circle of radius R
## in tile space projects identically across all 4 rotations to an axis-aligned 2:1 ellipse with
## rx = R * HALF_W * sqrt(2) and ry = R * HALF_H * sqrt(2).
static func iso_ellipse_points(center_world: Vector2, radius_tiles: float, segments: int = 56) -> PackedVector2Array:
	var out := PackedVector2Array()
	if radius_tiles <= 0.0:
		return out
	var segs: int = maxi(16, segments)
	var rx: float = radius_tiles * HALF_W * 1.41421356237
	var ry: float = radius_tiles * HALF_H * 1.41421356237
	out.resize(segs)
	for i in range(segs):
		var a: float = TAU * float(i) / float(segs)
		out[i] = center_world + Vector2(cos(a) * rx, sin(a) * ry)
	return out


## Returns all rotated tile coordinates ordered strictly back-to-front by (rx + rz).
static func rotated_cells_back_to_front(rot_w: int = DEFAULT_GRID_W, rot_h: int = DEFAULT_GRID_H) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.resize(maxi(0, rot_w * rot_h))
	var idx: int = 0
	var max_diag: int = rot_w + rot_h - 2
	for diag in range(max_diag + 1):
		var rx_start: int = maxi(0, diag - (rot_h - 1))
		var rx_end: int = mini(rot_w - 1, diag)
		for rx in range(rx_start, rx_end + 1):
			out[idx] = Vector2i(rx, diag - rx)
			idx += 1
	return out
