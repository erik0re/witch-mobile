extends Control

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")

const DESIGN_WIDTH := 390.0
const DESIGN_HEIGHT := 640.0
const GROUND_SURFACE_Y := 600.0
const PLAYER_START_X := 120.0
const CAMERA_PLAYER_OFFSET_X := -96.0
const OFF_SCREEN_MARGIN := 40.0
const DEFAULT_OBSTACLE_GOAL := 10
const ENDLESS_EXTEND_TRIGGER := 620.0
const PIXELS_PER_METER := 10.0
const SCORE_PER_OBSTACLE := 10
const SIGNPOST_INTERVAL_M := 100
const SIGNPOST_BUILD_AHEAD_M := 800

enum Phase { LOADING, WAITING, FLYING, WINNING, DONE }

@export var obstacle_goal := DEFAULT_OBSTACLE_GOAL

@onready var _parallax: BroomFlightParallax = $Parallax
@onready var _world: Node2D = %World
@onready var _camera: Camera2D = %Camera2D
@onready var _ground: ColorRect = %GroundStrip
@onready var _player: BroomPlayer = %BroomPlayer
@onready var _level_builder: BroomFlightLevelBuilder = %LevelBuilder
@onready var _obstacle_container: Node2D = %ObstacleContainer
@onready var _platform_container: Node2D = %PlatformContainer
@onready var _exit_door: Node2D = %ExitDoor
@onready var _top_hud: PanelContainer = %TopHud
@onready var _score_label: Label = %ScoreLabel
@onready var _hint_control: MiniGameHintControl = %MiniGameHintControl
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
var _delivery_npc: BroomDeliveryNpc
var _endless_mode := true
var _run_score := 0
var _distance_m := 0
var _extend_chunk := 6
var _extending := false
var _loading: MiniGameLoadingOverlay
var _score_counter: SlotCounter
var _distance_counter: SlotCounter
var _signpost_root: Node2D
var _signposts_built_to_m := 0


func _ready() -> void:
	_apply_ui_theme()
	_ensure_hud_counters()
	_ensure_signpost_root()
	_loading = _UI.attach_loading_overlay(self, _THEME.broom_palette())
	_apply_run_config()
	_level_builder.bind_nodes(_ground, _exit_door, _obstacle_container, _platform_container)
	_level_builder.play_height = DESIGN_HEIGHT
	_level_builder.obstacle_passed.connect(_on_obstacle_passed)
	_player.died.connect(_on_player_died)
	_retry_button.pressed.connect(_restart_run)
	_continue_button.pressed.connect(_on_continue_pressed)
	_result_panel.visible = false
	_score_label.visible = false
	if _top_hud:
		_top_hud.visible = false
	_camera.make_current()
	resized.connect(_fit_world)
	call_deferred("_fit_world")
	call_deferred("_start_run_async")


func _ensure_hud_counters() -> void:
	if _score_label == null:
		return
	var row := _score_label.get_parent() as HBoxContainer
	if row == null:
		return
	if _score_counter == null:
		_score_counter = WoodlandUi.make_slot_counter(2.6)
		_score_counter.name = "ScoreCounter"
		row.add_child(_score_counter)
		row.move_child(_score_counter, 0)
	if _distance_counter == null:
		_distance_counter = WoodlandUi.make_slot_counter(2.6)
		_distance_counter.name = "DistanceCounter"
		row.add_child(_distance_counter)
		row.move_child(_distance_counter, 1)
	_score_label.visible = false


func _ensure_signpost_root() -> void:
	if _signpost_root != null and is_instance_valid(_signpost_root):
		return
	_signpost_root = Node2D.new()
	_signpost_root.name = "DistanceSignposts"
	_signpost_root.z_index = 12
	_world.add_child(_signpost_root)


func _reset_signposts() -> void:
	_ensure_signpost_root()
	for child in _signpost_root.get_children():
		child.queue_free()
	_signposts_built_to_m = 0
	_ensure_signposts_to(_distance_m + SIGNPOST_BUILD_AHEAD_M)


func _ensure_signposts_to(target_m: int) -> void:
	_ensure_signpost_root()
	var next_m := _signposts_built_to_m + SIGNPOST_INTERVAL_M
	if _signposts_built_to_m <= 0:
		next_m = SIGNPOST_INTERVAL_M
	while next_m <= target_m:
		var marker := WoodlandUi.make_signpost_marker(next_m, 2.2)
		var marker_size := WoodlandUi.signpost_marker_size(marker)
		var x := PLAYER_START_X + float(next_m) * PIXELS_PER_METER
		marker.position = Vector2(x - marker_size.x * 0.5, GROUND_SURFACE_Y - marker_size.y)
		_signpost_root.add_child(marker)
		_signposts_built_to_m = next_m
		next_m += SIGNPOST_INTERVAL_M


func _current_broom_config() -> BroomConfig:
	var level := GameState.current_level
	if level == null:
		return null
	return level.broom_config


func _apply_run_config() -> void:
	var config := _current_broom_config()
	_endless_mode = config == null or config.endless_mode
	if config != null:
		_extend_chunk = maxi(1, config.endless_extend_chunk)
	_level_builder.configure_modifiers(config)
	_player.apply_config(config)


func _resolve_obstacle_goal() -> int:
	var level := GameState.current_level
	if level != null and level.obstacle_goal > 0:
		return level.obstacle_goal
	return maxi(1, obstacle_goal)


func _resolve_initial_obstacles() -> int:
	var config := _current_broom_config()
	if config != null and config.endless_initial_obstacles > 0:
		return config.endless_initial_obstacles
	return 12


func _ground_feet_y() -> float:
	return GROUND_SURFACE_Y


func _exit_stand_position() -> Vector2:
	return Vector2(_exit_door.position.x - 24.0, _ground_feet_y())


func _play_top_inset() -> float:
	return _UI.broom_play_top_inset(get_viewport(), _endless_mode)


func _fit_world() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var play_top := _play_top_inset()
	var play_size := Vector2(size.x, maxf(1.0, size.y - play_top))
	_world_scale = minf(play_size.x / DESIGN_WIDTH, play_size.y / DESIGN_HEIGHT)
	_world.scale = Vector2(_world_scale, _world_scale)
	_world.position = Vector2(
		(size.x - DESIGN_WIDTH * _world_scale) * 0.5,
		play_top
	)
	if _parallax:
		_parallax.fit_viewport(size, play_top)
		_parallax.update_scroll(_camera_scroll_x())
	_UI.apply_broom_shell_layout(self)
	if _phase == Phase.WAITING or _phase == Phase.DONE:
		_player.position = Vector2(PLAYER_START_X, _ground_feet_y())
		_snap_camera()


func _configure_camera_limits(level_width: float) -> void:
	_camera_min_x = DESIGN_WIDTH * 0.5
	_camera_max_x = maxf(_camera_min_x, level_width - DESIGN_WIDTH * 0.5)
	_camera.limit_left = 0
	_camera.limit_right = int(level_width)
	_camera.limit_top = 0
	_camera.limit_bottom = int(DESIGN_HEIGHT)
	_camera.limit_smoothed = false


func _snap_camera() -> void:
	var target_x := clampf(
		_player.position.x + CAMERA_PLAYER_OFFSET_X + DESIGN_WIDTH * 0.5,
		_camera_min_x,
		_camera_max_x
	)
	_camera.position = Vector2(target_x, DESIGN_HEIGHT * 0.5)
	_camera.reset_smoothing()
	if _parallax:
		_parallax.update_scroll(_camera_scroll_x())


func _update_camera(_delta: float) -> void:
	var target_x := clampf(
		_player.position.x + CAMERA_PLAYER_OFFSET_X + DESIGN_WIDTH * 0.5,
		_camera_min_x,
		_camera_max_x
	)
	_camera.position = Vector2(target_x, DESIGN_HEIGHT * 0.5)
	if _parallax:
		_parallax.update_scroll(_camera_scroll_x())


func _camera_scroll_x() -> float:
	return _camera.position.x * _world_scale


func _start_run_async() -> void:
	_loading.begin_loading("Preparing flight...")
	_clear_delivery_npc()
	_apply_run_config()
	_phase = Phase.LOADING
	_obstacles_passed = 0
	_run_score = 0
	_distance_m = 0
	_extending = false
	_result_panel.visible = false
	_score_label.visible = false
	_update_hint_text()
	if _hint_control != null:
		_hint_control.close_hint()
	if _top_hud:
		_top_hud.visible = _endless_mode
	_exit_door.visible = false
	_level_builder.play_height = DESIGN_HEIGHT
	if _endless_mode:
		_level_end_x = _level_builder.build_endless_start(_resolve_initial_obstacles())
	else:
		_goal = _resolve_obstacle_goal()
		_level_end_x = _level_builder.build_level(_goal)
	_configure_camera_limits(_level_end_x + 80.0)
	_player.prepare_on_ground()
	_player.show_satchel()
	_player.position = Vector2(PLAYER_START_X, _ground_feet_y())
	_snap_camera()
	_reset_signposts()
	_update_hud()
	_fit_world()
	await _loading.finish_loading()
	_phase = Phase.WAITING


func _start_run() -> void:
	_start_run_async()


func _restart_run() -> void:
	_start_run_async()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("flap"):
		return
	if _phase == Phase.WAITING:
		_begin_flight()
	elif _phase == Phase.FLYING:
		_player.flap()


func _update_hint_text() -> void:
	if _hint_control == null:
		return
	if _endless_mode:
		_hint_control.set_hint_text(
			"Tap to flap and dodge obstacles. Fly as far as you can."
		)
	else:
		_hint_control.set_hint_text(
			"Tap to flap. Clear obstacles to reach the exit door."
		)


func _begin_flight() -> void:
	_phase = Phase.FLYING
	if _hint_control != null:
		_hint_control.close_hint()
	_score_label.visible = _endless_mode
	_player.begin_flight()


func _process(delta: float) -> void:
	if _phase in [Phase.FLYING, Phase.WINNING]:
		_update_camera(delta)
	if _phase != Phase.FLYING:
		return
	for obstacle in _level_builder.get_obstacles():
		obstacle.try_mark_passed(_player.position.x)
	if _endless_mode:
		_update_endless_progress()
		_maybe_extend_endless_course()
	if _is_player_off_screen():
		_on_player_died()


func _update_endless_progress() -> void:
	_distance_m = _distance_meters_from_player()
	_ensure_signposts_to(_distance_m + SIGNPOST_BUILD_AHEAD_M)
	_update_hud()


func _distance_meters_from_player() -> int:
	return maxi(0, int(floor(maxf(0.0, _player.position.x - PLAYER_START_X) / PIXELS_PER_METER)))


func _maybe_extend_endless_course() -> void:
	if _extending:
		return
	var terrain_end := _level_builder.get_terrain_end_x()
	if _player.position.x < terrain_end - ENDLESS_EXTEND_TRIGGER:
		return
	_extending = true
	_level_end_x = _level_builder.extend_endless_obstacles(_extend_chunk)
	_configure_camera_limits(_level_end_x + 80.0)
	_ensure_signposts_to(_distance_m + SIGNPOST_BUILD_AHEAD_M)
	_extending = false


func _is_player_off_screen() -> bool:
	return _player.position.y > DESIGN_HEIGHT + OFF_SCREEN_MARGIN


func _on_obstacle_passed() -> void:
	if _phase != Phase.FLYING:
		return
	_obstacles_passed += 1
	if _endless_mode:
		_run_score += SCORE_PER_OBSTACLE
		_update_hud()
		return
	if _obstacles_passed >= _goal:
		_begin_win_sequence()


func _update_hud() -> void:
	if not _endless_mode:
		return
	if _score_counter != null:
		_score_counter.set_value(_run_score)
	if _distance_counter != null:
		_distance_counter.set_value(_distance_m)
	if _score_label != null:
		_score_label.visible = false


func _begin_win_sequence() -> void:
	if _phase != Phase.FLYING:
		return
	_phase = Phase.WINNING
	_player.stop_forward()
	await _player.glide_and_arc_land(_exit_stand_position(), _ground_feet_y())
	await _play_delivery_handoff()
	_finish_run(true)


func _play_delivery_handoff() -> void:
	var feet_y := _player.position.y
	var door_x := _exit_door.position.x
	var witch_pos := _player.position
	var npc := BroomDeliveryNpc.new()
	_world.add_child(npc)

	var emerge_from := Vector2(door_x, feet_y - 22.0)
	var onto_platform := Vector2(door_x - 6.0, feet_y)
	var past_witch := Vector2(witch_pos.x - 40.0, feet_y)

	await npc.emerge_to(onto_platform, emerge_from, 0.45)
	await npc.walk_to(past_witch, 0.55)
	_player.face_left()

	var package_sprite := _player.detach_satchel_for_transfer(_world)
	if package_sprite != null:
		var package_scale := package_sprite.scale
		var region_size := Vector2(306.0, 408.0)
		var atlas := package_sprite.texture as AtlasTexture
		if atlas != null:
			region_size = Vector2(atlas.region.size)
		var target := npc.get_package_anchor_global()
		target -= Vector2(
			region_size.x * package_scale.x * 0.5,
			region_size.y * package_scale.y * 0.5,
		)
		var transfer_tween := create_tween()
		transfer_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		transfer_tween.tween_property(package_sprite, "global_position", target, 0.45)
		await transfer_tween.finished
		npc.attach_package_sprite(package_sprite)

	await npc.say_thanks()
	_delivery_npc = npc


func _clear_delivery_npc() -> void:
	if _delivery_npc != null:
		_delivery_npc.queue_free()
		_delivery_npc = null


func _on_player_died() -> void:
	if _phase != Phase.FLYING:
		return
	_finish_run(false)


func _finish_run(won: bool) -> void:
	if _phase == Phase.DONE:
		return
	_phase = Phase.DONE
	_player.stop_flying()
	if _endless_mode:
		_distance_m = _distance_meters_from_player()
		var new_high_score := GameState.record_broom_endless_run(_obstacles_passed, _distance_m, _run_score)
		var gold_earned := GameState.gold_for_distance_m(_distance_m)
		var best_line := ""
		if GameState.broom_endless_best_obstacles > 0:
			best_line = "\nBest: %dm · %d obstacles · %d pts" % [
				GameState.broom_endless_best_distance,
				GameState.broom_endless_best_obstacles,
				GameState.broom_endless_best_score,
			]
		_result_label.text = _UI.with_high_score_headline(
			"You crashed!\nDistance: %dm\nObstacles: %d\nScore: %d\n+%d gold%s" % [
				_distance_m,
				_obstacles_passed,
				_run_score,
				gold_earned,
				best_line,
			],
			new_high_score
		)
	elif won:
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
	if _endless_mode:
		SceneManager.go_to_broom_setup()
		return
	var level := GameState.current_level
	if level != null and level.location_id == "broom_flight_hub":
		SceneManager.go_to_broom_select()
		return
	SceneManager.go_to_world_map()


func _apply_ui_theme() -> void:
	var palette := _THEME.broom_palette()
	_UI.decorate_broom_top_hud(_top_hud, palette)
	_UI.decorate_result_panel(_result_panel, palette)
	if _score_label != null:
		_score_label.add_theme_color_override("font_color", palette.text)
		_score_label.add_theme_font_size_override("font_size", 16)
	if _hint_control != null:
		_hint_control.apply_palette(palette)
		_hint_control.close_hint()
	_UI.configure_play_chrome(self, "broom", palette)
	_UI.apply_broom_shell_layout(self)
