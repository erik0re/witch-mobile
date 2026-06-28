extends Node


func _ready() -> void:
	if GameState.has_save():
		SceneManager.go_to_cottage()
	else:
		SceneManager.go_to_character_creation()
