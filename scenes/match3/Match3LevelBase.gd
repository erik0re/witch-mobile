extends Control

@onready var _hud: Match3Hud = %Match3Hud
@onready var _match3_board: Match3Board = %Match3Board
@onready var _lava_pit: LavaPitController = %LavaPitArea
@onready var _result_panel: PanelContainer = %ResultPanel
@onready var _result_label: Label = %ResultLabel
@onready var _continue_button: Button = %ContinueButton
@onready var _retry_button: Button = %RetryButton

var _round_active := false


func _ready() -> void:
	_hud.restart_pressed.connect(restart_level)
	_match3_board.match_resolved.connect(_on_match_resolved)
	_match3_board.move_committed.connect(_on_move_committed)
	_lava_pit.resized.connect(_on_pit_resized)
	_lava_pit.level_won.connect(_on_level_won)
	_lava_pit.level_lost.connect(_on_level_lost)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_continue_button.pressed.connect(_on_continue_pressed)
	_retry_button.pressed.connect(restart_level)
	_result_panel.visible = false
	call_deferred("start_level")


func _on_pit_resized() -> void:
	_fit_board_to_pit()


func _on_viewport_resized() -> void:
	call_deferred("_fit_board_to_pit")


func _fit_board_to_pit() -> void:
	if _lava_pit == null:
		return
	var area := _lava_pit.get_board_fit_size()
	if area.x <= 0.0 or area.y <= 0.0:
		return
	if _match3_board.is_busy():
		return
	_match3_board.refit_to_area(area, _lava_pit.get_cell_size())


func start_level() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_round_active = true
	_result_panel.visible = false
	_match3_board.set_input_enabled(true)
	_lava_pit.reset_pit()
	_reset_board_to_fit()
	_hud.start_round()


func restart_level() -> void:
	_hud.stop_timer()
	_match3_board.set_input_enabled(true)
	start_level()


func _reset_board_to_fit() -> void:
	_match3_board.reset_board(_lava_pit.get_board_fit_size(), _lava_pit.get_cell_size())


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
	_match3_board.set_input_enabled(false)
	_hud.stop_timer()
	_award_gold_on_win()
	_result_label.text = "You won!\nTime: %s\nMoves: %d\nScore: %d" % [_hud.get_elapsed_display(), _hud.moves, _hud.score]
	_result_panel.visible = true


func _on_level_lost() -> void:
	if not _round_active:
		return
	_round_active = false
	_match3_board.set_input_enabled(false)
	_hud.stop_timer()
	_result_label.text = "The lava reached the witch!\nTime: %s\nMoves: %d\nScore: %d" % [_hud.get_elapsed_display(), _hud.moves, _hud.score]
	_result_panel.visible = true


func _award_gold_on_win() -> void:
	var level := GameState.current_level
	if level == null:
		return
	if GameState.is_level_completed(level.id):
		return
	GameState.complete_level(level)


func _on_continue_pressed() -> void:
	SceneManager.go_to_world_map()
