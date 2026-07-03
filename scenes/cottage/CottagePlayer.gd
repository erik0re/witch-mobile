extends Node2D

const TILE_SIZE := 16

const CAMERA_ZOOM_LEVELS: Array[float] = [1.75, 1.35, 1.0]
const CAMERA_ZOOM_LABELS: Array[String] = ["Near", "Mid", "Far"]

enum Facing { FORWARD, BACKWARD, LEFT, RIGHT }

@export var move_speed: float = 90.0
@export_range(1.5, 3.0, 0.25) var sprite_height_tiles: float = 2.0
@export_range(1.0, 2.5, 0.25) var camera_zoom: float = 1.0

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _camera: Camera2D = $Camera2D

var _map_size_tiles: Vector2i = Vector2i(20, 28)
var _facing: Facing = Facing.FORWARD
var _sprite_height_px: float = 36.0
var _camera_zoom_index := 2


func _ready() -> void:
	var clearing := get_parent()
	if clearing.has_method("get_map_size_tiles"):
		_map_size_tiles = clearing.get_map_size_tiles()
	elif "map_size_tiles" in clearing:
		_map_size_tiles = clearing.map_size_tiles
	_sprite_height_px = sprite_height_tiles * float(TILE_SIZE)
	_scale_sprite()
	_sync_camera_zoom_index_from_export()
	_setup_camera()
	_play_idle()


func get_camera_zoom_index() -> int:
	return _camera_zoom_index


func get_camera_zoom_label() -> String:
	return CAMERA_ZOOM_LABELS[_camera_zoom_index]


func cycle_camera_zoom() -> void:
	_camera_zoom_index = (_camera_zoom_index + 1) % CAMERA_ZOOM_LEVELS.size()
	_apply_camera_zoom()


func set_camera_zoom_index(index: int) -> void:
	_camera_zoom_index = clampi(index, 0, CAMERA_ZOOM_LEVELS.size() - 1)
	_apply_camera_zoom()


func _sync_camera_zoom_index_from_export() -> void:
	var best_idx := 0
	var best_diff := INF
	for i in range(CAMERA_ZOOM_LEVELS.size()):
		var diff := absf(camera_zoom - CAMERA_ZOOM_LEVELS[i])
		if diff < best_diff:
			best_diff = diff
			best_idx = i
	_camera_zoom_index = best_idx


func _scale_sprite() -> void:
	var frames := _sprite.sprite_frames
	if frames == null:
		return
	var tex := frames.get_frame_texture("idle_forward", 0)
	if tex == null:
		return
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex_height := float(tex.get_height())
	if tex_height <= 0.0:
		return
	var scale_factor := _sprite_height_px / tex_height
	_sprite.scale = Vector2(scale_factor, scale_factor)
	_sprite.offset = Vector2(0.0, -tex_height * 0.5 * scale_factor)


func _setup_camera() -> void:
	_camera.enabled = true
	_apply_camera_zoom()


func _apply_camera_zoom() -> void:
	var zoom_level := CAMERA_ZOOM_LEVELS[_camera_zoom_index]
	camera_zoom = zoom_level
	_camera.zoom = Vector2(zoom_level, zoom_level)


func _process(delta: float) -> void:
	var direction := Vector2.ZERO
	if Input.is_action_pressed("ui_right"):
		direction.x += 1.0
	if Input.is_action_pressed("ui_left"):
		direction.x -= 1.0
	if Input.is_action_pressed("ui_down"):
		direction.y += 1.0
	if Input.is_action_pressed("ui_up"):
		direction.y -= 1.0

	if direction != Vector2.ZERO:
		direction = direction.normalized()
		position += direction * move_speed * delta
		_update_facing(direction)
		_play_walk()
	else:
		_play_idle()

	_clamp_to_map()


func _update_facing(direction: Vector2) -> void:
	if absf(direction.y) >= absf(direction.x):
		_facing = Facing.BACKWARD if direction.y < 0.0 else Facing.FORWARD
	else:
		_facing = Facing.LEFT if direction.x < 0.0 else Facing.RIGHT
	_sprite.flip_h = false


func _facing_suffix() -> String:
	match _facing:
		Facing.BACKWARD:
			return "backward"
		Facing.LEFT:
			return "left"
		Facing.RIGHT:
			return "right"
		_:
			return "forward"


func _play_walk() -> void:
	var anim := "walk_%s" % _facing_suffix()
	if _sprite.animation != anim or not _sprite.is_playing():
		_sprite.play(anim)


func _play_idle() -> void:
	var anim := "idle_%s" % _facing_suffix()
	if _sprite.animation != anim:
		_sprite.play(anim)
	_sprite.pause()


func _clamp_to_map() -> void:
	var map_w := float(_map_size_tiles.x * TILE_SIZE)
	var map_h := float(_map_size_tiles.y * TILE_SIZE)
	var margin := _sprite_height_px * 0.35
	position.x = clampf(position.x, margin, map_w - margin)
	position.y = clampf(position.y, margin, map_h - margin)
