extends Control

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")

const DEFAULT_SCORE_GOAL := 2000
const START_SECONDS := 60.0
const SECONDS_PER_TILE := 2.0

@export var score_goal := DEFAULT_SCORE_GOAL

@onready var _hud: MiniGamePlayHud = %MiniGamePlayHud
@onready var _board: SpellSeekerBoard = %SpellSeekerBoard
@onready var _scroll_bar: ProgressBar = %ScrollBar
@onready var _scroll_label: Label = %ScrollLabel
@onready var _score_label: Label = %ScoreLabel
@onready var _mentor_label: Label = %MentorLabel
@onready var _chain_label: Label = %ChainLabel
@onready var _cast_button: Button = %CastButton
@onready var _shuffle_button: Button = %ShuffleButton
@onready var _result_panel: Control = %ResultPanel
@onready var _result_label: Label = %ResultLabel
@onready var _retry_button: Button = %RetryButton
@onready var _continue_button: Button = %ContinueButton

var _round_active := false
var _goal := DEFAULT_SCORE_GOAL
var _score := 0
var _endless_mode := false
var _loading: MiniGameLoadingOverlay
var _time_left := START_SECONDS
var _clock_running := false


func _ready() -> void:
	_apply_ui_theme()
	_loading = _UI.attach_loading_overlay(self, _THEME.spell_palette())
	_hud.restart_pressed.connect(_restart_level)
	_board.selection_changed.connect(_on_selection_changed)
	_board.chain_submitted.connect(_on_chain_submitted)
	_board.curse_defeat_triggered.connect(_on_curse_defeat)
	_cast_button.pressed.connect(_on_cast_pressed)
	_shuffle_button.pressed.connect(_on_shuffle_pressed)
	_retry_button.pressed.connect(_restart_level)
	_continue_button.pressed.connect(_on_continue_pressed)
	_result_panel.visible = false
	call_deferred("_start_level_async")


func _get_spell_seeker_config() -> SpellSeekerConfig:
	var level := GameState.current_level
	if level != null:
		return level.spell_seeker_config
	return null


func _resolve_score_goal() -> int:
	var config := _get_spell_seeker_config()
	if config != null and config.endless_mode:
		return 0
	if config != null and config.score_goal > 0:
		return config.score_goal
	var level := GameState.current_level
	if level != null and level.score_goal > 0:
		return level.score_goal
	return maxi(1, score_goal)


func _apply_level_config() -> void:
	var config := _get_spell_seeker_config()
	if config != null:
		_board.apply_config(config)
		_endless_mode = config.endless_mode
	else:
		_endless_mode = false
	_goal = _resolve_score_goal()


func _start_level_async() -> void:
	_loading.begin_loading("Preparing scrolls...")
	_apply_level_config()
	_round_active = true
	_score = 0
	_time_left = START_SECONDS
	_clock_running = false
	_result_panel.visible = false
	_hud.start_round()
	_hud.set_time_left(_time_left)
	_board.set_input_enabled(false)
	_board.start_run()
	_cast_button.disabled = true
	_shuffle_button.disabled = true
	_mentor_label.text = ""
	_update_hud()
	await _loading.finish_loading()
	_board.set_input_enabled(true)
	_shuffle_button.disabled = false
	_clock_running = true
	_on_selection_changed()


func _restart_level() -> void:
	_start_level_async()


func _process(delta: float) -> void:
	if not _clock_running or not _round_active:
		return
	_time_left = maxf(0.0, _time_left - delta)
	_hud.set_time_left(_time_left)
	if _time_left <= 0.0:
		_on_level_lost("Time's up!")


func _on_selection_changed() -> void:
	var valid := _board.is_selection_valid()
	var busy := _board.is_busy()
	_cast_button.disabled = not valid or not _round_active or busy
	_shuffle_button.disabled = not _round_active or busy
	if valid:
		var values := _board.get_selection_values()
		var chain_text := _board.format_selection_chain(values)
		var points_text := "%d pts" % _board.get_selection_points()
		var multiplier := _board.get_selection_score_multiplier()
		if multiplier > 1:
			points_text = "%d pts (×%d)" % [_board.get_selection_points(), multiplier]
		_chain_label.text = "%s  (%s)" % [chain_text, points_text]
		_mentor_label.text = _board.get_factor_prompt()
	else:
		_chain_label.text = ""
		if _board.get_selection_values().size() >= 2:
			_mentor_label.text = _board.get_invalid_step_hint()
		else:
			_mentor_label.text = _board.get_factor_prompt()


func _on_cast_pressed() -> void:
	if not _round_active or _board.is_busy():
		return
	_board.submit_selection()
	_on_selection_changed()


func _on_shuffle_pressed() -> void:
	if not _round_active or _board.is_busy():
		return
	_board.shuffle_board()
	_on_selection_changed()


func _on_chain_submitted(tile_count: int, points: int, gold_tile_count: int) -> void:
	if not _round_active:
		return
	_score += points
	_time_left += SECONDS_PER_TILE * tile_count
	_hud.set_time_left(_time_left)
	_hud.add_move()
	var notes: PackedStringArray = PackedStringArray()
	var joined := _board.consume_joined_multiples()
	if not joined.is_empty():
		var names := PackedStringArray()
		for multiple in joined:
			names.append(str(multiple))
		notes.append("%s joins the multiples of %d." % [", ".join(names), _board.get_factor()])
	if gold_tile_count > 0:
		var multiplier := _board.gold_score_multiplier_for_count(gold_tile_count)
		notes.append("Gold multiplier: ×%d!" % multiplier)
	if notes.size() > 0:
		_mentor_label.text = " ".join(notes)
	_update_hud()
	if not _endless_mode and _goal > 0 and _score >= _goal:
		_on_level_won()


func _on_curse_defeat() -> void:
	if not _round_active:
		return
	_on_level_lost()


func _update_hud() -> void:
	_hud.set_score(_score)
	if _endless_mode:
		_scroll_bar.visible = false
		_scroll_label.text = "Score: %d" % _score
	else:
		_scroll_bar.visible = true
		_scroll_bar.max_value = _goal
		_scroll_bar.value = mini(_score, _goal)
		_scroll_label.text = "Goal: %d / %d pts" % [_score, _goal]
	_score_label.text = "+%d per tile" % _board.get_points_per_tile()


func _on_level_won() -> void:
	if not _round_active:
		return
	_round_active = false
	_clock_running = false
	_hud.stop_timer()
	_board.set_input_enabled(false)
	_cast_button.disabled = true
	_shuffle_button.disabled = true
	var level := GameState.current_level
	var gold_earned := 0
	if level != null:
		GameState.record_spell_seeker_run(level.id, _score)
		gold_earned = GameState.gold_for_score(_score)
		if not GameState.is_level_completed(level.id):
			GameState.complete_level(level)
	_result_label.text = "Spell complete!\nScore: %d\n+%d gold" % [_score, gold_earned]
	_result_panel.visible = true


func _on_level_lost(headline := "The curse reached the bottom!") -> void:
	_round_active = false
	_clock_running = false
	_hud.stop_timer()
	_board.set_input_enabled(false)
	_cast_button.disabled = true
	_shuffle_button.disabled = true
	var level := GameState.current_level
	var new_high_score := false
	var gold_earned := GameState.gold_for_score(_score)
	if level != null:
		new_high_score = GameState.record_spell_seeker_run(level.id, _score)
		if not GameState.is_level_completed(level.id):
			GameState.complete_level(level)
	var best_line := ""
	if level != null and GameState.get_spell_seeker_best_score(level.id) > 0:
		best_line = "\nBest: %d" % GameState.get_spell_seeker_best_score(level.id)
	if _endless_mode:
		_result_label.text = _UI.with_high_score_headline(
			"%s\nScore: %d\n+%d gold%s" % [headline, _score, gold_earned, best_line],
			new_high_score
		)
	else:
		_result_label.text = _UI.with_high_score_headline(
			"%s\nScore: %d / %d\n+%d gold" % [headline, _score, _goal, gold_earned],
			new_high_score
		)
	_result_panel.visible = true


## Leaving mid-run still pays out (MiniGamePlayHud calls this on exit).
func settle_run() -> void:
	if not _round_active:
		return
	_round_active = false
	_clock_running = false
	var level := GameState.current_level
	if level != null:
		GameState.record_spell_seeker_run(level.id, _score)
		if not GameState.is_level_completed(level.id):
			GameState.complete_level(level)


func _on_continue_pressed() -> void:
	SceneManager.go_to_adventure_menu()


func _apply_ui_theme() -> void:
	var palette := _THEME.spell_palette()
	_UI.decorate_play_screen(self, palette)
	_UI.decorate_result_panel(_result_panel, palette)
	_cast_button.custom_minimum_size = Vector2(132, 44)
	_shuffle_button.custom_minimum_size = Vector2(112, 44)
	_UI.configure_play_chrome(self)
