class_name CottagePet
extends Node2D

const SHADOW_SEGMENTS := 20
const BALL_DIAMETER := 22
const WANDER_SPEED := 28.0
const WANDER_RADIUS := 48.0
const IDLE_MIN := 1.4
const IDLE_MAX := 3.6

var pet_id: String = ""
var pet_uid: String = ""
var pet_name: String = ""
var _sprite: Sprite2D
var _feet_shadow: Polygon2D
var _idle_timer := 0.0
var _target: Vector2 = Vector2.ZERO
var _moving := false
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
	_sprite = Sprite2D.new()
	_sprite.centered = true
	_sprite.position = Vector2(0, -8)
	add_child(_sprite)
	_update_shadow(false)
	visible = false
	_refresh_map_bounds()
	_idle_timer = randf_range(IDLE_MIN, IDLE_MAX)


func setup(id: String, spawn_pos: Vector2 = Vector2.INF, display_name: String = "", uid: String = "") -> void:
	pet_id = id
	pet_uid = uid
	pet_name = display_name.strip_edges()
	if pet_name.is_empty():
		pet_name = PetCatalog.display_name(pet_id)
	if not PetCatalog.is_valid(pet_id):
		visible = false
		return
	_sprite.texture = PetCatalog.make_ball_texture(PetCatalog.body_color(pet_id), BALL_DIAMETER)
	visible = true
	_refresh_map_bounds()
	if spawn_pos != Vector2.INF:
		position = spawn_pos
		_home = spawn_pos
	elif _home == Vector2.ZERO:
		_home = position
	_moving = false
	_idle_timer = randf_range(IDLE_MIN * 0.5, IDLE_MAX)


func clear() -> void:
	pet_id = ""
	pet_uid = ""
	pet_name = ""
	visible = false
	_moving = false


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
			_update_shadow(false)
			return
		position += to_target.normalized() * WANDER_SPEED * delta
		_clamp_to_map()
		_update_shadow(true)
		return

	_idle_timer -= delta
	if _idle_timer > 0.0:
		return
	_pick_wander_target()
	_moving = true
	_update_shadow(true)


func _pick_wander_target() -> void:
	var angle := randf() * TAU
	var dist := randf_range(12.0, WANDER_RADIUS)
	_target = _clamp_point(_home + Vector2(cos(angle), sin(angle)) * dist)


func _refresh_map_bounds() -> void:
	var clearing := get_parent()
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
