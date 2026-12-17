extends Control
## Potion Pipes — rotate fittings so vat colors reach the waiting bottles.

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")

## The clock counts down; every level (the first included) adds this much.
const LEVEL_SECONDS := 60.0
const BOTTLES_PER_ROUND := 1
const ART_SIZE := Vector2(91, 192)
const CURTAIN_INNER_LEFT := 13.0
const CURTAIN_INNER_RIGHT := 78.0
const CURTAIN_OVERLAP := 4.0
const CAULDRON_TOP := 169.0
const CAULDRON_MOUTH := Vector2(45.5, 172.0)
const FUNNEL_TOP_GAP := 2.0

@onready var _hud: MiniGamePlayHud = %MiniGamePlayHud
@onready var _board: PotionPipesBoard = %PotionPipesBoard
@onready var _drain: PotionCauldronDrain = %CauldronDrain
@onready var _cauldron: TextureRect = %Cauldron
@onready var _result_panel: Control = %ResultPanel
@onready var _result_label: Label = %ResultLabel
@onready var _retry_button: Button = %RetryButton
@onready var _continue_button: Button = %ContinueButton
@onready var _liquid: TextureRect = %Liquid
@onready var _board_panel: PanelContainer = $MarginContainer/MainVBox/BoardPanel
@onready var _margin: MarginContainer = $MarginContainer

var _cauldron_slide := 0.0
var _cauldron_tween: Tween

var _round_active := false
var _score := 0
var _time_left := LEVEL_SECONDS
var _clock_running := false
var _level := 1
var _fed_this_level := 0
var _rng := RandomNumberGenerator.new()
var _loading: MiniGameLoadingOverlay
var _result_dimmer: ColorRect


func _ready() -> void:
	_rng.randomize()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_apply_ui_theme()
	_loading = _UI.attach_loading_overlay(self, _THEME.potion_pipes_palette())
	_result_dimmer = _UI.elevate_result_panel(self, _result_panel)
	_hud.restart_pressed.connect(_restart_level)
	if _drain != null:
		_drain.visible = false
	_board.pour_started.connect(_on_pour_started)
	_board.board_updated.connect(_on_board_updated)
	_board.feed_resolved.connect(_on_feed_resolved)
	_retry_button.pressed.connect(_restart_level)
	_continue_button.pressed.connect(_on_continue_pressed)
	_UI.set_result_panel_visible(_result_panel, _result_dimmer, false)
	resized.connect(_on_stage_resized)
	get_viewport().size_changed.connect(_on_stage_resized)
	call_deferred("_fit_potion_stage")
	call_deferred("_start_level_async")


func _on_stage_resized() -> void:
	call_deferred("_fit_potion_stage")


func _start_level_async() -> void:
	_loading.begin_loading("Warming the vats...")
	_apply_level_config()
	_round_active = true
	_score = 0
	_time_left = LEVEL_SECONDS
	_clock_running = false
	_fed_this_level = 0
	_result_panel.visible = false
	_UI.set_result_panel_visible(_result_panel, _result_dimmer, false)
	_hud.start_round()
	_hud.set_time_left(_time_left)
	_board.set_input_enabled(false)
	_board.reset_board(_present())
	_fill_empty_bottles()
	_update_hud()
	await _loading.finish_loading()
	_board.set_input_enabled(true)
	_clock_running = true


func _process(delta: float) -> void:
	if not _clock_running or not _round_active:
		return
	_time_left = maxf(0.0, _time_left - delta)
	_hud.set_time_left(_time_left)
	if _time_left <= 0.0:
		_on_time_up()


func _on_time_up() -> void:
	_clock_running = false
	_round_active = false
	_board.set_input_enabled(false)
	_hud.stop_timer()
	var new_high_score := GameState.record_potion_pipes_run(_level, _score)
	_result_label.text = _UI.with_high_score_headline(
		"Time's up!\nScore: %d\nBest: %d\n+%d gold" % [
			_score,
			GameState.potion_pipes_best_score,
			GameState.gold_for_score(_score),
		],
		new_high_score
	)
	_UI.set_result_panel_visible(_result_panel, _result_dimmer, true)


func _apply_level_config() -> void:
	var level := GameState.current_level
	var config: PotionPipesConfig = level.potion_pipes_config if level != null else null
	_level = 1
	if config != null:
		_level = maxi(1, config.starting_level)


func _present() -> int:
	if _level <= 10:
		return 1
	if _level <= 20:
		return 2
	return 3


func _needed() -> int:
	return BOTTLES_PER_ROUND


func _mix_depth() -> int:
	if _level <= 5:
		return 1
	if _level <= 15:
		return 2
	return 3


func _fill_empty_bottles() -> void:
	for cell in _board.sink_cells():
		if cell.bottle_color == PotionPipeCell.C_NONE:
			cell.set_bottle(PotionPipesBoard.random_bottle_color(_rng, _mix_depth()))
	_board.ensure_colors_solvable()
	_board.recolor()
	_update_cauldron_liquid()


func _on_pour_started(batch: Dictionary) -> void:
	var feeds: Array = batch.get("feeds", [])
	for feed_v in feeds:
		var feed: Dictionary = feed_v
		var juice := int(feed.get("juice", PotionPipeCell.C_NONE))
		if bool(feed.get("match", false)) and _liquid != null:
			_liquid.visible = true
			_liquid.modulate = PotionPipeCell.color_for_mask(juice)
	_place_cauldron(true)


func _on_board_updated() -> void:
	_place_cauldron(true)


func _on_feed_resolved(batch: Dictionary) -> void:
	if not _round_active:
		return
	var feeds: Array = batch.get("feeds", [])
	var gained := 0
	for feed_v in feeds:
		var feed: Dictionary = feed_v
		var pipes := int(feed.get("pipes", 0))
		var per := 2 if bool(feed.get("match", false)) else 1
		gained += pipes * per
		gained += int(feed.get("fruit", 0))
		_fed_this_level += 1
	if bool(batch.get("used_all", false)):
		gained += 50
	_score += maxi(0, gained)
	if _fed_this_level >= _needed():
		_advance_level()
	else:
		_fill_empty_bottles()
	_update_hud()


func _advance_level() -> void:
	_level += 1
	_fed_this_level = 0
	_time_left += LEVEL_SECONDS
	_hud.set_time_left(_time_left)
	_board.set_sink_layout(_present())
	_fill_empty_bottles()


func _restart_level() -> void:
	_UI.set_result_panel_visible(_result_panel, _result_dimmer, false)
	_start_level_async()


## Leaving mid-run still pays out (MiniGamePlayHud calls this on exit).
func settle_run() -> void:
	if not _round_active:
		return
	_round_active = false
	_clock_running = false
	GameState.record_potion_pipes_run(_level, _score)


func _on_continue_pressed() -> void:
	SceneManager.go_to_adventure_menu()


func _update_hud() -> void:
	_hud.set_score(_score)
	_update_cauldron_liquid()


func _update_cauldron_liquid() -> void:
	if _liquid == null:
		return
	var requested := _requested_bottle_color()
	if requested == PotionPipeCell.C_NONE:
		_liquid.visible = false
		return
	_liquid.visible = true
	_liquid.modulate = PotionPipeCell.color_for_mask(requested)


func _requested_bottle_color() -> int:
	if _board == null:
		return PotionPipeCell.C_NONE
	for cell in _board.sink_cells():
		if cell != null and cell.bottle_color != PotionPipeCell.C_NONE:
			return cell.bottle_color
	return PotionPipeCell.C_NONE


## The stage art fills the screen above the hotbar.
func _stage_size() -> Vector2:
	return Vector2(size.x, size.y - float(_UI.chrome_bottom_inset(get_viewport())))


func _fit_potion_stage() -> void:
	if _margin == null:
		return
	var view := _stage_size()
	if view.x < 8.0 or view.y < 8.0:
		return
	var stage_bottom := view.y - size.y
	for art in [$Background, _cauldron, _liquid, $Curtains]:
		(art as Control).offset_bottom = stage_bottom
	var cover := maxf(view.x / ART_SIZE.x, view.y / ART_SIZE.y)
	var origin := (view - ART_SIZE * cover) * 0.5
	var left := origin.x + (CURTAIN_INNER_LEFT - CURTAIN_OVERLAP) * cover
	var right := view.x - (origin.x + (CURTAIN_INNER_RIGHT + CURTAIN_OVERLAP) * cover)
	var bottom := size.y - (origin.y + CAULDRON_TOP * cover)
	var top := float(_UI.hud_bar_top(get_viewport()) + _UI.PLAY_HUD_BAR_HEIGHT) + FUNNEL_TOP_GAP
	if _board_panel != null:
		var vbox := _board_panel.get_parent() as VBoxContainer
		if vbox != null:
			vbox.add_theme_constant_override("separation", 0)
	_margin.clip_contents = false
	_margin.add_theme_constant_override("margin_left", int(round(maxf(left, 0.0))))
	_margin.add_theme_constant_override("margin_right", int(round(maxf(right, 0.0))))
	_margin.add_theme_constant_override("margin_bottom", int(round(maxf(bottom, 8.0))))
	_margin.add_theme_constant_override("margin_top", int(round(maxf(top, 0.0))))
	_place_cauldron(false)


func _place_cauldron(animate: bool) -> void:
	var view := _stage_size()
	if view.x < 8.0 or view.y < 8.0:
		return
	var cover := maxf(view.x / ART_SIZE.x, view.y / ART_SIZE.y)
	var origin := (view - ART_SIZE * cover) * 0.5
	var rest_mouth := origin + CAULDRON_MOUTH * cover
	var dx := _requested_nozzle_x() - rest_mouth.x
	if is_equal_approx(dx, _cauldron_slide):
		_apply_cauldron_slide(dx)
		return
	if _cauldron_tween != null:
		_cauldron_tween.kill()
		_cauldron_tween = null
	if not animate:
		_apply_cauldron_slide(dx)
		return
	_cauldron_tween = create_tween()
	_cauldron_tween.tween_method(_apply_cauldron_slide, _cauldron_slide, dx, 0.28).set_trans(
		Tween.TRANS_SINE
	).set_ease(Tween.EASE_IN_OUT)


func _apply_cauldron_slide(dx: float) -> void:
	_cauldron_slide = dx
	if _cauldron != null:
		_cauldron.offset_left = dx
		_cauldron.offset_right = dx
	if _liquid != null:
		_liquid.offset_left = dx
		_liquid.offset_right = dx


func _requested_nozzle_x() -> float:
	var view := _stage_size()
	var cover := maxf(view.x / ART_SIZE.x, view.y / ART_SIZE.y)
	var origin := (view - ART_SIZE * cover) * 0.5
	var rest_x := (origin + CAULDRON_MOUTH * cover).x
	if _board == null:
		return rest_x
	var sum := 0.0
	var count := 0
	for cell in _board.sink_cells():
		if cell == null:
			continue
		if cell.color_mask != PotionPipeCell.C_NONE:
			return _cell_center_x(cell)
		if cell.bottle_color != PotionPipeCell.C_NONE:
			sum += _cell_center_x(cell)
			count += 1
	if count == 0:
		return rest_x
	return sum / float(count)


func _cell_center_x(cell: PotionPipeCell) -> float:
	return (
		get_global_transform().affine_inverse()
		* (cell.get_global_transform() * Vector2(cell.size.x * 0.5, cell.size.y * 0.5))
	).x


func _apply_ui_theme() -> void:
	var palette := _THEME.potion_pipes_palette()
	_UI.decorate_play_screen(self, palette)
	_UI.decorate_result_panel(_result_panel, palette)
	_UI.configure_play_chrome(self)
	if _board_panel != null:
		_board_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_fit_potion_stage()
