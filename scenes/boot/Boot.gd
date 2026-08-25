extends Node


func _ready() -> void:
	UiFontSettings.apply_to_tree(get_tree())
	SceneManager.go_to_save_select()
