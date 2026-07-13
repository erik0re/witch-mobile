class_name PetSeller
extends Node2D

const SHADOW_SEGMENTS := 20
const BODY_COLOR := Color(0.42, 0.32, 0.55)
const SKIN_COLOR := Color(0.92, 0.78, 0.64)
const HAT_COLOR := Color(0.28, 0.22, 0.18)
const SPEAKER_NAME := "Pet Keeper"

var _feet_shadow: Polygon2D
var _body: Polygon2D
var _head: Polygon2D
var _hat: Polygon2D
var _portrait: ImageTexture


func _ready() -> void:
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_visual()
	_portrait = _make_portrait_texture()


func get_speaker_name() -> String:
	return SPEAKER_NAME


func get_portrait_texture() -> Texture2D:
	return _portrait


func _build_visual() -> void:
	_feet_shadow = Polygon2D.new()
	_feet_shadow.z_index = -1
	_feet_shadow.color = Color(0, 0, 0, 0.42)
	_feet_shadow.polygon = _ellipse(7.5, 2.2)
	add_child(_feet_shadow)

	_body = Polygon2D.new()
	_body.color = BODY_COLOR
	_body.polygon = PackedVector2Array([
		Vector2(-5, -2), Vector2(5, -2), Vector2(6, 0), Vector2(4, 10),
		Vector2(-4, 10), Vector2(-6, 0),
	])
	_body.position = Vector2(0, -10)
	add_child(_body)

	_head = Polygon2D.new()
	_head.color = SKIN_COLOR
	_head.polygon = _ellipse(5.5, 5.5)
	_head.position = Vector2(0, -18)
	add_child(_head)

	_hat = Polygon2D.new()
	_hat.color = HAT_COLOR
	_hat.polygon = PackedVector2Array([
		Vector2(-7, -1), Vector2(7, -1), Vector2(4, -8), Vector2(0, -11), Vector2(-4, -8),
	])
	_hat.position = Vector2(0, -22)
	add_child(_hat)


func _ellipse(radius_x: float, radius_y: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	points.resize(SHADOW_SEGMENTS)
	for i in SHADOW_SEGMENTS:
		var angle := TAU * float(i) / float(SHADOW_SEGMENTS)
		points[i] = Vector2(cos(angle) * radius_x, sin(angle) * radius_y)
	return points


func _make_portrait_texture() -> ImageTexture:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.55, 0.62, 0.48, 1.0))
	_fill_circle(img, Vector2(32, 48), 18, BODY_COLOR)
	_fill_circle(img, Vector2(32, 26), 14, SKIN_COLOR)
	_fill_rect_area(img, Rect2i(14, 10, 36, 12), HAT_COLOR)
	_fill_circle(img, Vector2(26, 26), 2, Color(0.15, 0.12, 0.1))
	_fill_circle(img, Vector2(38, 26), 2, Color(0.15, 0.12, 0.1))
	_fill_rect_area(img, Rect2i(28, 32, 8, 2), Color(0.55, 0.32, 0.28))
	return ImageTexture.create_from_image(img)


func _fill_circle(img: Image, center: Vector2, radius: float, color: Color) -> void:
	var r := int(ceil(radius))
	for y in range(int(center.y) - r, int(center.y) + r + 1):
		for x in range(int(center.x) - r, int(center.x) + r + 1):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			if Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(center) <= radius:
				img.set_pixel(x, y, color)


func _fill_rect_area(img: Image, rect: Rect2i, color: Color) -> void:
	for y in range(rect.position.y, rect.position.y + rect.size.y):
		for x in range(rect.position.x, rect.position.x + rect.size.x):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			img.set_pixel(x, y, color)
