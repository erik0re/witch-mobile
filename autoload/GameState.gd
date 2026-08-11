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
## Legacy single-pet id (kept in sync with owned_pets[0]).
var pet_id: String = ""
## Owned companions: [{ "uid": String, "type": String, "name": String }, ...]
var owned_pets: Array[Dictionary] = []
var completed_level_ids: Array[String] = []
var bonus_claimed_location_ids: Array[String] = []
var bag_slots: Array[Dictionary] = []
## Placed décor / furniture: [{ uid, item_id, scene, x, y, decorations }, ...]
## Outdoor stumps omit scene (or use ""); interior beds set scene (e.g. home_interior).
var placed_decor: Array[Dictionary] = []
## Scenes that have applied default interior furniture (so pick-up stays empty).
var interior_furniture_ready: Array[String] = []
## One-shot: snap saved interior beds to the right-wall default tile.
var beds_right_wall_migrated: bool = false
## Hoe-tilled farm cells: "scene|x|y" -> true.
var farm_tilled: Dictionary = {}

var current_location: LocationDefinition = null
var current_level: LevelDefinition = null
var wolf_chase_endless_best_distance: int = 0
var wolf_chase_endless_best_score: int = 0
var broom_endless_best_obstacles: int = 0
var broom_endless_best_distance: int = 0
var broom_endless_best_score: int = 0
var witchy_wings_endless_best_distance: int = 0
## Witchy Wings hill texture fill method. See WitchyWingsTerrain.HillFillMode.
var witchy_wings_hill_fill_mode: int = 0
## Witchy Wings: always uses the cloud ride band.
var witchy_wings_cloud_ride_layer: bool = true
var lava_endless_best_floor: int = 0
var lava_endless_best_score: int = 0
var spell_seeker_best_scores: Dictionary = {}
var pending_spawn_tile: Vector2i = Vector2i(-1, -1)
var pending_spawn_facing: int = -1
## Return path after leaving a shop interior (hub scene + spawn tile).
var pending_return_hub: String = ""
var pending_return_spawn: Vector2i = Vector2i(-1, -1)
var pending_shop_name: String = ""
## Cottage exploration camera: 0=1x, 1=2x, 2=3x. Persists across forest scenes.
var cottage_camera_zoom_index: int = 1
## GameClock daily one-shots (device-local calendar day). Clock itself is not saved.
var schedule_daily_key: String = ""
var schedule_fired_ids: Array[String] = []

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


func set_pending_return(hub_path: String, spawn_tile: Vector2i) -> void:
	pending_return_hub = hub_path
	pending_return_spawn = spawn_tile


func consume_pending_return_hub() -> String:
	var hub := pending_return_hub
	pending_return_hub = ""
	return hub


func consume_pending_return_spawn() -> Vector2i:
	var tile := pending_return_spawn
	pending_return_spawn = Vector2i(-1, -1)
	return tile


func set_pending_shop_name(shop_name: String) -> void:
	pending_shop_name = shop_name


func consume_pending_shop_name() -> String:
	var n := pending_shop_name
	pending_shop_name = ""
	return n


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


func remove_item(item_id: String, amount: int) -> int:
	## Removes up to `amount`. Returns how many were actually removed.
	if item_id.is_empty() or amount <= 0:
		return 0
	ensure_bag_initialized()
	var remaining := amount
	var removed := 0
	for i in BAG_SLOT_COUNT:
		if remaining <= 0:
			break
		var slot := bag_slots[i]
		if str(slot.get("item_id", "")) != item_id:
			continue
		var quantity := int(slot.get("quantity", 0))
		if quantity <= 0:
			continue
		var take := mini(remaining, quantity)
		quantity -= take
		remaining -= take
		removed += take
		if quantity <= 0:
			bag_slots[i] = _empty_slot()
		else:
			bag_slots[i] = {"item_id": item_id, "quantity": quantity}
	if removed > 0:
		save()
	return removed


func count_item(item_id: String) -> int:
	if item_id.is_empty():
		return 0
	ensure_bag_initialized()
	var total := 0
	for slot in bag_slots:
		if str(slot.get("item_id", "")) == item_id:
			total += int(slot.get("quantity", 0))
	return total


func get_placed_decor() -> Array[Dictionary]:
	return placed_decor


func upsert_placed_decor(entry: Dictionary) -> void:
	var uid := str(entry.get("uid", ""))
	if uid.is_empty():
		return
	for i in placed_decor.size():
		if str(placed_decor[i].get("uid", "")) == uid:
			placed_decor[i] = entry.duplicate(true)
			save()
			return
	placed_decor.append(entry.duplicate(true))
	save()


func remove_placed_decor(uid: String) -> Dictionary:
	for i in placed_decor.size():
		if str(placed_decor[i].get("uid", "")) == uid:
			var entry: Dictionary = placed_decor[i].duplicate(true)
			placed_decor.remove_at(i)
			save()
			return entry
	return {}


func clear_placed_decor() -> void:
	placed_decor.clear()
	save()


func farm_till_key(scene_id: String, cell: Vector2i) -> String:
	return "%s|%d|%d" % [scene_id, cell.x, cell.y]


func get_farm_tilled_cells(scene_id: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var prefix := "%s|" % scene_id
	for key_v in farm_tilled.keys():
		var key := str(key_v)
		if not key.begins_with(prefix):
			continue
		var parts := key.split("|")
		if parts.size() < 3:
			continue
		out.append(Vector2i(int(parts[1]), int(parts[2])))
	return out


func has_farm_till(scene_id: String, cell: Vector2i) -> bool:
	return farm_tilled.has(farm_till_key(scene_id, cell))


func set_farm_till(scene_id: String, cell: Vector2i) -> void:
	if scene_id.is_empty():
		return
	farm_tilled[farm_till_key(scene_id, cell)] = true
	save()


func clear_farm_till(scene_id: String, cell: Vector2i) -> void:
	var key := farm_till_key(scene_id, cell)
	if farm_tilled.erase(key):
		save()


## One-time: move every saved interior bed to tile (12, 4) world space.
func migrate_interior_beds_right_wall_once() -> void:
	if beds_right_wall_migrated:
		return
	beds_right_wall_migrated = true
	const TILE := 16.0
	const BED_TILE := Vector2i(12, 4)
	var half := TILE * 0.5
	var pos := Vector2(float(BED_TILE.x) * TILE + half, float(BED_TILE.y) * TILE + half)
	for i in placed_decor.size():
		var entry: Dictionary = placed_decor[i]
		if str(entry.get("item_id", "")) != "decor_bed":
			continue
		if str(entry.get("scene", "")).is_empty():
			continue
		entry = entry.duplicate(true)
		entry["x"] = pos.x
		entry["y"] = pos.y
		placed_decor[i] = entry
	save()


func is_interior_furniture_ready(scene_id: String) -> bool:
	return interior_furniture_ready.has(scene_id)


func mark_interior_furniture_ready(scene_id: String) -> void:
	if scene_id.is_empty() or interior_furniture_ready.has(scene_id):
		return
	interior_furniture_ready.append(scene_id)
	save()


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


func _serialize_placed_decor() -> Array:
	var result: Array = []
	for entry in placed_decor:
		result.append({
			"uid": str(entry.get("uid", "")),
			"item_id": str(entry.get("item_id", "decor_stump")),
			"scene": str(entry.get("scene", "")),
			"x": float(entry.get("x", 0.0)),
			"y": float(entry.get("y", 0.0)),
			"decorations": (entry.get("decorations", {}) as Dictionary).duplicate(true),
		})
	return result


func _load_placed_decor(data: Variant) -> void:
	placed_decor.clear()
	if typeof(data) != TYPE_ARRAY:
		return
	for entry_v in data:
		if typeof(entry_v) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_v
		var uid := str(entry.get("uid", ""))
		if uid.is_empty():
			continue
		var decorations: Dictionary = {}
		var raw_decor: Variant = entry.get("decorations", {})
		if typeof(raw_decor) == TYPE_DICTIONARY:
			decorations = (raw_decor as Dictionary).duplicate(true)
		placed_decor.append({
			"uid": uid,
			"item_id": str(entry.get("item_id", "decor_stump")),
			"scene": str(entry.get("scene", "")),
			"x": float(entry.get("x", 0.0)),
			"y": float(entry.get("y", 0.0)),
			"decorations": decorations,
		})


func _serialize_interior_furniture_ready() -> Array:
	var result: Array = []
	for scene_id in interior_furniture_ready:
		result.append(str(scene_id))
	return result


func _load_interior_furniture_ready(data: Variant) -> void:
	interior_furniture_ready.clear()
	if typeof(data) != TYPE_ARRAY:
		return
	for entry_v in data:
		var scene_id := str(entry_v)
		if not scene_id.is_empty() and not interior_furniture_ready.has(scene_id):
			interior_furniture_ready.append(scene_id)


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
		changed = true
	var gold_earned := gold_for_distance_m(distance_m)
	if gold_earned > 0:
		gold += gold_earned
		changed = true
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
		changed = true
	var gold_earned := gold_for_distance_m(distance_m)
	if gold_earned > 0:
		gold += gold_earned
		changed = true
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
		changed = true
	var gold_earned := gold_for_wolf_chase_run(distance_m, run_score)
	if gold_earned > 0:
		gold += gold_earned
		changed = true
	if changed:
		save()
	return new_high_score


func gold_for_distance_m(distance_m: int) -> int:
	## 1 gold per 100 meters traveled (broom / witchy wings).
	return maxi(0, int(float(distance_m) / 100.0))


func gold_for_wolf_chase_distance_m(distance_m: int) -> int:
	## Wolf chase distance: 10 gold per 100 meters.
	return maxi(0, int(float(distance_m) / 100.0) * 10)


func gold_for_wolf_chase_run(distance_m: int, run_score: int) -> int:
	## Distance gold + 10% of match-3 score (rounded down).
	return gold_for_wolf_chase_distance_m(distance_m) + maxi(0, int(float(run_score) / 10.0))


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


func try_spend_gold(amount: int) -> bool:
	if amount < 0 or gold < amount:
		return false
	gold -= amount
	save()
	return true


func set_pet_id(id: String) -> void:
	## Legacy helper — prefer adopt_pet / trade_pet.
	pet_id = id.strip_edges()
	if pet_id.is_empty():
		owned_pets.clear()
	elif owned_pets.is_empty() and PetCatalog.is_valid(pet_id):
		owned_pets.append(_make_pet_entry(pet_id, PetCatalog.display_name(pet_id)))
	elif not owned_pets.is_empty():
		owned_pets[0]["type"] = pet_id
	_sync_legacy_pet_id()
	save()


func has_pet() -> bool:
	return not owned_pets.is_empty()


func pet_count() -> int:
	return owned_pets.size()


func get_owned_pets() -> Array[Dictionary]:
	return owned_pets.duplicate(true)


func next_adopt_price() -> int:
	return PetCatalog.adopt_price_for_slot(owned_pets.size())


func can_adopt_more() -> bool:
	return owned_pets.size() < PetCatalog.MAX_OWNED_PETS


func adopt_pet(pet_type: String, pet_name: String) -> bool:
	if not PetCatalog.is_valid(pet_type) or not can_adopt_more():
		return false
	var price := next_adopt_price()
	if price < 0 or not try_spend_gold(price):
		return false
	var cleaned := pet_name.strip_edges()
	if cleaned.is_empty():
		cleaned = PetCatalog.display_name(pet_type)
	owned_pets.append(_make_pet_entry(pet_type, cleaned))
	_sync_legacy_pet_id()
	save()
	return true


func trade_pet(uid: String, new_type: String, new_name: String) -> bool:
	if not PetCatalog.is_valid(new_type):
		return false
	var idx := _find_pet_index(uid)
	if idx < 0:
		return false
	if not try_spend_gold(PetCatalog.TRADE_FEE):
		return false
	var cleaned := new_name.strip_edges()
	if cleaned.is_empty():
		cleaned = PetCatalog.display_name(new_type)
	owned_pets[idx]["type"] = new_type
	owned_pets[idx]["name"] = cleaned
	_sync_legacy_pet_id()
	save()
	return true


func rename_pet(uid: String, new_name: String) -> bool:
	var cleaned := new_name.strip_edges()
	if cleaned.is_empty():
		return false
	var idx := _find_pet_index(uid)
	if idx < 0:
		return false
	owned_pets[idx]["name"] = cleaned
	save()
	return true


func get_pet_by_uid(uid: String) -> Dictionary:
	var idx := _find_pet_index(uid)
	if idx < 0:
		return {}
	return owned_pets[idx].duplicate(true)


func _make_pet_entry(pet_type: String, pet_name: String) -> Dictionary:
	return {
		"uid": "%s_%d" % [pet_type, Time.get_ticks_msec() + owned_pets.size()],
		"type": pet_type,
		"name": pet_name,
	}


func _find_pet_index(uid: String) -> int:
	for i in owned_pets.size():
		if str(owned_pets[i].get("uid", "")) == uid:
			return i
	return -1


func _sync_legacy_pet_id() -> void:
	if owned_pets.is_empty():
		pet_id = ""
	else:
		pet_id = str(owned_pets[0].get("type", ""))


func _load_owned_pets(data: Dictionary) -> void:
	owned_pets.clear()
	var raw: Variant = data.get("owned_pets", null)
	if typeof(raw) == TYPE_ARRAY:
		for entry in raw:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var pet_type := str(entry.get("type", ""))
			if not PetCatalog.is_valid(pet_type):
				continue
			var pet_name := str(entry.get("name", "")).strip_edges()
			if pet_name.is_empty():
				pet_name = PetCatalog.display_name(pet_type)
			var uid := str(entry.get("uid", "")).strip_edges()
			if uid.is_empty():
				uid = "%s_%d" % [pet_type, owned_pets.size()]
			owned_pets.append({"uid": uid, "type": pet_type, "name": pet_name})
			if owned_pets.size() >= PetCatalog.MAX_OWNED_PETS:
				break
	## Migrate legacy single pet_id.
	if owned_pets.is_empty():
		var legacy := str(data.get("pet_id", "")).strip_edges()
		if PetCatalog.is_valid(legacy):
			owned_pets.append(_make_pet_entry(legacy, PetCatalog.display_name(legacy)))
	_sync_legacy_pet_id()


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
		"owned_pets": owned_pets.duplicate(true),
		"completed_level_ids": completed_level_ids,
		"bonus_claimed_location_ids": bonus_claimed_location_ids,
		"bag_slots": _serialize_bag_slots(),
		"placed_decor": _serialize_placed_decor(),
		"interior_furniture_ready": _serialize_interior_furniture_ready(),
		"beds_right_wall_migrated": beds_right_wall_migrated,
		"farm_tilled": farm_tilled.duplicate(true),
		"wolf_chase_endless_best_distance": wolf_chase_endless_best_distance,
		"wolf_chase_endless_best_score": wolf_chase_endless_best_score,
		"broom_endless_best_obstacles": broom_endless_best_obstacles,
		"broom_endless_best_distance": broom_endless_best_distance,
		"broom_endless_best_score": broom_endless_best_score,
		"witchy_wings_endless_best_distance": witchy_wings_endless_best_distance,
		"witchy_wings_hill_fill_mode": witchy_wings_hill_fill_mode,
		"witchy_wings_cloud_ride_layer": witchy_wings_cloud_ride_layer,
		"lava_endless_best_floor": lava_endless_best_floor,
		"lava_endless_best_score": lava_endless_best_score,
		"spell_seeker_best_scores": spell_seeker_best_scores.duplicate(),
		"schedule_daily_key": schedule_daily_key,
		"schedule_fired_ids": schedule_fired_ids.duplicate(),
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
	_load_owned_pets(data)
	completed_level_ids.assign(data.get("completed_level_ids", []))
	bonus_claimed_location_ids.assign(data.get("bonus_claimed_location_ids", []))
	wolf_chase_endless_best_distance = int(data.get("wolf_chase_endless_best_distance", 0))
	wolf_chase_endless_best_score = int(data.get("wolf_chase_endless_best_score", 0))
	broom_endless_best_obstacles = int(data.get("broom_endless_best_obstacles", 0))
	broom_endless_best_distance = int(data.get("broom_endless_best_distance", 0))
	broom_endless_best_score = int(data.get("broom_endless_best_score", 0))
	witchy_wings_endless_best_distance = int(data.get("witchy_wings_endless_best_distance", 0))
	witchy_wings_hill_fill_mode = clampi(int(data.get("witchy_wings_hill_fill_mode", 0)), 0, 5)
	witchy_wings_cloud_ride_layer = true
	lava_endless_best_floor = int(data.get("lava_endless_best_floor", 0))
	lava_endless_best_score = int(data.get("lava_endless_best_score", 0))
	var saved_spell_scores: Variant = data.get("spell_seeker_best_scores", {})
	spell_seeker_best_scores = saved_spell_scores if typeof(saved_spell_scores) == TYPE_DICTIONARY else {}
	schedule_daily_key = str(data.get("schedule_daily_key", ""))
	schedule_fired_ids.clear()
	var fired_raw: Variant = data.get("schedule_fired_ids", [])
	if fired_raw is Array:
		for id in fired_raw:
			schedule_fired_ids.append(str(id))
	_load_bag_slots(data.get("bag_slots", []))
	_load_placed_decor(data.get("placed_decor", []))
	_load_interior_furniture_ready(data.get("interior_furniture_ready", []))
	beds_right_wall_migrated = bool(data.get("beds_right_wall_migrated", false))
	var farm_raw: Variant = data.get("farm_tilled", {})
	farm_tilled = farm_raw.duplicate(true) if typeof(farm_raw) == TYPE_DICTIONARY else {}
	migrate_interior_beds_right_wall_once()
