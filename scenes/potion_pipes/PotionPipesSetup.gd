extends Control

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")

const PLAY_SCENE := "res://scenes/levels/potion_pipes.tscn"

@onready var _best_label: Label = %BestLabel


func _ready() -> void:
	_UI.decorate_setup_screen(self, _THEME.potion_pipes_palette())
	_refresh_best_label()


func _refresh_best_label() -> void:
	if _best_label == null:
		return
	if GameState.potion_pipes_best_score <= 0:
		_best_label.text = "Best run: none yet"
		return
	_best_label.text = "Best run: level %d · %d pts" % [
		GameState.potion_pipes_best_level,
		GameState.potion_pipes_best_score,
	]


func _on_back_pressed() -> void:
	SceneManager.go_to_world_map()


func _on_start_pressed() -> void:
	var config := PotionPipesConfig.new()
	config.starting_level = 1
	var level := LevelDefinition.new()
	level.id = "potion_pipes_run"
	level.display_name = "Potion Pipes"
	level.location_id = "mini_games"
	level.scene_path = PLAY_SCENE
	level.gold_reward = 0
	level.potion_pipes_config = config
	GameState.current_level = level
	SceneManager.go_to(PLAY_SCENE)
