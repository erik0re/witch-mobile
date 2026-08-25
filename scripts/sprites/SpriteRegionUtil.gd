class_name SpriteRegionUtil
extends RefCounted

static var _region_cache: Dictionary = {}
static var _bottom_row_cache: Dictionary = {}
static var _atlas_cache: Dictionary = {} ## "path:x,y,w,h" -> AtlasTexture


static func opaque_region(texture: Texture2D, alpha_threshold: float = 0.04) -> Rect2i:
	if texture == null:
		return Rect2i()
	var cache_key := "%s:%s" % [texture.resource_path, alpha_threshold]
	if _region_cache.has(cache_key):
		return _region_cache[cache_key]

	var image := texture.get_image()
	if image == null or image.is_empty():
		return Rect2i()
	if image.is_compressed():
		image.decompress()

	var min_x := image.get_width()
	var min_y := image.get_height()
	var max_x := -1
	var max_y := -1

	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > alpha_threshold:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)

	if max_x < 0:
		return Rect2i()

	var region := Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)
	_region_cache[cache_key] = region
	return region


static func padded_region(texture: Texture2D, region: Rect2i, pad: int) -> Rect2i:
	## Expand a crop so shaders can sample a 1px transparent rim (outlines).
	if texture == null or pad <= 0 or region.size == Vector2i.ZERO:
		return region
	var x := maxi(0, region.position.x - pad)
	var y := maxi(0, region.position.y - pad)
	var x2 := mini(texture.get_width(), region.position.x + region.size.x + pad)
	var y2 := mini(texture.get_height(), region.position.y + region.size.y + pad)
	return Rect2i(x, y, x2 - x, y2 - y)


static func make_atlas(texture: Texture2D, region: Rect2i) -> AtlasTexture:
	if texture == null:
		return null
	var cache_key := "%s:%d,%d,%d,%d" % [
		texture.resource_path, region.position.x, region.position.y, region.size.x, region.size.y
	]
	if _atlas_cache.has(cache_key):
		return _atlas_cache[cache_key] as AtlasTexture
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = region
	_atlas_cache[cache_key] = atlas
	return atlas


static func opaque_bottom_row(texture: Texture2D, region: Rect2i, alpha_threshold: float = 0.04) -> int:
	if texture == null or region.size == Vector2i.ZERO:
		return region.position.y + region.size.y - 1
	var cache_key := "%s:%d,%d,%d,%d:%s" % [
		texture.resource_path,
		region.position.x,
		region.position.y,
		region.size.x,
		region.size.y,
		alpha_threshold,
	]
	if _bottom_row_cache.has(cache_key):
		return int(_bottom_row_cache[cache_key])
	var image := texture.get_image()
	if image == null or image.is_empty():
		return region.position.y + region.size.y - 1
	if image.is_compressed():
		image.decompress()
	var found := region.position.y + region.size.y - 1
	for y in range(region.position.y + region.size.y - 1, region.position.y - 1, -1):
		for x in range(region.position.x, region.position.x + region.size.x):
			if image.get_pixel(x, y).a > alpha_threshold:
				found = y
				_bottom_row_cache[cache_key] = found
				return found
	_bottom_row_cache[cache_key] = found
	return found


static func setup_feet_anchored_sprite(
	sprite: Sprite2D,
	texture: Texture2D,
	display_height: float,
	region: Rect2i = Rect2i(),
	center_x: bool = true,
) -> Rect2i:
	if region.size == Vector2i.ZERO:
		region = opaque_region(texture)
	sprite.texture = make_atlas(texture, region)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	var scale_factor := display_height / float(region.size.y)
	sprite.scale = Vector2(scale_factor, scale_factor)
	var bottom_row := opaque_bottom_row(texture, region)
	var feet_px := float(bottom_row - region.position.y + 1) * scale_factor
	var x := -float(region.size.x) * scale_factor * 0.5 if center_x else 0.0
	sprite.position = Vector2(x, -feet_px)
	return region
