extends Node

const SAVE_PATH := "user://save.json"

var player_name: String = ""
var player_appearance: String = "default"
var gold: int = 0
var completed_level_ids: Array[String] = []
var bonus_claimed_location_ids: Array[String] = []

var current_location: LocationDefinition = null
var current_level: LevelDefinition = null

var _loaded := false


func _ready() -> void:
	load_save()


func has_save() -> bool:
	return player_name.strip_edges().length() > 0


func is_level_completed(level_id: String) -> bool:
	return level_id in completed_level_ids


func complete_level(level: LevelDefinition) -> void:
	if level == null or is_level_completed(level.id):
		return
	completed_level_ids.append(level.id)
	add_gold(level.gold_reward)
	save()


func add_gold(amount: int) -> void:
	gold += amount
	save()


func is_location_fully_cleared(location: LocationDefinition) -> bool:
	if location == null:
		return false
	for challenge in location.challenges:
		if not is_level_completed(challenge.id):
			return false
	return true


func can_claim_location_bonus(location: LocationDefinition) -> bool:
	return (
		is_location_fully_cleared(location)
		and location.id not in bonus_claimed_location_ids
	)


func claim_location_bonus(location: LocationDefinition) -> int:
	if not can_claim_location_bonus(location):
		return 0
	bonus_claimed_location_ids.append(location.id)
	add_gold(location.completion_bonus_gold)
	return location.completion_bonus_gold


func save() -> void:
	var data := {
		"player_name": player_name,
		"player_appearance": player_appearance,
		"gold": gold,
		"completed_level_ids": completed_level_ids,
		"bonus_claimed_location_ids": bonus_claimed_location_ids,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()


func load_save() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	player_name = str(data.get("player_name", ""))
	player_appearance = str(data.get("player_appearance", "default"))
	gold = int(data.get("gold", 0))
	completed_level_ids.assign(data.get("completed_level_ids", []))
	bonus_claimed_location_ids.assign(data.get("bonus_claimed_location_ids", []))
