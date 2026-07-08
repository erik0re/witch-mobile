class_name BroomFlightLevelBuilder
extends Node2D

signal obstacle_passed

const FIRST_OBSTACLE_X := 520.0
const OBSTACLE_SPACING := 230.0
const END_RUNWAY := 300.0
const ENDLESS_RUNWAY_BUFFER := 220.0
const GROUND_SURFACE_Y := 600.0
const START_PLATFORM_X := 120.0
const START_PLATFORM_WIDTH := 124.0
const LANDING_PLATFORM_WIDTH := 116.0
const LANDING_PLATFORM_DOOR_OFFSET := 24.0

@export var play_height := 640.0

var _ground: ColorRect
var _exit_door: Node2D
var _obstacle_container: Node2D
var _platform_container: Node2D
var _start_platform: BroomFlightPlatform
var _landing_platform: BroomFlightPlatform
var _rng := RandomNumberGenerator.new()
var _endless_mode := false
var _gap_enabled := true
var _ceiling_enabled := true
var _tall_enabled := true
var _next_spawn_x := FIRST_OBSTACLE_X
var _terrain_end_x := 0.0


func bind_nodes(
	ground: ColorRect,
	exit_door: Node2D,
	obstacle_container: Node2D,
	platform_container: Node2D,
) -> void:
	_ground = ground
	_exit_door = exit_door
	_obstacle_container = obstacle_container
	_platform_container = platform_container


func configure_modifiers(config: BroomConfig) -> void:
	_endless_mode = config != null and config.endless_mode
	_gap_enabled = config == null or config.gap_obstacles_enabled
	_ceiling_enabled = config == null or config.ceiling_obstacles_enabled
	_tall_enabled = config == null or config.tall_obstacles_enabled


func clear_level() -> void:
	if _obstacle_container != null:
		for child in _obstacle_container.get_children():
			child.queue_free()
	_clear_platforms()
	_next_spawn_x = FIRST_OBSTACLE_X
	_terrain_end_x = 0.0


func _clear_platforms() -> void:
	if _start_platform != null:
		_start_platform.queue_free()
		_start_platform = null
	if _landing_platform != null:
		_landing_platform.queue_free()
		_landing_platform = null


func build_level(goal: int) -> float:
	clear_level()
	goal = maxi(1, goal)
	_place_start_platform()
	var x := FIRST_OBSTACLE_X
	for _i in goal:
		_spawn_obstacle_set_at(x)
		x += OBSTACLE_SPACING + _rng.randf_range(-30.0, 40.0)
	var exit_x := x + END_RUNWAY
	_place_exit_door(exit_x)
	_resize_ground(exit_x + 80.0)
	_terrain_end_x = exit_x + 80.0
	return exit_x


func build_endless_start(obstacle_count: int) -> float:
	clear_level()
	_place_start_platform()
	if _exit_door != null:
		_exit_door.visible = false
	_append_obstacles(maxi(1, obstacle_count))
	return _terrain_end_x


func extend_endless_obstacles(count: int) -> float:
	_append_obstacles(maxi(1, count))
	return _terrain_end_x


func get_terrain_end_x() -> float:
	return _terrain_end_x


func get_obstacles() -> Array[BroomFlightObstacle]:
	var result: Array[BroomFlightObstacle] = []
	if _obstacle_container == null:
		return result
	for child in _obstacle_container.get_children():
		if child is BroomFlightObstacle:
			result.append(child)
	return result


func _append_obstacles(count: int) -> void:
	for _i in count:
		_spawn_obstacle_set_at(_next_spawn_x)
		_next_spawn_x += OBSTACLE_SPACING + _rng.randf_range(-30.0, 40.0)
	_terrain_end_x = _next_spawn_x + ENDLESS_RUNWAY_BUFFER
	_resize_ground(_terrain_end_x)


func _place_exit_door(x: float) -> void:
	_exit_door.position = Vector2(x, GROUND_SURFACE_Y)
	_exit_door.visible = true
	_place_landing_platform(x)


func _place_start_platform() -> void:
	if _platform_container == null:
		return
	_start_platform = BroomFlightPlatform.new()
	_start_platform.z_index = -2
	_start_platform.position = Vector2(START_PLATFORM_X, 0.0)
	_start_platform.setup(START_PLATFORM_WIDTH, GROUND_SURFACE_Y)
	_platform_container.add_child(_start_platform)


func _place_landing_platform(exit_x: float) -> void:
	if _platform_container == null:
		return
	_landing_platform = BroomFlightPlatform.new()
	_landing_platform.z_index = -2
	_landing_platform.position = Vector2(exit_x - LANDING_PLATFORM_DOOR_OFFSET, 0.0)
	_landing_platform.setup(LANDING_PLATFORM_WIDTH, GROUND_SURFACE_Y)
	_platform_container.add_child(_landing_platform)


func _resize_ground(width: float) -> void:
	_ground.offset_left = 0.0
	_ground.offset_top = GROUND_SURFACE_Y
	_ground.offset_right = width
	_ground.offset_bottom = play_height


func _spawn_obstacle_set_at(spawn_x: float) -> void:
	var kinds: Array[int] = [0]
	if _ceiling_enabled:
		kinds.append(1)
	if _gap_enabled:
		kinds.append(2)
	var kind := kinds[_rng.randi_range(0, kinds.size() - 1)]
	match kind:
		0:
			_spawn_floor_obstacle(spawn_x)
		1:
			_spawn_ceiling_obstacle(spawn_x)
		_:
			_spawn_gap_pair(spawn_x)


func _spawn_floor_obstacle(spawn_x: float) -> void:
	var obstacle_kind := _pick_kind([BroomFlightObstacle.Kind.SHORT, BroomFlightObstacle.Kind.MEDIUM])
	_add_obstacle(spawn_x, obstacle_kind, BroomFlightObstacle.Placement.FLOOR)


func _spawn_ceiling_obstacle(spawn_x: float) -> void:
	var options: Array = [
		BroomFlightObstacle.Kind.SHORT,
		BroomFlightObstacle.Kind.MEDIUM,
	]
	if _tall_enabled:
		options.append(BroomFlightObstacle.Kind.TALL)
	var obstacle_kind := _pick_kind(options)
	_add_obstacle(spawn_x, obstacle_kind, BroomFlightObstacle.Placement.CEILING)


func _spawn_gap_pair(spawn_x: float) -> void:
	var gap := _rng.randf_range(170.0, 230.0)
	var gap_center := _rng.randf_range(play_height * 0.38, play_height * 0.52)
	var gap_top := gap_center - gap * 0.5
	var gap_bottom := gap_center + gap * 0.5
	var top_kind := _pick_kind_fitting_height(gap_top, BroomFlightObstacle.Placement.CEILING)
	var bottom_kind := _pick_kind_fitting_height(play_height - gap_bottom, BroomFlightObstacle.Placement.FLOOR)
	var wave := BroomFlightObstacle.new()
	wave.position = Vector2(spawn_x, 0.0)
	wave.setup_pair(top_kind, bottom_kind, gap_center, gap, play_height)
	wave.passed.connect(_on_obstacle_passed)
	_obstacle_container.add_child(wave)


func _scaled_height(kind: BroomFlightObstacle.Kind, _placement: BroomFlightObstacle.Placement) -> float:
	var region := BroomFlightObstacle.region_for_kind(kind)
	return float(region.size.y) * BroomFlightObstacle.OBSTACLE_SCALE


func region_for_kind(kind: BroomFlightObstacle.Kind) -> Rect2i:
	return BroomFlightObstacle.region_for_kind(kind)


func _pick_kind_fitting_height(
	max_height: float,
	placement: BroomFlightObstacle.Placement,
) -> BroomFlightObstacle.Kind:
	var options: Array[BroomFlightObstacle.Kind] = []
	for kind in [
		BroomFlightObstacle.Kind.SHORT,
		BroomFlightObstacle.Kind.MEDIUM,
		BroomFlightObstacle.Kind.TALL,
	]:
		if kind == BroomFlightObstacle.Kind.TALL and not _tall_enabled:
			continue
		if _scaled_height(kind, placement) <= max_height:
			options.append(kind)
	if options.is_empty():
		return BroomFlightObstacle.Kind.SHORT
	return options[_rng.randi_range(0, options.size() - 1)]


func _pick_kind(options: Array) -> BroomFlightObstacle.Kind:
	var filtered: Array = []
	for option in options:
		if option == BroomFlightObstacle.Kind.TALL and not _tall_enabled:
			continue
		filtered.append(option)
	if filtered.is_empty():
		return BroomFlightObstacle.Kind.SHORT
	return filtered[_rng.randi_range(0, filtered.size() - 1)]


func _add_obstacle(
	spawn_x: float,
	kind: BroomFlightObstacle.Kind,
	placement: BroomFlightObstacle.Placement,
) -> void:
	var obstacle := BroomFlightObstacle.new()
	obstacle.position = Vector2(spawn_x, 0.0)
	obstacle.setup_sprite(kind, placement, play_height)
	obstacle.passed.connect(_on_obstacle_passed)
	_obstacle_container.add_child(obstacle)


func _on_obstacle_passed(_obstacle: BroomFlightObstacle) -> void:
	obstacle_passed.emit()
