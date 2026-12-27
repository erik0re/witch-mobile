class_name WorkMoon
extends TextureRect
## Crescent shown on a station while a pet is working there.

const MOON_SIZE := 24.0
const FILL := Color(1.0, 0.86, 0.12)
const TEX_PX := 24

static var _texture: ImageTexture


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	texture = crescent_texture()
	size = Vector2(MOON_SIZE, MOON_SIZE)
	custom_minimum_size = size
	z_index = 8
	visible = false


## Top-right of `rect`, inset so the moon stays on the station and off a
## harvest star held near the middle.
func show_on(rect: Rect2) -> void:
	var next := Vector2(rect.end.x - MOON_SIZE - 1.0, rect.position.y + 1.0).round()
	if position != next:
		position = next
	if not visible:
		visible = true


func hide_moon() -> void:
	if visible:
		visible = false


static func crescent_texture() -> ImageTexture:
	if _texture != null:
		return _texture
	var image := Image.create(TEX_PX, TEX_PX, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var outer := Vector2(10.8, 12.0)
	var inner := Vector2(15.6, 10.8)
	for y in TEX_PX:
		for x in TEX_PX:
			var point := Vector2(float(x) + 0.5, float(y) + 0.5)
			if point.distance_to(outer) <= 9.15 and point.distance_to(inner) > 7.5:
				image.set_pixel(x, y, FILL)
	_texture = ImageTexture.create_from_image(image)
	return _texture
