class_name PencilIcon
extends RefCounted
## A 16 px pixel-art pencil drawn in code (tip at the bottom left), for the
## forest's decorate-mode button.

const SIZE := 16
const INK := Color8(51, 47, 6)
const GRAPHITE := Color8(64, 60, 70)
const WOOD := Color8(232, 196, 140)
const BODY := Color8(244, 196, 64)
const BODY_SHADE := Color8(214, 150, 40)
const FERRULE := Color8(176, 180, 186)
const ERASER := Color8(236, 132, 150)
## Along the pencil from the tip: where each band ends (px).
const GRAPHITE_END := 1.8
const WOOD_END := 4.4
const BODY_END := 9.6
const FERRULE_END := 10.9
const LENGTH := 12.6
const HALF_WIDTH := 1.9

static var _texture: Texture2D


static func texture() -> Texture2D:
	if _texture != null:
		return _texture
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var tip := Vector2(2.6, 13.4)
	var along_dir := Vector2(1, -1).normalized()
	var across_dir := Vector2(1, 1).normalized()
	for y in SIZE:
		for x in SIZE:
			var rel := Vector2(float(x) + 0.5, float(y) + 0.5) - tip
			var along := rel.dot(along_dir)
			var across := rel.dot(across_dir)
			if along < -0.6 or along > LENGTH + 0.8:
				continue
			var half := _half_width(along)
			if absf(across) <= half and along >= 0.0 and along <= LENGTH:
				img.set_pixel(x, y, _band_color(along, across))
			elif absf(across) <= half + 0.95:
				img.set_pixel(x, y, INK)
	_texture = ImageTexture.create_from_image(img)
	return _texture


## The point narrows to the tip; the rest is full width.
static func _half_width(along: float) -> float:
	if along < WOOD_END:
		return HALF_WIDTH * clampf(along / WOOD_END, 0.0, 1.0)
	return HALF_WIDTH


static func _band_color(along: float, across: float) -> Color:
	if along < GRAPHITE_END:
		return GRAPHITE
	if along < WOOD_END:
		return WOOD
	if along < BODY_END:
		return BODY_SHADE if across > 0.6 else BODY
	if along < FERRULE_END:
		return FERRULE
	return ERASER
