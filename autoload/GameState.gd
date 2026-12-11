extends Node

## An item on shop table `table_index` sold for `price` gold (already in `gold`).
signal shop_item_sold(table_index: int, item_id: String, price: int)
## A pet's hat was put on or taken off (CottagePet nodes update themselves).
signal pet_hat_changed(uid: String)
## renown_xp changed (see RenownLevels).
signal renown_changed
## Bag slots were cleared (settings). Open lists refresh from this.
signal bag_changed

const SAVE_PATH := "user://save.json"
const SAVE_TMP_PATH := "user://save.json.tmp"
const SAVES_DIR := "user://saves"
const SAVES_INDEX_PATH := "user://saves/index.json"
const AUTOSAVE_SECONDS := 60.0
const BAG_ROWS := 15
const BAG_COLS := 4
const BAG_SLOT_COUNT := BAG_ROWS * BAG_COLS
const MAX_BAG_STACK := 999
const IDLE_TICK_SECONDS := 1.0
## A gap at least this long between idle ticks (app closed / backgrounded)
## counts as time away and gets a "While you were away" report.
const AWAY_REPORT_MIN_SECONDS := 30.0
## placed_decor "scene" for stumps in the home forest.
const HOME_DECOR_SCENE := "forest_home"

var player_name: String = ""
var player_appearance: String = "default"
var character_customization: Dictionary = {}
var gold: int = 0
## Running total of renown XP (RenownLevels turns it into a level).
var renown_xp: int = 0
## Legacy single-pet id (kept in sync with owned_pets[0]).
var pet_id: String = ""
## Owned companions: [{ "uid", "type", "name", "hat", "location", "xp" }, ...].
## "xp" is { job id: total XP float } (see PetLevels); the rest are Strings.
var owned_pets: Array[Dictionary] = []
## Pet "location" values. Home = outside the stump house in Forest One.
const PET_LOCATION_HOME := "home"
const PET_LOCATION_FORAGING := "foraging"
const PET_LOCATION_FARMING := "farming"
const PET_LOCATION_SHOP := "shop"
const PET_LOCATION_WORKSHOP := "workshop"
const PET_LOCATION_APIARY := "apiary"
var completed_level_ids: Array[String] = []
var bonus_claimed_location_ids: Array[String] = []
var bag_slots: Array[Dictionary] = []
## Placed décor: [{ uid, item_id, scene, x, y, decorations }, ...]
## Stumps in the home forest use scene HOME_DECOR_SCENE.
var placed_decor: Array[Dictionary] = []
## Hoe-tilled farm cells: "scene|x|y" -> true.
var farm_tilled: Dictionary = {}
## Buttons the player chose for the hotbar, left to right (home is implicit).
var hotbar_buttons: Array[String] = []
## True once a pet has been sent foraging (see start_foraging).
var foraging_active: bool = false
## True once a pet has been assigned to the farm (see start_farming).
var farm_active: bool = false
## One entry per farm plot (FarmCatalog.PLOT_COUNT): {} when empty, else
## { "seed": seed item id, "watered_at": unix seconds, or -1.0 while still dry }.
var farm_plots: Array[Dictionary] = []
## Seed item ids ticked in the farm's Seeds menu (planted when there's room).
var farm_seed_checks: Array[String] = []
## Seeds menu "Priority": false = plant the topmost ticked seed first
## (seed_priority_order), true = pick evenly among the ticked seeds.
var farm_priority_random: bool = false
## Checked seed ids, top to bottom planting priority. Unchecked seeds are
## listed A to Z and are not part of this order (see seed_priority_order).
var farm_seed_order: Array[String] = []
## Foraging level picked in the foraging Levels menu (ForageCatalog id).
## Only levels up through the player's renown level can be picked.
var forage_level: String = ForageCatalog.DEFAULT_LEVEL
## The three requests on the board (easy, medium, hard). Each is
## { "difficulty", "lines": [{ "item_id", "count" }] }.
var requests: Array[Dictionary] = []
## True once a pet has been assigned to the item shop (see start_shop).
var shop_active: bool = false
## One entry per shop table (ItemShopCatalog.TABLE_COUNT): {} when empty, else
## { "item_id", "placed_at": unix seconds, "rolls": sale chances already rolled }.
var shop_tables: Array[Dictionary] = []
## Item ids ticked in the shop's Items menu (put out for sale when a table frees up).
var shop_item_checks: Array[String] = []
## Items menu "Priority": false = stock the first checked item
## (shop_priority_order), true = pick evenly among the checked items.
var shop_priority_random: bool = false
## Checked item ids, top to bottom sale priority. Unchecked items are listed
## A to Z and are not part of this order (see shop_priority_order).
var shop_item_order: Array[String] = []
## True once a pet has been assigned to the workshop (see start_workshop).
var workshop_active: bool = false
## Plant ids ticked in the workshop's Drying Station menu.
var drying_checks: Array[String] = []
## Drying menu "Priority": false = hang the topmost ticked plant first.
var drying_priority_random: bool = false
## Plant ids in the player's dragged order (see drying_priority_order).
var drying_order: Array[String] = []
## One entry per drying hook (WorkshopCatalog.SLOT_COUNT): {} when empty, else
## { "plant_id", "hung_at": unix seconds the herb was hung }.
var drying_slots: Array[Dictionary] = []
## Plant ids ticked in the Tinctures menu (brewed from the matching dried herb).
var tincture_checks: Array[String] = []
## Tinctures menu "Priority": false = brew the topmost ticked recipe first.
var tincture_priority_random: bool = false
## Plant ids in the player's dragged tincture order.
var tincture_order: Array[String] = []
## One entry per tincture table: {} when empty, else
## { "plant_id", "started_at": unix seconds brewing began }.
var tincture_slots: Array[Dictionary] = []
## Candle colors ticked in the Candles menu.
var candle_checks: Array[String] = []
## Candles menu "Priority": false = pour the topmost ticked color first.
var candle_priority_random: bool = false
## Candle colors in the player's dragged order.
var candle_order: Array[String] = []
## One entry per candle table: {} when empty, else
## { "color", "started_at": unix seconds the candle was poured }.
var candle_slots: Array[Dictionary] = []
## Idle progress (see IdleSim): unix seconds the background sim last ran up to,
## and each job pet's "free again at" cursor. 0 = not started yet.
var idle_sim_at: float = 0.0
var forage_sim_cursor: float = 0.0
var farm_sim_cursor: float = 0.0
var shop_sim_cursor: float = 0.0
var workshop_sim_cursor: float = 0.0
## True once a pet has been assigned to the apiary (see start_apiary).
var apiary_active: bool = false
## One entry per hive: { phase: tend/wait/harvest, wait_until, remaining, product }.
## A waiting hive stores wait_until while a beekeeper is assigned, and remaining
## while the job is paused so the hive doesn't finish with nobody tending it.
var apiary_hives: Array[Dictionary] = []
var apiary_sim_cursor: float = 0.0
## Earnings from a catch-up (time away) not yet shown to the player:
## { seconds, capped, gold, sold, items: { item_id: count } }, or {} if none.
var away_report: Dictionary = {}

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
## Cottage exploration camera: 0=1x, 1=2x, 2=3x. Persists across forest scenes.
var cottage_camera_zoom_index: int = 1
## Settings cheat: shops, pets, and other buys cost 0 gold.
var everything_free: bool = false
## Settings: FPS counter in the top HUD.
var show_fps: bool = true

var _loaded := false
var active_slot_id: String = ""
var _in_session := false
var _autosave_elapsed := 0.0
var _idle_tick_left := 0.0
## Job screens currently on screen doing their own work (IdleSim skips them).
var _live_jobs: Dictionary = {}
## While > 0, save() only marks a save as pending (see begin_save_batch).
var _save_batch_depth := 0
var _save_pending := false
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
	_idle_tick_left -= delta
	if _idle_tick_left <= 0.0:
		_idle_tick_left = IDLE_TICK_SECONDS
		_tick_idle()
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


## The phone's character: the most recently saved slot, or "" if none exists yet.
func latest_save_slot_id() -> String:
	var best_id := ""
	var best_time := -1
	for entry in _slot_index:
		var updated := int(entry.get("updated_unix", 0))
		if updated > best_time:
			best_time = updated
			best_id = str(entry.get("id", ""))
	return best_id


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			if is_in_session():
				save()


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
	return "spell_seeker_prime" in completed_level_ids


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


## Adds renown XP (capped at the last level). `save_now` = false when the caller
## saves afterwards (IdleSim batches its sales).
func add_renown_xp(amount: int, save_now := true) -> void:
	var next := clampi(renown_xp + amount, 0, RenownLevels.max_xp())
	if next == renown_xp:
		return
	renown_xp = next
	if save_now:
		save()
	renown_changed.emit()


func get_renown_level() -> int:
	return RenownLevels.level_for(renown_xp)


## Shop sale price multiplier from the renown level.
func get_sale_multiplier() -> float:
	return RenownLevels.sale_multiplier(get_renown_level())


func add_gold(amount: int) -> void:
	gold += amount
	save()


func set_gold(amount: int) -> void:
	var next := maxi(0, amount)
	if next == gold:
		return
	gold = next
	save()


## Sets renown to `level` (1 through RenownLevels.MAX_LEVEL) at the start of that level.
func set_renown_level(level: int) -> void:
	var clamped := clampi(level, 1, RenownLevels.MAX_LEVEL)
	var xp := RenownLevels.total_xp_for(clamped)
	if xp == renown_xp:
		return
	renown_xp = xp
	save()
	renown_changed.emit()
	clamp_forage_level()


## Empties every bag slot.
func clear_bag() -> void:
	ensure_bag_initialized()
	var changed := false
	for i in bag_slots.size():
		if not _slot_is_empty(bag_slots[i]):
			bag_slots[i] = _empty_slot()
			changed = true
	if not changed:
		return
	save()
	bag_changed.emit()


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


func set_show_fps(enabled: bool) -> void:
	if show_fps == enabled:
		return
	show_fps = enabled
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
	owned_pets[idx]["xp"] = {}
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
		"location": PET_LOCATION_HOME,
		"xp": {},
	}


func get_pet_job_xp(uid: String, job: String) -> float:
	var idx := _find_pet_index(uid)
	if idx < 0:
		return 0.0
	return float((owned_pets[idx].get("xp", {}) as Dictionary).get(job, 0.0))


func get_pet_job_level(uid: String, job: String) -> int:
	return PetLevels.level_for(get_pet_job_xp(uid, job))


## Gives each pet stationed on an active job `seconds` worth of that job's XP.
func _award_job_xp(seconds: float) -> void:
	if seconds <= 0.0:
		return
	var gained := seconds / 60.0 * PetLevels.XP_PER_MINUTE
	var cap := float(PetLevels.max_xp())
	for entry in owned_pets:
		var job := PetLevels.job_at(get_pet_location(entry))
		if job.is_empty() or not _is_job_active(job):
			continue
		var xp: Dictionary = entry.get("xp", {})
		xp[job] = minf(cap, float(xp.get(job, 0.0)) + gained)
		entry["xp"] = xp


func _is_job_active(job: String) -> bool:
	match job:
		IdleSim.JOB_FORAGING:
			return foraging_active
		IdleSim.JOB_FARM:
			return farm_active
		IdleSim.JOB_SHOP:
			return shop_active
		IdleSim.JOB_CRAFTING:
			return workshop_active
		IdleSim.JOB_BEEKEEPING:
			return apiary_active
	return false


func get_pet_location(entry: Dictionary) -> String:
	var location := str(entry.get("location", "")).strip_edges()
	return PET_LOCATION_HOME if location.is_empty() else location


func get_pets_at(location: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in owned_pets:
		if get_pet_location(entry) == location:
			out.append(entry.duplicate(true))
	return out


## The (single) pet working at `location`, or {} if none.
func get_pet_at(location: String) -> Dictionary:
	var pets := get_pets_at(location)
	return pets[0] if not pets.is_empty() else {}


func get_foraging_pet() -> Dictionary:
	return get_pet_at(PET_LOCATION_FORAGING)


func is_foraging_active() -> bool:
	return foraging_active and not get_foraging_pet().is_empty()


## Sends `uid` foraging (any previous forager goes home) and activates foraging.
func start_foraging(uid: String) -> bool:
	if not _assign_pet(uid, PET_LOCATION_FORAGING):
		return false
	foraging_active = true
	save()
	return true


func get_farm_pet() -> Dictionary:
	return get_pet_at(PET_LOCATION_FARMING)


func is_farm_active() -> bool:
	return farm_active and not get_farm_pet().is_empty()


## Assigns `uid` to the farm (any previous farmer goes home) and activates it.
func start_farming(uid: String) -> bool:
	if not _assign_pet(uid, PET_LOCATION_FARMING):
		return false
	farm_active = true
	save()
	return true


## Moves `uid` to `location`; whoever worked there before goes home.
func _assign_pet(uid: String, location: String) -> bool:
	var idx := _find_pet_index(uid)
	if idx < 0:
		return false
	for entry in owned_pets:
		if get_pet_location(entry) == location:
			entry["location"] = PET_LOCATION_HOME
	owned_pets[idx]["location"] = location
	return true


func get_farm_plot(index: int) -> Dictionary:
	if index < 0 or index >= farm_plots.size():
		return {}
	return farm_plots[index]


## `plot` is {} (empty) or { seed, watered_at } — see farm_plots.
func set_farm_plot(index: int, plot: Dictionary) -> void:
	if index < 0:
		return
	while farm_plots.size() <= index:
		farm_plots.append({})
	farm_plots[index] = plot.duplicate()
	save()


func is_seed_checked(seed_id: String) -> bool:
	return seed_id in farm_seed_checks


## Fills any missing or no-longer-unlocked request so the board has one of
## each difficulty.
func ensure_requests() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var renown := get_renown_level()
	var kept := {}
	for req in requests:
		var difficulty := str(req.get("difficulty", ""))
		if not kept.has(difficulty) and RequestBoard.is_valid(req, renown):
			kept[difficulty] = req
	var built: Array[Dictionary] = []
	var changed := requests.size() != RequestBoard.DIFFICULTIES.size()
	for difficulty in RequestBoard.DIFFICULTIES:
		if kept.has(difficulty):
			built.append(kept[difficulty])
		else:
			var avoid: Array[String] = []
			for existing in built:
				avoid.append(RequestBoard.signature(existing))
			built.append(RequestBoard.generate(difficulty, renown, rng, avoid))
			changed = true
	if not changed:
		for i in built.size():
			if requests[i] != built[i]:
				changed = true
				break
	if changed:
		requests = built
		save()


func request_is_ready(index: int) -> bool:
	if index < 0 or index >= requests.size():
		return false
	for line in requests[index].get("lines", []):
		if count_item(str(line.get("item_id", ""))) < int(line.get("count", 0)):
			return false
	return true


## Spends the request's items, grants its renown XP, and posts a replacement.
func complete_request(index: int) -> bool:
	begin_save_batch()
	ensure_requests()
	if not request_is_ready(index):
		end_save_batch()
		return false
	var req: Dictionary = requests[index]
	for line in req.get("lines", []):
		remove_item(str(line.get("item_id", "")), int(line.get("count", 0)))
	add_renown_xp(RequestBoard.xp_for_request(req))
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var avoid: Array[String] = []
	for other in requests:
		avoid.append(RequestBoard.signature(other))
	requests[index] = RequestBoard.generate(str(req.get("difficulty", "")), get_renown_level(), rng, avoid)
	end_save_batch()
	return true


func set_forage_level(level_id: String) -> void:
	if level_id == forage_level or not ForageCatalog.is_unlocked(level_id, get_renown_level()):
		return
	forage_level = level_id
	save()


## A saved level above the current renown drops to the highest one still open.
func clamp_forage_level() -> void:
	if ForageCatalog.is_unlocked(forage_level, get_renown_level()):
		return
	forage_level = ForageCatalog.highest_unlocked_id(get_renown_level())
	save()


func set_seed_checked(seed_id: String, checked: bool) -> void:
	if checked == is_seed_checked(seed_id):
		return
	if checked:
		farm_seed_checks.append(seed_id)
		## Newly checked seeds start at the bottom of the active priority.
		farm_seed_order.erase(seed_id)
		farm_seed_order.append(seed_id)
	else:
		farm_seed_checks.erase(seed_id)
	save()


## Seeds in the bag: checked ones first (farm_seed_order), then unchecked A to Z.
func seed_priority_order() -> Array[String]:
	return _checked_then_name(_seeds_in_bag(), farm_seed_order, is_seed_checked)


func _seeds_in_bag() -> Array[String]:
	var ids: Array[String] = []
	for seed_id in FarmCatalog.all_seed_ids():
		if count_item(seed_id) > 0:
			ids.append(seed_id)
	return ids


## `shown` is the Seeds menu after a drag. Only checked rows are stored;
## a checked seed that isn't in the bag keeps its place at the end.
func set_seed_priority_order(shown: Array[String]) -> void:
	farm_seed_order = _active_priority(shown, farm_seed_order, is_seed_checked)
	save()


## The seed the farm pet plants next, or "" if no ticked seed is in the bag.
func pick_seed_to_plant() -> String:
	var ticked := seed_priority_order().filter(is_seed_checked)
	return _pick_by_priority(ticked, farm_priority_random)


func set_farm_priority_random(random: bool) -> void:
	if random == farm_priority_random:
		return
	farm_priority_random = random
	save()


## Bag items for the Items menu: checked ones first (shop_item_order), then
## unchecked ones A to Z.
func shop_priority_order() -> Array[String]:
	return _checked_then_name(_items_in_bag(), shop_item_order, is_shop_item_checked)


func _items_in_bag() -> Array[String]:
	ensure_bag_initialized()
	var ids: Array[String] = []
	var seen := {}
	for slot in bag_slots:
		var item_id := str(slot.get("item_id", ""))
		var quantity := int(slot.get("quantity", 0))
		if item_id.is_empty() or quantity <= 0 or seen.has(item_id):
			continue
		seen[item_id] = true
		ids.append(item_id)
	return ids


## `shown` is the Items menu after a drag. Only checked rows are stored;
## a checked item that isn't in the bag keeps its place at the end.
func set_shop_priority_order(shown: Array[String]) -> void:
	shop_item_order = _active_priority(shown, shop_item_order, is_shop_item_checked)
	save()


## Checked entries of `present` in `saved_order`, then any other checked ones
## A to Z, then the unchecked ones A to Z.
func _checked_then_name(present: Array[String], saved_order: Array[String], checked: Callable) -> Array[String]:
	var active: Array[String] = []
	for id in saved_order:
		if id in present and checked.call(id) and id not in active:
			active.append(id)
	var extra: Array[String] = []
	var inactive: Array[String] = []
	for id in present:
		if id in active:
			continue
		if checked.call(id):
			extra.append(id)
		else:
			inactive.append(id)
	return active + _ids_by_display_name(extra) + _ids_by_display_name(inactive)


## Checked ids in `shown`, then checked ids that were saved but not shown.
func _active_priority(shown: Array[String], saved_order: Array[String], checked: Callable) -> Array[String]:
	var active: Array[String] = []
	for id in shown:
		if checked.call(id) and id not in active:
			active.append(id)
	for id in saved_order:
		if checked.call(id) and id not in active:
			active.append(id)
	return active


func _ids_by_display_name(ids: Array[String]) -> Array[String]:
	var sorted := ids.duplicate()
	sorted.sort_custom(func(a: String, b: String) -> bool:
		var compared := ItemCatalog.get_display_name(a).nocasecmp_to(ItemCatalog.get_display_name(b))
		if compared == 0:
			return a < b
		return compared < 0
	)
	return sorted


## `full` with the entries that appear in `shown` rearranged into `shown`'s order,
## leaving everything else where it was.
func _merge_order(full: Array[String], shown: Array[String]) -> Array[String]:
	var out := full.duplicate()
	var next := 0
	for i in out.size():
		if out[i] in shown and next < shown.size():
			out[i] = shown[next]
			next += 1
	return out


## The item the shopkeeper stocks next, or "" if no ticked item is in the bag.
func pick_shop_item() -> String:
	var ticked := shop_priority_order().filter(is_shop_item_checked)
	return _pick_by_priority(ticked, shop_priority_random)


func set_shop_priority_random(random: bool) -> void:
	if random == shop_priority_random:
		return
	shop_priority_random = random
	save()


## First of `ordered`, or (with `random`) any of them with even odds; "" if empty.
func _pick_by_priority(ordered: Array, random: bool) -> String:
	if ordered.is_empty():
		return ""
	return str(ordered[randi() % ordered.size()] if random else ordered[0])


func get_shop_pet() -> Dictionary:
	return get_pet_at(PET_LOCATION_SHOP)


func is_shop_active() -> bool:
	return shop_active and not get_shop_pet().is_empty()


## Assigns `uid` to the item shop (any previous shopkeeper goes home).
func start_shop(uid: String) -> bool:
	if not _assign_pet(uid, PET_LOCATION_SHOP):
		return false
	shop_active = true
	save()
	return true


func get_workshop_pet() -> Dictionary:
	return get_pet_at(PET_LOCATION_WORKSHOP)


func is_workshop_active() -> bool:
	return workshop_active and not get_workshop_pet().is_empty()


## Assigns `uid` to the workshop (any previous crafter goes home).
func start_workshop(uid: String) -> bool:
	if not _assign_pet(uid, PET_LOCATION_WORKSHOP):
		return false
	workshop_active = true
	save()
	return true


func get_apiary_pet() -> Dictionary:
	return get_pet_at(PET_LOCATION_APIARY)


func is_apiary_active() -> bool:
	return apiary_active and not get_apiary_pet().is_empty()


## Assigns `uid` to the apiary (any previous beekeeper goes home).
func start_apiary(uid: String) -> bool:
	if not _assign_pet(uid, PET_LOCATION_APIARY):
		return false
	_ensure_apiary_hives()
	resume_apiary_waits(Time.get_unix_time_from_system())
	apiary_active = true
	save()
	return true


func apiary_tend_seconds() -> float:
	var uid := str(get_apiary_pet().get("uid", ""))
	return ApiaryCatalog.TEND_SECONDS * PetLevels.beekeeping_time_mult(uid)


func apiary_wait_seconds() -> float:
	var uid := str(get_apiary_pet().get("uid", ""))
	return ApiaryCatalog.WAIT_SECONDS * PetLevels.beekeeping_time_mult(uid)


func _blank_hive() -> Dictionary:
	return {
		"phase": ApiaryCatalog.PHASE_TEND,
		"wait_until": 0.0,
		"remaining": ApiaryCatalog.WAIT_SECONDS,
		"product": "",
	}


func _ensure_apiary_hives() -> void:
	while apiary_hives.size() < ApiaryCatalog.HIVE_COUNT:
		apiary_hives.append(_blank_hive())
	if apiary_hives.size() > ApiaryCatalog.HIVE_COUNT:
		apiary_hives.resize(ApiaryCatalog.HIVE_COUNT)
	for i in apiary_hives.size():
		if apiary_hives[i].is_empty():
			apiary_hives[i] = _blank_hive()


func get_apiary_hive(index: int) -> Dictionary:
	_ensure_apiary_hives()
	if index < 0 or index >= apiary_hives.size():
		return {}
	return apiary_hives[index].duplicate()


## Freezes waiting hives as remaining seconds so they don't finish unmanned.
func pause_apiary_waits(now: float) -> void:
	_ensure_apiary_hives()
	var changed := false
	for i in apiary_hives.size():
		var hive: Dictionary = apiary_hives[i]
		if str(hive.get("phase", "")) != ApiaryCatalog.PHASE_WAIT:
			continue
		if float(hive.get("wait_until", 0.0)) <= 0.0:
			continue
		hive["remaining"] = maxf(0.0, float(hive["wait_until"]) - now)
		hive["wait_until"] = 0.0
		apiary_hives[i] = hive
		changed = true
	if changed:
		save()


## Puts paused waits back on the clock. No-op for hives already counting.
func resume_apiary_waits(now: float) -> void:
	_ensure_apiary_hives()
	var changed := false
	for i in apiary_hives.size():
		var hive: Dictionary = apiary_hives[i]
		if str(hive.get("phase", "")) != ApiaryCatalog.PHASE_WAIT:
			continue
		if float(hive.get("wait_until", 0.0)) > 0.0:
			continue
		hive["wait_until"] = now + float(hive.get("remaining", 0.0))
		apiary_hives[i] = hive
		changed = true
	if changed:
		save()


## When a wait has finished, 25% of the time it holds honey (25%) or wax (75%).
## Otherwise the hive is ready to be tended again. `rng` is the idle sim's
## generator; the live screen uses the global one.
func resolve_apiary_waits(at: float, rng: Variant = null) -> void:
	_ensure_apiary_hives()
	var changed := false
	for i in apiary_hives.size():
		var hive: Dictionary = apiary_hives[i]
		if str(hive.get("phase", "")) != ApiaryCatalog.PHASE_WAIT:
			continue
		if at < float(hive.get("wait_until", 0.0)):
			continue
		var produced := _apiary_randf(rng) < ApiaryCatalog.PRODUCE_CHANCE
		if produced:
			var honey := _apiary_randf(rng) < ApiaryCatalog.HONEY_CHANCE
			hive["product"] = ApiaryCatalog.HONEY_ID if honey else ApiaryCatalog.WAX_ID
			hive["phase"] = ApiaryCatalog.PHASE_HARVEST
		else:
			hive["product"] = ""
			hive["phase"] = ApiaryCatalog.PHASE_TEND
		hive["wait_until"] = 0.0
		apiary_hives[i] = hive
		changed = true
	if changed:
		save()


func finish_apiary_tend(index: int, at: float) -> void:
	_ensure_apiary_hives()
	if index < 0 or index >= apiary_hives.size():
		return
	var hive: Dictionary = apiary_hives[index]
	if str(hive.get("phase", "")) != ApiaryCatalog.PHASE_TEND:
		return
	var seconds := apiary_wait_seconds()
	hive["phase"] = ApiaryCatalog.PHASE_WAIT
	hive["wait_until"] = at + seconds
	hive["remaining"] = seconds
	hive["product"] = ""
	apiary_hives[index] = hive
	save()


## Puts the hive's honey or wax in the bag and leaves it ready to tend.
## Returns false if the bag can't take it (the product stays on the hive).
func finish_apiary_harvest(index: int) -> bool:
	_ensure_apiary_hives()
	if index < 0 or index >= apiary_hives.size():
		return false
	var hive: Dictionary = apiary_hives[index]
	if str(hive.get("phase", "")) != ApiaryCatalog.PHASE_HARVEST:
		return false
	var product := str(hive.get("product", ""))
	if product.is_empty() or add_item(product, 1) != 0:
		return false
	hive["product"] = ""
	hive["phase"] = ApiaryCatalog.PHASE_TEND
	apiary_hives[index] = hive
	save()
	return true


func next_apiary_wait_time() -> float:
	_ensure_apiary_hives()
	var best := INF
	for hive in apiary_hives:
		if str(hive.get("phase", "")) != ApiaryCatalog.PHASE_WAIT:
			continue
		best = minf(best, float(hive.get("wait_until", 0.0)))
	return best


func _apiary_randf(rng: Variant) -> float:
	if rng is RandomNumberGenerator:
		return (rng as RandomNumberGenerator).randf()
	return randf()


func _ensure_drying_slots() -> void:
	while drying_slots.size() < WorkshopCatalog.SLOT_COUNT:
		drying_slots.append({})
	if drying_slots.size() > WorkshopCatalog.SLOT_COUNT:
		drying_slots.resize(WorkshopCatalog.SLOT_COUNT)


func get_drying_slot(index: int) -> Dictionary:
	_ensure_drying_slots()
	if index < 0 or index >= drying_slots.size():
		return {}
	return drying_slots[index]


## True once the herb on hook `index` has hung long enough to be dried.
func drying_ready_at(index: int, at: float) -> bool:
	var slot := get_drying_slot(index)
	var plant := str(slot.get("plant_id", ""))
	if plant.is_empty():
		return false
	var uid := str(get_workshop_pet().get("uid", ""))
	var seconds := WorkshopCatalog.drying_seconds(plant) * PetLevels.drying_time_mult(uid)
	return at >= float(slot.get("hung_at", 0.0)) + seconds


## Seconds until the herb on hook `index` is dried, 0 if it is ready, or -1 if
## the hook is empty. `at` < 0 means now.
func drying_seconds_left(index: int, at: float = -1.0) -> float:
	var slot := get_drying_slot(index)
	var plant := str(slot.get("plant_id", ""))
	if plant.is_empty():
		return -1.0
	if at < 0.0:
		at = Time.get_unix_time_from_system()
	var uid := str(get_workshop_pet().get("uid", ""))
	var total := WorkshopCatalog.drying_seconds(plant) * PetLevels.drying_time_mult(uid)
	return maxf(0.0, float(slot.get("hung_at", 0.0)) + total - at)


## Unix time the next hanging herb finishes, or INF if nothing is drying.
func next_drying_ready_time() -> float:
	_ensure_drying_slots()
	var best := INF
	var uid := str(get_workshop_pet().get("uid", ""))
	var mult := PetLevels.drying_time_mult(uid)
	for slot in drying_slots:
		var plant := str(slot.get("plant_id", ""))
		if plant.is_empty():
			continue
		var ready_at := float(slot.get("hung_at", 0.0)) + WorkshopCatalog.drying_seconds(plant) * mult
		best = minf(best, ready_at)
	return best


## Takes one `plant_id` from the bag and hangs it. `hung_at` < 0 means now.
func try_hang_plant(index: int, plant_id: String, hung_at: float = -1.0) -> bool:
	_ensure_drying_slots()
	if index < 0 or index >= drying_slots.size() or not drying_slots[index].is_empty():
		return false
	if not WorkshopCatalog.is_plant(plant_id) or count_item(plant_id) <= 0:
		return false
	if remove_item(plant_id, 1) != 1:
		return false
	if hung_at < 0.0:
		hung_at = Time.get_unix_time_from_system()
	drying_slots[index] = {"plant_id": plant_id, "hung_at": hung_at}
	save()
	return true


## Puts a finished herb in the bag as its dried item and clears the hook.
func try_collect_dried(index: int, at: float) -> bool:
	if not drying_ready_at(index, at):
		return false
	var plant := str(get_drying_slot(index).get("plant_id", ""))
	var dried := WorkshopCatalog.dried_id(plant)
	if add_item(dried, 1) > 0:
		return false
	drying_slots[index] = {}
	save()
	return true


func is_drying_checked(plant_id: String) -> bool:
	return plant_id in drying_checks


func set_drying_checked(plant_id: String, checked: bool) -> void:
	if checked == is_drying_checked(plant_id):
		return
	if checked:
		drying_checks.append(plant_id)
	else:
		drying_checks.erase(plant_id)
	save()


## Plants the bag has, in priority order (top to bottom in the drying menu).
func drying_priority_order() -> Array[String]:
	return _full_drying_order().filter(func(id: String) -> bool: return count_item(id) > 0)


func _full_drying_order() -> Array[String]:
	var out: Array[String] = []
	for plant_id in drying_order:
		if WorkshopCatalog.is_plant(plant_id) and plant_id not in out:
			out.append(plant_id)
	for plant_id in ForageCatalog.HERBS:
		if plant_id not in out:
			out.append(plant_id)
	return out


func set_drying_priority_order(shown: Array[String]) -> void:
	drying_order = _merge_order(_full_drying_order(), shown)
	save()


## The plant the crafter hangs next, or "" if no ticked plant is in the bag.
func pick_plant_to_dry() -> String:
	var ticked := drying_priority_order().filter(is_drying_checked)
	return _pick_by_priority(ticked, drying_priority_random)


func set_drying_priority_random(random: bool) -> void:
	if random == drying_priority_random:
		return
	drying_priority_random = random
	save()


func _ensure_tincture_slots() -> void:
	while tincture_slots.size() < WorkshopCatalog.TINCTURE_TABLE_COUNT:
		tincture_slots.append({})
	if tincture_slots.size() > WorkshopCatalog.TINCTURE_TABLE_COUNT:
		tincture_slots.resize(WorkshopCatalog.TINCTURE_TABLE_COUNT)


func get_tincture_slot(index: int) -> Dictionary:
	_ensure_tincture_slots()
	if index < 0 or index >= tincture_slots.size():
		return {}
	return tincture_slots[index]


func tincture_ready_at(index: int, at: float) -> bool:
	var slot := get_tincture_slot(index)
	var plant := str(slot.get("plant_id", ""))
	if plant.is_empty():
		return false
	var uid := str(get_workshop_pet().get("uid", ""))
	var seconds := WorkshopCatalog.brew_seconds(plant) * PetLevels.drying_time_mult(uid)
	return at >= float(slot.get("started_at", 0.0)) + seconds


## Seconds until the bottle on table `index` is ready, 0 if it is, or -1 if the
## table is empty. `at` < 0 means now.
func tincture_seconds_left(index: int, at: float = -1.0) -> float:
	var slot := get_tincture_slot(index)
	var plant := str(slot.get("plant_id", ""))
	if plant.is_empty():
		return -1.0
	if at < 0.0:
		at = Time.get_unix_time_from_system()
	var uid := str(get_workshop_pet().get("uid", ""))
	var total := WorkshopCatalog.brew_seconds(plant) * PetLevels.drying_time_mult(uid)
	return maxf(0.0, float(slot.get("started_at", 0.0)) + total - at)


func next_tincture_ready_time() -> float:
	_ensure_tincture_slots()
	var best := INF
	var uid := str(get_workshop_pet().get("uid", ""))
	var mult := PetLevels.drying_time_mult(uid)
	for slot in tincture_slots:
		var plant := str(slot.get("plant_id", ""))
		if plant.is_empty():
			continue
		var ready_at := float(slot.get("started_at", 0.0)) + WorkshopCatalog.brew_seconds(plant) * mult
		best = minf(best, ready_at)
	return best


## Spends one dried herb and starts that tincture on table `index`.
func try_start_tincture(index: int, plant_id: String, started_at: float = -1.0) -> bool:
	_ensure_tincture_slots()
	if index < 0 or index >= tincture_slots.size() or not tincture_slots[index].is_empty():
		return false
	if not WorkshopCatalog.is_plant(plant_id):
		return false
	var dried := WorkshopCatalog.dried_id(plant_id)
	if count_item(dried) <= 0 or remove_item(dried, 1) != 1:
		return false
	if started_at < 0.0:
		started_at = Time.get_unix_time_from_system()
	tincture_slots[index] = {"plant_id": plant_id, "started_at": started_at}
	save()
	return true


## Puts a finished brew in the bag and clears the table.
func try_collect_tincture(index: int, at: float) -> bool:
	if not tincture_ready_at(index, at):
		return false
	var plant := str(get_tincture_slot(index).get("plant_id", ""))
	if add_item(WorkshopCatalog.tincture_id(plant), 1) > 0:
		return false
	tincture_slots[index] = {}
	save()
	return true


func is_tincture_checked(plant_id: String) -> bool:
	return plant_id in tincture_checks


func set_tincture_checked(plant_id: String, checked: bool) -> void:
	if checked == is_tincture_checked(plant_id):
		return
	if checked:
		tincture_checks.append(plant_id)
	else:
		tincture_checks.erase(plant_id)
	save()


## Plants whose dried herb is in the bag, in priority order.
func tincture_priority_order() -> Array[String]:
	return _full_tincture_order().filter(func(id: String) -> bool:
		return count_item(WorkshopCatalog.dried_id(id)) > 0
	)


func _full_tincture_order() -> Array[String]:
	var out: Array[String] = []
	for plant_id in tincture_order:
		if WorkshopCatalog.is_plant(plant_id) and plant_id not in out:
			out.append(plant_id)
	for plant_id in ForageCatalog.HERBS:
		if plant_id not in out:
			out.append(plant_id)
	return out


func set_tincture_priority_order(shown: Array[String]) -> void:
	tincture_order = _merge_order(_full_tincture_order(), shown)
	save()


## The tincture the crafter brews next, or "" if none is checked and stocked.
func pick_tincture_to_brew() -> String:
	var ticked := tincture_priority_order().filter(is_tincture_checked)
	return _pick_by_priority(ticked, tincture_priority_random)


func set_tincture_priority_random(random: bool) -> void:
	if random == tincture_priority_random:
		return
	tincture_priority_random = random
	save()


func _ensure_candle_slots() -> void:
	while candle_slots.size() < WorkshopCatalog.CANDLE_TABLE_COUNT:
		candle_slots.append({})
	if candle_slots.size() > WorkshopCatalog.CANDLE_TABLE_COUNT:
		candle_slots.resize(WorkshopCatalog.CANDLE_TABLE_COUNT)


func get_candle_slot(index: int) -> Dictionary:
	_ensure_candle_slots()
	if index < 0 or index >= candle_slots.size():
		return {}
	return candle_slots[index]


func candle_ready_at(index: int, at: float) -> bool:
	var slot := get_candle_slot(index)
	var color := str(slot.get("color", ""))
	if color.is_empty():
		return false
	var uid := str(get_workshop_pet().get("uid", ""))
	var seconds := WorkshopCatalog.set_seconds(color) * PetLevels.drying_time_mult(uid)
	return at >= float(slot.get("started_at", 0.0)) + seconds


## Seconds until the candle on table `index` is set, 0 if it is, or -1 if the
## table is empty. `at` < 0 means now.
func candle_seconds_left(index: int, at: float = -1.0) -> float:
	var slot := get_candle_slot(index)
	var color := str(slot.get("color", ""))
	if color.is_empty():
		return -1.0
	if at < 0.0:
		at = Time.get_unix_time_from_system()
	var uid := str(get_workshop_pet().get("uid", ""))
	var total := WorkshopCatalog.set_seconds(color) * PetLevels.drying_time_mult(uid)
	return maxf(0.0, float(slot.get("started_at", 0.0)) + total - at)


func next_candle_ready_time() -> float:
	_ensure_candle_slots()
	var best := INF
	var uid := str(get_workshop_pet().get("uid", ""))
	var mult := PetLevels.drying_time_mult(uid)
	for slot in candle_slots:
		var color := str(slot.get("color", ""))
		if color.is_empty():
			continue
		var ready_at := float(slot.get("started_at", 0.0)) + WorkshopCatalog.set_seconds(color) * mult
		best = minf(best, ready_at)
	return best


func is_candle_checked(color: String) -> bool:
	return color in candle_checks


func set_candle_checked(color: String, checked: bool) -> void:
	if not WorkshopCatalog.is_candle_color(color) or checked == is_candle_checked(color):
		return
	if checked:
		candle_checks.append(color)
	else:
		candle_checks.erase(color)
	save()


## Every candle color, saved drag order first.
func candle_priority_order() -> Array[String]:
	return _full_candle_order()


func _full_candle_order() -> Array[String]:
	var out: Array[String] = []
	for color in candle_order:
		if WorkshopCatalog.is_candle_color(color) and color not in out:
			out.append(color)
	for color in WorkshopCatalog.CANDLE_COLORS:
		if color not in out:
			out.append(color)
	return out


func set_candle_priority_order(shown: Array[String]) -> void:
	candle_order = _merge_order(_full_candle_order(), shown)
	save()


func set_candle_priority_random(random: bool) -> void:
	if random == candle_priority_random:
		return
	candle_priority_random = random
	save()


## How many tinctures of `color` are in the bag.
func tincture_count_of_color(color: String) -> int:
	var total := 0
	for plant_id in ForageCatalog.HERBS:
		if WorkshopCatalog.tincture_color(plant_id) != color:
			continue
		total += count_item(WorkshopCatalog.tincture_id(plant_id))
	return total


## How many of `color` the bag can pour right now.
func candles_makeable(color: String) -> int:
	if not WorkshopCatalog.is_candle_color(color):
		return 0
	var count := count_item(WorkshopCatalog.WAX_ID)
	for dye in WorkshopCatalog.dyes_for(color):
		count = mini(count, tincture_count_of_color(dye))
	return count


## Cheapest tincture of `color` currently in the bag, or "".
func cheapest_tincture_of_color(color: String) -> String:
	var best := ""
	var best_index := 9999
	for i in ForageCatalog.HERBS.size():
		var plant_id: String = ForageCatalog.HERBS[i]
		if WorkshopCatalog.tincture_color(plant_id) != color:
			continue
		var item_id := WorkshopCatalog.tincture_id(plant_id)
		if count_item(item_id) <= 0 or i >= best_index:
			continue
		best_index = i
		best = item_id
	return best


## The candle color the crafter pours next, or "" if none is checked and stocked.
func pick_candle_to_pour() -> String:
	var ticked: Array[String] = []
	for color in candle_priority_order():
		if is_candle_checked(color) and candles_makeable(color) > 0:
			ticked.append(color)
	return _pick_by_priority(ticked, candle_priority_random)


## Spends one wax (and the candle's tinctures) and starts `color` on table `index`.
## Uses the cheapest tincture of each dye color.
func try_start_candle(index: int, color: String, started_at: float = -1.0) -> bool:
	_ensure_candle_slots()
	if index < 0 or index >= candle_slots.size() or not candle_slots[index].is_empty():
		return false
	if candles_makeable(color) <= 0:
		return false
	var spent: Array[String] = []
	if remove_item(WorkshopCatalog.WAX_ID, 1) != 1:
		return false
	spent.append(WorkshopCatalog.WAX_ID)
	for dye in WorkshopCatalog.dyes_for(color):
		var item_id := cheapest_tincture_of_color(dye)
		if item_id.is_empty() or remove_item(item_id, 1) != 1:
			for back in spent:
				add_item(back, 1)
			return false
		spent.append(item_id)
	if started_at < 0.0:
		started_at = Time.get_unix_time_from_system()
	candle_slots[index] = {"color": color, "started_at": started_at}
	save()
	return true


## Puts a finished candle in the bag and clears the table.
func try_collect_candle(index: int, at: float) -> bool:
	if not candle_ready_at(index, at):
		return false
	var color := str(get_candle_slot(index).get("color", ""))
	if add_item(WorkshopCatalog.candle_id(color), 1) > 0:
		return false
	candle_slots[index] = {}
	save()
	return true


func get_shop_table(index: int) -> Dictionary:
	if index < 0 or index >= shop_tables.size():
		return {}
	return shop_tables[index]


## `table` is {} (empty) or { item_id, placed_at, rolls } — see shop_tables.
func set_shop_table(index: int, table: Dictionary) -> void:
	if index < 0:
		return
	while shop_tables.size() <= index:
		shop_tables.append({})
	shop_tables[index] = table.duplicate()
	save()


## Seconds the item on table `index` has been for sale (0 if the table is empty).
func shop_table_seconds(index: int) -> float:
	var table := get_shop_table(index)
	if table.is_empty():
		return 0.0
	return maxf(0.0, Time.get_unix_time_from_system() - float(table.get("placed_at", 0.0)))


func is_shop_item_checked(item_id: String) -> bool:
	return item_id in shop_item_checks


func set_shop_item_checked(item_id: String, checked: bool) -> void:
	if checked == is_shop_item_checked(item_id):
		return
	if checked:
		shop_item_checks.append(item_id)
		## Newly checked items start at the bottom of the active priority.
		shop_item_order.erase(item_id)
		shop_item_order.append(item_id)
	else:
		shop_item_checks.erase(item_id)
	save()


func set_job_live(job: String, live: bool) -> void:
	if live:
		_live_jobs[job] = true
	else:
		_live_jobs.erase(job)


func is_job_live(job: String) -> bool:
	return _live_jobs.has(job)


## Coalesces the many save() calls a long catch-up makes into one write.
func begin_save_batch() -> void:
	_save_batch_depth += 1


func end_save_batch() -> void:
	_save_batch_depth = maxi(0, _save_batch_depth - 1)
	if _save_batch_depth == 0 and _save_pending:
		_save_pending = false
		save()


func has_away_report() -> bool:
	return not away_report.is_empty()


func clear_away_report() -> void:
	away_report = {}


## Runs IdleSim up to now. A long gap since the last tick (app was closed or in
## the background) is time away: its earnings are added to away_report.
func _tick_idle() -> void:
	var now := Time.get_unix_time_from_system()
	if idle_sim_at <= 0.0:
		idle_sim_at = now
		forage_sim_cursor = now
		farm_sim_cursor = now
		shop_sim_cursor = now
		workshop_sim_cursor = now
		apiary_sim_cursor = now
		return
	var gap := now - idle_sim_at
	var report: Variant = null
	if gap >= AWAY_REPORT_MIN_SECONDS:
		report = {"gold": 0, "sold": 0, "items": {}}
	begin_save_batch()
	_award_job_xp(clampf(gap, 0.0, IdleSim.OFFLINE_CAP_SECONDS))
	IdleSim.advance(self, now, report)
	idle_sim_at = now
	end_save_batch()
	if report == null or (int(report["gold"]) <= 0 and (report["items"] as Dictionary).is_empty()):
		return
	_merge_away_report(report, minf(gap, IdleSim.OFFLINE_CAP_SECONDS), gap > IdleSim.OFFLINE_CAP_SECONDS)
	save()


func _merge_away_report(report: Dictionary, seconds: float, capped: bool) -> void:
	if away_report.is_empty():
		away_report = {"seconds": 0.0, "capped": false, "gold": 0, "sold": 0, "items": {}}
	away_report["seconds"] = float(away_report["seconds"]) + seconds
	away_report["capped"] = bool(away_report["capped"]) or capped
	away_report["gold"] = int(away_report["gold"]) + int(report["gold"])
	away_report["sold"] = int(away_report["sold"]) + int(report["sold"])
	var items: Dictionary = away_report["items"]
	var gained: Dictionary = report["items"]
	for item_id in gained:
		items[item_id] = int(items.get(item_id, 0)) + int(gained[item_id])


func get_pet_hat(uid: String) -> String:
	var idx := _find_pet_index(uid)
	if idx < 0:
		return ""
	return str(owned_pets[idx].get("hat", "")).strip_edges()


func try_equip_pet_hat(uid: String, hat_id: String) -> bool:
	if not PetHatCatalog.can_wear(hat_id):
		return false
	var idx := _find_pet_index(uid)
	if idx < 0 or count_item(hat_id) <= 0:
		return false
	var current := str(owned_pets[idx].get("hat", "")).strip_edges()
	if current == hat_id:
		return true
	if remove_item(hat_id, 1) < 1:
		return false
	if not current.is_empty() and PetHatCatalog.can_wear(current):
		var leftover := add_item(current, 1)
		if leftover > 0:
			add_item(hat_id, 1)
			return false
	owned_pets[idx]["hat"] = hat_id
	save()
	pet_hat_changed.emit(uid)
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
	pet_hat_changed.emit(uid)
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
			if not hat_id.is_empty() and not PetHatCatalog.can_wear(hat_id):
				hat_id = ""
			var location := str(entry.get("location", "")).strip_edges()
			if location not in [PET_LOCATION_FORAGING, PET_LOCATION_FARMING, PET_LOCATION_SHOP, PET_LOCATION_WORKSHOP, PET_LOCATION_APIARY]:
				location = PET_LOCATION_HOME
			var xp := {}
			var raw_xp: Variant = entry.get("xp", {})
			if typeof(raw_xp) == TYPE_DICTIONARY:
				for job in PetLevels.JOBS:
					var amount := clampf(float(raw_xp.get(job, 0.0)), 0.0, float(PetLevels.max_xp()))
					if amount > 0.0:
						xp[job] = amount
			owned_pets.append({
				"uid": uid, "type": pet_type, "name": pet_name, "hat": hat_id, "location": location,
				"xp": xp,
			})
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


func set_hotbar_buttons(ids: Array[String]) -> void:
	if hotbar_buttons == ids:
		return
	hotbar_buttons = ids.duplicate()
	save()


func save() -> void:
	if _save_batch_depth > 0:
		_save_pending = true
		return
	var data := {
		"player_name": player_name,
		"player_appearance": player_appearance,
		"character_customization": character_customization,
		"gold": gold,
		"renown_xp": renown_xp,
		"pet_id": pet_id,
		"owned_pets": owned_pets.duplicate(true),
		"completed_level_ids": completed_level_ids,
		"bonus_claimed_location_ids": bonus_claimed_location_ids,
		"bag_slots": _serialize_bag_slots(),
		"placed_decor": _serialize_placed_decor(),
		"farm_tilled": farm_tilled.duplicate(true),
		"hotbar_buttons": hotbar_buttons.duplicate(),
		"foraging_active": foraging_active,
		"farm_active": farm_active,
		"farm_plots": farm_plots.duplicate(true),
		"farm_seed_checks": farm_seed_checks.duplicate(),
		"farm_priority_random": farm_priority_random,
		"farm_seed_order": farm_seed_order.duplicate(),
		"forage_level": forage_level,
		"requests": requests.duplicate(true),
		"shop_active": shop_active,
		"shop_tables": shop_tables.duplicate(true),
		"shop_item_checks": shop_item_checks.duplicate(),
		"shop_priority_random": shop_priority_random,
		"shop_item_order": shop_item_order.duplicate(),
		"workshop_active": workshop_active,
		"drying_checks": drying_checks.duplicate(),
		"drying_priority_random": drying_priority_random,
		"drying_order": drying_order.duplicate(),
		"drying_slots": drying_slots.duplicate(true),
		"tincture_checks": tincture_checks.duplicate(),
		"tincture_priority_random": tincture_priority_random,
		"tincture_order": tincture_order.duplicate(),
		"tincture_slots": tincture_slots.duplicate(true),
		"candle_checks": candle_checks.duplicate(),
		"candle_priority_random": candle_priority_random,
		"candle_order": candle_order.duplicate(),
		"candle_slots": candle_slots.duplicate(true),
		"idle_sim_at": idle_sim_at,
		"forage_sim_cursor": forage_sim_cursor,
		"farm_sim_cursor": farm_sim_cursor,
		"shop_sim_cursor": shop_sim_cursor,
		"workshop_sim_cursor": workshop_sim_cursor,
		"apiary_active": apiary_active,
		"apiary_hives": apiary_hives.duplicate(true),
		"apiary_sim_cursor": apiary_sim_cursor,
		"away_report": away_report.duplicate(true),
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
		"everything_free": everything_free,
		"show_fps": show_fps,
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
	renown_xp = clampi(int(data.get("renown_xp", 0)), 0, RenownLevels.max_xp())
	everything_free = bool(data.get("everything_free", false))
	show_fps = bool(data.get("show_fps", true))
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
	_load_bag_slots(data.get("bag_slots", []))
	_load_placed_decor(data.get("placed_decor", []))
	var farm_raw: Variant = data.get("farm_tilled", {})
	farm_tilled = farm_raw.duplicate(true) if typeof(farm_raw) == TYPE_DICTIONARY else {}
	hotbar_buttons.clear()
	var hotbar_raw: Variant = data.get("hotbar_buttons", [])
	if hotbar_raw is Array:
		for id in hotbar_raw:
			hotbar_buttons.append(str(id))
	foraging_active = bool(data.get("foraging_active", false))
	farm_active = bool(data.get("farm_active", false))
	farm_plots.clear()
	var plots_raw: Variant = data.get("farm_plots", [])
	if plots_raw is Array:
		for plot in plots_raw:
			farm_plots.append(plot.duplicate() if plot is Dictionary else {})
	farm_seed_checks.clear()
	var checks_raw: Variant = data.get("farm_seed_checks", [])
	if checks_raw is Array:
		for id in checks_raw:
			farm_seed_checks.append(str(id))
	farm_priority_random = bool(data.get("farm_priority_random", false))
	farm_seed_order.clear()
	var seed_order_raw: Variant = data.get("farm_seed_order", [])
	if seed_order_raw is Array:
		for id in seed_order_raw:
			farm_seed_order.append(str(id))
	forage_level = str(data.get("forage_level", ForageCatalog.DEFAULT_LEVEL))
	if not ForageCatalog.is_unlocked(forage_level, get_renown_level()):
		forage_level = ForageCatalog.highest_unlocked_id(get_renown_level())
	requests.clear()
	var requests_raw: Variant = data.get("requests", [])
	if requests_raw is Array:
		for entry in requests_raw:
			if entry is Dictionary:
				requests.append((entry as Dictionary).duplicate(true))
	shop_active = bool(data.get("shop_active", false))
	shop_tables.clear()
	var tables_raw: Variant = data.get("shop_tables", [])
	if tables_raw is Array:
		for table in tables_raw:
			shop_tables.append(table.duplicate() if table is Dictionary else {})
	shop_item_checks.clear()
	var shop_checks_raw: Variant = data.get("shop_item_checks", [])
	if shop_checks_raw is Array:
		for id in shop_checks_raw:
			shop_item_checks.append(str(id))
	shop_priority_random = bool(data.get("shop_priority_random", false))
	shop_item_order.clear()
	var shop_order_raw: Variant = data.get("shop_item_order", [])
	if shop_order_raw is Array:
		for id in shop_order_raw:
			shop_item_order.append(str(id))
	## Saves from before idle progress start counting from now (no catch-up).
	var now := Time.get_unix_time_from_system()
	idle_sim_at = float(data.get("idle_sim_at", now))
	forage_sim_cursor = float(data.get("forage_sim_cursor", idle_sim_at))
	farm_sim_cursor = float(data.get("farm_sim_cursor", idle_sim_at))
	shop_sim_cursor = float(data.get("shop_sim_cursor", idle_sim_at))
	workshop_active = bool(data.get("workshop_active", false))
	drying_checks.clear()
	var drying_checks_raw: Variant = data.get("drying_checks", [])
	if drying_checks_raw is Array:
		for id in drying_checks_raw:
			drying_checks.append(str(id))
	drying_priority_random = bool(data.get("drying_priority_random", false))
	drying_order.clear()
	var drying_order_raw: Variant = data.get("drying_order", [])
	if drying_order_raw is Array:
		for id in drying_order_raw:
			drying_order.append(str(id))
	drying_slots.clear()
	var drying_slots_raw: Variant = data.get("drying_slots", [])
	if drying_slots_raw is Array:
		for slot in drying_slots_raw:
			drying_slots.append(slot.duplicate() if slot is Dictionary else {})
	_ensure_drying_slots()
	tincture_checks.clear()
	var tincture_checks_raw: Variant = data.get("tincture_checks", [])
	if tincture_checks_raw is Array:
		for id in tincture_checks_raw:
			tincture_checks.append(str(id))
	tincture_priority_random = bool(data.get("tincture_priority_random", false))
	tincture_order.clear()
	var tincture_order_raw: Variant = data.get("tincture_order", [])
	if tincture_order_raw is Array:
		for id in tincture_order_raw:
			tincture_order.append(str(id))
	tincture_slots.clear()
	var tincture_slots_raw: Variant = data.get("tincture_slots", [])
	if tincture_slots_raw is Array:
		for slot in tincture_slots_raw:
			tincture_slots.append(slot.duplicate() if slot is Dictionary else {})
	_ensure_tincture_slots()
	candle_checks.clear()
	var candle_checks_raw: Variant = data.get("candle_checks", [])
	if candle_checks_raw is Array:
		for id in candle_checks_raw:
			candle_checks.append(str(id))
	candle_priority_random = bool(data.get("candle_priority_random", false))
	candle_order.clear()
	var candle_order_raw: Variant = data.get("candle_order", [])
	if candle_order_raw is Array:
		for id in candle_order_raw:
			candle_order.append(str(id))
	candle_slots.clear()
	var candle_slots_raw: Variant = data.get("candle_slots", [])
	if candle_slots_raw is Array:
		for slot in candle_slots_raw:
			candle_slots.append(slot.duplicate() if slot is Dictionary else {})
	_ensure_candle_slots()
	workshop_sim_cursor = float(data.get("workshop_sim_cursor", idle_sim_at))
	apiary_active = bool(data.get("apiary_active", false))
	apiary_hives.clear()
	var apiary_raw: Variant = data.get("apiary_hives", [])
	if apiary_raw is Array:
		for hive in apiary_raw:
			apiary_hives.append(hive.duplicate() if hive is Dictionary else {})
	_ensure_apiary_hives()
	apiary_sim_cursor = float(data.get("apiary_sim_cursor", idle_sim_at))
	var report_raw: Variant = data.get("away_report", {})
	away_report = (report_raw as Dictionary).duplicate(true) if report_raw is Dictionary else {}
	_refund_removed_area_decor()


## Décor from removed areas (Forest Two stumps, shop interior beds) can't be
## shown anywhere: stumps and their decorations go back to the bag.
func _refund_removed_area_decor() -> void:
	for i in range(placed_decor.size() - 1, -1, -1):
		var entry: Dictionary = placed_decor[i]
		if str(entry.get("scene", "")) == HOME_DECOR_SCENE:
			continue
		placed_decor.remove_at(i)
		var item_id := str(entry.get("item_id", ""))
		if not DecorCatalog.is_outdoor_placeable(item_id):
			continue
		var refunds: Array[String] = [item_id]
		var decorations: Dictionary = entry.get("decorations", {})
		for slot_key in decorations:
			refunds.append(str(decorations[slot_key]))
		for refund_id in refunds:
			if not refund_id.is_empty():
				_fill_empty_slots(refund_id, _stack_into_existing(refund_id, 1))


func _reset_game_data() -> void:
	player_name = ""
	player_appearance = "default"
	character_customization = {}
	gold = 0
	renown_xp = 0
	pet_id = ""
	owned_pets.clear()
	completed_level_ids.clear()
	bonus_claimed_location_ids.clear()
	bag_slots.clear()
	placed_decor.clear()
	farm_tilled.clear()
	hotbar_buttons.clear()
	foraging_active = false
	farm_active = false
	farm_plots.clear()
	farm_seed_checks.clear()
	farm_priority_random = false
	farm_seed_order.clear()
	forage_level = ForageCatalog.DEFAULT_LEVEL
	requests.clear()
	shop_active = false
	shop_tables.clear()
	shop_item_checks.clear()
	shop_priority_random = false
	shop_item_order.clear()
	workshop_active = false
	drying_checks.clear()
	drying_priority_random = false
	drying_order.clear()
	drying_slots.clear()
	tincture_checks.clear()
	tincture_priority_random = false
	tincture_order.clear()
	tincture_slots.clear()
	candle_checks.clear()
	candle_priority_random = false
	candle_order.clear()
	candle_slots.clear()
	idle_sim_at = 0.0
	forage_sim_cursor = 0.0
	farm_sim_cursor = 0.0
	shop_sim_cursor = 0.0
	workshop_sim_cursor = 0.0
	apiary_active = false
	apiary_hives.clear()
	apiary_sim_cursor = 0.0
	away_report = {}
	_live_jobs.clear()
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
	everything_free = false
	show_fps = true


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
