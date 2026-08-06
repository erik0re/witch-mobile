extends Control

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")

const LAVA_LEVEL_SCENE := "res://scenes/levels/whispering_woods_01.tscn"

@onready var _pour_option: OptionButton = %PourOption
@onready var _drain_option: OptionButton = %DrainOption
@onready var _signs_option: OptionButton = %SignsOption
@onready var _best_label: Label = %BestLabel


func _ready() -> void:
	_UI.decorate_setup_screen(self, _THEME.lava_palette())
	_signs_option.add_item("4 forest signs", 4)
	_signs_option.add_item("5 signs (+ spirit orb)", 5)
	_signs_option.select(1)
	_pour_option.add_item("Slow pour", 0)
	_pour_option.add_item("Normal pour", 1)
	_pour_option.add_item("Fast pour", 2)
	_pour_option.select(1)
	_drain_option.add_item("Slow drain", 0)
	_drain_option.add_item("Normal drain", 1)
	_drain_option.add_item("Fast drain", 2)
	_drain_option.select(1)
	_refresh_best_label()


func _refresh_best_label() -> void:
	if _best_label == null:
		return
	if GameState.lava_endless_best_floor <= 0:
		_best_label.text = "Best run: none yet"
		return
	_best_label.text = "Best run: floor %d · %d pts" % [
		GameState.lava_endless_best_floor,
		GameState.lava_endless_best_score,
	]


func _pour_settings() -> Dictionary:
	match _pour_option.selected:
		0:
			return {"ticks": 12, "interval": 0.44}
		2:
			return {"ticks": 18, "interval": 0.32}
		_:
			return {"ticks": 15, "interval": 0.38}


func _drain_interval() -> float:
	match _drain_option.selected:
		0:
			return 0.14
		2:
			return 0.05
		_:
			return 0.08


func _on_back_pressed() -> void:
	SceneManager.go_to_world_map()


func _on_start_pressed() -> void:
	var pour := _pour_settings()
	var config := LavaConfig.new()
	config.endless_mode = true
	config.gem_type_count = int(_signs_option.get_item_id(_signs_option.selected))
	config.pour_ticks_per_move = pour.ticks
	config.pour_interval = pour.interval
	config.drain_interval = _drain_interval()

	var level := LevelDefinition.new()
	level.id = "lava_endless"
	level.display_name = "Lava Descent"
	level.location_id = "mini_games"
	level.scene_path = LAVA_LEVEL_SCENE
	level.gold_reward = 0
	level.lava_config = config

	GameState.current_level = level
	SceneManager.go_to(LAVA_LEVEL_SCENE)
