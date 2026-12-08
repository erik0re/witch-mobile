extends Control

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")

@onready var _hud: MiniGamePlayHud = %MiniGamePlayHud
@onready var _match3_board: Match3Board = %Match3Board
@onready var _lava_pit: LavaPitController = %LavaPitArea
@onready var _result_panel: PanelContainer = %ResultPanel
@onready var _result_label: Label = %ResultLabel
@onready var _continue_button: Button = %ContinueButton
@onready var _retry_button: Button = %RetryButton
@onready var _hint_control: MiniGameHintControl = _hud.get_hint_control()

var _round_active := false
var _endless_mode := false
var _loading: MiniGameLoadingOverlay


func _ready() -> void:
	_apply_ui_theme()
	_loading = _UI.attach_loading_overlay(self, _THEME.lava_palette())
	_hud.restart_pressed.connect(restart_level)
	if _match3_board != null:
		_match3_board.match_resolved.connect(_on_match_resolved)
		_match3_board.move_committed.connect(_on_move_committed)
	if _lava_pit != null:
		_lava_pit.resized.connect(_on_pit_resized)
		_lava_pit.level_won.connect(_on_level_won)
		_lava_pit.level_lost.connect(_on_level_lost)
		_lava_pit.floor_cleared.connect(_on_floor_cleared)
		_lava_pit.floor_transition_started.connect(_on_floor_transition_started)
		_lava_pit.floor_transition_finished.connect(_on_floor_transition_finished)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_continue_button.pressed.connect(_on_continue_pressed)
	_retry_button.pressed.connect(restart_level)
	_result_panel.visible = false
	call_deferred("start_level")


func _on_pit_resized() -> void:
	if _lava_pit.is_intro_playing():
		return
	_fit_board_to_pit()


func _on_viewport_resized() -> void:
	if _lava_pit != null and _lava_pit.is_intro_playing():
		return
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


func _apply_level_config() -> void:
	var level := GameState.current_level
	var config: LavaConfig = level.lava_config if level != null else null
	_endless_mode = config != null and config.endless_mode
	_lava_pit.configure_lava(config)
	if config != null:
		_match3_board.gem_type_count = clampi(config.gem_type_count, 4, 5)


func start_level() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_loading.begin_loading("Preparing chamber...")
	_apply_level_config()
	_round_active = true
	_result_panel.visible = false
	_match3_board.set_input_enabled(false)
	_lava_pit.reset_pit()
	await get_tree().process_frame
	await _lava_pit.setup_start()
	if not _round_active:
		return
	_reset_board_to_fit()
	await _loading.finish_loading()
	_match3_board.set_input_enabled(true)
	_hud.start_round(false, _endless_mode)
	if _endless_mode:
		_hud.set_floor_index(1)
		_continue_button.text = "Change modifiers"
	else:
		_continue_button.text = "Back to map"
	_update_hint_text()


func _update_hint_text() -> void:
	if _hint_control == null:
		return
	if _endless_mode:
		_hint_control.set_hint_text(
			"Match stones to open a drain. Lava creeps up each move — "
			+ "drain it before it reaches you, then fly down to the next chamber."
		)
	else:
		_hint_control.set_hint_text(
			"Each move the lava rises. Match gems to open a drain column before it reaches the witch."
		)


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


func _on_floor_cleared(floor_completed: int) -> void:
	if not _round_active:
		return
	var bonus := _lava_pit.get_floor_score_bonus() * floor_completed
	_hud.add_score(bonus)
	_hud.set_floor_index(_lava_pit.get_floor_index())


func _on_floor_transition_started() -> void:
	_match3_board.set_input_enabled(false)


func _on_floor_transition_finished() -> void:
	if _round_active:
		_match3_board.set_input_enabled(true)


func _on_level_won() -> void:
	if not _round_active:
		return
	_round_active = false
	_match3_board.set_input_enabled(false)
	_hud.stop_timer()
	_award_gold_on_win()
	_result_label.text = "You won!\nTime: %s\nMoves: %d\nScore: %d" % [
		_hud.get_elapsed_display(), _hud.moves, _hud.score]
	_result_panel.visible = true


func _on_level_lost() -> void:
	if not _round_active:
		return
	_round_active = false
	_match3_board.set_input_enabled(false)
	_hud.stop_timer()
	if _endless_mode:
		var floor_index := _lava_pit.get_floor_index()
		var new_high_score := GameState.record_lava_endless_run(floor_index, _hud.score)
		var best_line := ""
		if GameState.lava_endless_best_floor > 0:
			best_line = "\nBest: floor %d · %d pts" % [
				GameState.lava_endless_best_floor,
				GameState.lava_endless_best_score,
			]
		_result_label.text = _UI.with_high_score_headline(
			"The lava reached you!\nFloor: %d\nTime: %s\nMoves: %d\nScore: %d%s" % [
				floor_index,
				_hud.get_elapsed_display(),
				_hud.moves,
				_hud.score,
				best_line,
			],
			new_high_score
		)
	else:
		_result_label.text = "The lava reached the witch!\nTime: %s\nMoves: %d\nScore: %d" % [
			_hud.get_elapsed_display(), _hud.moves, _hud.score]
	_result_panel.visible = true


func settle_run_from_pause() -> void:
	if _round_active:
		_round_active = false
		_match3_board.set_input_enabled(false)
		_hud.stop_timer()
		if _endless_mode:
			var floor_index := _lava_pit.get_floor_index() if _lava_pit != null else 1
			GameState.record_lava_endless_run(floor_index, _hud.score)
		else:
			_award_gold_on_win()
	SceneManager.go_to_level_selection()


func _award_gold_on_win() -> void:
	var level := GameState.current_level
	if level == null:
		return
	if GameState.is_level_completed(level.id):
		return
	GameState.complete_level(level)


func _on_continue_pressed() -> void:
	if _endless_mode:
		SceneManager.go_to_lava_setup()
		return
	SceneManager.go_to_world_map()


func _apply_ui_theme() -> void:
	var palette := _THEME.lava_palette()
	_UI.decorate_play_screen(self, palette)
	_UI.decorate_result_panel(_result_panel, palette)
	if _hint_control != null:
		_hint_control.apply_palette(palette)
		_hint_control.close_hint()
	_UI.configure_play_chrome(self, "lava", palette)
	LavaVisuals.ensure_screen_border(self)
	if _lava_pit != null and _lava_pit.has_node("OuterBorder"):
		(_lava_pit.get_node("OuterBorder") as CanvasItem).visible = false
