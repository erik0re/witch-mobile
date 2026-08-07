class_name CottagePlayer
extends Node2D

const DEFAULT_TILE_SIZE := 16
const SHADOW_SEGMENTS := 20
## How far past the walkable map edge the camera may show (in tiles).
const CAMERA_BORDER_PADDING_TILES := 2
## Same z as Buildings / Foliage 2 / y-sorted props so feet Y decides front/behind.
const WORLD_Y_SORT_Z := 5

## 1x = closest, 2x = default, 3x = farthest. Cycle: 2x → 3x → 1x → 2x.
const CAMERA_ZOOM_LEVELS: Array[float] = [1.0, 0.75, 0.5]
const CAMERA_ZOOM_LABELS: Array[String] = ["1x", "2x", "3x"]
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
## Idle pose after the last move: front/back/se/sw.
var _human_pose := CharacterPartCatalog.FACING_SE
## Active walk stride while moving: idle|front|back|side_l|side_r.
var _human_stride := "idle"
var _sprite_height_px: float = 36.0
var _camera_zoom_index := 1
var _idle_time := 0.0
var _is_moving := false
var movement_enabled := true
## Touch joystick / external stick; takes priority over keyboard when non-zero.
var _external_move := Vector2.ZERO
var _bed_idle_timer := 0.0
var _in_bed_sleep := false
var _emote_bubble: NpcSpeechBubble
var _f_key_latched := false
const BED_SLEEP_DELAY := 1.0


func _ready() -> void:
	_configure_feet_y_sort()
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
	_setup_emote_bubble()


func _setup_emote_bubble() -> void:
	_emote_bubble = NpcSpeechBubble.new()
	_emote_bubble.name = "EmoteBubble"
	_emote_bubble.visible = false
	_emote_bubble.set_anchor_y(-38.0)
	add_child(_emote_bubble)


func show_emote(emote_id: String, duration_sec: float = 5.0) -> void:
	if _emote_bubble == null:
		_setup_emote_bubble()
	_emote_bubble.position.x = 10.0
	_emote_bubble.show_emote(emote_id, duration_sec)


func _configure_feet_y_sort() -> void:
	## position = feet. Keep the whole body as one sort unit so if the head
	## overlaps a canopy/roof but the feet are in front, the character draws in front.
	y_sort_enabled = false
	z_index = WORLD_Y_SORT_Z
	if _character != null:
		_character.y_sort_enabled = false
		_character.z_as_relative = true
		_character.z_index = 0
	if _feet_shadow != null:
		_feet_shadow.z_as_relative = true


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
		_external_move = Vector2.ZERO
		_is_moving = false
		_idle_time = 0.0
		if _character:
			_character.set_walking(false)
		_update_feet_shadow()


func set_external_move_direction(direction: Vector2) -> void:
	_external_move = direction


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
	var pad := _camera_padding_tiles()
	var pad_l := float(pad.x * _tile_size)
	var pad_t := float(pad.y * _tile_size)
	var pad_r := float(pad.z * _tile_size)
	var pad_b := float(pad.w * _tile_size)
	var map_node := get_parent() as Node2D
	var top_left := Vector2(-pad_l, -pad_t)
	var bottom_right := Vector2(map_w + pad_r, map_h + pad_b)
	if map_node != null:
		top_left = map_node.to_global(top_left)
		bottom_right = map_node.to_global(bottom_right)
	_camera.limit_left = int(floorf(minf(top_left.x, bottom_right.x)))
	_camera.limit_top = int(floorf(minf(top_left.y, bottom_right.y)))
	_camera.limit_right = int(ceilf(maxf(top_left.x, bottom_right.x)))
	_camera.limit_bottom = int(ceilf(maxf(top_left.y, bottom_right.y)))
	_camera.limit_enabled = true


func _camera_padding_tiles() -> Vector4:
	## left, top, right, bottom — tiles past the walkable map the camera may show.
	var map_node := get_parent()
	if map_node != null and map_node.has_method("get_camera_padding_tiles"):
		var custom: Variant = map_node.call("get_camera_padding_tiles")
		if custom is Vector4:
			return custom as Vector4
		if custom is Vector2i:
			var v := custom as Vector2i
			return Vector4(float(v.x), float(v.y), float(v.x), float(v.y))
		if custom is Vector2:
			var v2 := custom as Vector2
			return Vector4(v2.x, v2.y, v2.x, v2.y)
	var d := float(CAMERA_BORDER_PADDING_TILES)
	return Vector4(d, d, d, d)


func play_wand_wave() -> bool:
	if _character == null or not _uses_human_body():
		return false
	if _character.is_playing_wand_wave():
		return false
	_wake_from_bed_sleep()
	_is_moving = false
	_idle_time = 0.0
	_character.set_walking(false)
	_human_stride = CharacterPartCatalog.ANIM_WAND_WAVE
	var started := _character.play_wand_wave(Callable(self, "_on_wand_wave_finished"))
	if started:
		movement_enabled = false
	else:
		_human_stride = "idle"
	return started


func _on_wand_wave_finished() -> void:
	_human_stride = "idle"
	movement_enabled = true
	_apply_render_facing()


func _physics_process(delta: float) -> void:
	if _character != null and _character.is_playing_wand_wave():
		_update_feet_shadow()
		return
	if Input.is_physical_key_pressed(KEY_F):
		if not _f_key_latched:
			_f_key_latched = true
			play_wand_wave()
	else:
		_f_key_latched = false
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
		_wake_from_bed_sleep()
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
	else:
		_update_bed_sleep(delta)

	_clamp_to_map()
	_update_feet_shadow()


func _update_bed_sleep(delta: float) -> void:
	var bed := _get_bed()
	if bed == null or not bed.contains_feet(position):
		_bed_idle_timer = 0.0
		if _in_bed_sleep:
			_wake_from_bed_sleep()
		return
	if _in_bed_sleep:
		return
	_bed_idle_timer += delta
	if _bed_idle_timer < BED_SLEEP_DELAY:
		return
	_enter_bed_sleep()


func _enter_bed_sleep() -> void:
	_in_bed_sleep = true
	## Face SE or SW so sleepy eyes show (flip handled on the overlay).
	if _human_pose != CharacterPartCatalog.FACING_SE and _human_pose != CharacterPartCatalog.FACING_SW:
		_human_pose = CharacterPartCatalog.FACING_SW if _facing == Facing.LEFT else CharacterPartCatalog.FACING_SE
	_human_stride = "idle"
	_facing = Facing.LEFT if _human_pose == CharacterPartCatalog.FACING_SW else Facing.RIGHT
	_apply_render_facing()
	if _character != null:
		_character.set_sleepy(true)
	## Persist until they move / leave the bed.
	show_emote(EmoteCatalog.EMOTE_SLEEP, -1.0)


func _wake_from_bed_sleep() -> void:
	_bed_idle_timer = 0.0
	if not _in_bed_sleep:
		return
	_in_bed_sleep = false
	if _character != null:
		_character.set_sleepy(false)
	if _emote_bubble != null:
		_emote_bubble.visible = false
		_emote_bubble.clear_content()


func _get_bed() -> HomeInteriorBed:
	var map_root := get_parent()
	if map_root == null:
		return null
	if map_root.has_method("get_bed"):
		return map_root.call("get_bed") as HomeInteriorBed
	return map_root.get_node_or_null("HomeBed") as HomeInteriorBed


func _read_move_direction() -> Vector2:
	if _external_move.length_squared() > 0.0001:
		return _external_move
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
	## Dominant axis (not "any diagonal") so joystick up/down can use front/back
	## walk — analog sticks almost always have a little X even when aiming vertical.
	var abs_x := absf(direction.x)
	var abs_y := absf(direction.y)
	var prefer_horizontal := abs_x > abs_y * FACING_SWITCH_BIAS
	var prefer_vertical := abs_y > abs_x * FACING_SWITCH_BIAS
	if _facing == Facing.FORWARD or _facing == Facing.BACKWARD:
		prefer_horizontal = abs_x > abs_y * FACING_KEEP_BIAS
		prefer_vertical = not prefer_horizontal
	elif _facing == Facing.LEFT or _facing == Facing.RIGHT:
		prefer_vertical = abs_y > abs_x * FACING_KEEP_BIAS
		prefer_horizontal = not prefer_vertical
	elif not prefer_horizontal and not prefer_vertical:
		prefer_horizontal = abs_x >= abs_y
		prefer_vertical = not prefer_horizontal

	if prefer_horizontal:
		if direction.x < 0.0:
			_human_pose = CharacterPartCatalog.FACING_SW
			_human_stride = "side_l"
			_facing = Facing.LEFT
		else:
			_human_pose = CharacterPartCatalog.FACING_SE
			_human_stride = "side_r"
			_facing = Facing.RIGHT
	else:
		if direction.y < 0.0:
			_human_pose = CharacterPartCatalog.FACING_HUMAN_BACK
			_human_stride = "back"
			_facing = Facing.BACKWARD
		else:
			_human_pose = CharacterPartCatalog.FACING_HUMAN_FRONT
			_human_stride = "front"
			_facing = Facing.FORWARD
	_character.set_human_state(_human_pose, _human_stride)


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
