class_name GroundShadow2D
extends Node2D
## Shared soft elliptical ground-contact shadow for player, NPCs, and pets.
## Softens toward the edge (same idea as Simple Shadow 2D).

const MIN_SIZE := 2
const DEFAULT_COLOR := Color(0.0, 0.0, 0.0, 0.55)
## 0 = hard disk, 1 = fully feathered edge.
const DEFAULT_SMOOTHING := 0.48
## Human feet oval: width/height from sprite height.
const HUMAN_RADIUS_X_FRAC := 0.22
const HUMAN_RADIUS_Y_FRAC := 0.065
## Pets: a bit rounder so the soft oval still kisses the body.
const PET_ASPECT := 0.38
const PET_WIDTH_FRAC := 0.55
## Pull oval up so the soft top meets the sprite feet (avoids a floating gap).
## Humans need less than pets — their feet art already sits on the sort point.
const HUMAN_CONTACT_NUDGE_FRAC := 0.12
const PET_CONTACT_NUDGE_FRAC := 0.32

static var _texture_cache: Dictionary = {}

var _sprite: Sprite2D
var _width := 12.0
var _height := 4.0
var _color := DEFAULT_COLOR
var _smoothing := DEFAULT_SMOOTHING


func _ready() -> void:
	z_as_relative = true
	z_index = -1
	y_sort_enabled = false
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_ensure_sprite()
	_rebuild()


static func ensure_child(parent: Node2D, node_name: String = "FeetShadow") -> GroundShadow2D:
	if parent == null:
		return null
	var existing := parent.get_node_or_null(node_name)
	if existing is GroundShadow2D:
		return existing as GroundShadow2D
	if existing != null:
		## Replace hard Polygon2D / old sprite shadows.
		var idx := existing.get_index()
		existing.free()
		var created := GroundShadow2D.new()
		created.name = node_name
		parent.add_child(created)
		parent.move_child(created, idx)
		return created
	var shadow := GroundShadow2D.new()
	shadow.name = node_name
	parent.add_child(shadow)
	parent.move_child(shadow, 0)
	return shadow


static func human_size(sprite_height_px: float, walking: bool = false, _walk_frame: int = 0) -> Vector2:
	## Keep size stable across walk frames — pulsing width/height + contact nudge
	## made soft shadows jitter mid-stride.
	var radius_x := sprite_height_px * HUMAN_RADIUS_X_FRAC
	var radius_y := sprite_height_px * HUMAN_RADIUS_Y_FRAC
	if walking:
		radius_x *= 1.03
		radius_y *= 0.98
	return Vector2(radius_x * 2.0, radius_y * 2.0)


static func pet_size(body_width_px: float, walking: bool = false) -> Vector2:
	var width := maxf(body_width_px * PET_WIDTH_FRAC, 7.0)
	if walking:
		width *= 1.06
	var height := width * PET_ASPECT
	return Vector2(width, maxf(height, 2.5))


static func idle_alpha() -> float:
	return 0.55


static func walk_alpha() -> float:
	return 0.62


static func make_texture(
	width: float,
	height: float,
	color: Color = DEFAULT_COLOR,
	smoothing: float = DEFAULT_SMOOTHING,
) -> ImageTexture:
	var w := maxi(MIN_SIZE, int(ceil(width)))
	var h := maxi(MIN_SIZE, int(ceil(height)))
	## Odd sizes keep a true center pixel for cleaner feet alignment.
	if w % 2 == 0:
		w += 1
	if h % 2 == 0:
		h += 1
	var key := "%d|%d|%d|%08x" % [w, h, int(smoothing * 1000.0), color.to_rgba32()]
	if _texture_cache.has(key):
		return _texture_cache[key] as ImageTexture
	var image := Image.create(w, h, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var center := Vector2(float(w) * 0.5, float(h) * 0.5)
	var radius_x := center.x
	var radius_y := center.y
	var soft := clampf(smoothing, 0.0, 1.0)
	for py in h:
		var dy := ((float(py) + 0.5) - center.y) / radius_y
		for px in w:
			var dx := ((float(px) + 0.5) - center.x) / radius_x
			var dist := sqrt(dx * dx + dy * dy)
			if dist > 1.0:
				continue
			var alpha := color.a
			if soft > 0.0:
				## Dense core, soft rim (less aggressive than edge² alone).
				var edge := clampf((1.0 - dist) / soft, 0.0, 1.0)
				alpha *= lerpf(edge * edge, edge, 0.55)
			else:
				alpha *= 1.0 - dist
			image.set_pixel(px, py, Color(color.r, color.g, color.b, alpha))
	var texture := ImageTexture.create_from_image(image)
	_texture_cache[key] = texture
	return texture


func apply_size(size: Vector2, alpha: float = -1.0, contact_nudge_frac: float = HUMAN_CONTACT_NUDGE_FRAC) -> void:
	var next_w := maxf(size.x, float(MIN_SIZE))
	var next_h := maxf(size.y, float(MIN_SIZE))
	var next_a := _color.a if alpha < 0.0 else alpha
	var next_pos := Vector2(0.0, -next_h * clampf(contact_nudge_frac, 0.0, 1.0))
	var same := (
		is_equal_approx(_width, next_w)
		and is_equal_approx(_height, next_h)
		and is_equal_approx(_color.a, next_a)
		and position.is_equal_approx(next_pos)
	)
	_width = next_w
	_height = next_h
	_color.a = next_a
	## Soft top of the oval meets the feet instead of floating a gap below.
	position = next_pos
	if not same:
		_rebuild()


func set_shadow_color(color: Color) -> void:
	_color = color
	_rebuild()


func set_smoothing(amount: float) -> void:
	_smoothing = clampf(amount, 0.0, 1.0)
	_rebuild()


func _ensure_sprite() -> void:
	if _sprite != null and is_instance_valid(_sprite):
		return
	_sprite = Sprite2D.new()
	_sprite.name = "ShadowSprite"
	_sprite.centered = true
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sprite.z_as_relative = true
	_sprite.z_index = 0
	add_child(_sprite)


func _rebuild() -> void:
	_ensure_sprite()
	var tex := make_texture(_width, _height, _color, _smoothing)
	_sprite.texture = tex
	## Texture is authored at the target pixel size; keep scale 1 for crisp feet align.
	_sprite.scale = Vector2.ONE
	_sprite.position = Vector2.ZERO
	_sprite.modulate = Color.WHITE
