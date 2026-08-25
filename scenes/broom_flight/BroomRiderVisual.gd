class_name BroomRiderVisual
extends Node2D

## Seated broom rider: layered skin / hair / eyes + 2-frame broom + hair bob.

const TEX_BROOM_FRAMES: Array[Texture2D] = [
	preload("res://assets/broom_flight/rider/broom_1.png"),
	preload("res://assets/broom_flight/rider/broom_2.png"),
]
const TEX_SKIN_DARK := preload("res://assets/broom_flight/rider/skin_dark.png")
const TEX_SKIN_MEDIUM := preload("res://assets/broom_flight/rider/skin_medium.png")
const TEX_SKIN_LIGHT := preload("res://assets/broom_flight/rider/skin_light.png")
const TEX_HAIR_DARK_FRAMES: Array[Texture2D] = [
	preload("res://assets/broom_flight/rider/hair_dark_1.png"),
	preload("res://assets/broom_flight/rider/hair_dark_2.png"),
]
const TEX_HAIR_MEDIUM_FRAMES: Array[Texture2D] = [
	preload("res://assets/broom_flight/rider/hair_medium_1.png"),
	preload("res://assets/broom_flight/rider/hair_medium_2.png"),
]
const TEX_HAIR_LIGHT_FRAMES: Array[Texture2D] = [
	preload("res://assets/broom_flight/rider/hair_light_1.png"),
	preload("res://assets/broom_flight/rider/hair_light_2.png"),
]
const TEX_EYES_OUTLINE := preload("res://assets/broom_flight/rider/eyes_outline.png")
const TEX_EYES_IRIS := preload("res://assets/broom_flight/rider/eyes_iris.png")

## Asset order → bounce: 1 → 2 → 1 → …
const BROOM_CYCLE: Array[int] = [0, 1]
## Default fixed rate (Broom Flight / when not speed-driven).
const BROOM_CYCLE_HZ := 10.0
## Witchy Wings: Hz at full reference speed; never faster than this.
const SPEED_DRIVEN_HZ_MAX := 14.0
const RIDER_CANVAS_SIZE := Vector2(67.0, 64.0)
const FILL_TINT_MATERIAL := preload("res://shaders/fill_tint_material.tres")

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
var _broom_index := 0
var _broom_timer := 0.0
var _hair_index := 0
var _hair_timer := 0.0
## When true, frame swap rate tracks ride speed (Witchy Wings).
var _speed_driven := false
var _ride_speed := 0.0
var _ride_speed_ref := 1.0
## 1 = full shadow; lower fades / shrinks (Broom Flight under-feet use).
var _shadow_strength := 1.0
var _ground_shadow_enabled := true

var _broom: Sprite2D
var _skin_dark: Sprite2D
var _skin_medium: Sprite2D
var _skin_light: Sprite2D
var _eyes_outline: Sprite2D
var _eyes_iris: Sprite2D
var _hair_dark: Sprite2D
var _hair_medium: Sprite2D
var _hair_light: Sprite2D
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
	_apply_tints()
	_update_transform()


func set_sprite_height(height_px: float) -> void:
	_sprite_height_px = maxf(height_px, 1.0)
	_update_transform()


func set_facing_left(facing_left: bool) -> void:
	if _facing_left == facing_left:
		return
	_facing_left = facing_left
	_update_flips()


## Kept for call-site compatibility; riding art now includes its own hair.
func set_use_right_idle_hair(_enabled: bool) -> void:
	pass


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


## Drive the 2-frame bob from travel speed. Speed 0 stays on frame 1;
## higher speed swaps faster, capped at SPEED_DRIVEN_HZ_MAX.
func set_ride_speed(speed: float, max_speed: float) -> void:
	_speed_driven = true
	_ride_speed = maxf(speed, 0.0)
	_ride_speed_ref = maxf(max_speed, 0.001)
	if _ride_speed <= 0.001:
		_snap_to_frame_one()


func set_speed_driven(enabled: bool) -> void:
	_speed_driven = enabled
	if not enabled:
		return
	if _ride_speed <= 0.001:
		_snap_to_frame_one()


## Stop the 2-frame bob (HUD icons, still portraits).
func freeze_still() -> void:
	_speed_driven = true
	_ride_speed = 0.0
	set_process(false)
	_snap_to_frame_one()


static func make_ground_shadow_texture() -> ImageTexture:
	return GroundShadow2D.make_texture(
		float(GROUND_SHADOW_TEX_SIZE.x),
		float(GROUND_SHADOW_TEX_SIZE.y),
		Color(0.0, 0.0, 0.0, 1.0),
		GroundShadow2D.DEFAULT_SMOOTHING,
	)


func _build_sprites() -> void:
	_broom = _make_sprite("Broom", -1)
	_skin_dark = _make_sprite("SkinDark", 0)
	_skin_medium = _make_sprite("SkinMedium", 1)
	_skin_light = _make_sprite("SkinLight", 2)
	_eyes_outline = _make_sprite("EyesOutline", 3)
	_eyes_iris = _make_sprite("EyesIris", 4)
	_hair_dark = _make_sprite("HairDark", 5)
	_hair_medium = _make_sprite("HairMedium", 6)
	_hair_light = _make_sprite("HairLight", 7)

	_broom.texture = TEX_BROOM_FRAMES[0]
	_skin_dark.texture = TEX_SKIN_DARK
	_skin_medium.texture = TEX_SKIN_MEDIUM
	_skin_light.texture = TEX_SKIN_LIGHT
	_eyes_outline.texture = TEX_EYES_OUTLINE
	_eyes_iris.texture = TEX_EYES_IRIS
	_hair_dark.texture = TEX_HAIR_DARK_FRAMES[0]
	_hair_medium.texture = TEX_HAIR_MEDIUM_FRAMES[0]
	_hair_light.texture = TEX_HAIR_LIGHT_FRAMES[0]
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
	var hz := _current_cycle_hz()
	if hz <= 0.001:
		_snap_to_frame_one()
		_update_ground_shadow()
		return

	var duration := 1.0 / hz
	_broom_timer += delta
	if _broom_timer >= duration:
		_broom_timer = fmod(_broom_timer, duration)
		_broom_index = (_broom_index + 1) % BROOM_CYCLE.size()
		_apply_frame_index(_broom_index)
		## Keep hair in lockstep with the broom bob.
		_hair_index = _broom_index
		_hair_timer = _broom_timer

	_update_ground_shadow()


func _current_cycle_hz() -> float:
	if not _speed_driven:
		return BROOM_CYCLE_HZ
	var t := clampf(_ride_speed / _ride_speed_ref, 0.0, 1.0)
	return t * SPEED_DRIVEN_HZ_MAX


func _snap_to_frame_one() -> void:
	_broom_timer = 0.0
	_hair_timer = 0.0
	_broom_index = 0
	_hair_index = 0
	_apply_frame_index(0)


func _apply_frame_index(index: int) -> void:
	var frame := BROOM_CYCLE[clampi(index, 0, BROOM_CYCLE.size() - 1)]
	if _broom != null:
		_broom.texture = TEX_BROOM_FRAMES[frame]
	if _hair_dark != null:
		_hair_dark.texture = TEX_HAIR_DARK_FRAMES[frame]
	if _hair_medium != null:
		_hair_medium.texture = TEX_HAIR_MEDIUM_FRAMES[frame]
	if _hair_light != null:
		_hair_light.texture = TEX_HAIR_LIGHT_FRAMES[frame]


func _update_flips() -> void:
	## Riding art on disk faces right.
	for sprite in [
		_broom,
		_skin_dark,
		_skin_medium,
		_skin_light,
		_eyes_outline,
		_eyes_iris,
		_hair_dark,
		_hair_medium,
		_hair_light,
	]:
		if sprite:
			sprite.flip_h = _facing_left


func _apply_tints() -> void:
	_apply_tint(_skin_dark, CharacterColorPalettes.skin_dark_color(_appearance.skin_color_index))
	_apply_tint(_skin_medium, CharacterColorPalettes.skin_color(_appearance.skin_color_index))
	_apply_tint(_skin_light, CharacterColorPalettes.skin_light_color(_appearance.skin_color_index))
	_apply_tint(_hair_dark, CharacterColorPalettes.hair_dark_color(_appearance.hair_color_index))
	_apply_tint(_hair_medium, CharacterColorPalettes.hair_color(_appearance.hair_color_index))
	var hair_light := (
		CharacterColorPalettes.hair_highlight_color(_appearance.hair_highlight_color_index)
		if _appearance.hair_highlights_enabled
		else CharacterColorPalettes.hair_light_color(_appearance.hair_color_index)
	)
	_apply_tint(_hair_light, hair_light)
	if _eyes_outline != null:
		_eyes_outline.material = null
		_eyes_outline.self_modulate = Color.WHITE
	_apply_tint(_eyes_iris, CharacterColorPalettes.eye_color(_appearance.eye_color_index))


func _apply_tint(sprite: Sprite2D, tint: Color) -> void:
	if sprite == null:
		return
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
	for sprite in [
		_broom,
		_skin_dark,
		_skin_medium,
		_skin_light,
		_eyes_outline,
		_eyes_iris,
		_hair_dark,
		_hair_medium,
		_hair_light,
	]:
		if sprite == null:
			continue
		sprite.position = Vector2.ZERO
		sprite.scale = Vector2.ONE
		sprite.offset = rider_offset

	_update_ground_shadow()
