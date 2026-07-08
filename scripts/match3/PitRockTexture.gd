class_name PitRockTexture
extends RefCounted

const TILE_SIZE := 64

static var _cached: ImageTexture


static func tile_texture() -> Texture2D:
	if _cached != null:
		return _cached
	var image := Image.create(TILE_SIZE, TILE_SIZE, false, Image.FORMAT_RGBA8)
	for y in TILE_SIZE:
		for x in TILE_SIZE:
			image.set_pixel(x, y, _rock_pixel(x, y))
	_cached = ImageTexture.create_from_image(image)
	return _cached


static func _rock_pixel(x: int, y: int) -> Color:
	var nx := float(x) / float(TILE_SIZE)
	var ny := float(y) / float(TILE_SIZE)
	var grain := (
		sin(nx * TAU * 2.4) * 0.22
		+ cos(ny * TAU * 1.9) * 0.20
		+ sin((nx + ny) * TAU * 3.7) * 0.16
		+ sin(nx * TAU * 6.0 + ny * TAU * 4.5) * 0.10
	)
	var speck := sin(float(x * 17 + y * 29) * 0.31) * 0.08
	var tone := clampf(0.52 + grain + speck, 0.0, 1.0)
	var dark := Color(0.30, 0.26, 0.22)
	var mid := Color(0.44, 0.39, 0.34)
	var light := Color(0.56, 0.50, 0.44)
	var col := mid
	if tone < 0.45:
		col = dark.lerp(mid, tone / 0.45)
	else:
		col = mid.lerp(light, (tone - 0.45) / 0.55)
	var vein := absf(sin(nx * TAU * 1.3 + ny * TAU * 0.8))
	if vein > 0.94:
		col = col.darkened(0.18)
	return col
