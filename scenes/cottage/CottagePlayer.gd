class_name CottagePlayer
extends Node2D

const DEFAULT_TILE_SIZE := TileMath.TILE_PX
## How far past the walkable map edge the camera may show (in tiles).
const CAMERA_BORDER_PADDING_TILES := 2
## Same z as Buildings / Foliage 2 / y-sorted props so feet Y decides front/behind.
const WORLD_Y_SORT_Z := 5

## 1x = closest, 2x = default, 3x = farthest. Cycle: 2x → 3x → 1x → 2x.
const CAMERA_ZOOM_LEVELS: Array[float] = [1.0, 0.75, 0.5]
const CAMERA_ZOOM_LABELS: Array[String] = ["1x", "2x", "3x"]
## Side facing when |x| exceeds |y| times this. Below 1 widens left/right vs front/back.
const FACING_SWITCH_BIAS := 0.62
## Leave front/back when |x| exceeds |y| times this (lower = smaller front/back cone).
const FACING_KEEP_FRONT_BIAS := 0.78
## Leave a side facing when |y| exceeds |x| times this (higher = wider side cone).
const FACING_KEEP_SIDE_BIAS := 1.7
const WALK_STOP_GRACE := 0.07
const FOOTSTEPS_GRASS_PATH := "res://assets/audio/sfx/footsteps_grass.wav"
const FOOTSTEPS_INDOOR_PATH := "res://assets/audio/sfx/footsteps_mattress.wav"

enum Facing { FORWARD, BACKWARD, LEFT, RIGHT }

@export var move_speed: float = 112.0
@export_range(1.5, 3.0, 0.25) var sprite_height_tiles: float = 1.75
@export_range(0.5, 2.5, 0.25) var camera_zoom: float = 0.75

@onready var _character: LayeredCharacterSprite = $LayeredCharacterSprite
@onready var _camera: Camera2D = $Camera2D
var _feet_shadow: GroundShadow2D
var _footsteps: AudioStreamPlayer
var _footsteps_indoor := false

var _map_origin_tiles: Vector2i = Vector2i.ZERO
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
var _emote_bubble: NpcSpeechBubble


func _ready() -> void:
	_configure_feet_y_sort()
	_refresh_map_bounds_from_parent()
	_sprite_height_px = sprite_height_tiles * float(_tile_size)
	_character.setup(GameState.get_character_appearance())
	_character.set_sprite_height(_sprite_height_px)
	_character.set_walk_speed_scale(0.7)
	_character.set_ground_shadow_enabled(false)
	_restore_camera_zoom_from_game_state()
	_setup_camera()
	_apply_render_facing()
	_character.set_walking(false)
	_setup_footsteps()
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
	position = TileMath.tile_to_world_center(tile, _tile_size)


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
		_sync_footstep_audio()
		_update_feet_shadow()


func set_external_move_direction(direction: Vector2) -> void:
	_external_move = direction


func refresh_appearance() -> void:
	if _character:
		_character.refresh_appearance()


func _setup_footsteps() -> void:
	_footsteps = AudioStreamPlayer.new()
	_footsteps.name = "Footsteps"
	_footsteps.bus = &"Master"
	_footsteps.volume_db = -8.0
	add_child(_footsteps)
	_apply_footstep_stream(_is_indoors())


func _is_indoors() -> bool:
	var n: Node = get_parent()
	while n != null:
		if n.has_method("is_indoor_map") and bool(n.call("is_indoor_map")):
			return true
		n = n.get_parent()
	return false


func _looped_wav_stream(path: String) -> AudioStream:
	var stream := load(path)
	if stream is AudioStreamWAV:
		## Duplicate uncompressed PCM only — duplicating QOA/IMA streams can play silence.
		var src := stream as AudioStreamWAV
		if src.format == AudioStreamWAV.FORMAT_16_BITS:
			var wav := src.duplicate() as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			if wav.loop_end <= 0:
				var bytes := wav.data.size()
				var stride := 2
				if wav.stereo:
					stride *= 2
				if bytes >= stride:
					wav.loop_end = int(float(bytes) / float(stride))
			return wav
		src.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return stream


func _apply_footstep_stream(indoor: bool) -> void:
	if _footsteps == null:
		return
	_footsteps_indoor = indoor
	## Mattress source is much quieter than grass; keep indoor steps audible.
	_footsteps.volume_db = -10.0 if indoor else -8.0
	var path := FOOTSTEPS_INDOOR_PATH if indoor else FOOTSTEPS_GRASS_PATH
	_footsteps.stream = _looped_wav_stream(path)


func _sync_footstep_audio() -> void:
	if _footsteps == null:
		return
	var indoor := _is_indoors()
	if indoor != _footsteps_indoor or _footsteps.stream == null:
		var was_playing := _footsteps.playing
		_apply_footstep_stream(indoor)
		if was_playing and _is_moving:
			_footsteps.play()
	if _is_moving:
		if not _footsteps.playing:
			_footsteps.play()
	elif _footsteps.playing:
		_footsteps.stop()


func _setup_feet_shadow() -> void:
	var stale_sprite_shadow := get_node_or_null("ground_shadow")
	if stale_sprite_shadow != null:
		stale_sprite_shadow.queue_free()
	var stale_map_shadow := get_parent().get_node_or_null("PlayerGroundShadow") if get_parent() != null else null
	if stale_map_shadow != null:
		stale_map_shadow.queue_free()
	_feet_shadow = GroundShadow2D.ensure_child(self, "FeetShadow")


func _update_feet_shadow() -> void:
	if _feet_shadow == null:
		_feet_shadow = GroundShadow2D.ensure_child(self, "FeetShadow")
	if _feet_shadow == null:
		return
	var walking := _character != null and _character.is_walking()
	var frame := 0
	if walking and _character.has_method("get_walk_frame"):
		frame = int(_character.get_walk_frame())
	var size := GroundShadow2D.human_size(_sprite_height_px, walking, frame)
	var alpha := GroundShadow2D.walk_alpha() if walking else GroundShadow2D.idle_alpha()
	_feet_shadow.apply_size(size, alpha)


func set_camera_zoom_index(index: int) -> void:
	_camera_zoom_index = clampi(index, 0, CAMERA_ZOOM_LEVELS.size() - 1)
	_apply_camera_zoom()
	_persist_camera_zoom()


## Points the camera at forest-local `world` instead of the player
## (Vector2.INF: back on the player).
func set_camera_focus(world: Vector2) -> void:
	if _camera != null:
		_camera.position = Vector2.ZERO if world == Vector2.INF else world - position


func _restore_camera_zoom_from_game_state() -> void:
	_camera_zoom_index = clampi(
		GameState.cottage_camera_zoom_index,
		0,
		CAMERA_ZOOM_LEVELS.size() - 1
	)
	camera_zoom = CAMERA_ZOOM_LEVELS[_camera_zoom_index]


func _persist_camera_zoom() -> void:
	GameState.cottage_camera_zoom_index = _camera_zoom_index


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
	var origin := Vector2(
		float(_map_origin_tiles.x * _tile_size),
		float(_map_origin_tiles.y * _tile_size),
	)
	var map_w := float(_map_size_tiles.x * _tile_size)
	var map_h := float(_map_size_tiles.y * _tile_size)
	var pad := _camera_padding_tiles()
	var pad_l := float(pad.x * _tile_size)
	var pad_t := float(pad.y * _tile_size)
	var pad_r := float(pad.z * _tile_size)
	var pad_b := float(pad.w * _tile_size)
	var map_node := get_parent() as Node2D
	var top_left := origin + Vector2(-pad_l, -pad_t)
	var bottom_right := origin + Vector2(map_w + pad_r, map_h + pad_b)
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


func _physics_process(delta: float) -> void:
	if not movement_enabled:
		if _is_moving:
			_is_moving = false
			_character.set_walking(false)
			_apply_render_facing()
			_sync_footstep_audio()
		_update_feet_shadow()
		return
	var direction := _read_move_direction()
	if direction != Vector2.ZERO:
		_idle_time = 0.0
		direction = direction.normalized()
		var motion := direction * move_speed * GameState.spell_move_pace() * delta
		var map_root := get_parent() as Node2D
		position = ForestTileCollision.resolve_move(map_root, position, motion)
		position = Vector2(roundf(position.x), roundf(position.y))
		if not _is_moving:
			_is_moving = true
			_character.set_walking(true)
			_sync_footstep_audio()
		_update_facing(direction)
	elif _is_moving:
		_idle_time += delta
		if _idle_time >= WALK_STOP_GRACE:
			_is_moving = false
			_character.set_walking(false)
			# Idle keeps the last move's pose (front/back/SE/SW/NE/NW).
			_apply_render_facing()
			_sync_footstep_audio()

	_clamp_to_map()
	_update_feet_shadow()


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
	var prefer_horizontal := _prefer_horizontal_facing(direction)
	var next := Facing.RIGHT if direction.x > 0.0 else Facing.LEFT
	if not prefer_horizontal:
		next = Facing.FORWARD if direction.y > 0.0 else Facing.BACKWARD
	if next == _facing:
		return
	_facing = next
	_apply_render_facing()


func _uses_human_body() -> bool:
	var appearance := GameState.get_character_appearance()
	return appearance != null and appearance.is_human()


func _prefer_horizontal_facing(direction: Vector2) -> bool:
	var abs_x := absf(direction.x)
	var abs_y := absf(direction.y)
	if _facing == Facing.FORWARD or _facing == Facing.BACKWARD:
		return abs_x > abs_y * FACING_KEEP_FRONT_BIAS
	if _facing == Facing.LEFT or _facing == Facing.RIGHT:
		return abs_y <= abs_x * FACING_KEEP_SIDE_BIAS
	return abs_x > abs_y * FACING_SWITCH_BIAS


func _update_human_facing(direction: Vector2) -> void:
	var prefer_horizontal := _prefer_horizontal_facing(direction)
	var state := CharacterPartCatalog.human_walk_state(direction, prefer_horizontal)
	_human_pose = state["pose"]
	_human_stride = state["stride"]
	if prefer_horizontal:
		_facing = Facing.LEFT if direction.x < 0.0 else Facing.RIGHT
	else:
		_facing = Facing.BACKWARD if direction.y < 0.0 else Facing.FORWARD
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
	var origin_x := float(_map_origin_tiles.x * _tile_size)
	var origin_y := float(_map_origin_tiles.y * _tile_size)
	var map_w := float(_map_size_tiles.x * _tile_size)
	var map_h := float(_map_size_tiles.y * _tile_size)
	var margin := _sprite_height_px * 0.35
	position.x = clampf(position.x, origin_x + margin, origin_x + map_w - margin)
	position.y = clampf(position.y, origin_y + margin, origin_y + map_h - margin)


func refresh_map_bounds() -> void:
	_refresh_map_bounds_from_parent()
	_update_camera_limits()


func _refresh_map_bounds_from_parent() -> void:
	var clearing := get_parent()
	if clearing == null:
		return
	if clearing.has_method("get_walkable_rect_tiles"):
		var rect: Rect2i = clearing.call("get_walkable_rect_tiles") as Rect2i
		_map_origin_tiles = rect.position
		_map_size_tiles = rect.size
	else:
		_map_origin_tiles = Vector2i.ZERO
		if clearing.has_method("get_map_origin_tiles"):
			_map_origin_tiles = clearing.call("get_map_origin_tiles") as Vector2i
		if clearing.has_method("get_map_size_tiles"):
			_map_size_tiles = clearing.get_map_size_tiles()
		elif "map_size_tiles" in clearing:
			_map_size_tiles = clearing.map_size_tiles
	if clearing.has_method("get_tile_size"):
		_tile_size = int(clearing.get_tile_size())
