extends Control

@export var round_duration_seconds: float = 60.0

@onready var _hud: Match3Hud = %Match3Hud
@onready var _match3_board: Match3Board = %Match3Board
@onready var _puzzle_area: Control = %PuzzleArea
@onready var _result_panel: PanelContainer = %ResultPanel
@onready var _result_label: Label = %ResultLabel
@onready var _continue_button: Button = %ContinueButton
@onready var _retry_button: Button = %RetryButton

var _round_active := false


func _ready() -> void:
	_hud.duration_seconds = round_duration_seconds
	_hud.time_expired.connect(_on_time_expired)
	_hud.restart_pressed.connect(restart_level)
	_match3_board.match_resolved.connect(_on_match_resolved)
	_puzzle_area.resized.connect(_on_puzzle_area_resized)
	_continue_button.pressed.connect(_on_continue_pressed)
	_retry_button.pressed.connect(restart_level)
	_result_panel.visible = false
	call_deferred("start_level")


func _on_puzzle_area_resized() -> void:
	_match3_board.refit_layout()


func start_level() -> void:
	await get_tree().process_frame
	_round_active = true
	_result_panel.visible = false
	_match3_board.set_input_enabled(true)
	_reset_board_to_fit()
	_hud.start_round()


func restart_level() -> void:
	_hud.stop_timer()
	_match3_board.set_input_enabled(true)
	start_level()


func _reset_board_to_fit() -> void:
	_match3_board.reset_board(_puzzle_area.size)


func _on_match_resolved(gem_count: int, combo: int) -> void:
	if not _round_active:
		return
	var points := gem_count * 10 * combo
	_hud.add_score(points)


func _on_time_expired() -> void:
	if not _round_active:
		return
	_round_active = false
	_match3_board.set_input_enabled(false)
	_award_gold_if_needed()
	_result_label.text = "Time's up!\nScore: %d" % _hud.score
	_result_panel.visible = true


func _award_gold_if_needed() -> void:
	var level := GameState.current_level
	if level == null:
		return
	if GameState.is_level_completed(level.id):
		return
	if _hud.score < 100:
		return
	GameState.complete_level(level)


func _on_continue_pressed() -> void:
	SceneManager.go_to_world_map()
