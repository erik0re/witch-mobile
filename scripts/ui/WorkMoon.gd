class_name WorkMoon
extends TextureRect
## Crescent shown on a station while a pet is working there.

const MOON_SIZE := 16.0
const FILL := Color(0.93, 0.86, 0.58)
const EDGE := Color(0.42, 0.32, 0.16)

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
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var outer := Vector2(7.2, 8.0)
	var inner := Vector2(10.4, 7.2)
	for y in 16:
		for x in 16:
			var point := Vector2(float(x) + 0.5, float(y) + 0.5)
			var in_outer := point.distance_to(outer) <= 6.1
			var in_inner := point.distance_to(inner) <= 5.0
			if not in_outer or in_inner:
				continue
			var edge := point.distance_to(outer) > 5.1 or point.distance_to(inner) < 5.8
			image.set_pixel(x, y, EDGE if edge else FILL)
	_texture = ImageTexture.create_from_image(image)
	return _texture
