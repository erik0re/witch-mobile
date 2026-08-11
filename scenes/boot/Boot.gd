extends Node


func _ready() -> void:
	UiFontSettings.apply_to_tree(get_tree())
	if GameState.has_save():
		SceneManager.go_to_cottage()
	else:
		SceneManager.go_to_character_creation()
