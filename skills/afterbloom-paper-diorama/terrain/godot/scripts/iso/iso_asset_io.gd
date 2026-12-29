extends RefCounted

## Shared .pck-safe asset loader for Afterbloom bundled res:// images, JSON, and OGG audio.
##
## Works identically in both:
##   1. Unimported dev/headless runs (reads raw PNG/JSON/OGG directly via FileAccess on res://
##      with zero .godot/imported/ cache dependency), and
##   2. Exported standalone .app/.exe .pck bundles (seamlessly falls back to ResourceLoader.load()
##      for Godot-compiled .ctex textures and .oggvorbisstr streams, and reads packed JSON via
##      FileAccess on res://).
##
## NEVER calls ProjectSettings.globalize_path() on res:// paths — globalize_path() is reserved
## strictly for writable user:// paths (saves, postcards) and external OS paths.


static func asset_exists(path: String) -> bool:
	if path.is_empty():
		return false
	if FileAccess.file_exists(path):
		return true
	if path.begins_with("res://") and ResourceLoader.exists(path):
		return true
	return false


static func load_rgba_image(path: String) -> Image:
	if path.is_empty():
		return null
	var img: Image = null
	if FileAccess.file_exists(path):
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		if not bytes.is_empty():
			img = _decode_image_from_bytes(bytes, path)
	if (img == null or img.is_empty()) and path.begins_with("res://") and ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			img = (res as Texture2D).get_image()
		elif res is Image:
			img = (res as Image).duplicate()
	if (img == null or img.is_empty()) and not path.begins_with("res://"):
		var abs_path: String = ProjectSettings.globalize_path(path) if path.begins_with("user://") else path
		if FileAccess.file_exists(abs_path):
			var disk_img := Image.new()
			if disk_img.load(abs_path) == OK and not disk_img.is_empty():
				img = disk_img
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		if img.decompress() != OK:
			return null
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


static func load_image_texture(path: String) -> ImageTexture:
	var img: Image = load_rgba_image(path)
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


static func load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	# Prefer raw PNG bytes when present (dev/headless hot-reload with zero .import requirement).
	if FileAccess.file_exists(path):
		var tex: ImageTexture = load_image_texture(path)
		if tex != null:
			return tex
	# Exported .pck path where Godot compiled .png into .godot/imported/*.ctex.
	if path.begins_with("res://") and ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			return res as Texture2D
		if res is Image:
			var img: Image = res as Image
			if not img.is_empty():
				return ImageTexture.create_from_image(img)
	# Writable user:// or explicit external OS image path (e.g. player postcards).
	if not path.begins_with("res://"):
		return load_image_texture(path)
	return null


static func load_text(path: String) -> String:
	if path.is_empty():
		return ""
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)


static func load_json_dict(path: String) -> Dictionary:
	var raw: String = load_text(path)
	if raw.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(raw)
	return (parsed as Dictionary) if (parsed is Dictionary) else {}


static func load_ogg_stream(res_path: String, looping: bool = false) -> AudioStream:
	if res_path.is_empty():
		return null
	if ResourceLoader.exists(res_path):
		var loaded: Resource = ResourceLoader.load(res_path)
		if loaded is AudioStreamOggVorbis:
			var ogg_res: AudioStreamOggVorbis = loaded as AudioStreamOggVorbis
			ogg_res.loop = looping
			return ogg_res
		if loaded is AudioStream:
			return loaded as AudioStream
	if FileAccess.file_exists(res_path):
		var raw_bytes: PackedByteArray = FileAccess.get_file_as_bytes(res_path)
		if not raw_bytes.is_empty():
			var ogg_buf: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_buffer(raw_bytes)
			if ogg_buf != null:
				ogg_buf.loop = looping
				return ogg_buf
	return null


static func _decode_image_from_bytes(bytes: PackedByteArray, path: String) -> Image:
	var img := Image.new()
	var lower: String = path.to_lower()
	var err: Error = ERR_FILE_UNRECOGNIZED
	if lower.ends_with(".webp"):
		err = img.load_webp_from_buffer(bytes)
	elif lower.ends_with(".jpg") or lower.ends_with(".jpeg"):
		err = img.load_jpg_from_buffer(bytes)
	else:
		err = img.load_png_from_buffer(bytes)
	if err == OK and not img.is_empty():
		return img
	return null
