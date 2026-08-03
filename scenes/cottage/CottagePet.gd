class_name CottagePet
extends Node2D

const SHADOW_SEGMENTS := 10
const BALL_DIAMETER := 22
const WANDER_SPEED := 28.0
const WANDER_RADIUS := 48.0
const IDLE_MIN := 2.0
const IDLE_MAX := 10.0
## Cat sit fidget plays occasionally while standing still.
const FIDGET_MIN := 1.0
const FIDGET_MAX := 6.0

var pet_id: String = ""
var pet_uid: String = ""
var pet_name: String = ""
var _ball_sprite: Sprite2D
var _anim_sprite: AnimatedSprite2D
var _feet_shadow: Polygon2D
var _idle_timer := 0.0
var _fidget_timer := 0.0
var _target: Vector2 = Vector2.ZERO
var _moving := false
var _facing_right := true
var _map_size_tiles := Vector2i(20, 24)
var _tile_size := 16
var _home: Vector2 = Vector2.ZERO


func _ready() -> void:
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_feet_shadow = Polygon2D.new()
	_feet_shadow.z_index = -1
	_feet_shadow.antialiased = true
	add_child(_feet_shadow)
	_ball_sprite = Sprite2D.new()
	_ball_sprite.name = "BallSprite"
	_ball_sprite.centered = true
	_ball_sprite.position = Vector2(0, -8)
	add_child(_ball_sprite)
	_anim_sprite = AnimatedSprite2D.new()
	_anim_sprite.name = "AnimSprite"
	_anim_sprite.centered = true
	_anim_sprite.position = Vector2(0, -10)
	_anim_sprite.visible = false
	_anim_sprite.animation_finished.connect(_on_anim_finished)
	add_child(_anim_sprite)
	_update_shadow(false)
	visible = false
	_refresh_map_bounds()
	_idle_timer = randf_range(IDLE_MIN, IDLE_MAX)
	_fidget_timer = randf_range(FIDGET_MIN, FIDGET_MAX)


func setup(id: String, spawn_pos: Vector2 = Vector2.INF, display_name: String = "", uid: String = "") -> void:
	pet_id = id
	pet_uid = uid
	pet_name = display_name.strip_edges()
	if pet_name.is_empty():
		pet_name = PetCatalog.display_name(pet_id)
	if not PetCatalog.is_valid(pet_id):
		visible = false
		return
	_apply_visual()
	visible = true
	_refresh_map_bounds()
	if spawn_pos != Vector2.INF:
		position = spawn_pos
		_home = spawn_pos
	elif _home == Vector2.ZERO:
		_home = position
	_moving = false
	_idle_timer = randf_range(IDLE_MIN * 0.5, IDLE_MAX)
	_fidget_timer = randf_range(FIDGET_MIN * 0.5, FIDGET_MAX)
	_play_idle()


func clear() -> void:
	pet_id = ""
	pet_uid = ""
	pet_name = ""
	visible = false
	_moving = false
	if _anim_sprite != null:
		_anim_sprite.stop()
		_anim_sprite.visible = false
	if _ball_sprite != null:
		_ball_sprite.visible = false


func _apply_visual() -> void:
	var frames := PetCatalog.sprite_frames(pet_id)
	if frames != null:
		_ball_sprite.visible = false
		_anim_sprite.visible = true
		_anim_sprite.sprite_frames = frames
		_anim_sprite.centered = true
		match pet_id:
			PetCatalog.PET_CAT:
				## Frames are cropped + ground-aligned; 50% of native pixel size.
				_anim_sprite.scale = Vector2(0.5, 0.5)
			PetCatalog.PET_TOAD:
				_anim_sprite.scale = Vector2(0.5, 0.5)
			_:
				_anim_sprite.scale = Vector2.ONE
		_plant_anim_feet()
		return
	_anim_sprite.visible = false
	_anim_sprite.stop()
	_ball_sprite.visible = true
	_ball_sprite.texture = PetCatalog.make_ball_texture(PetCatalog.body_color(pet_id), BALL_DIAMETER)
	_ball_sprite.position = Vector2(0, -8)


func _plant_anim_feet() -> void:
	## Place the sprite so the bottom of the (cropped) texture sits on the shadow.
	if _anim_sprite == null or _anim_sprite.sprite_frames == null:
		return
	var anim := String(_anim_sprite.animation)
	if anim.is_empty() or not _anim_sprite.sprite_frames.has_animation(anim):
		anim = PetCatalog.ANIM_IDLE
	if not _anim_sprite.sprite_frames.has_animation(anim):
		return
	var tex := _anim_sprite.sprite_frames.get_frame_texture(anim, 0)
	if tex == null:
		return
	var half_h := float(tex.get_height()) * absf(_anim_sprite.scale.y) * 0.5
	_anim_sprite.position = Vector2(0.0, -half_h)


func _physics_process(delta: float) -> void:
	if not visible or pet_id.is_empty():
		return
	if _moving:
		var to_target := _target - position
		var dist := to_target.length()
		if dist <= 1.5:
			position = _target
			_moving = false
			_idle_timer = randf_range(IDLE_MIN, IDLE_MAX)
			_fidget_timer = randf_range(FIDGET_MIN, FIDGET_MAX)
			_update_shadow(false)
			_play_idle()
			return
		var step := to_target.normalized() * WANDER_SPEED * delta
		_set_facing(step.x)
		var map_root := _forest_map_root()
		var next := ForestTileCollision.resolve_move(map_root, position, step)
		if next.distance_squared_to(position) < 0.01:
			_moving = false
			_idle_timer = randf_range(IDLE_MIN, IDLE_MAX)
			_fidget_timer = randf_range(FIDGET_MIN, FIDGET_MAX)
			_update_shadow(false)
			_play_idle()
			return
		position = next
		_clamp_to_map()
		_update_shadow(true)
		_play_move_anim()
		return

	_update_idle_anim(delta)
	_idle_timer -= delta
	if _idle_timer > 0.0:
		return
	_pick_wander_target()
	_moving = true
	_set_facing(_target.x - position.x)
	_update_shadow(true)
	_play_move_anim()


func _update_idle_anim(delta: float) -> void:
	if not PetCatalog.uses_sprite_art(pet_id) or _anim_sprite == null or not _anim_sprite.visible:
		return
	if pet_id != PetCatalog.PET_CAT:
		return
	if _anim_sprite.animation == PetCatalog.ANIM_IDLE_FIDGET and _anim_sprite.is_playing():
		return
	_fidget_timer -= delta
	if _fidget_timer > 0.0:
		return
	_fidget_timer = randf_range(FIDGET_MIN, FIDGET_MAX)
	if _anim_sprite.sprite_frames != null and _anim_sprite.sprite_frames.has_animation(PetCatalog.ANIM_IDLE_FIDGET):
		_anim_sprite.play(PetCatalog.ANIM_IDLE_FIDGET)


func _on_anim_finished() -> void:
	if _moving:
		return
	if _anim_sprite.animation == PetCatalog.ANIM_IDLE_FIDGET:
		_play_idle()


func _play_idle() -> void:
	if not _anim_sprite.visible or _anim_sprite.sprite_frames == null:
		return
	if _anim_sprite.sprite_frames.has_animation(PetCatalog.ANIM_IDLE):
		_anim_sprite.play(PetCatalog.ANIM_IDLE)


func _play_move_anim() -> void:
	if not _anim_sprite.visible or _anim_sprite.sprite_frames == null:
		return
	var anim := PetCatalog.ANIM_WALK
	if pet_id == PetCatalog.PET_TOAD:
		anim = PetCatalog.ANIM_JUMP
	if not _anim_sprite.sprite_frames.has_animation(anim):
		return
	if _anim_sprite.animation != anim or not _anim_sprite.is_playing():
		_anim_sprite.play(anim)


func _set_facing(dx: float) -> void:
	if absf(dx) < 0.05:
		return
	_facing_right = dx > 0.0
	if _anim_sprite != null:
		_anim_sprite.flip_h = not _facing_right


func _pick_wander_target() -> void:
	var map_root := _forest_map_root()
	for _attempt in range(8):
		var angle := randf() * TAU
		var dist := randf_range(12.0, WANDER_RADIUS)
		var candidate := _clamp_point(_home + Vector2(cos(angle), sin(angle)) * dist)
		if not ForestTileCollision.is_blocked(map_root, candidate):
			_target = candidate
			return
	_target = position


func _forest_map_root() -> Node2D:
	var n: Node = get_parent()
	while n != null:
		if n.has_method("get_map_size_tiles") or n.get_node_or_null("Ground") != null:
			return n as Node2D
		n = n.get_parent()
	return get_parent() as Node2D


func _refresh_map_bounds() -> void:
	var clearing := _forest_map_root()
	if clearing == null:
		return
	if clearing.has_method("get_map_size_tiles"):
		_map_size_tiles = clearing.get_map_size_tiles()
	if clearing.has_method("get_tile_size"):
		_tile_size = int(clearing.get_tile_size())


func _clamp_to_map() -> void:
	position = _clamp_point(position)


func _clamp_point(point: Vector2) -> Vector2:
	var map_w := float(_map_size_tiles.x * _tile_size)
	var map_h := float(_map_size_tiles.y * _tile_size)
	var margin := 10.0
	point.x = clampf(point.x, margin, map_w - margin)
	point.y = clampf(point.y, margin, map_h - margin)
	return point


func _update_shadow(walking: bool) -> void:
	if _feet_shadow == null:
		return
	var radius_x := 7.0 if walking else 6.5
	var radius_y := 2.0 if walking else 1.8
	_feet_shadow.polygon = _ellipse(radius_x, radius_y)
	_feet_shadow.color = Color(0, 0, 0, 0.46 if walking else 0.4)


func _ellipse(radius_x: float, radius_y: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	points.resize(SHADOW_SEGMENTS)
	for i in SHADOW_SEGMENTS:
		var angle := TAU * float(i) / float(SHADOW_SEGMENTS)
		points[i] = Vector2(cos(angle) * radius_x, sin(angle) * radius_y)
	return points
