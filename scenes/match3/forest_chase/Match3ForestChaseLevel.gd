extends Control

@onready var _hud: Match3Hud = %Match3Hud
@onready var _match3_board: Match3Board = %Match3Board
@onready var _chase: ForestChaseController = %ForestChaseArea
@onready var _result_panel: PanelContainer = %ResultPanel
@onready var _result_label: Label = %ResultLabel
@onready var _continue_button: Button = %ContinueButton
@onready var _retry_button: Button = %RetryButton
@onready var _skip_button: Button = %SkipButton

var _round_active := false


func _ready() -> void:
	_hud.restart_pressed.connect(restart_level)
	_match3_board.move_committed.connect(_on_move_committed)
	_match3_board.match_resolved.connect(_on_match_resolved)
	_chase.resized.connect(_on_chase_resized)
	_chase.level_won.connect(_on_level_won)
	_chase.level_lost.connect(_on_level_lost)
	_chase.chase_action_state_changed.connect(_on_chase_action_state_changed)
	_match3_board.board_busy_changed.connect(_on_board_busy_for_skip)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_continue_button.pressed.connect(_on_continue_pressed)
	_retry_button.pressed.connect(restart_level)
	_result_panel.visible = false
	if _skip_button:
		_skip_button.pressed.connect(_on_skip_pressed)
	call_deferred("start_level")


func _on_chase_resized() -> void:
	_fit_board_to_chase()


func _on_viewport_resized() -> void:
	call_deferred("_fit_board_to_chase")


func _fit_board_to_chase() -> void:
	if _chase == null:
		return
	if _chase.is_intro_playing() or _chase.is_chase_busy():
		return
	var area := _chase.get_board_refit_size()
	if area.x <= 0.0 or area.y <= 0.0:
		return
	if _match3_board.is_busy():
		return
	_match3_board.refit_to_area(area, _chase.get_cell_size())
	_chase.sync_layout_from_board_refit()


func start_level() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_apply_level_config()
	_round_active = true
	_result_panel.visible = false
	_match3_board.set_input_enabled(false)
	_chase.set_round_active(true)
	_chase.reset_chase()
	_reset_board_to_fit()
	await get_tree().process_frame
	_chase.setup_start()
	if not _round_active:
		return
	_match3_board.set_input_enabled(true)
	_hud.start_round()
	_update_skip_button()
	_update_board_input()


func _on_skip_pressed() -> void:
	if not _round_active:
		return
	_chase.skip_turn()
	_hud.add_move()
	_update_skip_button()


func _on_board_busy_for_skip(_is_busy: bool) -> void:
	_on_chase_action_state_changed()


func _on_chase_action_state_changed() -> void:
	_update_skip_button()
	_update_board_input()


func _update_board_input() -> void:
	if not _round_active:
		_match3_board.set_input_enabled(false)
		return
	var locked := _chase.is_chase_busy() or _match3_board.is_busy()
	_match3_board.set_input_enabled(not locked)


func _update_skip_button() -> void:
	if _skip_button == null:
		return
	_skip_button.visible = _round_active
	_skip_button.disabled = not _chase.can_skip_turn()


func restart_level() -> void:
	_hud.stop_timer()
	_match3_board.set_input_enabled(false)
	start_level()


func _reset_board_to_fit() -> void:
	_chase.sync_board_play_window()
	_match3_board.reset_board(_chase.get_board_refit_size(), _chase.get_cell_size())


func _on_move_committed() -> void:
	if not _round_active:
		return
	_hud.add_move()


func _on_match_resolved(gem_count: int, combo: int) -> void:
	if not _round_active:
		return
	var points := gem_count * 10 * combo
	_hud.add_score(points)


func _on_level_won() -> void:
	if not _round_active:
		return
	_round_active = false
	_chase.set_round_active(false)
	_match3_board.set_input_enabled(false)
	_hud.stop_timer()
	_award_gold_on_win()
	_result_label.text = "You escaped the wolves!\nTime: %s\nMoves: %d\nScore: %d" % [_hud.get_elapsed_display(), _hud.moves, _hud.score]
	_result_panel.visible = true
	_update_skip_button()


func _on_level_lost() -> void:
	if not _round_active:
		return
	_round_active = false
	_chase.set_round_active(false)
	_match3_board.set_input_enabled(false)
	_hud.stop_timer()
	_result_label.text = "The wolf caught you!\nTime: %s\nMoves: %d\nScore: %d" % [_hud.get_elapsed_display(), _hud.moves, _hud.score]
	_result_panel.visible = true
	_update_skip_button()


func _award_gold_on_win() -> void:
	var level := GameState.current_level
	if level == null:
		return
	if GameState.is_level_completed(level.id):
		return
	GameState.complete_level(level)


func _apply_level_config() -> void:
	var level := GameState.current_level
	if level == null or level.wolf_chase_config == null:
		return
	_match3_board.gem_type_count = level.wolf_chase_config.gem_type_count


func _on_continue_pressed() -> void:
	var level := GameState.current_level
	if level != null and level.location_id == "wolf_chase_hub":
		SceneManager.go_to_wolf_chase_select()
		return
	SceneManager.go_to_world_map()
