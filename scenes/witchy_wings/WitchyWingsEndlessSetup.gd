extends Control

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")

const PLAY_SCENE := "res://scenes/levels/witchy_wings.tscn"

@onready var _best_label: Label = %BestLabel


func _ready() -> void:
	_UI.decorate_setup_screen(self, _THEME.witchy_wings_palette())
	_refresh_best_label()


func _refresh_best_label() -> void:
	if _best_label == null:
		return
	if GameState.witchy_wings_endless_best_distance <= 0:
		_best_label.text = "Best flight: none yet"
		return
	_best_label.text = "Best flight: %dm" % GameState.witchy_wings_endless_best_distance


func _on_back_pressed() -> void:
	SceneManager.go_to_world_map()


func _on_start_pressed() -> void:
	# Cloud ride is the only mode now.
	GameState.witchy_wings_cloud_ride_layer = true
	GameState.save()
	var level := LevelDefinition.new()
	level.id = "witchy_wings_endless"
	level.display_name = "Witchy Wings"
	level.location_id = "mini_games"
	level.scene_path = PLAY_SCENE
	level.gold_reward = 0
	GameState.current_level = level
	SceneManager.go_to(PLAY_SCENE)
