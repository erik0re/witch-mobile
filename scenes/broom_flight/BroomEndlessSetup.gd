extends Control

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")

const BROOM_FLIGHT_SCENE := "res://scenes/levels/broom_flight.tscn"
const BROOM_CONFIG_PATHS: Array[String] = [
	"res://data/broom_configs/broom_01.tres",
	"res://data/broom_configs/broom_02.tres",
]
const BROOM_LABELS: Array[String] = ["Broom 1", "Broom 2"]

@onready var _gap_check: CheckButton = %GapCheck
@onready var _ceiling_check: CheckButton = %CeilingCheck
@onready var _tall_check: CheckButton = %TallCheck
@onready var _best_label: Label = %BestLabel

var _broom_configs: Array[BroomConfig] = []
var _broom_buttons: Array[Button] = []
var _selected_broom_index := 0


func _ready() -> void:
	_UI.decorate_setup_screen(self, _THEME.broom_palette())
	for path in BROOM_CONFIG_PATHS:
		var config := load(path) as BroomConfig
		if config != null:
			_broom_configs.append(config)
	_build_broom_picker()
	_gap_check.button_pressed = true
	_ceiling_check.button_pressed = true
	_tall_check.button_pressed = true
	_refresh_best_label()


func _build_broom_picker() -> void:
	var row := get_node_or_null("%BroomRow") as HBoxContainer
	if row == null:
		return
	for i in _broom_configs.size():
		var button := Button.new()
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(0, 54)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.size_flags_stretch_ratio = 1.0
		button.text = _broom_button_text(i)
		button.pressed.connect(_on_broom_selected.bind(i))
		row.add_child(button)
		_broom_buttons.append(button)
	_update_broom_selection()


func _broom_button_text(index: int) -> String:
	var label := BROOM_LABELS[index] if index < BROOM_LABELS.size() else "Broom"
	return "%s\n%s" % [label, _broom_feel_summary(_broom_configs[index])]


func _broom_feel_summary(config: BroomConfig) -> String:
	if config == null:
		return "Classic"
	if is_equal_approx(config.gravity, 880.0):
		return "Floaty lift"
	if is_equal_approx(config.gravity, 1045.0):
		return "Softer glide"
	return "Balanced"


func _on_broom_selected(index: int) -> void:
	_selected_broom_index = index
	_update_broom_selection()


func _update_broom_selection() -> void:
	for i in _broom_buttons.size():
		_broom_buttons[i].button_pressed = i == _selected_broom_index


func _refresh_best_label() -> void:
	if _best_label == null:
		return
	if GameState.broom_endless_best_obstacles <= 0:
		_best_label.text = "Best run: none yet"
		return
	_best_label.text = "Best run: %dm · %d obstacles · %d pts" % [
		GameState.broom_endless_best_distance,
		GameState.broom_endless_best_obstacles,
		GameState.broom_endless_best_score,
	]


func _on_back_pressed() -> void:
	SceneManager.go_to_world_map()


func _on_start_pressed() -> void:
	var config := BroomConfig.new()
	if _selected_broom_index < _broom_configs.size():
		var base := _broom_configs[_selected_broom_index]
		config.gravity = base.gravity
		config.flap_velocity = base.flap_velocity
		config.max_fall_speed = base.max_fall_speed
		config.forward_speed = base.forward_speed
	config.endless_mode = true
	config.endless_initial_obstacles = 12
	config.endless_extend_chunk = 6
	config.gap_obstacles_enabled = _gap_check.button_pressed
	config.ceiling_obstacles_enabled = _ceiling_check.button_pressed
	config.tall_obstacles_enabled = _tall_check.button_pressed

	var level := LevelDefinition.new()
	level.id = "broom_flight_endless"
	level.display_name = "Broom Flight"
	level.location_id = "mini_games"
	level.scene_path = BROOM_FLIGHT_SCENE
	level.gold_reward = 0
	level.broom_config = config

	GameState.current_level = level
	SceneManager.go_to(BROOM_FLIGHT_SCENE)
