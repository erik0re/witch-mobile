class_name BroomRiderVisual
extends Node2D

## Seated broom rider: flipped riding art + animated hair + left eyes at pixel scale.

const TEX_BODY := preload("res://assets/broom_flight/rider/body.png")
const TEX_DRESS := preload("res://assets/broom_flight/rider/dress.png")
const TEX_BROOM_FRAMES: Array[Texture2D] = [
	preload("res://assets/broom_flight/rider/broom_1.png"),
	preload("res://assets/broom_flight/rider/broom_2.png"),
	preload("res://assets/broom_flight/rider/broom_3.png"),
]
const TEX_HAIR_FRAMES: Array[Texture2D] = [
	preload("res://assets/broom_flight/rider/hair_1.png"),
	preload("res://assets/broom_flight/rider/hair_2.png"),
	preload("res://assets/broom_flight/rider/hair_3.png"),
]
## Asset order → bounce: 1 → 2 → 3 → 2 → …
const BROOM_CYCLE: Array[int] = [0, 1, 2, 1]
const HAIR_CYCLE: Array[int] = [0, 1, 2, 1]
const BROOM_CYCLE_HZ := 10.0
const HAIR_CYCLE_HZ := 10.0
const RIDER_CANVAS_SIZE := Vector2(32.0, 64.0)
const FACE_CANVAS_SIZE := Vector2(19.0, 42.0)
const FILL_TINT_MATERIAL := preload("res://shaders/fill_tint_material.tres")

## Eyes from the walk pack (19×42) onto the riding head (32×64).
const FACE_ALIGN_RIGHT := Vector2(0.0, -16.0)
const FACE_ALIGN_LEFT := Vector2(0.0, -16.0)
## Nudge catalog right-idle hair down on the rider canvas (texels before scale).
const RIGHT_IDLE_HAIR_NUDGE := Vector2(0.0, 4.0)

## Soft oval under the broom / feet (Broom Flight). Witchy Wings disables this
## and projects a hill-anchored shadow instead.
@export var ground_shadow_enabled := true
const GROUND_SHADOW_TEX_SIZE := Vector2i(48, 16)
const GROUND_SHADOW_ALPHA := 0.62
## World size of the oval relative to rider height.
const GROUND_SHADOW_WIDTH_RATIO := 0.72
const GROUND_SHADOW_HEIGHT_RATIO := 0.18

var _appearance := CharacterAppearance.defaults()
var _sprite_height_px := 68.0
var _facing_left := false
## When true, use customization right-facing idle hair instead of broom rider hair frames.
var _use_right_idle_hair := false
var _broom_index := 0
var _broom_timer := 0.0
var _hair_index := 0
var _hair_timer := 0.0
## 1 = full shadow; lower fades / shrinks (Broom Flight under-feet use).
var _shadow_strength := 1.0
var _ground_shadow_enabled := true

var _broom: Sprite2D
var _body: Sprite2D
var _dress: Sprite2D
var _eyes_outline: Sprite2D
var _eyes_fill: Sprite2D
var _hair: Sprite2D
var _extra_face_layers: Array[Sprite2D] = []
var _ground_shadow: Sprite2D
var _ground_shadow_texture: ImageTexture


func _ready() -> void:
	_ground_shadow_enabled = ground_shadow_enabled
	_build_sprites()
	if _ground_shadow_enabled:
		_ensure_ground_shadow()
	set_process(true)
	refresh_appearance()


func setup(appearance: CharacterAppearance) -> void:
	_appearance = appearance.duplicate_appearance() if appearance != null else CharacterAppearance.defaults()
	refresh_appearance()


func refresh_appearance() -> void:
	_appearance = GameState.get_character_appearance()
	_apply_face_textures()
	_update_transform()


func set_sprite_height(height_px: float) -> void:
	_sprite_height_px = maxf(height_px, 1.0)
	_update_transform()


func set_facing_left(facing_left: bool) -> void:
	if _facing_left == facing_left:
		return
	_facing_left = facing_left
	_update_flips()
	_update_transform()


func set_use_right_idle_hair(enabled: bool) -> void:
	if _use_right_idle_hair == enabled:
		return
	_use_right_idle_hair = enabled
	refresh_appearance()


func set_ground_shadow_enabled(enabled: bool) -> void:
	_ground_shadow_enabled = enabled
	if enabled:
		_ensure_ground_shadow()
		_update_ground_shadow()
		return
	if _ground_shadow != null and is_instance_valid(_ground_shadow):
		_ground_shadow.queue_free()
	_ground_shadow = null


func set_shadow_strength(strength: float) -> void:
	_shadow_strength = clampf(strength, 0.0, 1.0)
	_update_ground_shadow()


static func make_ground_shadow_texture() -> ImageTexture:
	var size := GROUND_SHADOW_TEX_SIZE
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	var center := Vector2(float(size.x) * 0.5, float(size.y) * 0.5)
	var radius_x := float(size.x) * 0.5 - 1.0
	var radius_y := float(size.y) * 0.5 - 1.0
	for y in size.y:
		for x in size.x:
			var dx := (float(x) - center.x) / radius_x
			var dy := (float(y) - center.y) / radius_y
			var dist_sq := dx * dx + dy * dy
			if dist_sq > 1.0:
				continue
			var alpha := 1.0 - sqrt(dist_sq)
			image.set_pixel(x, y, Color(0.0, 0.0, 0.0, alpha * alpha))
	return ImageTexture.create_from_image(image)


func _build_sprites() -> void:
	_broom = _make_sprite("Broom", -1)
	_body = _make_sprite("Body", 0)
	_dress = _make_sprite("Dress", 1)
	_eyes_outline = _make_sprite("EyesOutline", 2)
	_eyes_fill = _make_sprite("EyesFill", 3)
	_hair = _make_sprite("Hair", 4)
	_broom.texture = TEX_BROOM_FRAMES[0]
	_body.texture = TEX_BODY
	_dress.texture = TEX_DRESS
	_hair.texture = TEX_HAIR_FRAMES[0]
	_hair.visible = true
	_update_flips()


func _ensure_ground_shadow() -> void:
	if _ground_shadow != null or not _ground_shadow_enabled:
		return
	_ground_shadow_texture = make_ground_shadow_texture()
	_ground_shadow = Sprite2D.new()
	_ground_shadow.name = "GroundShadow"
	_ground_shadow.texture = _ground_shadow_texture
	_ground_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_ground_shadow.centered = true
	_ground_shadow.z_index = -2
	add_child(_ground_shadow)
	move_child(_ground_shadow, 0)


func _update_ground_shadow() -> void:
	if _ground_shadow == null or not _ground_shadow_enabled:
		return
	var should_show := _shadow_strength > 0.02
	_ground_shadow.visible = should_show
	if not should_show:
		return
	## Local Y: feet / broom sit near 0 after foot anchoring.
	var scale_factor := maxf(absf(scale.x), 0.001)
	var world_w := _sprite_height_px * GROUND_SHADOW_WIDTH_RATIO
	var world_h := _sprite_height_px * GROUND_SHADOW_HEIGHT_RATIO
	## Shrink slightly when faded (airborne).
	var size_mul := lerpf(0.55, 1.0, _shadow_strength)
	world_w *= size_mul
	world_h *= size_mul
	_ground_shadow.position = Vector2(0.0, 2.0 / scale_factor)
	## Keep the oval flat in the world while the rider leans.
	_ground_shadow.rotation = -rotation
	_ground_shadow.scale = Vector2(
		world_w / (float(GROUND_SHADOW_TEX_SIZE.x) * scale_factor),
		world_h / (float(GROUND_SHADOW_TEX_SIZE.y) * scale_factor),
	)
	_ground_shadow.modulate = Color(1.0, 1.0, 1.0, GROUND_SHADOW_ALPHA * _shadow_strength)


func _make_sprite(node_name: String, z: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = z
	add_child(sprite)
	return sprite


func _process(delta: float) -> void:
	var broom_duration := 1.0 / BROOM_CYCLE_HZ
	_broom_timer += delta
	if _broom_timer >= broom_duration:
		_broom_timer = fmod(_broom_timer, broom_duration)
		_broom_index = (_broom_index + 1) % BROOM_CYCLE.size()
		if _broom != null:
			_broom.texture = TEX_BROOM_FRAMES[BROOM_CYCLE[_broom_index]]

	var hair_duration := 1.0 / HAIR_CYCLE_HZ
	_hair_timer += delta
	if (
		not _use_right_idle_hair
		and _hair_timer >= hair_duration
	):
		_hair_timer = fmod(_hair_timer, hair_duration)
		_hair_index = (_hair_index + 1) % HAIR_CYCLE.size()
		if _hair != null and CharacterPartCatalog.is_v2_appearance(_appearance):
			_hair.texture = TEX_HAIR_FRAMES[HAIR_CYCLE[_hair_index]]

	_update_ground_shadow()


func _update_flips() -> void:
	## Riding art on disk faces right. Walk eyes face left → flip opposite of body.
	var rider_flip := _facing_left
	var eye_flip := not _facing_left
	## Catalog right-idle hair already faces right; only flip when the rider faces left.
	var hair_flip := _facing_left if _use_right_idle_hair else rider_flip
	for sprite in [_broom, _body, _dress]:
		if sprite:
			sprite.flip_h = rider_flip
	if _hair:
		_hair.flip_h = hair_flip
	for sprite in [_eyes_outline, _eyes_fill]:
		if sprite:
			sprite.flip_h = eye_flip
	for sprite in _extra_face_layers:
		if is_instance_valid(sprite):
			var is_hair := str(sprite.name).begins_with("Face_hair") or str(sprite.name) == "Face_base_hair_fill" or str(sprite.name).begins_with("Face_style_hair")
			sprite.flip_h = hair_flip if (is_hair and _use_right_idle_hair) else eye_flip


func _apply_face_textures() -> void:
	for sprite in _extra_face_layers:
		if is_instance_valid(sprite):
			sprite.queue_free()
	_extra_face_layers.clear()

	var hair_facing := (
		CharacterPartCatalog.FACING_RIGHT
		if _use_right_idle_hair
		else CharacterPartCatalog.FACING_LEFT
	)
	## Eyes stay on left sheets + opposite flip (riding head alignment).
	var eye_facing := CharacterPartCatalog.FACING_LEFT
	var frame := CharacterPartCatalog.PREVIEW_FRAME

	if CharacterPartCatalog.is_v2_appearance(_appearance):
		_eyes_outline.texture = CharacterPartCatalog.load_texture(
			"base/%s/frame_%d/eyes_outline.png" % [eye_facing, frame], _appearance
		)
		_eyes_fill.texture = CharacterPartCatalog.load_texture(
			"base/%s/frame_%d/eyes_fill.png" % [eye_facing, frame], _appearance
		)
		_eyes_outline.visible = _eyes_outline.texture != null
		_eyes_fill.visible = _eyes_fill.texture != null
		if _use_right_idle_hair:
			var style := clampi(_appearance.hair_index, 0, CharacterPartCatalog.V2_HAIR_STYLE_COUNT - 1) + 1
			_hair.texture = CharacterPartCatalog.load_texture(
				"hair/%d/right.png" % style, _appearance
			)
			_hair.visible = _hair.texture != null
		else:
			_hair.texture = TEX_HAIR_FRAMES[HAIR_CYCLE[_hair_index]]
			_hair.visible = true
		_tint_eye_fill()
		_update_flips()
		_update_transform()
		return

	_eyes_outline.visible = false
	_hair.visible = false
	_eyes_fill.texture = CharacterPartCatalog.load_texture(
		"base/%s/frame_%d/eyes_fill.png" % [eye_facing, frame], _appearance
	)
	_eyes_fill.visible = _eyes_fill.texture != null
	_tint_eye_fill()
	var layers := CharacterPartCatalog.resolve_layers(_appearance, hair_facing, frame)
	for layer_data in layers:
		var layer_id := String(layer_data.id)
		if layer_id != "base_hair_fill" and not layer_id.begins_with("hair_") and layer_id != "style_hair":
			continue
		var tex: Texture2D = layer_data.texture
		if tex == null:
			continue
		var sprite := _make_sprite("Face_%s" % layer_id, 4)
		sprite.texture = tex
		var hair_mirror := bool(layer_data.get("hair_mirror", false))
		sprite.flip_h = hair_mirror != _facing_left if _use_right_idle_hair else (not _facing_left)
		var tint: Color = layer_data.get("tint", Color.WHITE)
		if tint != Color.WHITE:
			_apply_tint(sprite, tint)
		_extra_face_layers.append(sprite)
	_update_transform()


func _tint_eye_fill() -> void:
	if _eyes_fill == null or _eyes_fill.texture == null:
		return
	var tint := CharacterColorPalettes.eye_color(_appearance.eye_color_index)
	_apply_tint(_eyes_fill, tint)


func _apply_tint(sprite: Sprite2D, tint: Color) -> void:
	sprite.self_modulate = Color.WHITE
	var tint_material := FILL_TINT_MATERIAL.duplicate() as ShaderMaterial
	if tint_material != null and tint_material.shader != null:
		tint_material.set_shader_parameter("tint_color", tint)
		sprite.material = tint_material
	else:
		sprite.self_modulate = tint


func _foot_anchor_offset(canvas_h: float) -> Vector2:
	return Vector2(0.0, -canvas_h * 0.5)


func _update_transform() -> void:
	var scale_factor := _sprite_height_px / RIDER_CANVAS_SIZE.y
	scale = Vector2(scale_factor, scale_factor)

	var rider_offset := _foot_anchor_offset(RIDER_CANVAS_SIZE.y)
	for sprite in [_broom, _body, _dress, _hair]:
		if sprite == null:
			continue
		sprite.position = Vector2.ZERO
		sprite.scale = Vector2.ONE
		sprite.offset = rider_offset

	var face_h := FACE_CANVAS_SIZE.y
	if _eyes_fill != null and _eyes_fill.texture != null:
		face_h = float(_eyes_fill.texture.get_height())
	var face_align := FACE_ALIGN_LEFT if _facing_left else FACE_ALIGN_RIGHT
	var face_offset := _foot_anchor_offset(face_h) + face_align
	var hair_nudge := RIGHT_IDLE_HAIR_NUDGE if _use_right_idle_hair else Vector2.ZERO
	for sprite in [_eyes_outline, _eyes_fill]:
		if sprite == null:
			continue
		sprite.position = Vector2.ZERO
		sprite.scale = Vector2.ONE
		sprite.offset = face_offset
	if _hair != null and _use_right_idle_hair:
		_hair.offset = rider_offset + hair_nudge
	for sprite in _extra_face_layers:
		if not is_instance_valid(sprite):
			continue
		sprite.position = Vector2.ZERO
		sprite.scale = Vector2.ONE
		sprite.offset = face_offset + hair_nudge

	_update_ground_shadow()
