extends Node

const SAVE_PATH := "user://save.json"
const BAG_ROWS := 10
const BAG_COLS := 6
const BAG_SLOT_COUNT := BAG_ROWS * BAG_COLS
const MAX_BAG_STACK := 999

var player_name: String = ""
var player_appearance: String = "default"
var character_customization: Dictionary = {}
var gold: int = 0
## Empty = no pet. Values: "toad", "crow", "cat".
var pet_id: String = ""
var completed_level_ids: Array[String] = []
var bonus_claimed_location_ids: Array[String] = []
var bag_slots: Array[Dictionary] = []

var current_location: LocationDefinition = null
var current_level: LevelDefinition = null
var wolf_chase_endless_best_distance: int = 0
var wolf_chase_endless_best_score: int = 0
var broom_endless_best_obstacles: int = 0
var broom_endless_best_distance: int = 0
var broom_endless_best_score: int = 0
var witchy_wings_endless_best_distance: int = 0
var lava_endless_best_floor: int = 0
var lava_endless_best_score: int = 0
var spell_seeker_best_scores: Dictionary = {}
var pending_spawn_tile: Vector2i = Vector2i(-1, -1)
var pending_spawn_facing: int = -1
## Cottage exploration camera: 0=Near, 1=Wide, 2=Wider. Persists across forest scenes.
var cottage_camera_zoom_index: int = 1

var _loaded := false


func _ready() -> void:
	load_save()
	ensure_bag_initialized()
	_preload_character_textures()


func set_pending_spawn(tile: Vector2i) -> void:
	pending_spawn_tile = tile


func consume_pending_spawn() -> Vector2i:
	var tile := pending_spawn_tile
	pending_spawn_tile = Vector2i(-1, -1)
	return tile


func set_pending_facing(facing: int) -> void:
	pending_spawn_facing = facing


func consume_pending_facing() -> int:
	var facing := pending_spawn_facing
	pending_spawn_facing = -1
	return facing


func ensure_bag_initialized() -> void:
	if bag_slots.size() == BAG_SLOT_COUNT:
		return
	bag_slots.clear()
	for _i in BAG_SLOT_COUNT:
		bag_slots.append(_empty_slot())


func get_bag_slot(index: int) -> Dictionary:
	ensure_bag_initialized()
	if index < 0 or index >= BAG_SLOT_COUNT:
		return _empty_slot()
	return bag_slots[index]


func count_used_bag_slots() -> int:
	ensure_bag_initialized()
	var used := 0
	for slot in bag_slots:
		if not _slot_is_empty(slot):
			used += 1
	return used


func remaining_bag_slots() -> int:
	return BAG_SLOT_COUNT - count_used_bag_slots()


func add_item(item_id: String, amount: int) -> int:
	if item_id.is_empty() or amount <= 0:
		return amount
	ensure_bag_initialized()
	var remaining := amount
	remaining = _stack_into_existing(item_id, remaining)
	remaining = _fill_empty_slots(item_id, remaining)
	if remaining != amount:
		save()
	return remaining


func _stack_into_existing(item_id: String, amount: int) -> int:
	var remaining := amount
	for i in BAG_SLOT_COUNT:
		var slot := bag_slots[i]
		if slot.get("item_id", "") != item_id:
			continue
		var quantity := int(slot.get("quantity", 0))
		if quantity <= 0 or quantity >= MAX_BAG_STACK:
			continue
		var room := MAX_BAG_STACK - quantity
		var added := mini(remaining, room)
		slot["quantity"] = quantity + added
		bag_slots[i] = slot
		remaining -= added
		if remaining <= 0:
			break
	return remaining


func _fill_empty_slots(item_id: String, amount: int) -> int:
	var remaining := amount
	while remaining > 0:
		var slot_index := _first_empty_slot_index()
		if slot_index < 0:
			break
		var added := mini(remaining, MAX_BAG_STACK)
		bag_slots[slot_index] = {"item_id": item_id, "quantity": added}
		remaining -= added
	return remaining


func _first_empty_slot_index() -> int:
	for i in BAG_SLOT_COUNT:
		if _slot_is_empty(bag_slots[i]):
			return i
	return -1


func _slot_is_empty(slot: Dictionary) -> bool:
	return slot.get("item_id", "").is_empty() or int(slot.get("quantity", 0)) <= 0


func _empty_slot() -> Dictionary:
	return {"item_id": "", "quantity": 0}


func _seed_starter_items_if_empty() -> void:
	if count_used_bag_slots() > 0:
		return
	bag_slots[0] = {"item_id": "wood", "quantity": 24}
	bag_slots[1] = {"item_id": "stone", "quantity": 8}


func _serialize_bag_slots() -> Array:
	ensure_bag_initialized()
	var result: Array = []
	for slot in bag_slots:
		result.append({
			"item_id": str(slot.get("item_id", "")),
			"quantity": int(slot.get("quantity", 0)),
		})
	return result


func _load_bag_slots(data: Variant) -> void:
	ensure_bag_initialized()
	if typeof(data) != TYPE_ARRAY:
		_seed_starter_items_if_empty()
		return
	var saved: Array = data
	for i in BAG_SLOT_COUNT:
		bag_slots[i] = _empty_slot()
	for i in mini(saved.size(), BAG_SLOT_COUNT):
		var entry: Variant = saved[i]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var slot: Dictionary = entry
		var item_id := str(slot.get("item_id", ""))
		var quantity := clampi(int(slot.get("quantity", 0)), 0, MAX_BAG_STACK)
		if item_id.is_empty() or quantity <= 0:
			continue
		bag_slots[i] = {"item_id": item_id, "quantity": quantity}
	_seed_starter_items_if_empty()


func has_save() -> bool:
	return player_name.strip_edges().length() > 0


func is_level_completed(level_id: String) -> bool:
	if level_id == "spell_seeker":
		return _is_spell_seeker_hub_complete()
	if level_id == "broom_flight":
		return _is_broom_flight_hub_complete()
	if level_id == "forest_wolf_chase":
		return _is_wolf_chase_hub_complete()
	return level_id in completed_level_ids


func _is_spell_seeker_hub_complete() -> bool:
	for sub_id in [
		"spell_seeker_xo",
		"spell_seeker_1234",
		"spell_seeker_prime",
		"spell_seeker_pi",
		"spell_seeker_alphabet",
	]:
		if sub_id not in completed_level_ids:
			return false
	return true


func _is_broom_flight_hub_complete() -> bool:
	return broom_endless_best_obstacles > 0 or "broom_flight" in completed_level_ids


func _is_wolf_chase_hub_complete() -> bool:
	return wolf_chase_endless_best_distance > 0 or "forest_wolf_chase" in completed_level_ids


func complete_level(level: LevelDefinition) -> void:
	if level == null or is_level_completed(level.id):
		return
	completed_level_ids.append(level.id)
	add_gold(level.gold_reward)
	save()


func record_lava_endless_run(floor_reached: int, run_score: int) -> bool:
	var new_high_score := run_score > lava_endless_best_score
	var changed := false
	if floor_reached > lava_endless_best_floor:
		lava_endless_best_floor = floor_reached
		changed = true
	if new_high_score:
		lava_endless_best_score = run_score
		changed = true
	if "whispering_woods_01" not in completed_level_ids:
		completed_level_ids.append("whispering_woods_01")
		add_gold(50)
		return new_high_score
	if changed:
		save()
	return new_high_score


func record_broom_endless_run(obstacles: int, distance_m: int, run_score: int) -> bool:
	var new_high_score := run_score > broom_endless_best_score
	var changed := false
	if obstacles > broom_endless_best_obstacles:
		broom_endless_best_obstacles = obstacles
		changed = true
	if distance_m > broom_endless_best_distance:
		broom_endless_best_distance = distance_m
		changed = true
	if new_high_score:
		broom_endless_best_score = run_score
		changed = true
	if "broom_flight" not in completed_level_ids:
		completed_level_ids.append("broom_flight")
		add_gold(75)
		return new_high_score
	if changed:
		save()
	return new_high_score


func record_witchy_wings_endless_run(distance_m: int) -> bool:
	var new_best := distance_m > witchy_wings_endless_best_distance
	var changed := false
	if new_best:
		witchy_wings_endless_best_distance = distance_m
		changed = true
	if "witchy_wings" not in completed_level_ids:
		completed_level_ids.append("witchy_wings")
		add_gold(50)
		return new_best
	if changed:
		save()
	return new_best


func record_wolf_chase_endless_run(distance_m: int, run_score: int) -> bool:
	var new_high_score := run_score > wolf_chase_endless_best_score
	var changed := false
	if distance_m > wolf_chase_endless_best_distance:
		wolf_chase_endless_best_distance = distance_m
		changed = true
	if new_high_score:
		wolf_chase_endless_best_score = run_score
		changed = true
	if "forest_wolf_chase" not in completed_level_ids:
		completed_level_ids.append("forest_wolf_chase")
		add_gold(100)
		return new_high_score
	if changed:
		save()
	return new_high_score


func get_spell_seeker_best_score(level_id: String) -> int:
	return int(spell_seeker_best_scores.get(level_id, 0))


func record_spell_seeker_run(level_id: String, run_score: int) -> bool:
	var best := get_spell_seeker_best_score(level_id)
	if run_score <= best:
		return false
	spell_seeker_best_scores[level_id] = run_score
	save()
	return true


func add_gold(amount: int) -> void:
	gold += amount
	save()


func set_pet_id(id: String) -> void:
	pet_id = id.strip_edges()
	save()


func has_pet() -> bool:
	return not pet_id.is_empty()


func set_player_name(new_name: String) -> void:
	var trimmed := new_name.strip_edges()
	if trimmed.is_empty():
		return
	player_name = trimmed
	save()


func get_character_appearance() -> CharacterAppearance:
	if character_customization.is_empty():
		return CharacterAppearance.defaults()
	return CharacterAppearance.from_dict(character_customization)


func set_character_appearance(appearance: CharacterAppearance) -> void:
	if appearance == null:
		return
	character_customization = appearance.to_dict()
	player_appearance = "custom"
	_preload_character_textures()
	save()


func _preload_character_textures() -> void:
	CharacterPartCatalog.preload_appearance(get_character_appearance())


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
		"character_customization": character_customization,
		"gold": gold,
		"pet_id": pet_id,
		"completed_level_ids": completed_level_ids,
		"bonus_claimed_location_ids": bonus_claimed_location_ids,
		"bag_slots": _serialize_bag_slots(),
		"wolf_chase_endless_best_distance": wolf_chase_endless_best_distance,
		"wolf_chase_endless_best_score": wolf_chase_endless_best_score,
		"broom_endless_best_obstacles": broom_endless_best_obstacles,
		"broom_endless_best_distance": broom_endless_best_distance,
		"broom_endless_best_score": broom_endless_best_score,
		"witchy_wings_endless_best_distance": witchy_wings_endless_best_distance,
		"lava_endless_best_floor": lava_endless_best_floor,
		"lava_endless_best_score": lava_endless_best_score,
		"spell_seeker_best_scores": spell_seeker_best_scores.duplicate(),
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
		ensure_bag_initialized()
		_seed_starter_items_if_empty()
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
	character_customization = CharacterAppearance.from_dict(
		data.get("character_customization", {})
	).to_dict()
	gold = int(data.get("gold", 0))
	pet_id = str(data.get("pet_id", ""))
	completed_level_ids.assign(data.get("completed_level_ids", []))
	bonus_claimed_location_ids.assign(data.get("bonus_claimed_location_ids", []))
	wolf_chase_endless_best_distance = int(data.get("wolf_chase_endless_best_distance", 0))
	wolf_chase_endless_best_score = int(data.get("wolf_chase_endless_best_score", 0))
	broom_endless_best_obstacles = int(data.get("broom_endless_best_obstacles", 0))
	broom_endless_best_distance = int(data.get("broom_endless_best_distance", 0))
	broom_endless_best_score = int(data.get("broom_endless_best_score", 0))
	witchy_wings_endless_best_distance = int(data.get("witchy_wings_endless_best_distance", 0))
	lava_endless_best_floor = int(data.get("lava_endless_best_floor", 0))
	lava_endless_best_score = int(data.get("lava_endless_best_score", 0))
	var saved_spell_scores: Variant = data.get("spell_seeker_best_scores", {})
	spell_seeker_best_scores = saved_spell_scores if typeof(saved_spell_scores) == TYPE_DICTIONARY else {}
	_load_bag_slots(data.get("bag_slots", []))
