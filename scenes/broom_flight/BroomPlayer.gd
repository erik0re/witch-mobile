class_name BroomPlayer
extends CharacterBody2D

signal died

const DEFAULT_GRAVITY := 1100.0
const DEFAULT_FLAP_VELOCITY := -360.0
const DEFAULT_MAX_FALL_SPEED := 520.0
const DEFAULT_FORWARD_SPEED := 247.5
const SPRITE_HEIGHT_PX := 52.0

var _gravity := DEFAULT_GRAVITY
var _flap_velocity := DEFAULT_FLAP_VELOCITY
var _max_fall_speed := DEFAULT_MAX_FALL_SPEED
var _forward_speed := DEFAULT_FORWARD_SPEED

var _alive := true
var _can_flap := false
var _flight_started := false
var _forward_enabled := false

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _collision: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	_scale_sprite()
	velocity = Vector2.ZERO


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


func _scale_sprite() -> void:
	if _sprite == null or _sprite.texture == null:
		return
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex_height := float(_sprite.texture.get_height())
	if tex_height <= 0.0:
		return
	var scale_factor := SPRITE_HEIGHT_PX / tex_height
	_sprite.scale = Vector2(scale_factor, scale_factor)


func prepare_on_ground() -> void:
	_alive = true
	_flight_started = false
	_forward_enabled = false
	_can_flap = false
	velocity = Vector2.ZERO
	_collision.disabled = false
	set_physics_process(false)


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

	const GLIDE_DISTANCE := 210.0
	const GLIDE_DURATION := 1.15
	const ARC_DURATION := 1.05
	const WALK_DURATION := 0.85

	var start := position
	var glide_end := Vector2(start.x + GLIDE_DISTANCE, start.y)

	var glide_tween := create_tween()
	glide_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	glide_tween.tween_property(self, "position", glide_end, GLIDE_DURATION)
	await glide_tween.finished

	var land_at := Vector2(walk_target.x, ground_y)
	var arc_control := Vector2(
		(glide_end.x + land_at.x) * 0.52,
		minf(glide_end.y, land_at.y) - 85.0
	)
	await _tween_quadratic_bezier(glide_end, arc_control, land_at, ARC_DURATION)

	var walk_tween := create_tween()
	walk_tween.set_trans(Tween.TRANS_LINEAR)
	walk_tween.tween_property(self, "position", walk_target, WALK_DURATION)
	await walk_tween.finished


func _tween_quadratic_bezier(from: Vector2, control: Vector2, to: Vector2, duration: float) -> void:
	var tween := create_tween()
	tween.tween_method(
		func(t: float) -> void:
			var inv := 1.0 - t
			position = inv * inv * from + 2.0 * inv * t * control + t * t * to,
		0.0,
		1.0,
		duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tween.finished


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
