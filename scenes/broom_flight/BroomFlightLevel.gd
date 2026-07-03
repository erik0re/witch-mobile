extends Control

const DESIGN_WIDTH := 390.0
const DESIGN_HEIGHT := 640.0
const GROUND_SURFACE_Y := 600.0
const PLAYER_START_X := 120.0
const CAMERA_PLAYER_OFFSET_X := -96.0
const DEFAULT_OBSTACLE_GOAL := 8

enum Phase { LOADING, WAITING, FLYING, WINNING, DONE }

@export var obstacle_goal := DEFAULT_OBSTACLE_GOAL

@onready var _world: Node2D = %World
@onready var _camera: Camera2D = %Camera2D
@onready var _ground: ColorRect = %GroundStrip
@onready var _player: BroomPlayer = %BroomPlayer
@onready var _level_builder: BroomFlightLevelBuilder = %LevelBuilder
@onready var _obstacle_container: Node2D = %ObstacleContainer
@onready var _exit_door: Node2D = %ExitDoor
@onready var _score_label: Label = %ScoreLabel
@onready var _hint_label: Label = %HintLabel
@onready var _result_panel: PanelContainer = %ResultPanel
@onready var _result_label: Label = %ResultLabel
@onready var _retry_button: Button = %RetryButton
@onready var _continue_button: Button = %ContinueButton

var _phase := Phase.LOADING
var _obstacles_passed := 0
var _goal := DEFAULT_OBSTACLE_GOAL
var _level_end_x := 0.0
var _camera_min_x := 0.0
var _camera_max_x := 0.0
var _world_scale := 1.0


func _ready() -> void:
	_apply_broom_config()
	_goal = _resolve_obstacle_goal()
	_level_builder.bind_nodes(_ground, _exit_door, _obstacle_container)
	_level_builder.play_height = DESIGN_HEIGHT
	_level_builder.obstacle_passed.connect(_on_obstacle_passed)
	_player.died.connect(_on_player_died)
	_retry_button.pressed.connect(_restart_run)
	_continue_button.pressed.connect(_on_continue_pressed)
	_result_panel.visible = false
	_score_label.visible = false
	_hint_label.visible = false
	_camera.make_current()
	resized.connect(_fit_world)
	call_deferred("_fit_world")
	call_deferred("_start_run")


func _resolve_obstacle_goal() -> int:
	var level := GameState.current_level
	if level != null and level.obstacle_goal > 0:
		return level.obstacle_goal
	return maxi(1, obstacle_goal)


func _apply_broom_config() -> void:
	var level := GameState.current_level
	var config: BroomConfig = level.broom_config if level != null else null
	_player.apply_config(config)


func _ground_player_y() -> float:
	return GROUND_SURFACE_Y - 18.0


func _exit_stand_position() -> Vector2:
	return Vector2(_exit_door.position.x - 28.0, _ground_player_y())


func _fit_world() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_world_scale = minf(size.x / DESIGN_WIDTH, size.y / DESIGN_HEIGHT)
	_world.scale = Vector2(_world_scale, _world_scale)
	_world.position = Vector2(
		(size.x - DESIGN_WIDTH * _world_scale) * 0.5,
		(size.y - DESIGN_HEIGHT * _world_scale) * 0.5
	)
	if _phase == Phase.WAITING or _phase == Phase.DONE:
		_player.position = Vector2(PLAYER_START_X, _ground_player_y())
		_snap_camera()


func _configure_camera_limits(level_width: float) -> void:
	_camera_min_x = DESIGN_WIDTH * 0.5
	_camera_max_x = maxf(_camera_min_x, level_width - DESIGN_WIDTH * 0.5)
	_camera.limit_left = 0
	_camera.limit_right = int(level_width)
	_camera.limit_top = 0
	_camera.limit_bottom = int(DESIGN_HEIGHT)
	_camera.limit_smoothed = true


func _snap_camera() -> void:
	var target_x := clampf(
		_player.position.x + CAMERA_PLAYER_OFFSET_X + DESIGN_WIDTH * 0.5,
		_camera_min_x,
		_camera_max_x
	)
	_camera.position = Vector2(target_x, DESIGN_HEIGHT * 0.5)


func _update_camera(_delta: float) -> void:
	var target_x := clampf(
		_player.position.x + CAMERA_PLAYER_OFFSET_X + DESIGN_WIDTH * 0.5,
		_camera_min_x,
		_camera_max_x
	)
	_camera.position = Vector2(target_x, DESIGN_HEIGHT * 0.5)


func _start_run() -> void:
	_apply_broom_config()
	_phase = Phase.LOADING
	_obstacles_passed = 0
	_goal = _resolve_obstacle_goal()
	_result_panel.visible = false
	_score_label.visible = false
	_hint_label.visible = false
	_exit_door.visible = false
	_level_builder.play_height = DESIGN_HEIGHT
	_level_end_x = _level_builder.build_level(_goal)
	_configure_camera_limits(_level_end_x + 80.0)
	_player.prepare_on_ground()
	_player.position = Vector2(PLAYER_START_X, _ground_player_y())
	_snap_camera()
	_phase = Phase.WAITING


func _restart_run() -> void:
	_start_run()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("flap"):
		return
	if _phase == Phase.WAITING:
		_begin_flight()
	elif _phase == Phase.FLYING:
		_player.flap()


func _begin_flight() -> void:
	_phase = Phase.FLYING
	_player.begin_flight()


func _process(delta: float) -> void:
	if _phase in [Phase.WAITING, Phase.FLYING, Phase.WINNING]:
		_update_camera(delta)
	if _phase != Phase.FLYING:
		return
	for obstacle in _level_builder.get_obstacles():
		obstacle.try_mark_passed(_player.position.x)
	if _player.position.y < -40.0 or _player.position.y > DESIGN_HEIGHT + 40.0:
		_on_player_died()


func _on_obstacle_passed() -> void:
	if _phase != Phase.FLYING:
		return
	_obstacles_passed += 1
	if _obstacles_passed >= _goal:
		_begin_win_sequence()


func _begin_win_sequence() -> void:
	if _phase != Phase.FLYING:
		return
	_phase = Phase.WINNING
	_player.stop_forward()
	await _player.glide_and_arc_land(_exit_stand_position(), _ground_player_y())
	_finish_run(true)


func _on_player_died() -> void:
	if _phase != Phase.FLYING:
		return
	_finish_run(false)


func _finish_run(won: bool) -> void:
	if _phase == Phase.DONE:
		return
	_phase = Phase.DONE
	_player.stop_flying()
	if won:
		var level := GameState.current_level
		if level != null and not GameState.is_level_completed(level.id):
			GameState.complete_level(level)
		_result_label.text = "Delivery complete!\n+%d gold" % (
			GameState.current_level.gold_reward if GameState.current_level else 0
		)
	else:
		_result_label.text = "Delivery failed!"
	_result_panel.visible = true


func _on_continue_pressed() -> void:
	var level := GameState.current_level
	if level != null and level.location_id == "broom_flight_hub":
		SceneManager.go_to_broom_select()
		return
	SceneManager.go_to_world_map()
