extends Control

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")

const FOREST_CHASE_SCENE := "res://scenes/levels/forest_wolf_chase.tscn"

@onready var _mushrooms_check: CheckButton = %MushroomsCheck
@onready var _brambles_check: CheckButton = %BramblesCheck
@onready var _refill_check: CheckButton = %RefillCheck
@onready var _spirit_orb_check: CheckButton = %SpiritOrbCheck
@onready var _wolf_turns_5_check: CheckButton = %WolfTurns5Check
@onready var _wolf_turns_6_check: CheckButton = %WolfTurns6Check
@onready var _best_label: Label = %BestLabel


func _ready() -> void:
	_UI.decorate_setup_screen(self, _THEME.wolf_palette())
	if _wolf_turns_5_check != null:
		_wolf_turns_5_check.toggled.connect(_on_wolf_turns_5_toggled)
	if _wolf_turns_6_check != null:
		_wolf_turns_6_check.toggled.connect(_on_wolf_turns_6_toggled)
	_refresh_best_label()


func _on_wolf_turns_5_toggled(pressed: bool) -> void:
	if pressed and _wolf_turns_6_check != null and _wolf_turns_6_check.button_pressed:
		_wolf_turns_6_check.set_pressed_no_signal(false)


func _on_wolf_turns_6_toggled(pressed: bool) -> void:
	if pressed and _wolf_turns_5_check != null and _wolf_turns_5_check.button_pressed:
		_wolf_turns_5_check.set_pressed_no_signal(false)


func _refresh_best_label() -> void:
	if _best_label == null:
		return
	if GameState.wolf_chase_endless_best_distance <= 0:
		_best_label.text = "Best run: none yet"
		return
	_best_label.text = "Best run: %dm · %d pts" % [
		GameState.wolf_chase_endless_best_distance,
		GameState.wolf_chase_endless_best_score,
	]


func _resolved_wolf_spawn_turn() -> int:
	if _wolf_turns_6_check != null and _wolf_turns_6_check.button_pressed:
		return 6
	if _wolf_turns_5_check != null and _wolf_turns_5_check.button_pressed:
		return 5
	return 4


func _on_back_pressed() -> void:
	SceneManager.go_to_world_map()


func _on_start_pressed() -> void:
	var config := WolfChaseConfig.new()
	config.endless_mode = true
	config.gem_type_count = 5 if (_spirit_orb_check != null and _spirit_orb_check.button_pressed) else 4
	config.mushrooms_enabled = _mushrooms_check.button_pressed
	config.brambles_enabled = _brambles_check.button_pressed
	config.gem_refill_enabled = _refill_check.button_pressed
	config.wolf_spawn_turn = _resolved_wolf_spawn_turn()
	config.endless_initial_width = 24
	config.endless_extend_chunk = 12

	var level := LevelDefinition.new()
	level.id = "forest_wolf_chase_endless"
	level.display_name = "Wolf Chase"
	level.location_id = "mini_games"
	level.challenge_index = 0
	level.scene_path = FOREST_CHASE_SCENE
	level.gold_reward = 0
	level.wolf_chase_config = config

	GameState.current_level = level
	SceneManager.go_to(FOREST_CHASE_SCENE)
