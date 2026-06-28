extends Node

const CHARACTER_CREATION := "res://scenes/character_creation/CharacterCreation.tscn"
const COTTAGE_HUB := "res://scenes/cottage/CottageHub.tscn"
const WORLD_MAP := "res://scenes/world_map/WorldMap.tscn"
const LOCATION_DETAIL := "res://scenes/location_detail/LocationDetail.tscn"


func go_to(path: String) -> void:
	get_tree().call_deferred("change_scene_to_file", path)


func go_to_character_creation() -> void:
	go_to(CHARACTER_CREATION)


func go_to_cottage() -> void:
	go_to(COTTAGE_HUB)


func go_to_world_map() -> void:
	go_to(WORLD_MAP)


func go_to_location_detail() -> void:
	go_to(LOCATION_DETAIL)


func go_to_level(level: LevelDefinition) -> void:
	if level == null or level.scene_path.is_empty():
		push_warning("SceneManager: missing level scene path.")
		return
	GameState.current_level = level
	go_to(level.scene_path)
