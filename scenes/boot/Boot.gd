extends Node

const _WITCH_FONT := preload("res://scripts/ui/WitchBitmapFont.gd")


func _ready() -> void:
	_WITCH_FONT.apply_project_default(get_tree())
	if GameState.has_save():
		SceneManager.go_to_cottage()
	else:
		SceneManager.go_to_character_creation()
