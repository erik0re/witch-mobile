extends Node

const CHARACTER_CREATION := "res://scenes/character_creation/CharacterCreation.tscn"
const COTTAGE_HUB := "res://scenes/cottage/CottageHub.tscn"
const WORLD_MAP := "res://scenes/world_map/WorldMap.tscn"
const LOCATION_DETAIL := "res://scenes/location_detail/LocationDetail.tscn"
const SPELL_SEEKER_SELECT := "res://scenes/spell_seeker/SpellSeekerSelect.tscn"
const BROOM_SELECT := "res://scenes/broom_flight/BroomSelect.tscn"
const WOLF_CHASE_SELECT := "res://scenes/match3/forest_chase/WolfChaseSelect.tscn"


func go_to(path: String) -> void:
	get_tree().paused = false
	get_tree().call_deferred("change_scene_to_file", path)


func go_to_character_creation() -> void:
	go_to(CHARACTER_CREATION)


func go_to_cottage() -> void:
	go_to(COTTAGE_HUB)


func go_to_world_map() -> void:
	go_to(WORLD_MAP)


func go_to_location_detail() -> void:
	go_to(LOCATION_DETAIL)


func go_to_spell_seeker_select() -> void:
	go_to(SPELL_SEEKER_SELECT)


func go_to_broom_select() -> void:
	go_to(BROOM_SELECT)


func go_to_wolf_chase_select() -> void:
	go_to(WOLF_CHASE_SELECT)


func go_to_level_selection() -> void:
	get_tree().paused = false
	var level := GameState.current_level
	if level != null and level.location_id == "spell_seeker_hub":
		go_to_spell_seeker_select()
	elif level != null and level.location_id == "broom_flight_hub":
		go_to_broom_select()
	elif level != null and level.location_id == "wolf_chase_hub":
		go_to_wolf_chase_select()
	else:
		go_to_world_map()


func go_to_level(level: LevelDefinition) -> void:
	if level == null or level.scene_path.is_empty():
		push_warning("SceneManager: missing level scene path.")
		return
	GameState.current_level = level
	go_to(level.scene_path)
