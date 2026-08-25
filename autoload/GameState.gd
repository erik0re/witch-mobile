extends Node

const SAVE_PATH := "user://save.json"
const SAVE_TMP_PATH := "user://save.json.tmp"
const SAVES_DIR := "user://saves"
const SAVES_INDEX_PATH := "user://saves/index.json"
const AUTOSAVE_SECONDS := 60.0
const BAG_ROWS := 15
const BAG_COLS := 4
const BAG_SLOT_COUNT := BAG_ROWS * BAG_COLS
const MAX_BAG_STACK := 999

var player_name: String = ""
var player_appearance: String = "default"
var character_customization: Dictionary = {}
var gold: int = 0
## Legacy single-pet id (kept in sync with owned_pets[0]).
var pet_id: String = ""
## Owned companions: [{ "uid": String, "type": String, "name": String, "hat": String }, ...]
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
var potion_pipes_best_level: int = 0
var potion_pipes_best_score: int = 0
var spell_seeker_best_scores: Dictionary = {}
var pending_spawn_tile: Vector2i = Vector2i(-1, -1)
var pending_spawn_facing: int = -1
## Return path after leaving a shop interior (hub scene + spawn tile).
var pending_return_hub: String = ""
var pending_return_spawn: Vector2i = Vector2i(-1, -1)
var pending_shop_name: String = ""
## DoorLink currently in use (so shared shop interiors know which end to return through).
var active_door_link_id: String = ""
## After arriving or tapping Stay, ignore the zone until the player walks out.
var door_ignore_until_exit: bool = false
## Cottage exploration camera: 0=1x, 1=2x, 2=3x. Persists across forest scenes.
var cottage_camera_zoom_index: int = 1
## Settings cheat: shops, pets, and other buys cost 0 gold.
var everything_free: bool = false
## GameClock daily one-shots (device-local calendar day). Clock itself is not saved.
var schedule_daily_key: String = ""
var schedule_fired_ids: Array[String] = []

var _loaded := false
var active_slot_id: String = ""
var _in_session := false
var _autosave_elapsed := 0.0
var _slot_index: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_saves_dir()
	_load_slot_index()
	_migrate_legacy_save()
	ensure_bag_initialized()
	_purge_legacy_bag_filler()


func _process(delta: float) -> void:
	if not _in_session or active_slot_id.is_empty():
		return
	_autosave_elapsed += delta
	if _autosave_elapsed < AUTOSAVE_SECONDS:
		return
	_autosave_elapsed = 0.0
	save()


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
	const TILE := TileMath.TILE_PX_F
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
	## Legacy wood/stone seeds removed — bag starts empty (or from save).
	pass


func _purge_legacy_bag_filler() -> void:
	## Drop old placeholder wood/stone stacks from early satchel seeds.
	ensure_bag_initialized()
	for i in BAG_SLOT_COUNT:
		var slot := bag_slots[i]
		var item_id := str(slot.get("item_id", ""))
		if item_id == "wood" or item_id == "stone":
			bag_slots[i] = _empty_slot()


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
		_purge_legacy_bag_filler()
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
	_purge_legacy_bag_filler()


func has_save() -> bool:
	return not list_save_slots().is_empty()


func is_in_session() -> bool:
	return _in_session and not active_slot_id.is_empty()


func list_save_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in _slot_index:
		out.append(entry.duplicate(true))
	return out


func load_slot(slot_id: String) -> bool:
	var path := _slot_path(slot_id)
	var data := _read_json_dict(path)
	if data.is_empty():
		return false
	_reset_game_data()
	_apply_save_data(data)
	active_slot_id = slot_id
	_in_session = true
	_autosave_elapsed = 0.0
	ensure_bag_initialized()
	_purge_legacy_bag_filler()
	_preload_character_textures()
	return true


func create_new_slot(p_name: String, appearance: CharacterAppearance) -> String:
	var cleaned := p_name.strip_edges()
	if cleaned.is_empty():
		cleaned = "Witch"
	_reset_game_data()
	active_slot_id = "slot_%d_%d" % [int(Time.get_unix_time_from_system()), Time.get_ticks_msec()]
	player_name = cleaned
	if appearance != null:
		character_customization = appearance.to_dict()
		player_appearance = "custom"
	ensure_bag_initialized()
	_seed_starter_items_if_empty()
	_purge_legacy_bag_filler()
	_preload_character_textures()
	_in_session = true
	_autosave_elapsed = 0.0
	_index_upsert_active()
	save()
	return active_slot_id


func save_and_return_to_title() -> void:
	if _in_session:
		save()
	_in_session = false
	active_slot_id = ""
	_autosave_elapsed = 0.0
	_reset_game_data()
	ensure_bag_initialized()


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


func award_current_level_gold_if_needed() -> void:
	var level := current_level
	if level == null or level.gold_reward <= 0:
		return
	complete_level(level)


func record_potion_pipes_run(level_reached: int, run_score: int) -> bool:
	var new_high_score := run_score > potion_pipes_best_score
	var changed := false
	if level_reached > potion_pipes_best_level:
		potion_pipes_best_level = level_reached
		changed = true
	if new_high_score:
		potion_pipes_best_score = run_score
		changed = true
	if "potion_pipes" not in completed_level_ids:
		completed_level_ids.append("potion_pipes")
		add_gold(50)
		return new_high_score
	if changed:
		save()
	return new_high_score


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


func buy_price(amount: int) -> int:
	if amount < 0:
		return amount
	if everything_free:
		return 0
	return amount


func try_spend_gold(amount: int) -> bool:
	var cost := buy_price(amount)
	if cost < 0 or gold < cost:
		return false
	if cost > 0:
		gold -= cost
		save()
	return true


func set_everything_free(enabled: bool) -> void:
	if everything_free == enabled:
		return
	everything_free = enabled
	save()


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
	return buy_price(PetCatalog.adopt_price_for_slot(owned_pets.size()))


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
		"hat": "",
	}


func get_pet_hat(uid: String) -> String:
	var idx := _find_pet_index(uid)
	if idx < 0:
		return ""
	return str(owned_pets[idx].get("hat", "")).strip_edges()


func try_equip_pet_hat(uid: String, hat_id: String) -> bool:
	if not PetHatCatalog.is_hat(hat_id):
		return false
	var idx := _find_pet_index(uid)
	if idx < 0 or count_item(hat_id) <= 0:
		return false
	var current := str(owned_pets[idx].get("hat", "")).strip_edges()
	if current == hat_id:
		return true
	if remove_item(hat_id, 1) < 1:
		return false
	if not current.is_empty() and PetHatCatalog.is_hat(current):
		var leftover := add_item(current, 1)
		if leftover > 0:
			add_item(hat_id, 1)
			return false
	owned_pets[idx]["hat"] = hat_id
	save()
	return true


func try_unequip_pet_hat(uid: String) -> bool:
	var idx := _find_pet_index(uid)
	if idx < 0:
		return false
	var current := str(owned_pets[idx].get("hat", "")).strip_edges()
	if current.is_empty():
		return true
	if remaining_bag_slots() <= 0 and count_item(current) <= 0:
		return false
	var leftover := add_item(current, 1)
	if leftover > 0:
		return false
	owned_pets[idx]["hat"] = ""
	save()
	return true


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
			var hat_id := str(entry.get("hat", "")).strip_edges()
			if not hat_id.is_empty() and not PetHatCatalog.is_hat(hat_id):
				hat_id = ""
			owned_pets.append({"uid": uid, "type": pet_type, "name": pet_name, "hat": hat_id})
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
		"potion_pipes_best_level": potion_pipes_best_level,
		"potion_pipes_best_score": potion_pipes_best_score,
		"spell_seeker_best_scores": spell_seeker_best_scores.duplicate(),
		"schedule_daily_key": schedule_daily_key,
		"schedule_fired_ids": schedule_fired_ids.duplicate(),
		"everything_free": everything_free,
		"active_door_link_id": active_door_link_id,
	}
	if active_slot_id.is_empty():
		return
	_write_json_file(_slot_path(active_slot_id), JSON.stringify(data, "\t"))
	_index_upsert_active()


func load_save() -> void:
	## Kept for older callers; slots now load via load_slot().
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(SAVE_PATH):
		ensure_bag_initialized()
		_seed_starter_items_if_empty()
		_purge_legacy_bag_filler()
		return
	var data := _read_json_dict(SAVE_PATH)
	if data.is_empty():
		return
	_apply_save_data(data)


func _apply_save_data(data: Dictionary) -> void:
	player_name = str(data.get("player_name", ""))
	player_appearance = str(data.get("player_appearance", "default"))
	character_customization = CharacterAppearance.from_dict(
		data.get("character_customization", {})
	).to_dict()
	gold = int(data.get("gold", 0))
	everything_free = bool(data.get("everything_free", false))
	active_door_link_id = str(data.get("active_door_link_id", ""))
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
	potion_pipes_best_level = int(data.get("potion_pipes_best_level", 0))
	potion_pipes_best_score = int(data.get("potion_pipes_best_score", 0))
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


func _reset_game_data() -> void:
	player_name = ""
	player_appearance = "default"
	character_customization = {}
	gold = 0
	pet_id = ""
	owned_pets.clear()
	completed_level_ids.clear()
	bonus_claimed_location_ids.clear()
	bag_slots.clear()
	placed_decor.clear()
	interior_furniture_ready.clear()
	beds_right_wall_migrated = false
	farm_tilled.clear()
	current_location = null
	current_level = null
	wolf_chase_endless_best_distance = 0
	wolf_chase_endless_best_score = 0
	broom_endless_best_obstacles = 0
	broom_endless_best_distance = 0
	broom_endless_best_score = 0
	witchy_wings_endless_best_distance = 0
	witchy_wings_hill_fill_mode = 0
	witchy_wings_cloud_ride_layer = true
	lava_endless_best_floor = 0
	lava_endless_best_score = 0
	potion_pipes_best_level = 0
	potion_pipes_best_score = 0
	spell_seeker_best_scores.clear()
	pending_spawn_tile = Vector2i(-1, -1)
	pending_spawn_facing = -1
	pending_return_hub = ""
	pending_return_spawn = Vector2i(-1, -1)
	pending_shop_name = ""
	active_door_link_id = ""
	door_ignore_until_exit = false
	everything_free = false
	schedule_daily_key = ""
	schedule_fired_ids.clear()


func _slot_path(slot_id: String) -> String:
	return "%s/%s.json" % [SAVES_DIR, slot_id]


func _ensure_saves_dir() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVES_DIR))


func _load_slot_index() -> void:
	_slot_index.clear()
	var data := _read_json_dict(SAVES_INDEX_PATH)
	var raw: Variant = data.get("slots", [])
	if raw is Array:
		for entry_v in raw:
			if typeof(entry_v) != TYPE_DICTIONARY:
				continue
			_slot_index.append((entry_v as Dictionary).duplicate(true))


func _write_slot_index() -> void:
	var slots: Array = []
	for entry in _slot_index:
		slots.append(entry)
	_write_json_file(SAVES_INDEX_PATH, JSON.stringify({"slots": slots}, "\t"))


func _index_upsert_active() -> void:
	if active_slot_id.is_empty():
		return
	var found := false
	for i in _slot_index.size():
		if str(_slot_index[i].get("id", "")) == active_slot_id:
			_slot_index[i] = _slot_summary_from_state()
			found = true
			break
	if not found:
		_slot_index.append(_slot_summary_from_state())
	_write_slot_index()


func _slot_summary_from_state() -> Dictionary:
	return {
		"id": active_slot_id,
		"name": player_name,
		"updated_unix": int(Time.get_unix_time_from_system()),
		"appearance": character_customization.duplicate(true),
	}


func _migrate_legacy_save() -> void:
	if not _slot_index.is_empty():
		return
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data := _read_json_dict(SAVE_PATH)
	if data.is_empty() or str(data.get("player_name", "")).strip_edges().is_empty():
		return
	_apply_save_data(data)
	active_slot_id = "slot_legacy"
	_index_upsert_active()
	_write_json_file(_slot_path(active_slot_id), JSON.stringify(data, "\t"))
	_reset_game_data()
	active_slot_id = ""
	ensure_bag_initialized()


func _read_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var raw_text := file.get_as_text()
	file.close()
	var extracted := _extract_first_json_object(raw_text)
	if extracted.is_empty():
		return {}
	var json := JSON.new()
	if json.parse(extracted) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data as Dictionary


func _write_json_file(path: String, text: String) -> void:
	_ensure_saves_dir()
	var tmp_path := path + ".tmp"
	var tmp := FileAccess.open(tmp_path, FileAccess.WRITE)
	if tmp == null:
		return
	tmp.store_string(text)
	tmp.flush()
	tmp.close()
	var dir_path := path.get_base_dir()
	var file_name := path.get_file()
	var tmp_name := tmp_path.get_file()
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	if dir.file_exists(file_name):
		dir.remove(file_name)
	dir.rename(tmp_name, file_name)


func _extract_first_json_object(text: String) -> String:
	var start := text.find("{")
	if start < 0:
		return ""
	var depth := 0
	var in_string := false
	var escape := false
	for i in range(start, text.length()):
		var ch := text[i]
		if in_string:
			if escape:
				escape = false
			elif ch == "\\":
				escape = true
			elif ch == "\"":
				in_string = false
			continue
		if ch == "\"":
			in_string = true
			continue
		if ch == "{":
			depth += 1
		elif ch == "}":
			depth -= 1
			if depth == 0:
				return text.substr(start, i - start + 1)
	return ""
