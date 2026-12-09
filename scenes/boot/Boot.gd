extends Node
## One character per phone: load it straight into the cottage, or make one on
## first launch.


func _ready() -> void:
	UiFontSettings.apply_to_tree(get_tree())
	var slot_id := GameState.latest_save_slot_id()
	if not slot_id.is_empty() and GameState.load_slot(slot_id):
		SceneManager.go_to_cottage()
	else:
		SceneManager.go_to_character_creation()
