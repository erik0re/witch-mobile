class_name WitchyWingsPlayer
extends CharacterBody2D

## Simple drive model:
##   hold space  → acceleration ramps up
##   release     → acceleration = 0
##   speed      += acceleration * delta
## Motion follows the hill tangent (or coasts through the air).

signal died

const MAX_ACCEL := 200.0
## How fast acceleration climbs while space is held (lower = slower ramp).
const ACCEL_BUILD_RATE := 200.0
const MAX_SPEED := 2000.0
const START_SPEED := 500.0
const COAST_FRICTION := 20.0
const AIR_GRAVITY := 500.0
## While holding space, gravity is multiplied by this (heavier = falls faster).
const DIVE_GRAVITY_SCALE := 10.0
const MAX_FALL_SPEED := 1200.0
const DIVE_STICK := 70.0
const LAUNCH_LOFT := 0.50
const ORB_RADIUS_PX := 20.0
## Rider height in world pixels (collision stays an orb-sized circle).
const RIDER_HEIGHT_PX := 76.0
## Empty texels under the rider art on the 64px canvas (body opaque ends ~y40).
## Empty texels under the broom bristles on the 67×64 riding canvas.
const RIDER_CANVAS_EMPTY_BOTTOM_PX := 12.0
## Lift the rider visual slightly so art doesn't sit flush on the hill.
const RIDER_GROUND_GAP_PX := 3.0
## Max lean while airborne / on slopes (radians).
const MAX_AIR_TILT := 0.4
const MAX_SLOPE_TILT := 0.55
const TILT_LERP := 10.0
## Max pixels of motion per physics substep (prevents tunneling).
const MAX_MOVE_STEP := 5.0
## Height above the ride surface where the ground oval is smallest / faintest.
const SHADOW_FADE_HEIGHT_PX := 280.0
## Never fully hide the ground shadow — keep a landing marker while airborne.
const SHADOW_MIN_STRENGTH := 0.38
const SHADOW_SURFACE_NUDGE_PX := 2.0
## World z_index: above terrain cloud band (0), below rider sprites.
const SHADOW_Z_INDEX := 1

## --- Crash / game-over (landing impact into the hill) ---
## Master switch for crash deaths.
const CRASH_ENABLED := true
## Ignore crash checks for this long after takeoff (avoids start-of-run flukes).
const CRASH_GRACE_SEC := 0.45
## Never crash below this total speed (px/s).
const CRASH_MIN_SPEED := 500.0
## Into-normal speed that is always fatal (px/s). Higher = more forgiving.
const CRASH_FATAL_IMPACT := 1000.0
## Into-normal speed that can crash if the hit is also steep (px/s).
const CRASH_SOFT_IMPACT := 250.0
## Incidence from surface tangent (0° = glide along hill, 90° = smash face-on).
## Below SAFE: always glide. At/above HARD: soft impact threshold applies fully.
const CRASH_SAFE_ANGLE_DEG := 45.0
const CRASH_HARD_ANGLE_DEG := 75.0

var terrain: WitchyWingsTerrain

var alive := true
var diving := false
var flight_started := false
var _distance_traveled := 0.0
var _acceleration := 0.0
var _speed := 0.0
var _was_on_floor := false
var _on_floor := false
var _last_floor_normal := Vector2.UP
var _flight_age := 0.0
var _ground_shadow: Sprite2D

@onready var _rider: BroomRiderVisual = $BroomRiderVisual
@onready var _collision: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	floor_snap_length = 12.0
	floor_max_angle = deg_to_rad(80.0)
	safe_margin = 0.12
	_setup_visual()
	velocity = Vector2.ZERO


func _exit_tree() -> void:
	if _ground_shadow != null and is_instance_valid(_ground_shadow):
		_ground_shadow.queue_free()
	_ground_shadow = null


func _setup_visual() -> void:
	z_index = 2
	z_as_relative = false
	if _rider:
		_rider.setup(GameState.get_character_appearance())
		_rider.set_sprite_height(RIDER_HEIGHT_PX)
		_rider.set_facing_left(false)
		_rider.set_use_right_idle_hair(true)
		## Sink by the empty canvas under the art so broom/feet meet the hill.
		var ground_nudge := RIDER_CANVAS_EMPTY_BOTTOM_PX * (RIDER_HEIGHT_PX / 64.0)
		_rider.position = Vector2(0.0, ORB_RADIUS_PX + ground_nudge - RIDER_GROUND_GAP_PX)
		_rider.rotation = 0.0
		## Shadow is projected onto the hill, not stuck under the rider sprite.
		_rider.set_ground_shadow_enabled(false)
		_sync_rider_anim_speed()
	if _collision and _collision.shape is CircleShape2D:
		(_collision.shape as CircleShape2D).radius = ORB_RADIUS_PX
	_ensure_ground_shadow()


func _ensure_ground_shadow() -> void:
	if _ground_shadow != null:
		return
	_ground_shadow = Sprite2D.new()
	_ground_shadow.name = "PlayerGroundShadow"
	_ground_shadow.texture = BroomRiderVisual.make_ground_shadow_texture()
	_ground_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_ground_shadow.centered = true
	_ground_shadow.z_index = SHADOW_Z_INDEX
	_ground_shadow.z_as_relative = false
	## Host under World (sibling of Player) so vertical player motion never carries it.
	## Deferred: parent World is still finishing _ready / child setup.
	var host := get_parent()
	if host != null:
		host.add_child.call_deferred(_ground_shadow)
	else:
		add_child.call_deferred(_ground_shadow)
	call_deferred("_on_ground_shadow_ready")


func _on_ground_shadow_ready() -> void:
	if _ground_shadow != null and is_instance_valid(_ground_shadow):
		_update_ground_shadow()


func reset_at(start: Vector2) -> void:
	alive = true
	diving = false
	flight_started = false
	_distance_traveled = 0.0
	_acceleration = 0.0
	_speed = START_SPEED
	_was_on_floor = false
	_on_floor = true
	_last_floor_normal = Vector2.UP
	_flight_age = 0.0
	position = start
	velocity = Vector2(START_SPEED, 0.0)
	if _rider:
		_rider.rotation = 0.0
		_rider.set_use_right_idle_hair(true)
		_rider.refresh_appearance()
		_rider.set_sprite_height(RIDER_HEIGHT_PX)
		_rider.set_facing_left(false)
		_rider.set_ground_shadow_enabled(false)
		_sync_rider_anim_speed()
	_update_ground_shadow()
	set_physics_process(true)


func begin_flight() -> void:
	if not alive:
		return
	flight_started = true
	_sync_rider_anim_speed()


func kill() -> void:
	if not alive:
		return
	alive = false
	velocity = Vector2.ZERO
	_acceleration = 0.0
	_speed = 0.0
	_sync_rider_anim_speed()
	set_physics_process(false)
	if _ground_shadow != null:
		_ground_shadow.visible = false
	died.emit()


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if not flight_started:
		_sync_rider_anim_speed()
		_update_ground_shadow()
		return

	_flight_age += delta
	diving = _is_dive_pressed()

	if diving:
		_acceleration = move_toward(_acceleration, MAX_ACCEL, ACCEL_BUILD_RATE * delta)
	else:
		_acceleration = 0.0

	_speed += _acceleration * delta
	if not diving:
		_speed = move_toward(_speed, 0.0, COAST_FRICTION * delta)
	_speed = clampf(_speed, 0.0, MAX_SPEED)
	_sync_rider_anim_speed()

	# Prefer last frame's contact — move_and_collide doesn't update is_on_floor().
	var airborne_before_move := not _on_floor
	if _on_floor:
		_apply_ground_velocity()
	else:
		_apply_air_velocity(delta)

	if _was_on_floor and not _on_floor:
		_apply_launch_loft()

	var previous := position
	_move_with_substeps(delta, airborne_before_move)
	if not alive:
		return
	_correct_terrain_penetration()
	_refresh_floor_from_surface()
	_distance_traveled += position.distance_to(previous)
	_update_rider_tilt(delta)
	_update_ground_shadow()
	if _on_floor:
		_apply_ground_velocity()
	_was_on_floor = _on_floor


## Split fast motion into short steps so we can't skip through thin hill tops.
func _move_with_substeps(delta: float, check_landing_crash: bool = false) -> void:
	_on_floor = false
	var remaining := velocity * delta
	var guard := 16
	while remaining.length_squared() > 0.0001 and guard > 0:
		guard -= 1
		var step := remaining.limit_length(MAX_MOVE_STEP)
		var pre_vel := velocity
		var col := move_and_collide(step)
		if col:
			var n := col.get_normal()
			if check_landing_crash and _is_fatal_impact(pre_vel, n):
				kill()
				return
			remaining = (remaining - step).slide(n)
			velocity = velocity.slide(n)
			if n.y < -0.35:
				_on_floor = true
				_last_floor_normal = n
		else:
			remaining -= step


## Best-practice crash test: measure how hard we hit INTO the surface normal,
## scaled by how face-on the hit is (ski/slope games use V·N impact).
func _is_fatal_impact(pre_vel: Vector2, normal: Vector2) -> bool:
	if not CRASH_ENABLED:
		return false
	if _flight_age < CRASH_GRACE_SEC:
		return false
	# Only treat upward-facing contacts as landings (skip ceilings/side bumps).
	if normal.y >= -0.2:
		return false
	var speed := pre_vel.length()
	if speed < CRASH_MIN_SPEED:
		return false
	var n := normal.normalized()
	# Positive = moving into the hill.
	var impact := -pre_vel.dot(n)
	if impact <= 0.0:
		return false
	# 0° = parallel to surface (glide), 90° = straight into the face.
	var tangent := Vector2(-n.y, n.x)
	var along := absf(pre_vel.normalized().dot(tangent.normalized()))
	var incidence_deg := rad_to_deg(acos(clampf(along, 0.0, 1.0)))
	if incidence_deg <= CRASH_SAFE_ANGLE_DEG:
		return false
	if impact >= CRASH_FATAL_IMPACT:
		return true
	# Between soft and fatal: require a steeper hit as impact gets lower.
	var angle_t := inverse_lerp(CRASH_SAFE_ANGLE_DEG, CRASH_HARD_ANGLE_DEG, incidence_deg)
	angle_t = clampf(angle_t, 0.0, 1.0)
	var threshold := lerpf(CRASH_FATAL_IMPACT, CRASH_SOFT_IMPACT, angle_t)
	return impact >= threshold


## If we ever clip under the authored surface, pop back on top immediately.
func _correct_terrain_penetration() -> void:
	if terrain == null:
		return
	var surface_y := terrain.sample_surface_y(position.x)
	var target_y := surface_y - ORB_RADIUS_PX - 0.5
	if position.y <= target_y + 1.5:
		return
	position.y = target_y
	velocity.y = minf(velocity.y, 0.0)
	_last_floor_normal = _estimate_surface_normal(position.x)
	_on_floor = true


## Soft floor snap when skimming just above the cosine surface.
func _refresh_floor_from_surface() -> void:
	if terrain == null or _on_floor:
		return
	var surface_y := terrain.sample_surface_y(position.x)
	var target_y := surface_y - ORB_RADIUS_PX - 0.5
	var gap := target_y - position.y
	# Above the ground by a tiny amount while falling/skimming → stick.
	if gap >= 0.0 and gap <= 10.0 and velocity.y >= -40.0:
		position.y = target_y
		velocity.y = minf(velocity.y, 0.0)
		_last_floor_normal = _estimate_surface_normal(position.x)
		_on_floor = true


func _estimate_surface_normal(x: float) -> Vector2:
	if terrain == null:
		return Vector2.UP
	var y0 := terrain.sample_surface_y(x - 6.0)
	var y1 := terrain.sample_surface_y(x + 6.0)
	var tangent := Vector2(12.0, y1 - y0)
	if tangent.length_squared() < 0.0001:
		return Vector2.UP
	tangent = tangent.normalized()
	var normal := Vector2(-tangent.y, tangent.x)
	if normal.y > 0.0:
		normal = -normal
	return normal


func restore_drive_state(speed: float, accel: float) -> void:
	_speed = clampf(speed, 0.0, MAX_SPEED)
	_acceleration = maxf(accel, 0.0)
	velocity = Vector2(_speed, minf(velocity.y, 0.0))
	_sync_rider_anim_speed()


func snap_to_surface_y(surface_y: float) -> void:
	position.y = surface_y - ORB_RADIUS_PX - 1.0
	_on_floor = true
	_was_on_floor = true
	_last_floor_normal = _estimate_surface_normal(position.x)
	_apply_ground_velocity()


func is_grounded() -> bool:
	return _on_floor


func _forward_tangent() -> Vector2:
	var normal := _last_floor_normal
	if normal == Vector2.ZERO:
		normal = Vector2.UP
	var tangent := Vector2(-normal.y, normal.x)
	if tangent.length_squared() < 0.0001:
		return Vector2.RIGHT
	tangent = tangent.normalized()
	return tangent if tangent.x >= 0.0 else -tangent


func _apply_ground_velocity() -> void:
	var forward := _forward_tangent()
	var normal := _last_floor_normal
	velocity = forward * _speed
	if diving:
		velocity -= normal * DIVE_STICK


func _apply_air_velocity(delta: float) -> void:
	velocity.x = _speed
	var g_scale := DIVE_GRAVITY_SCALE if diving else 1.0
	velocity.y += AIR_GRAVITY * g_scale * delta
	velocity.y = minf(velocity.y, MAX_FALL_SPEED)


func _apply_launch_loft() -> void:
	var tangent := Vector2(-_last_floor_normal.y, _last_floor_normal.x)
	var rise := maxf(-tangent.y, 0.0)
	if rise <= 0.02:
		return
	velocity.y -= _speed * rise * LAUNCH_LOFT


func _is_dive_pressed() -> bool:
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return true
	if Input.is_action_pressed("flap"):
		return true
	if Input.is_action_pressed("ui_accept"):
		return true
	return false


func _update_rider_tilt(delta: float) -> void:
	if _rider == null:
		return
	var target := 0.0
	if _on_floor:
		var forward := _forward_tangent()
		target = clampf(forward.angle(), -MAX_SLOPE_TILT, MAX_SLOPE_TILT)
	else:
		target = clampf(velocity.y / maxf(MAX_FALL_SPEED, 1.0) * MAX_AIR_TILT, -MAX_AIR_TILT, MAX_AIR_TILT)
	var t := 1.0 - exp(-TILT_LERP * delta)
	_rider.rotation = lerpf(_rider.rotation, target, t)


func _update_ground_shadow() -> void:
	if _ground_shadow == null or not is_instance_valid(_ground_shadow):
		return
	if not _ground_shadow.is_inside_tree():
		return
	if terrain == null:
		_ground_shadow.visible = false
		return
	_ground_shadow.visible = true
	var surface_y := terrain.sample_surface_y(position.x)
	var normal := _estimate_surface_normal(position.x)
	if _on_floor and _last_floor_normal != Vector2.ZERO:
		normal = _last_floor_normal.normalized()
	## World local space (shadow is a World sibling, not a Player child).
	_ground_shadow.position = Vector2(position.x, surface_y) - normal * SHADOW_SURFACE_NUDGE_PX
	var tangent := Vector2(-normal.y, normal.x)
	if tangent.x < 0.0:
		tangent = -tangent
	_ground_shadow.rotation = tangent.angle()

	var gap := maxf(surface_y - ORB_RADIUS_PX - position.y, 0.0)
	var height_t := clampf(gap / SHADOW_FADE_HEIGHT_PX, 0.0, 1.0)
	var strength := lerpf(1.0, SHADOW_MIN_STRENGTH, height_t)
	var size_mul := lerpf(1.0, 0.62, height_t)
	var world_w := RIDER_HEIGHT_PX * BroomRiderVisual.GROUND_SHADOW_WIDTH_RATIO * size_mul
	var world_h := RIDER_HEIGHT_PX * BroomRiderVisual.GROUND_SHADOW_HEIGHT_RATIO * size_mul
	_ground_shadow.scale = Vector2(
		world_w / float(BroomRiderVisual.GROUND_SHADOW_TEX_SIZE.x),
		world_h / float(BroomRiderVisual.GROUND_SHADOW_TEX_SIZE.y),
	)
	_ground_shadow.modulate = Color(
		1.0, 1.0, 1.0, BroomRiderVisual.GROUND_SHADOW_ALPHA * strength
	)


func get_speed() -> float:
	return _speed


func get_acceleration() -> float:
	return _acceleration


func _sync_rider_anim_speed() -> void:
	if _rider == null:
		return
	## Pre-flight / dead: hold frame 1. In flight, bob scales with travel speed.
	var anim_speed := _speed if flight_started and alive else 0.0
	_rider.set_ride_speed(anim_speed, MAX_SPEED)
