class_name BroomPlayer
extends CharacterBody2D

signal died

const DEFAULT_GRAVITY := 1100.0
const DEFAULT_FLAP_VELOCITY := -360.0
const DEFAULT_MAX_FALL_SPEED := 520.0
const DEFAULT_FORWARD_SPEED := 247.5
const SPRITE_HEIGHT_PX := 68.0
const PACKAGE_HEIGHT_PX := 26.0
const TEX_PACKAGE := preload("res://assets/broom_flight/delivery_package.png")

var _gravity := DEFAULT_GRAVITY
var _flap_velocity := DEFAULT_FLAP_VELOCITY
var _max_fall_speed := DEFAULT_MAX_FALL_SPEED
var _forward_speed := DEFAULT_FORWARD_SPEED

var _alive := true
var _can_flap := false
var _flight_started := false
var _forward_enabled := false
var _facing_left := false

@onready var _character: LayeredCharacterSprite = $LayeredCharacterSprite
@onready var _collision: CollisionShape2D = $CollisionShape2D

var _satchel: Sprite2D
var _package_region := Rect2i()


func _ready() -> void:
	_setup_satchel()
	_setup_character()
	velocity = Vector2.ZERO


func _setup_character() -> void:
	if _character == null:
		return
	_character.setup(GameState.get_character_appearance())
	_character.set_sprite_height(SPRITE_HEIGHT_PX)
	_character.set_walking(false)
	_character.set_ground_shadow_enabled(false)
	_apply_facing()


func refresh_appearance() -> void:
	if _character == null:
		return
	_character.refresh_appearance()
	_character.set_sprite_height(SPRITE_HEIGHT_PX)
	_character.set_ground_shadow_enabled(false)
	_apply_facing()


func _setup_satchel() -> void:
	_package_region = SpriteRegionUtil.opaque_region(TEX_PACKAGE)
	_satchel = Sprite2D.new()
	_satchel.name = "Satchel"
	_satchel.texture = SpriteRegionUtil.make_atlas(TEX_PACKAGE, _package_region)
	_satchel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_satchel.centered = false
	var package_scale := PACKAGE_HEIGHT_PX / float(_package_region.size.y)
	_satchel.scale = Vector2(package_scale, package_scale)
	_update_satchel_side()
	_satchel.z_index = 1
	add_child(_satchel)
	show_satchel()


func show_satchel() -> void:
	if _satchel:
		_satchel.visible = true


func hide_satchel() -> void:
	if _satchel:
		_satchel.visible = false


func get_satchel_global_position() -> Vector2:
	if _satchel == null:
		return global_position
	return _satchel.global_position + Vector2(
		_package_region.size.x * _satchel.scale.x * 0.5,
		_package_region.size.y * _satchel.scale.y * 0.5,
	)


func detach_satchel_for_transfer(world_parent: Node) -> Sprite2D:
	if _satchel == null:
		return null
	var transfer_sprite := Sprite2D.new()
	transfer_sprite.texture = _satchel.texture
	transfer_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	transfer_sprite.centered = false
	transfer_sprite.scale = _satchel.scale
	transfer_sprite.global_position = _satchel.global_position
	world_parent.add_child(transfer_sprite)
	hide_satchel()
	return transfer_sprite


func apply_config(config: BroomConfig) -> void:
	if config == null:
		_gravity = DEFAULT_GRAVITY
		_flap_velocity = DEFAULT_FLAP_VELOCITY
		_max_fall_speed = DEFAULT_MAX_FALL_SPEED
		_forward_speed = DEFAULT_FORWARD_SPEED
		return
	_gravity = config.gravity
	_flap_velocity = config.flap_velocity
	_max_fall_speed = config.max_fall_speed
	_forward_speed = config.forward_speed if config.forward_speed > 0.0 else DEFAULT_FORWARD_SPEED


func get_feet_y() -> float:
	return position.y


func face_left() -> void:
	_facing_left = true
	_apply_facing()
	_update_satchel_side()


func face_right() -> void:
	_facing_left = false
	_apply_facing()
	_update_satchel_side()


func _apply_facing() -> void:
	if _character == null:
		return
	var facing := CharacterPartCatalog.FACING_LEFT if _facing_left else CharacterPartCatalog.FACING_RIGHT
	_character.set_render_facing(facing)


func _update_satchel_side() -> void:
	if _satchel == null or _package_region.size == Vector2i.ZERO:
		return
	var package_scale := PACKAGE_HEIGHT_PX / float(_package_region.size.y)
	var package_width := _package_region.size.x * package_scale
	var hold_y := -SPRITE_HEIGHT_PX * 0.55
	if _facing_left:
		_satchel.position = Vector2(-package_width - 12.0, hold_y)
	else:
		_satchel.position = Vector2(10.0, hold_y)


func prepare_on_ground() -> void:
	_alive = true
	_flight_started = false
	_forward_enabled = false
	_can_flap = false
	velocity = Vector2.ZERO
	_collision.disabled = false
	set_physics_process(false)
	refresh_appearance()
	show_satchel()
	face_right()


func begin_flight() -> void:
	if _flight_started:
		return
	_flight_started = true
	_forward_enabled = true
	_can_flap = true
	set_physics_process(true)
	flap()


func stop_forward() -> void:
	_forward_enabled = false
	velocity.x = 0.0


func stop_flying() -> void:
	_alive = false
	_forward_enabled = false
	_can_flap = false
	set_physics_process(false)
	velocity = Vector2.ZERO


func flap() -> void:
	if not _alive or not _can_flap or not _flight_started:
		return
	velocity.y = _flap_velocity


func glide_and_arc_land(walk_target: Vector2, ground_y: float) -> void:
	_can_flap = false
	_alive = false
	_forward_enabled = false
	set_physics_process(false)
	velocity = Vector2.ZERO
	_collision.disabled = true

	const LAND_DURATION := 1.65
	const ARC_LIFT := 24.0

	var start := position
	var end := Vector2(walk_target.x, ground_y)
	var control := start.lerp(end, 0.5) + Vector2(0.0, -ARC_LIFT)

	var tween := create_tween()
	tween.tween_method(
		func(t: float) -> void:
			var inv := 1.0 - t
			position = inv * inv * start + 2.0 * inv * t * control + t * t * end,
		0.0,
		1.0,
		LAND_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished

	if position.distance_to(walk_target) > 1.0:
		var walk_tween := create_tween()
		walk_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		walk_tween.tween_property(self, "position", walk_target, 0.35)
		await walk_tween.finished


func _physics_process(delta: float) -> void:
	if not _alive or not _flight_started:
		return
	velocity.x = _forward_speed if _forward_enabled else 0.0
	velocity.y = minf(velocity.y + _gravity * delta, _max_fall_speed)
	move_and_slide()
	if get_slide_collision_count() > 0:
		_alive = false
		_can_flap = false
		_forward_enabled = false
		died.emit()
