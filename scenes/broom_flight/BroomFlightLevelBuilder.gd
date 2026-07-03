class_name BroomFlightLevelBuilder
extends Node2D

signal obstacle_passed

const FIRST_OBSTACLE_X := 520.0
const OBSTACLE_SPACING := 230.0
const END_RUNWAY := 300.0

@export var play_height := 640.0

var _ground: ColorRect
var _exit_door: Node2D
var _obstacle_container: Node2D
var _rng := RandomNumberGenerator.new()


func bind_nodes(ground: ColorRect, exit_door: Node2D, obstacle_container: Node2D) -> void:
	_ground = ground
	_exit_door = exit_door
	_obstacle_container = obstacle_container


func clear_level() -> void:
	if _obstacle_container == null:
		return
	for child in _obstacle_container.get_children():
		child.queue_free()


func build_level(goal: int) -> float:
	clear_level()
	goal = maxi(1, goal)
	var x := FIRST_OBSTACLE_X
	for _i in goal:
		_spawn_obstacle_set_at(x)
		x += OBSTACLE_SPACING + _rng.randf_range(-30.0, 40.0)
	var exit_x := x + END_RUNWAY
	_place_exit_door(exit_x)
	_resize_ground(exit_x + 80.0)
	return exit_x


func get_obstacles() -> Array[BroomFlightObstacle]:
	var result: Array[BroomFlightObstacle] = []
	if _obstacle_container == null:
		return result
	for child in _obstacle_container.get_children():
		if child is BroomFlightObstacle:
			result.append(child)
	return result


func _place_exit_door(x: float) -> void:
	_exit_door.position = Vector2(x, 600.0)
	_exit_door.visible = true


func _resize_ground(width: float) -> void:
	_ground.offset_left = 0.0
	_ground.offset_top = 600.0
	_ground.offset_right = width
	_ground.offset_bottom = 640.0


func _spawn_obstacle_set_at(spawn_x: float) -> void:
	var kind := _rng.randi_range(0, 2)
	match kind:
		0:
			_spawn_floor_hurdle(spawn_x)
		1:
			_spawn_ceiling_block(spawn_x)
		_:
			_spawn_gap_pair(spawn_x)


func _spawn_floor_hurdle(spawn_x: float) -> void:
	var width := _rng.randf_range(48.0, 96.0)
	var height := _rng.randf_range(56.0, 120.0)
	var y := play_height - height
	_add_obstacle(spawn_x, Rect2(0.0, y, width, height), Color(0.42, 0.28, 0.18, 1.0))


func _spawn_ceiling_block(spawn_x: float) -> void:
	var width := _rng.randf_range(56.0, 110.0)
	var height := _rng.randf_range(48.0, 140.0)
	_add_obstacle(spawn_x, Rect2(0.0, 0.0, width, height), Color(0.35, 0.22, 0.32, 1.0))


func _spawn_gap_pair(spawn_x: float) -> void:
	var gap := _rng.randf_range(150.0, 210.0)
	var gap_center := _rng.randf_range(play_height * 0.35, play_height * 0.62)
	var top_h := maxf(40.0, gap_center - gap * 0.5)
	var bottom_y := gap_center + gap * 0.5
	var bottom_h := maxf(40.0, play_height - bottom_y)
	var width := _rng.randf_range(52.0, 72.0)
	var wave := BroomFlightObstacle.new()
	wave.position = Vector2(spawn_x, 0.0)
	wave.setup(Rect2(0.0, 0.0, width, top_h), Color(0.3, 0.45, 0.28, 1.0))
	wave.setup(Rect2(0.0, bottom_y, width, bottom_h), Color(0.3, 0.45, 0.28, 1.0))
	wave.passed.connect(_on_obstacle_passed)
	_obstacle_container.add_child(wave)


func _add_obstacle(spawn_x: float, rect: Rect2, color: Color) -> void:
	var obstacle := BroomFlightObstacle.new()
	obstacle.position = Vector2(spawn_x, 0.0)
	obstacle.setup(rect, color)
	obstacle.passed.connect(_on_obstacle_passed)
	_obstacle_container.add_child(obstacle)


func _on_obstacle_passed(_obstacle: BroomFlightObstacle) -> void:
	obstacle_passed.emit()
