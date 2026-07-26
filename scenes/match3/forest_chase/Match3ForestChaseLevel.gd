extends Control

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")

@onready var _hud: Match3Hud = %Match3Hud
@onready var _match3_board: Match3Board = %Match3Board
@onready var _chase: ForestChaseController = %ForestChaseArea
@onready var _result_panel: PanelContainer = %ResultPanel
@onready var _result_label: Label = %ResultLabel
@onready var _continue_button: Button = %ContinueButton
@onready var _retry_button: Button = %RetryButton
@onready var _walk_forward_button: WalkForwardButton = %WalkForwardButton
@onready var _sky_score_badge: PanelContainer = %SkyScoreBadge
@onready var _sky_score_label: Label = %SkyScoreLabel
@onready var _hint_control: MiniGameHintControl = _hud.get_hint_control()

var _round_active := false
var _endless_mode := false
var _loading: MiniGameLoadingOverlay
var _result_dimmer: ColorRect


func _ready() -> void:
	_apply_ui_theme()
	_style_sky_score_badge()
	_loading = _UI.attach_loading_overlay(self, _THEME.wolf_palette())
	_result_dimmer = _UI.elevate_result_panel(self, _result_panel)
	_hud.restart_pressed.connect(restart_level)
	_match3_board.move_committed.connect(_on_move_committed)
	_match3_board.match_resolved.connect(_on_match_resolved)
	_chase.resized.connect(_on_chase_resized)
	_chase.level_won.connect(_on_level_won)
	_chase.level_lost.connect(_on_level_lost)
	_chase.chase_action_state_changed.connect(_on_chase_action_state_changed)
	_chase.distance_updated.connect(_on_distance_updated)
	_chase.distance_score_awarded.connect(_on_distance_score_awarded)
	_match3_board.board_busy_changed.connect(_on_board_busy_for_walk)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_continue_button.pressed.connect(_on_continue_pressed)
	_retry_button.pressed.connect(restart_level)
	_UI.set_result_panel_visible(_result_panel, _result_dimmer, false)
	if _walk_forward_button:
		_walk_forward_button.pressed.connect(_on_walk_forward_pressed)
	## Top HUD skip is unused; walk-forward lives under the board.
	var hud_skip := _hud.get_skip_button()
	if hud_skip != null:
		hud_skip.visible = false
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
	if _match3_board.is_busy():
		return
	_chase.sync_layout_from_board_refit()


func start_level() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_loading.begin_loading("Preparing the forest...")
	_apply_level_config()
	_endless_mode = true
	_round_active = true
	_UI.set_result_panel_visible(_result_panel, _result_dimmer, false)
	_match3_board.set_input_enabled(false)
	_chase.set_round_active(true)
	_chase.reset_chase()
	_reset_board_to_fit()
	await get_tree().process_frame
	await _chase.setup_start()
	await _loading.finish_loading()
	_match3_board.ensure_starting_playability_silent()
	if not _round_active:
		return
	_match3_board.set_input_enabled(true)
	_hud.start_round(true)
	_refresh_sky_score()
	_update_hint_text()
	_update_walk_forward_button()
	_update_board_input()


func _on_walk_forward_pressed() -> void:
	if not _round_active:
		return
	_chase.skip_turn()
	_hud.add_move()
	_update_walk_forward_button()


func _on_board_busy_for_walk(_is_busy: bool) -> void:
	_on_chase_action_state_changed()


func _on_chase_action_state_changed() -> void:
	_update_walk_forward_button()
	_update_board_input()


func _update_board_input() -> void:
	if not _round_active:
		_match3_board.set_input_enabled(false)
		return
	var locked := _chase.is_chase_busy() or _match3_board.is_busy()
	_match3_board.set_input_enabled(not locked)


func _update_hint_text() -> void:
	if _hint_control == null:
		return
	var wolf_turns := 4
	var level := GameState.current_level
	if level != null and level.wolf_chase_config != null:
		wolf_turns = level.wolf_chase_config.wolf_spawn_turn
	_hint_control.set_hint_text(
		"Match signs to march right. Use Walk forward when the path is clear, or Punch when you need to break a gem. "
		+ "The wolf enters after %d turns. Run until you're caught." % wolf_turns
	)


func _update_walk_forward_button() -> void:
	if _walk_forward_button == null:
		return
	_walk_forward_button.visible = _round_active
	_walk_forward_button.set_disabled(not _chase.can_skip_turn() or _chase.is_chase_busy())
	var punch := _round_active and _chase.witch_needs_punch()
	var mode := WalkForwardButton.Mode.PUNCH if punch else WalkForwardButton.Mode.WALK
	_walk_forward_button.set_mode(mode, true)


func restart_level() -> void:
	_hud.stop_timer()
	_match3_board.set_input_enabled(false)
	start_level()


func _reset_board_to_fit() -> void:
	_chase.prepare_board_reset()
	_chase.sync_board_play_window()
	_match3_board.reset_board(_chase.get_board_refit_size(), _chase.get_cell_size())
	_chase.sync_board_play_window()
	_chase.sync_startup_layout(true)


func _on_move_committed() -> void:
	if not _round_active:
		return
	_hud.add_move()


func _on_match_resolved(gem_count: int, combo: int) -> void:
	if not _round_active:
		return
	var points := gem_count * 10 * combo
	_hud.add_score(points)
	_refresh_sky_score()
	_update_walk_forward_button()


func _on_distance_updated(meters: int) -> void:
	if not _round_active:
		return
	_hud.set_distance_meters(meters)


func _on_distance_score_awarded(points: int) -> void:
	if not _round_active:
		return
	_hud.add_score(points)
	_refresh_sky_score()


func _style_sky_score_badge() -> void:
	if _sky_score_badge == null:
		return
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.12, 0.16, 0.72)
	style.border_color = Color(0.92, 0.88, 0.72, 0.55)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	_sky_score_badge.add_theme_stylebox_override("panel", style)
	_refresh_sky_score()


func _refresh_sky_score() -> void:
	if _sky_score_label == null or _hud == null:
		return
	_sky_score_label.text = "Score %d" % _hud.score
	_sky_score_badge.reset_size()


func _on_level_won() -> void:
	if not _round_active:
		return
	_round_active = false
	_chase.set_round_active(false)
	_match3_board.set_input_enabled(false)
	_hud.stop_timer()
	_award_gold_on_win()
	_result_label.text = "You escaped the wolves!\nTime: %s\nMoves: %d\nScore: %d" % [_hud.get_elapsed_display(), _hud.moves, _hud.score]
	_UI.set_result_panel_visible(_result_panel, _result_dimmer, true)
	_update_walk_forward_button()


func _on_level_lost() -> void:
	if not _round_active:
		return
	_round_active = false
	_chase.set_round_active(false)
	_match3_board.set_input_enabled(false)
	_hud.stop_timer()
	var meters := _chase.get_distance_meters()
	var new_high_score := GameState.record_wolf_chase_endless_run(meters, _hud.score)
	var gold_earned := GameState.gold_for_wolf_chase_run(meters, _hud.score)
	var best_line := ""
	if GameState.wolf_chase_endless_best_distance > 0:
		best_line = "\nBest: %dm · %d pts" % [
			GameState.wolf_chase_endless_best_distance,
			GameState.wolf_chase_endless_best_score,
		]
	_result_label.text = _UI.with_high_score_headline(
		"The wolf caught you!\nDistance: %dm\nTime: %s\nMoves: %d\nScore: %d\n+%d gold%s" % [
			meters,
			_hud.get_elapsed_display(),
			_hud.moves,
			_hud.score,
			gold_earned,
			best_line,
		],
		new_high_score
	)
	_UI.set_result_panel_visible(_result_panel, _result_dimmer, true)
	_update_walk_forward_button()


func _award_gold_on_win() -> void:
	var level := GameState.current_level
	if level == null:
		return
	if GameState.is_level_completed(level.id):
		return
	GameState.complete_level(level)


func _apply_level_config() -> void:
	_match3_board.brambles_enabled = false
	_match3_board.bramble_count = 4
	_match3_board.mushrooms_enabled = false
	_match3_board.rising_tiles_enabled = false
	_match3_board.endless_terrain_enabled = true
	_match3_board.chase_hill_layout_enabled = true
	_match3_board.gem_refill_enabled = false
	_match3_board.grid_height = 10
	_match3_board.grid_width = 24
	_chase.configure_chase(null)
	var level := GameState.current_level
	if level == null or level.wolf_chase_config == null:
		var fallback := WolfChaseConfig.new()
		fallback.endless_mode = true
		_chase.configure_chase(fallback)
		return
	var config := level.wolf_chase_config
	config.endless_mode = true
	_chase.configure_chase(config)
	_match3_board.gem_type_count = config.gem_type_count
	_match3_board.brambles_enabled = config.brambles_enabled
	_match3_board.bramble_count = config.bramble_count
	_match3_board.mushrooms_enabled = config.mushrooms_enabled
	_match3_board.gem_refill_enabled = config.gem_refill_enabled
	_match3_board.grid_width = maxi(config.endless_initial_width, Match3Board.MIN_GRID_WIDTH)


func _on_continue_pressed() -> void:
	SceneManager.go_to_wolf_chase_setup()


func _apply_ui_theme() -> void:
	var palette := _THEME.wolf_palette()
	_UI.decorate_play_screen(self, palette)
	_UI.decorate_result_panel(_result_panel, palette)
	if _walk_forward_button != null:
		_walk_forward_button.walk_fill = palette.accent
		_walk_forward_button.walk_fill_pressed = palette.accent.darkened(0.18)
		_walk_forward_button.punch_fill = Color(0.82, 0.42, 0.32, 1.0)
		_walk_forward_button.punch_fill_pressed = Color(0.68, 0.3, 0.22, 1.0)
		_walk_forward_button.fill_disabled = Color(palette.panel_border, 0.45)
		_walk_forward_button.border_color = Color(0.85, 0.95, 0.86, 0.95)
		_walk_forward_button.text_color = Color(0.07, 0.16, 0.1, 1.0)
		_walk_forward_button.queue_redraw()
	if _hint_control != null:
		_hint_control.apply_palette(palette)
		_hint_control.close_hint()
	_UI.configure_play_chrome(self, "wolf", palette)
	var hud_skip := _hud.get_skip_button()
	if hud_skip != null:
		hud_skip.visible = false
