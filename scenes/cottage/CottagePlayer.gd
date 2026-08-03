class_name CottagePlayer
extends Node2D

const DEFAULT_TILE_SIZE := 16
const SHADOW_SEGMENTS := 20
## How far past the walkable map edge the camera may show (in tiles).
const CAMERA_BORDER_PADDING_TILES := 2

const CAMERA_ZOOM_LEVELS: Array[float] = [1.0, 0.75, 0.5]
const CAMERA_ZOOM_LABELS: Array[String] = ["Near", "Wide", "Wider"]
const FACING_SWITCH_BIAS := 1.35
## Harder to leave forward/back for a side facing (stops diagonal flicker into left/right art).
const FACING_KEEP_BIAS := 1.85
const WALK_STOP_GRACE := 0.07

enum Facing { FORWARD, BACKWARD, LEFT, RIGHT }

@export var move_speed: float = 112.0
@export_range(1.5, 3.0, 0.25) var sprite_height_tiles: float = 1.75
@export_range(0.5, 2.5, 0.25) var camera_zoom: float = 0.75

@onready var _character: LayeredCharacterSprite = $LayeredCharacterSprite
@onready var _camera: Camera2D = $Camera2D
@onready var _feet_shadow: Polygon2D = $FeetShadow

var _map_size_tiles: Vector2i = Vector2i(20, 28)
var _tile_size: int = DEFAULT_TILE_SIZE
var _facing: Facing = Facing.FORWARD
## Idle pose after the last move: front/back/se/sw/ne/nw.
var _human_pose := CharacterPartCatalog.FACING_SE
## Active walk stride while moving: idle|front|back|side_l|side_r.
var _human_stride := "idle"
var _sprite_height_px: float = 36.0
var _camera_zoom_index := 1
var _idle_time := 0.0
var _is_moving := false
var movement_enabled := true


func _ready() -> void:
	var clearing := get_parent()
	if clearing.has_method("get_map_size_tiles"):
		_map_size_tiles = clearing.get_map_size_tiles()
	elif "map_size_tiles" in clearing:
		_map_size_tiles = clearing.map_size_tiles
	if clearing.has_method("get_tile_size"):
		_tile_size = int(clearing.get_tile_size())
	_sprite_height_px = sprite_height_tiles * float(_tile_size)
	_character.setup(GameState.get_character_appearance())
	_character.set_sprite_height(_sprite_height_px)
	_character.set_walk_speed_scale(0.7)
	_character.set_ground_shadow_enabled(false)
	_restore_camera_zoom_from_game_state()
	_setup_camera()
	_apply_render_facing()
	_character.set_walking(false)
	_setup_feet_shadow()
	_update_feet_shadow()


func apply_spawn_tile(tile: Vector2i) -> void:
	var half := float(_tile_size) * 0.5
	position = Vector2(float(tile.x * _tile_size) + half, float(tile.y * _tile_size) + half)


func apply_spawn_facing(facing: int) -> void:
	_facing = facing as Facing
	if _uses_human_body():
		match _facing:
			Facing.LEFT:
				_human_pose = CharacterPartCatalog.FACING_SW
			Facing.RIGHT:
				_human_pose = CharacterPartCatalog.FACING_SE
			Facing.BACKWARD:
				_human_pose = CharacterPartCatalog.FACING_HUMAN_BACK
			Facing.FORWARD:
				_human_pose = CharacterPartCatalog.FACING_HUMAN_FRONT
		_human_stride = "idle"
	_apply_render_facing()


func is_facing_right() -> bool:
	return _facing == Facing.RIGHT


func is_facing_left() -> bool:
	return _facing == Facing.LEFT


func is_moving() -> bool:
	return _is_moving


func set_movement_enabled(enabled: bool) -> void:
	movement_enabled = enabled
	if not enabled:
		_is_moving = false
		_idle_time = 0.0
		if _character:
			_character.set_walking(false)
		_update_feet_shadow()


func refresh_appearance() -> void:
	if _character:
		_character.refresh_appearance()


func _setup_feet_shadow() -> void:
	if _feet_shadow == null:
		return
	var stale_sprite_shadow := get_node_or_null("ground_shadow")
	if stale_sprite_shadow != null:
		stale_sprite_shadow.queue_free()
	var stale_map_shadow := get_parent().get_node_or_null("PlayerGroundShadow")
	if stale_map_shadow != null:
		stale_map_shadow.queue_free()
	_feet_shadow.z_index = -1
	_feet_shadow.antialiased = true
	_feet_shadow.visible = true


func _shadow_polygon(radius_x: float, radius_y: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	points.resize(SHADOW_SEGMENTS)
	for i in SHADOW_SEGMENTS:
		var angle := TAU * float(i) / float(SHADOW_SEGMENTS)
		points[i] = Vector2(cos(angle) * radius_x, sin(angle) * radius_y)
	return points


func _update_feet_shadow() -> void:
	if _feet_shadow == null:
		return
	var radius_x := _sprite_height_px * 0.157
	var radius_y := _sprite_height_px * 0.04
	if _character.is_walking():
		var frame: int = _character.get_walk_frame()
		var step_weight := 1.0 if frame == 1 or frame == 3 else 0.35
		radius_x *= 1.0 + step_weight * 0.06
		radius_y *= 1.0 - step_weight * 0.04
	_feet_shadow.position = Vector2.ZERO
	_feet_shadow.polygon = _shadow_polygon(radius_x, radius_y)
	var alpha := 0.48 if _character.is_walking() else 0.42
	_feet_shadow.color = Color(0.0, 0.0, 0.0, alpha)


func get_camera_zoom_index() -> int:
	return _camera_zoom_index


func get_camera_zoom_label() -> String:
	return CAMERA_ZOOM_LABELS[_camera_zoom_index]


func cycle_camera_zoom() -> void:
	_camera_zoom_index = (_camera_zoom_index + 1) % CAMERA_ZOOM_LEVELS.size()
	_apply_camera_zoom()
	_persist_camera_zoom()


func set_camera_zoom_index(index: int) -> void:
	_camera_zoom_index = clampi(index, 0, CAMERA_ZOOM_LEVELS.size() - 1)
	_apply_camera_zoom()
	_persist_camera_zoom()


func _restore_camera_zoom_from_game_state() -> void:
	_camera_zoom_index = clampi(
		GameState.cottage_camera_zoom_index,
		0,
		CAMERA_ZOOM_LEVELS.size() - 1
	)
	camera_zoom = CAMERA_ZOOM_LEVELS[_camera_zoom_index]


func _persist_camera_zoom() -> void:
	GameState.cottage_camera_zoom_index = _camera_zoom_index


func _sync_camera_zoom_index_from_export() -> void:
	var best_idx := 0
	var best_diff := INF
	for i in range(CAMERA_ZOOM_LEVELS.size()):
		var diff := absf(camera_zoom - CAMERA_ZOOM_LEVELS[i])
		if diff < best_diff:
			best_diff = diff
			best_idx = i
	_camera_zoom_index = best_idx


func _setup_camera() -> void:
	_camera.enabled = true
	_apply_camera_zoom()
	_camera.reset_smoothing()


func _apply_camera_zoom() -> void:
	var zoom_level := CAMERA_ZOOM_LEVELS[_camera_zoom_index]
	camera_zoom = zoom_level
	_camera.zoom = Vector2(zoom_level, zoom_level)
	_update_camera_limits()
	_camera.reset_smoothing()


func _update_camera_limits() -> void:
	if _camera == null:
		return
	var map_w := float(_map_size_tiles.x * _tile_size)
	var map_h := float(_map_size_tiles.y * _tile_size)
	var pad := float(CAMERA_BORDER_PADDING_TILES * _tile_size)
	var map_node := get_parent() as Node2D
	var top_left := Vector2(-pad, -pad)
	var bottom_right := Vector2(map_w + pad, map_h + pad)
	if map_node != null:
		top_left = map_node.to_global(top_left)
		bottom_right = map_node.to_global(bottom_right)
	_camera.limit_left = int(floorf(minf(top_left.x, bottom_right.x)))
	_camera.limit_top = int(floorf(minf(top_left.y, bottom_right.y)))
	_camera.limit_right = int(ceilf(maxf(top_left.x, bottom_right.x)))
	_camera.limit_bottom = int(ceilf(maxf(top_left.y, bottom_right.y)))
	_camera.limit_enabled = true


func _physics_process(delta: float) -> void:
	if not movement_enabled:
		if _is_moving:
			_is_moving = false
			_character.set_walking(false)
			_apply_render_facing()
		_update_feet_shadow()
		return
	var direction := _read_move_direction()
	if direction != Vector2.ZERO:
		_idle_time = 0.0
		direction = direction.normalized()
		var motion := direction * move_speed * delta
		var map_root := get_parent() as Node2D
		position = ForestTileCollision.resolve_move(map_root, position, motion)
		position = Vector2(roundf(position.x), roundf(position.y))
		if not _is_moving:
			_is_moving = true
			_character.set_walking(true)
		_update_facing(direction)
	elif _is_moving:
		_idle_time += delta
		if _idle_time >= WALK_STOP_GRACE:
			_is_moving = false
			_character.set_walking(false)
			# Idle keeps the last move's pose (front/back/SE/SW/NE/NW).
			_apply_render_facing()

	_clamp_to_map()
	_update_feet_shadow()


func _read_move_direction() -> Vector2:
	var direction := Vector2.ZERO
	if Input.is_action_pressed("ui_right"):
		direction.x += 1.0
	if Input.is_action_pressed("ui_left"):
		direction.x -= 1.0
	if Input.is_action_pressed("ui_down"):
		direction.y += 1.0
	if Input.is_action_pressed("ui_up"):
		direction.y -= 1.0
	return direction


func _update_facing(direction: Vector2) -> void:
	if _uses_human_body():
		_update_human_facing(direction)
		return
	var abs_x := absf(direction.x)
	var abs_y := absf(direction.y)
	var next := _facing
	var prefer_horizontal := abs_x > abs_y * FACING_SWITCH_BIAS
	var prefer_vertical := abs_y > abs_x * FACING_SWITCH_BIAS
	# Stick to the current axis a bit so slight diagonals don't flash side art
	# in the middle of a forward/back walk (or the reverse).
	if _facing == Facing.FORWARD or _facing == Facing.BACKWARD:
		prefer_horizontal = abs_x > abs_y * FACING_KEEP_BIAS
	elif _facing == Facing.LEFT or _facing == Facing.RIGHT:
		prefer_vertical = abs_y > abs_x * FACING_KEEP_BIAS
	if prefer_horizontal:
		next = Facing.RIGHT if direction.x > 0.0 else Facing.LEFT
	elif prefer_vertical:
		next = Facing.FORWARD if direction.y > 0.0 else Facing.BACKWARD
	if next == _facing:
		return
	_facing = next
	_apply_render_facing()


func _uses_human_body() -> bool:
	var appearance := GameState.get_character_appearance()
	return appearance != null and appearance.is_human()


func _update_human_facing(direction: Vector2) -> void:
	var left := direction.x < -0.01
	var right := direction.x > 0.01
	var up := direction.y < -0.01
	var down := direction.y > 0.01
	if up and left:
		_human_pose = CharacterPartCatalog.FACING_SW
		_human_stride = "side_l"
	elif up and right:
		_human_pose = CharacterPartCatalog.FACING_SE
		_human_stride = "side_r"
	elif down and left:
		_human_pose = CharacterPartCatalog.FACING_SW
		_human_stride = "side_l"
	elif down and right:
		_human_pose = CharacterPartCatalog.FACING_SE
		_human_stride = "side_r"
	elif left:
		_human_pose = CharacterPartCatalog.FACING_SW
		_human_stride = "side_l"
	elif right:
		_human_pose = CharacterPartCatalog.FACING_SE
		_human_stride = "side_r"
	elif up:
		_human_pose = CharacterPartCatalog.FACING_HUMAN_BACK
		_human_stride = "back"
	elif down:
		_human_pose = CharacterPartCatalog.FACING_HUMAN_FRONT
		_human_stride = "front"
	_character.set_human_state(_human_pose, _human_stride)
	if left or right:
		_facing = Facing.RIGHT if right else Facing.LEFT
	elif up or down:
		_facing = Facing.FORWARD if down else Facing.BACKWARD


func _apply_render_facing() -> void:
	if _uses_human_body():
		_character.set_human_state(_human_pose, "idle" if not _is_moving else _human_stride)
		return
	var catalog_facing := CharacterPartCatalog.FACING_FRONT
	match _facing:
		Facing.BACKWARD:
			catalog_facing = CharacterPartCatalog.FACING_BACK
		Facing.LEFT:
			catalog_facing = CharacterPartCatalog.FACING_LEFT
		Facing.RIGHT:
			catalog_facing = CharacterPartCatalog.FACING_RIGHT
	_character.set_render_facing(catalog_facing)


func _clamp_to_map() -> void:
	_refresh_map_bounds_from_parent()
	var map_w := float(_map_size_tiles.x * _tile_size)
	var map_h := float(_map_size_tiles.y * _tile_size)
	var margin := _sprite_height_px * 0.35
	position.x = clampf(position.x, margin, map_w - margin)
	position.y = clampf(position.y, margin, map_h - margin)


func refresh_map_bounds() -> void:
	_refresh_map_bounds_from_parent()
	_update_camera_limits()


func _refresh_map_bounds_from_parent() -> void:
	var clearing := get_parent()
	if clearing == null:
		return
	if clearing.has_method("get_map_size_tiles"):
		_map_size_tiles = clearing.get_map_size_tiles()
	elif "map_size_tiles" in clearing:
		_map_size_tiles = clearing.map_size_tiles
	if clearing.has_method("get_tile_size"):
		_tile_size = int(clearing.get_tile_size())
