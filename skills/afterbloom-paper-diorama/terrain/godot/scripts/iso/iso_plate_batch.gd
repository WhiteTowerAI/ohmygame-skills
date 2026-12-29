extends RefCounted

## Decode the Atlantic's six layers in small batches. Workers only touch
## their private CPU images. Texture creation stays on the main thread.
const PLATES := 4
const WORKERS := 4

class Layer:
	var path: String
	var format: Image.Format
	var image: Image

var _jobs: Array[Layer] = []
var _pending: Dictionary = {}


func _request(path: String, format: Image.Format = Image.FORMAT_RGBA8) -> void:
	if path.is_empty() or _pending.has(path) or not FileAccess.file_exists(path):
		return
	var layer := Layer.new()
	layer.path = path
	layer.format = format
	_jobs.append(layer)
	_pending[path] = layer


func _decode(index: int) -> void:
	var layer := _jobs[index]
	var raw := FileAccess.get_file_as_bytes(layer.path)
	var image := Image.new()
	if not raw.is_empty() and image.load_png_from_buffer(raw) == OK:
		if image.get_format() != layer.format:
			image.convert(layer.format)
		layer.image = image


func prepare(plates: Array, weather: Dictionary, index: int, resolve: Callable) -> void:
	_jobs.clear()
	_pending.clear()
	for i in range(index, mini(index + PLATES, plates.size())):
		if not plates[i] is Dictionary:
			continue
		var tile: Dictionary = plates[i]
		var sky: Dictionary = weather.get("c%d_%d" % [tile.tx, tile.ty], {})
		_request(resolve.call(tile.get("ground")))
		_request(resolve.call(tile.get("ground_n")))
		_request(resolve.call(sky.get("snow_map")), Image.FORMAT_RG8)
		if tile.get("has_water", false):
			_request(resolve.call(tile.get("river_bed")))
			_request(resolve.call(tile.get("river_mask")), Image.FORMAT_LA8)
			_request(resolve.call(sky.get("ice_map")))
	if not _jobs.is_empty():
		var task := WorkerThreadPool.add_group_task(_decode, _jobs.size(), WORKERS, false, "Atlantic terrain")
		WorkerThreadPool.wait_for_group_task_completion(task)


func take(path: String) -> Image:
	var layer: Layer = _pending.get(path)
	if layer == null:
		return null
	# Release each CPU image as its texture is uploaded.
	var result := layer.image
	layer.image = null
	return result
