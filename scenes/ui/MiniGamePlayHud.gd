class_name MiniGamePlayHud
extends CanvasLayer
## Shared mini-game chrome: two boxes at the top (this run's score, the game's
## high score) and the hotbar + home menu at the bottom.
## Leaving the scene (hotbar travel, Adventure) settles the run through the
## host's `settle_run()`, so a run cut short still pays out.

signal restart_pressed

enum Game { WOLF_CHASE, BROOM_FLIGHT, SPELL_SEEKER, WITCHY_WINGS, POTION_PIPES, JELLY_BLOBS, MAGIC_POP, WISH_MAKER }

## Above the result overlays (90) so the hotbar always shows.
const HOTBAR_LAYER := 95
const HOTBAR_OPEN_LAYER := 96
const PROFILE_LAYER := 97
const BOX_SCALE := 3
const BOX_MIN_WIDTH := 136.0
## Narrower boxes once a game adds the Time box, so three fit across.
const BOX_MIN_WIDTH_WITH_TIME := 100.0
const LOW_TIME_SECONDS := 10.0
const LOW_TIME_COLOR := Color(0.75, 0.18, 0.14)

@export var game: Game = Game.WOLF_CHASE

var score: int = 0
var moves: int = 0
var distance_meters: int = 0
var _elapsed_seconds: float = 0.0
var _running := false
var _score_label: Label
var _best_label: Label
var _time_label: Label
var _hotbar: Hotbar
var _home_menu: HomeMenuOverlay
var _profile_menu: PlayerProfileMenu
var _menu_paused := false
## Character or Settings was opened from the home menu, so Back returns there.
var _profile_from_menu := false


func _ready() -> void:
	layer = 94
	process_mode = Node.PROCESS_MODE_ALWAYS
	var row := get_node("HudRoot/BoxRow") as HBoxContainer
	_score_label = _add_box(row, "ScoreBox", _make_caption("Score"))
	_best_label = _add_box(row, "BestBox", _make_caption("Best"))
	_add_hotbar()
	_refresh_boxes()
	get_viewport().size_changed.connect(_on_viewport_resized)
	call_deferred("_apply_layout")


func _exit_tree() -> void:
	if _menu_paused:
		get_tree().paused = false
		_menu_paused = false
	var host := get_parent()
	if host != null and host.has_method("settle_run"):
		host.call("settle_run")


func _make_caption(text: String) -> Label:
	var caption := Label.new()
	caption.text = text
	_style_box_label(caption)
	caption.add_theme_font_size_override("font_size", 16)
	return caption


func _add_box(row: HBoxContainer, box_name: String, lead: Control) -> Label:
	var box := PanelContainer.new()
	box.name = box_name
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size = Vector2(BOX_MIN_WIDTH, MiniGameUi.PLAY_HUD_BAR_HEIGHT)
	box.add_theme_stylebox_override("panel", ForestTopHud.gold_counter_style(BOX_SCALE))
	row.add_child(box)
	var inner := HBoxContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_theme_constant_override("separation", 6)
	box.add_child(inner)
	lead.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inner.add_child(lead)
	var value := Label.new()
	value.name = "Value"
	value.text = "0"
	_style_box_label(value)
	inner.add_child(value)
	return value


func _style_box_label(label: Label) -> void:
	ForestTopHud.style_cream_label(label)
	label.add_theme_color_override("font_color", ForestTopHud.GOLD_COUNTER_INK)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _add_hotbar() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HotbarCanvas"
	canvas.layer = HOTBAR_LAYER
	add_child(canvas)
	var bar := ForestTopHud.add_hotbar(canvas)
	_hotbar = bar["hotbar"] as Hotbar
	_home_menu = bar["home_menu"] as HomeMenuOverlay
	_home_menu.open_layer = HOTBAR_OPEN_LAYER
	_hotbar.button_pressed.connect(_on_hotbar_button_pressed)
	_home_menu.button_pressed.connect(_on_home_button_activated)
	var profile_canvas := CanvasLayer.new()
	profile_canvas.name = "ProfileCanvas"
	profile_canvas.layer = PROFILE_LAYER
	add_child(profile_canvas)
	_profile_menu = (load(ForestTopHud.PROFILE_MENU_PATH) as PackedScene).instantiate() as PlayerProfileMenu
	_profile_menu.name = "PlayerProfileMenu"
	profile_canvas.add_child(_profile_menu)
	_profile_menu.back_requested.connect(_on_profile_back_requested)


func get_hotbar() -> Hotbar:
	return _hotbar


func get_home_menu() -> HomeMenuOverlay:
	return _home_menu


func _on_hotbar_button_pressed(id: StringName) -> void:
	if id == Hotbar.HOME_ID:
		_home_menu.toggle()
	elif _home_menu.has_list(id):
		if RenownUnlocks.place_level(id) > GameState.get_renown_level():
			return
		if _home_menu.is_showing_list(id):
			_home_menu.close()
		else:
			_home_menu.open_list(id, true)
	else:
		_on_home_button_activated(id)


## A home menu / hotbar button that leads somewhere (not home or a list page).
func _on_home_button_activated(id: StringName) -> void:
	match id:
		HomeButtonCatalog.CHARACTER:
			_profile_from_menu = _home_menu.is_showing_menu()
			_home_menu.close()
			_profile_menu.open_character()
			return
		HomeButtonCatalog.SETTINGS:
			_profile_from_menu = _home_menu.is_showing_menu()
			_home_menu.close()
			_profile_menu.open_settings()
			return
	var scene := HomeButtonCatalog.scene_for(id)
	if scene.is_empty() or RenownUnlocks.place_level(id) > GameState.get_renown_level():
		return
	_home_menu.close()
	SceneManager.go_to(scene)


func _on_profile_back_requested() -> void:
	_profile_menu.close_menu()
	if _profile_from_menu:
		_home_menu.open()
	_profile_from_menu = false


func _on_viewport_resized() -> void:
	_apply_layout()


func _apply_layout() -> void:
	MiniGameUi.apply_play_hud_layout(self)


func _process(delta: float) -> void:
	## Open menus pause the game under them.
	var menu_open := _home_menu.is_open() or _profile_menu.is_open()
	if menu_open != _menu_paused:
		_menu_paused = menu_open
		get_tree().paused = menu_open
	if _running and not get_tree().paused:
		_elapsed_seconds += delta


func start_round(_show_distance: bool = false) -> void:
	_elapsed_seconds = 0.0
	score = 0
	moves = 0
	distance_meters = 0
	_running = true
	_refresh_boxes()


func set_distance_meters(meters: int) -> void:
	distance_meters = maxi(0, meters)
	_refresh_boxes()


func set_score(value: int) -> void:
	score = maxi(0, value)
	_refresh_boxes()


func add_score(points: int) -> void:
	set_score(score + points)


## Countdown games (Potion Pipes, Spell Seeker): the first call adds a Time box before Score.
func set_time_left(seconds: float) -> void:
	if _time_label == null:
		var row := get_node("HudRoot/BoxRow") as HBoxContainer
		_time_label = _add_box(row, "TimeBox", _make_caption("Time"))
		row.move_child(row.get_node("TimeBox"), 0)
		row.add_theme_constant_override("separation", 6)
		for box in row.get_children():
			(box as Control).custom_minimum_size.x = BOX_MIN_WIDTH_WITH_TIME
	var total := ceili(seconds)
	_time_label.text = "%d:%02d" % [int(float(total) / 60.0), total % 60]
	var low := seconds <= LOW_TIME_SECONDS
	_time_label.add_theme_color_override("font_color", LOW_TIME_COLOR if low else ForestTopHud.GOLD_COUNTER_INK)


func add_move() -> void:
	moves += 1


func stop_timer() -> void:
	_running = false


func is_running() -> bool:
	return _running


func get_elapsed_display() -> String:
	var total_seconds: int = maxi(0, int(floor(_elapsed_seconds)))
	return "%d:%02d" % [int(float(total_seconds) / 60.0), total_seconds % 60]


func request_restart() -> void:
	restart_pressed.emit()


## Wolf Chase, Broom, and Witchy Wings score the distance travelled, in meters.
func _scores_distance() -> bool:
	return game == Game.WOLF_CHASE or game == Game.BROOM_FLIGHT or game == Game.WITCHY_WINGS


func current_score() -> int:
	return distance_meters if _scores_distance() else score


## Saved best, or this run's score once it beats it.
func high_score() -> int:
	var saved := 0
	match game:
		Game.WOLF_CHASE:
			saved = GameState.wolf_chase_endless_best_distance
		Game.BROOM_FLIGHT:
			saved = GameState.broom_endless_best_distance
		Game.WITCHY_WINGS:
			saved = GameState.witchy_wings_endless_best_distance
		Game.POTION_PIPES:
			saved = GameState.potion_pipes_best_score
		Game.JELLY_BLOBS:
			saved = GameState.jelly_blobs_best_score
		Game.MAGIC_POP:
			saved = GameState.magic_pop_best_score
		Game.WISH_MAKER:
			saved = GameState.wish_maker_best_score
		Game.SPELL_SEEKER:
			var level := GameState.current_level
			saved = GameState.get_spell_seeker_best_score(level.id if level != null else "spell_seeker_prime")
	return maxi(saved, current_score())


func _refresh_boxes() -> void:
	if _score_label == null:
		return
	var unit := "m" if _scores_distance() else ""
	_score_label.text = str(current_score()) + unit
	_best_label.text = str(high_score()) + unit
