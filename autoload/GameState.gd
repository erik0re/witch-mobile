extends Node

## An item on shop table `table_index` sold for `price` gold (already in `gold`).
signal shop_item_sold(table_index: int, item_id: String, price: int)
## A shop table was bought (shop_table_count grew).
signal shop_tables_changed
## A farm plot was bought (farm_plot_count grew).
signal farm_plots_changed
## An apiary hive or flower plot was bought.
signal apiary_upgrades_changed
## The summoning circle started charging, granted a buff, or went quiet.
signal circle_buff_changed
## A workshop table was bought, sold, moved, or granted.
signal workshop_tables_changed
## A pet's hat was put on or taken off (CottagePet nodes update themselves).
signal pet_hat_changed(uid: String)
## renown_xp changed (see RenownLevels).
signal renown_changed
signal forage_level_changed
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
const PET_LOCATION_MINING := "mining"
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
## Plots the player owns. The rest of the grid stays hidden until bought.
var farm_plot_count: int = FarmCatalog.START_PLOTS
## Seed item id the player chose for each plot. Empty until they pick one.
## Harvesting does not clear it; the pet replants that seed when the plot is empty.
var farm_assignments: Array[String] = []
## Seed item ids ticked in the farm's Seeds menu (no longer used for planting).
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
## True once a pet has been sent mining (see start_mining).
var mining_active: bool = false
## Mining level picked in the mining Levels menu (MineCatalog id).
var mine_level: String = MineCatalog.DEFAULT_LEVEL
## The three requests on the board (easy, medium, hard). Each is
## { "difficulty", "lines": [{ "item_id", "count" }] }.
var requests: Array[Dictionary] = []
## True once a pet has been assigned to the item shop (see start_shop).
var shop_active: bool = false
## One entry per shop table (ItemShopCatalog.TABLE_COUNT): {} when empty, else
## { "item_id", "placed_at": unix seconds, "rolls": sale chances already rolled }.
var shop_tables: Array[Dictionary] = []
## Item id each table should stock next, or "" for a plus. Kept after a sale
## so the shopkeeper puts the same thing back when the bag has one.
var shop_assignments: Array[String] = []
## How many grid slots are built. The rest of the grid is bought from the
## shop upgrades panel.
var shop_table_count: int = ItemShopCatalog.START_TABLES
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
## Recipe chosen for each drying hook. Two hooks per table. "" is unassigned.
var drying_assignments: Array[String] = []
## Drying menu "Priority": false = hang the topmost ticked plant first.
var drying_priority_random: bool = false
## Plant ids in the player's dragged order (see drying_priority_order).
var drying_order: Array[String] = []
## One entry per drying hook (WorkshopCatalog.SLOT_COUNT): {} when empty, else
## { "plant_id", "hung_at": unix seconds the herb was hung }.
var drying_slots: Array[Dictionary] = []
## Plant ids ticked in the Tinctures menu (brewed from the matching dried herb).
var tincture_checks: Array[String] = []
## Plant chosen for each tincture table. "" is unassigned.
var tincture_assignments: Array[String] = []
## Tinctures menu "Priority": false = brew the topmost ticked recipe first.
var tincture_priority_random: bool = false
## Plant ids in the player's dragged tincture order.
var tincture_order: Array[String] = []
## One entry per tincture table: {} when empty, else
## { "plant_id", "started_at": unix seconds brewing began }.
var tincture_slots: Array[Dictionary] = []
## Candle colors ticked in the Candles menu.
var candle_checks: Array[String] = []
## Candle chosen for each candle table. "" is unassigned.
var candle_assignments: Array[String] = []
## Candles menu "Priority": false = pour the topmost ticked color first.
var candle_priority_random: bool = false
## Candle ids in the player's dragged order.
var candle_order: Array[String] = []
## One entry per candle table: {} when empty, else
## { "recipe", "started_at": unix seconds the candle was poured }.
## Older saves stored "color" instead of "recipe".
var candle_slots: Array[Dictionary] = []
## Jar ids ticked in the Jars menu.
var jar_checks: Array[String] = []
## Jar chosen for each jar table. "" is unassigned.
var jar_assignments: Array[String] = []
## How many tables each station owns, and which grid cell each one sits on.
var drying_table_count: int = 0
var drying_cells: Array[int] = []
var drying_gifted: bool = false
var tincture_table_count: int = 0
var tincture_cells: Array[int] = []
var tincture_gifted: bool = false
var candle_table_count: int = 0
var candle_cells: Array[int] = []
var candle_gifted: bool = false
var jar_table_count: int = 0
var jar_cells: Array[int] = []
var jar_gifted: bool = false
## Jars menu "Priority": false = seal the topmost ticked jar first.
var jar_priority_random: bool = false
## Jar ids in the player's dragged order.
var jar_order: Array[String] = []
## One entry per jar table: {} when empty, else
## { "recipe", "started_at": unix seconds the jar was started }.
var jar_slots: Array[Dictionary] = []
## Idle progress (see IdleSim): unix seconds the background sim last ran up to,
## and each job pet's "free again at" cursor. 0 = not started yet.
var idle_sim_at: float = 0.0
## Summoning circle at home. `circle_anchor` is when charging began (0 if no
## circle is down). Every CHARGE_SECONDS a buff is rolled and the bar starts
## over, even while that buff is still running. `circle_rolled` is how many of
## those buffs have already been chosen. `circle_buffs` holds ones the sim has
## not finished with yet: { id, start, end }.
var circle_anchor: float = 0.0
var circle_rolled: int = 0
var circle_buffs: Array[Dictionary] = []
## When set, the next buff rolled is this id (then it clears). Tests use it.
var circle_forced_buff: String = ""
var _circle_windows: Array[Dictionary] = []
var _buff_layer: CanvasLayer
var _buff_box: VBoxContainer
var forage_sim_cursor: float = 0.0
var mine_sim_cursor: float = 0.0
var farm_sim_cursor: float = 0.0
var shop_sim_cursor: float = 0.0
var workshop_sim_cursor: float = 0.0
## True once a pet has been assigned to the apiary (see start_apiary).
var apiary_active: bool = false
## One entry per hive: { phase: tend/wait/harvest, wait_until, remaining, product }.
## A waiting hive stores wait_until while a beekeeper is assigned, and remaining
## while the job is paused so the hive doesn't finish with nobody tending it.
var apiary_hives: Array[Dictionary] = []
## Hives the player owns. Two are free; four more can be bought, six at most.
var apiary_hive_count: int = ApiaryCatalog.START_HIVES
## One flower plot per hive, bought separately. { seed, planted_at } while a
## plant is growing or standing full-grown. It is never harvested.
var apiary_plots: Array[Dictionary] = []
var apiary_plot_count: int = 0
var apiary_sim_cursor: float = 0.0
## Earnings from a catch-up (time away) not yet shown to the player:
## { seconds, capped, gold, sold, items: { item_id: count } }, or {} if none.
var away_report: Dictionary = {}
## Level-up popups still waiting to be shown, earliest first.
## { kind: "renown"|"pet", at: unix time, level, and for a pet: uid, job, name, pet_type }.
var pending_level_ups: Array[Dictionary] = []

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
		if not is_equal_approx(Engine.time_scale, 1.0):
			Engine.time_scale = 1.0
		if _buff_box != null:
			_buff_box.visible = false
		return
	var now := Time.get_unix_time_from_system()
	_sync_time_scale(now)
	_sync_banner(now)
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
	while bag_slots.size() < BAG_SLOT_COUNT:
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
	for i in bag_slots.size():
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
			_touch_circle()
			save()
			return
	placed_decor.append(entry.duplicate(true))
	_touch_circle()
	save()


func remove_placed_decor(uid: String) -> Dictionary:
	for i in placed_decor.size():
		if str(placed_decor[i].get("uid", "")) == uid:
			var entry: Dictionary = placed_decor[i].duplicate(true)
			placed_decor.remove_at(i)
			_touch_circle()
			save()
			return entry
	return {}


func clear_placed_decor() -> void:
	placed_decor.clear()
	_touch_circle()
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
	for i in bag_slots.size():
		var slot := bag_slots[i]
		if slot.get("item_id", "") != item_id:
			continue
		var quantity := int(slot.get("quantity", 0))
		if quantity <= 0:
			continue
		slot["quantity"] = quantity + remaining
		bag_slots[i] = slot
		return 0
	return remaining


func _fill_empty_slots(item_id: String, amount: int) -> int:
	var remaining := amount
	while remaining > 0:
		var slot_index := _first_empty_slot_index()
		if slot_index < 0:
			break
		var added := remaining
		bag_slots[slot_index] = {"item_id": item_id, "quantity": added}
		remaining -= added
	return remaining


func _first_empty_slot_index() -> int:
	for i in bag_slots.size():
		if _slot_is_empty(bag_slots[i]):
			return i
	bag_slots.append(_empty_slot())
	return bag_slots.size() - 1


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
	for i in bag_slots.size():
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
	bag_slots.clear()
	if typeof(data) != TYPE_ARRAY:
		ensure_bag_initialized()
		_seed_starter_items_if_empty()
		_purge_legacy_bag_filler()
		return
	var saved: Array = data
	for entry in saved:
		if typeof(entry) != TYPE_DICTIONARY:
			bag_slots.append(_empty_slot())
			continue
		var slot: Dictionary = entry
		var item_id := str(slot.get("item_id", ""))
		var quantity := int(slot.get("quantity", 0))
		if item_id.is_empty() or quantity <= 0:
			bag_slots.append(_empty_slot())
			continue
		bag_slots.append({"item_id": item_id, "quantity": quantity})
	ensure_bag_initialized()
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
		changed = true
	var gold_earned := gold_for_score(run_score)
	if gold_earned > 0:
		gold += gold_earned
		changed = true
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


func gold_for_score(run_score: int) -> int:
	## 1 gold per 10 score points. Pipes and spells pay this every run.
	## Wolf chase pays it on top of its distance gold.
	return maxi(0, int(float(run_score) / 10.0))


func gold_for_distance_m(distance_m: int) -> int:
	## 1 gold per 100 meters traveled (broom / witchy wings).
	return maxi(0, int(float(distance_m) / 100.0))


func gold_for_wolf_chase_distance_m(distance_m: int) -> int:
	## Wolf chase distance: 10 gold per 100 meters.
	return maxi(0, int(float(distance_m) / 100.0) * 10)


func gold_for_wolf_chase_run(distance_m: int, run_score: int) -> int:
	## Distance gold + 1 gold per 10 score points.
	return gold_for_wolf_chase_distance_m(distance_m) + gold_for_score(run_score)


func get_spell_seeker_best_score(level_id: String) -> int:
	return int(spell_seeker_best_scores.get(level_id, 0))


func record_spell_seeker_run(level_id: String, run_score: int) -> bool:
	var gold_earned := gold_for_score(run_score)
	if gold_earned > 0:
		gold += gold_earned
	var best := get_spell_seeker_best_score(level_id)
	if run_score <= best:
		if gold_earned > 0:
			save()
		return false
	spell_seeker_best_scores[level_id] = run_score
	save()
	return true


## Adds renown XP (capped at the last level). `save_now` = false when the caller
## saves afterwards (IdleSim batches its sales).
func add_renown_xp(amount: int, save_now := true, at := -1.0) -> void:
	var before := RenownLevels.level_for(renown_xp)
	var next := clampi(renown_xp + amount, 0, RenownLevels.max_xp())
	if next == renown_xp:
		return
	renown_xp = next
	var when := at if at >= 0.0 else Time.get_unix_time_from_system()
	for level in range(before + 1, RenownLevels.level_for(renown_xp) + 1):
		_enqueue_level_up({"kind": "renown", "at": when, "level": level})
	var leveled := RenownLevels.level_for(renown_xp) > before
	if save_now:
		save()
	renown_changed.emit()
	if leveled:
		_gift_workshop_tables(save_now)


func get_renown_level() -> int:
	return RenownLevels.level_for(renown_xp)


func has_pending_level_up() -> bool:
	return not pending_level_ups.is_empty()


## The level-up popup that should appear next, or {} if none.
func pending_level_up() -> Dictionary:
	if pending_level_ups.is_empty():
		return {}
	return pending_level_ups[0].duplicate(true)


func dismiss_level_up() -> void:
	if pending_level_ups.is_empty():
		return
	pending_level_ups.remove_at(0)
	save()


## Inserts `entry` so earlier times stay ahead. The same time keeps the order
## they were gained (a later call with an equal time waits behind).
func _enqueue_level_up(entry: Dictionary) -> void:
	if not _accept_level_up(entry):
		return
	var kind := str(entry.get("kind", ""))
	var level := int(entry.get("level", 0))
	for existing in pending_level_ups:
		if str(existing.get("kind", "")) != kind or int(existing.get("level", 0)) != level:
			continue
		if kind == "renown":
			return
		if str(existing.get("uid", "")) == str(entry.get("uid", "")) and str(existing.get("job", "")) == str(entry.get("job", "")):
			return
	var at := float(entry.get("at", 0.0))
	var index := 0
	while index < pending_level_ups.size() and float(pending_level_ups[index].get("at", 0.0)) <= at:
		index += 1
	pending_level_ups.insert(index, entry)


func _accept_level_up(entry: Dictionary) -> bool:
	var kind := str(entry.get("kind", ""))
	var level := int(entry.get("level", 0))
	if kind == "renown":
		return level >= 2 and level <= RenownLevels.MAX_LEVEL
	if kind == "pet":
		var job := str(entry.get("job", ""))
		return (
			level >= 2
			and level <= PetLevels.MAX_LEVEL
			and job in PetLevels.JOBS
			and not str(entry.get("uid", "")).is_empty()
		)
	return false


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
	_release_locked_work(false)
	save()
	renown_changed.emit()
	clamp_forage_level()
	clamp_mine_level()
	_gift_workshop_tables(true)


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


## Sets every owned pet back to level 1 on every job.
func reset_pet_levels() -> void:
	var changed := false
	for entry in owned_pets:
		var xp: Variant = entry.get("xp", {})
		if xp is Dictionary and (xp as Dictionary).is_empty():
			continue
		entry["xp"] = {}
		changed = true
	var kept: Array[Dictionary] = []
	for notice in pending_level_ups:
		if str(notice.get("kind", "")) == "pet":
			changed = true
			continue
		kept.append(notice)
	pending_level_ups = kept
	if not changed:
		return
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


## Buys one fashion-store decor piece into the bag. Refunds the gold if it won't fit.
func try_buy_decor(item_id: String) -> bool:
	if not DecorCatalog.is_sold(item_id):
		return false
	var price := DecorCatalog.buy_price(item_id)
	if not try_spend_gold(price):
		return false
	if add_item(item_id, 1) != 0:
		add_gold(buy_price(price))
		return false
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
func _award_job_xp(seconds: float, ended_at := -1.0) -> void:
	if seconds <= 0.0:
		return
	var gained := seconds / 60.0 * PetLevels.XP_PER_MINUTE
	var cap := float(PetLevels.max_xp())
	var end := ended_at if ended_at >= 0.0 else Time.get_unix_time_from_system()
	var start := end - seconds
	var rate := PetLevels.XP_PER_MINUTE / 60.0
	for entry in owned_pets:
		var job := PetLevels.job_at(get_pet_location(entry))
		if job.is_empty() or not _is_job_active(job):
			continue
		var xp: Dictionary = entry.get("xp", {})
		var before_xp := float(xp.get(job, 0.0))
		var after_xp := minf(cap, before_xp + gained)
		xp[job] = after_xp
		entry["xp"] = xp
		var before_level := PetLevels.level_for(before_xp)
		var after_level := PetLevels.level_for(after_xp)
		for level in range(before_level + 1, after_level + 1):
			var need := float(PetLevels.total_xp_for(level))
			var offset := 0.0 if rate <= 0.0 else (need - before_xp) / rate
			_enqueue_level_up({
				"kind": "pet",
				"at": start + clampf(offset, 0.0, seconds),
				"level": level,
				"uid": str(entry.get("uid", "")),
				"job": job,
				"name": str(entry.get("name", "")),
				"pet_type": str(entry.get("type", "")),
			})


func _is_job_active(job: String) -> bool:
	if not _job_renown_open(job):
		return false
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
		IdleSim.JOB_MINING:
			return mining_active
	return false


## Foraging and the shop are open from the start. The farm, workshop, and
## apiary stay shut until renown opens them.
func _job_renown_open(job: String) -> bool:
	var level := get_renown_level()
	match job:
		IdleSim.JOB_FARM:
			return RenownUnlocks.farm_unlocked(level)
		IdleSim.JOB_CRAFTING:
			return RenownUnlocks.drying_unlocked(level)
		IdleSim.JOB_BEEKEEPING:
			return RenownUnlocks.apiary_unlocked(level)
		IdleSim.JOB_MINING:
			return RenownUnlocks.mining_unlocked(level)
		_:
			return true


func _craft_kind_unlocked(kind: String) -> bool:
	var level := get_renown_level()
	match kind:
		"tincture":
			return RenownUnlocks.tincture_unlocked(level)
		"candle":
			return RenownUnlocks.candle_unlocked(level)
		"jar":
			return RenownUnlocks.jar_unlocked(level)
		_:
			return RenownUnlocks.drying_unlocked(level)


## A locked job has no worker, no saved table or plot choice, and no pet XP.
func _release_locked_work(save_now: bool) -> void:
	var level := get_renown_level()
	var changed := false
	if not RenownUnlocks.farm_unlocked(level):
		changed = _send_pets_home(PET_LOCATION_FARMING) or changed
		if farm_active:
			farm_active = false
			changed = true
		changed = _blank_string_list(farm_assignments) or changed
		changed = _clear_job_progress(IdleSim.JOB_FARM) or changed
	if not RenownUnlocks.drying_unlocked(level):
		changed = _send_pets_home(PET_LOCATION_WORKSHOP) or changed
		if workshop_active:
			workshop_active = false
			changed = true
		var kinds: Array[String] = ["dry", "tincture", "candle", "jar"]
		for kind in kinds:
			changed = _blank_craft_assignments(kind) or changed
		changed = _clear_job_progress(IdleSim.JOB_CRAFTING) or changed
	else:
		if not RenownUnlocks.tincture_unlocked(level):
			changed = _blank_craft_assignments("tincture") or changed
		if not RenownUnlocks.candle_unlocked(level):
			changed = _blank_craft_assignments("candle") or changed
		if not RenownUnlocks.jar_unlocked(level):
			changed = _blank_craft_assignments("jar") or changed
	if not RenownUnlocks.apiary_unlocked(level):
		changed = _send_pets_home(PET_LOCATION_APIARY) or changed
		if apiary_active:
			apiary_active = false
			changed = true
		changed = _blank_locked_apiary() or changed
		changed = _clear_job_progress(IdleSim.JOB_BEEKEEPING) or changed
	if not RenownUnlocks.mining_unlocked(level):
		changed = _send_pets_home(PET_LOCATION_MINING) or changed
		if mining_active:
			mining_active = false
			changed = true
		changed = _clear_job_progress(IdleSim.JOB_MINING) or changed
	if changed and save_now:
		save()


func _send_pets_home(location: String) -> bool:
	var changed := false
	for entry in owned_pets:
		if get_pet_location(entry) != location:
			continue
		entry["location"] = PET_LOCATION_HOME
		changed = true
	return changed


func _blank_string_list(list: Array[String]) -> bool:
	var changed := false
	for i in list.size():
		if list[i].is_empty():
			continue
		list[i] = ""
		changed = true
	return changed


func _blank_craft_assignments(kind: String) -> bool:
	var list := _assignment_list(kind)
	var had := false
	for recipe in list:
		if not recipe.is_empty():
			had = true
			break
	if had:
		_clear_workshop_assignments(kind)
	return had


func _blank_locked_apiary() -> bool:
	var changed := false
	for i in apiary_hives.size():
		var hive: Dictionary = apiary_hives[i]
		var idle := str(hive.get("phase", "")) == ApiaryCatalog.PHASE_TEND and str(hive.get("product", "")).is_empty() and float(hive.get("wait_until", 0.0)) <= 0.0
		if idle:
			continue
		apiary_hives[i] = _blank_hive()
		changed = true
	return changed


func _clear_job_progress(job: String) -> bool:
	var changed := false
	for entry in owned_pets:
		var xp: Dictionary = entry.get("xp", {})
		if float(xp.get(job, 0.0)) <= 0.0:
			continue
		xp.erase(job)
		entry["xp"] = xp
		changed = true
	var kept: Array[Dictionary] = []
	var dropped := false
	for notice in pending_level_ups:
		if str(notice.get("kind", "")) == "pet" and str(notice.get("job", "")) == job:
			dropped = true
			continue
		kept.append(notice)
	if dropped:
		pending_level_ups = kept
		changed = true
	return changed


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


func get_mining_pet() -> Dictionary:
	return get_pet_at(PET_LOCATION_MINING)


func is_mining_active() -> bool:
	return mining_active and not get_mining_pet().is_empty() and RenownUnlocks.mining_unlocked(get_renown_level())


func start_mining(uid: String) -> bool:
	if not RenownUnlocks.mining_unlocked(get_renown_level()):
		return false
	if not _assign_pet(uid, PET_LOCATION_MINING):
		return false
	mining_active = true
	save()
	return true


func set_mine_level(level_id: String) -> void:
	if level_id == mine_level or not MineCatalog.is_unlocked(level_id, get_renown_level()):
		return
	mine_level = level_id
	save()


func clamp_mine_level() -> void:
	if MineCatalog.is_unlocked(mine_level, get_renown_level()):
		return
	var next: String = MineCatalog.highest_unlocked_id(get_renown_level())
	if next == mine_level:
		return
	mine_level = next
	save()


func get_farm_pet() -> Dictionary:
	return get_pet_at(PET_LOCATION_FARMING)


func is_farm_active() -> bool:
	return farm_active and not get_farm_pet().is_empty() and RenownUnlocks.farm_unlocked(get_renown_level())


## Assigns `uid` to the farm (any previous farmer goes home) and activates it.
func start_farming(uid: String) -> bool:
	if not RenownUnlocks.farm_unlocked(get_renown_level()):
		return false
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


func get_farm_plot_count() -> int:
	return clampi(farm_plot_count, FarmCatalog.START_PLOTS, FarmCatalog.PLOT_COUNT)


## Buys the next plot for PLOT_PRICE. False when the grid is full or gold is short.
func try_buy_farm_plot() -> bool:
	if get_farm_plot_count() >= FarmCatalog.PLOT_COUNT:
		return false
	if not try_spend_gold(FarmCatalog.PLOT_PRICE):
		return false
	farm_plot_count = get_farm_plot_count() + 1
	save()
	farm_plots_changed.emit()
	return true


func get_farm_plot(index: int) -> Dictionary:
	if index < 0 or index >= farm_plots.size():
		return {}
	return farm_plots[index]


## `plot` is {} (empty) or { seed, watered_at } — see farm_plots.
func set_farm_plot(index: int, plot: Dictionary) -> void:
	if index < 0 or index >= get_farm_plot_count():
		return
	while farm_plots.size() <= index:
		farm_plots.append({})
	farm_plots[index] = plot.duplicate()
	save()


func get_farm_assignment(index: int) -> String:
	if not RenownUnlocks.farm_unlocked(get_renown_level()):
		return ""
	if index < 0 or index >= farm_assignments.size():
		return ""
	var seed := farm_assignments[index]
	return seed if FarmCatalog.is_seed(seed) else ""


## Remembers which seed plot `index` should grow. Pass "" to clear it.
func set_farm_assignment(index: int, seed_id: String) -> void:
	if not RenownUnlocks.farm_unlocked(get_renown_level()):
		return
	if index < 0 or index >= get_farm_plot_count():
		return
	if not seed_id.is_empty() and not FarmCatalog.is_seed(seed_id):
		return
	while farm_assignments.size() <= index:
		farm_assignments.append("")
	if farm_assignments[index] == seed_id:
		return
	farm_assignments[index] = seed_id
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


## Spends the request's items, grants its renown XP and gold, and posts a
## replacement. Gold is priced at the renown the player has before the XP.
func complete_request(index: int) -> bool:
	begin_save_batch()
	ensure_requests()
	if not request_is_ready(index):
		end_save_batch()
		return false
	var req: Dictionary = requests[index]
	var gold := RequestBoard.gold_for_request(req)
	for line in req.get("lines", []):
		remove_item(str(line.get("item_id", "")), int(line.get("count", 0)))
	add_gold(gold)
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
	forage_level_changed.emit()


## A saved level above the current renown drops to the highest one still open.
func clamp_forage_level() -> void:
	if ForageCatalog.is_unlocked(forage_level, get_renown_level()):
		return
	forage_level = ForageCatalog.highest_unlocked_id(get_renown_level())
	save()
	forage_level_changed.emit()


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
	return (
		workshop_active
		and not get_workshop_pet().is_empty()
		and RenownUnlocks.drying_unlocked(get_renown_level())
	)


## Assigns `uid` to the workshop (any previous crafter goes home).
func start_workshop(uid: String) -> bool:
	if not RenownUnlocks.drying_unlocked(get_renown_level()):
		return false
	if not _assign_pet(uid, PET_LOCATION_WORKSHOP):
		return false
	workshop_active = true
	save()
	return true


func get_apiary_pet() -> Dictionary:
	return get_pet_at(PET_LOCATION_APIARY)


func is_apiary_active() -> bool:
	return (
		apiary_active
		and not get_apiary_pet().is_empty()
		and RenownUnlocks.apiary_unlocked(get_renown_level())
	)


## Assigns `uid` to the apiary (any previous beekeeper goes home).
func start_apiary(uid: String) -> bool:
	if not RenownUnlocks.apiary_unlocked(get_renown_level()):
		return false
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
	var count := get_apiary_hive_count()
	while apiary_hives.size() < count:
		apiary_hives.append(_blank_hive())
	if apiary_hives.size() > count:
		apiary_hives.resize(count)
	for i in apiary_hives.size():
		if apiary_hives[i].is_empty():
			apiary_hives[i] = _blank_hive()
	var plots := get_apiary_plot_count()
	while apiary_plots.size() < plots:
		apiary_plots.append({})
	if apiary_plots.size() > plots:
		apiary_plots.resize(plots)


func get_apiary_hive_count() -> int:
	return clampi(apiary_hive_count, ApiaryCatalog.START_HIVES, ApiaryCatalog.MAX_HIVES)


func try_buy_apiary_hive() -> bool:
	if get_apiary_hive_count() >= ApiaryCatalog.MAX_HIVES:
		return false
	if not try_spend_gold(ApiaryCatalog.HIVE_PRICE):
		return false
	apiary_hive_count = get_apiary_hive_count() + 1
	_ensure_apiary_hives()
	save()
	apiary_upgrades_changed.emit()
	return true


func get_apiary_plot_count() -> int:
	return clampi(apiary_plot_count, 0, get_apiary_hive_count())


func try_buy_apiary_plot() -> bool:
	if get_apiary_plot_count() >= get_apiary_hive_count():
		return false
	if not try_spend_gold(ApiaryCatalog.PLOT_PRICE):
		return false
	apiary_plot_count = get_apiary_plot_count() + 1
	_ensure_apiary_hives()
	save()
	apiary_upgrades_changed.emit()
	return true


func get_apiary_plot(index: int) -> Dictionary:
	_ensure_apiary_hives()
	if index < 0 or index >= apiary_plots.size():
		return {}
	return apiary_plots[index].duplicate()


## Plants `seed_id` on plot `index`, taking one seed from the bag. A plant
## already there gives its seed back first. The plant grows and then stays.
func plant_apiary_plot(index: int, seed_id: String) -> bool:
	_ensure_apiary_hives()
	if index < 0 or index >= get_apiary_plot_count() or not FarmCatalog.is_seed(seed_id):
		return false
	var current := str(get_apiary_plot(index).get("seed", ""))
	if current == seed_id and float(get_apiary_plot(index).get("planted_at", -1.0)) >= 0.0:
		return true
	if count_item(seed_id) < 1:
		return false
	if not current.is_empty():
		add_item(current, 1)
	if remove_item(seed_id, 1) < 1:
		return false
	apiary_plots[index] = {"seed": seed_id, "planted_at": Time.get_unix_time_from_system()}
	save()
	return true


## Puts the plot's seed back in the bag and leaves the dirt empty.
func clear_apiary_plot(index: int) -> void:
	_ensure_apiary_hives()
	if index < 0 or index >= apiary_plots.size():
		return
	var seed_id := str(apiary_plots[index].get("seed", ""))
	if not seed_id.is_empty():
		add_item(seed_id, 1)
	apiary_plots[index] = {}
	save()


func apiary_plot_ready(index: int, at: float) -> bool:
	var plot := get_apiary_plot(index)
	var seed_id := str(plot.get("seed", ""))
	if seed_id.is_empty():
		return false
	var grown := {"seed": seed_id, "watered_at": float(plot.get("planted_at", -1.0))}
	return FarmCatalog.stage_of(grown, at) == FarmCatalog.Stage.READY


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
		if float(hive.get("wait_until", 0.0)) <= 0.0 and float(hive.get("wait_from", -1.0)) < 0.0:
			continue
		var from := float(hive.get("wait_from", -1.0))
		var need := float(hive.get("wait_need", hive.get("remaining", 0.0)))
		if from >= 0.0:
			hive["remaining"] = maxf(0.0, need - circle_work_between(from, now, CircleBuffs.APIARY))
		else:
			hive["remaining"] = maxf(0.0, float(hive["wait_until"]) - now)
		hive["wait_until"] = 0.0
		hive["wait_from"] = -1.0
		hive["wait_need"] = float(hive["remaining"])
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
		hive["wait_from"] = now
		hive["wait_need"] = float(hive.get("remaining", 0.0))
		hive["wait_until"] = now + float(hive["wait_need"])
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
		var from := float(hive.get("wait_from", -1.0))
		var need := float(hive.get("wait_need", 0.0))
		if from >= 0.0:
			if circle_work_between(from, at, CircleBuffs.APIARY) + 0.001 < need:
				continue
		elif at < float(hive.get("wait_until", 0.0)):
			continue
		var produced := _apiary_randf(rng) < ApiaryCatalog.PRODUCE_CHANCE
		if produced:
			var honey := _apiary_randf(rng) < ApiaryCatalog.HONEY_CHANCE
			if honey:
				var flavored := ""
				if apiary_plot_ready(i, at) and _apiary_randf(rng) < ApiaryCatalog.FLAVOR_CHANCE:
					var crop := FarmCatalog.crop_for(str(get_apiary_plot(i).get("seed", "")))
					flavored = ApiaryCatalog.flavored_honey_id(crop)
				hive["product"] = flavored if not flavored.is_empty() else ApiaryCatalog.HONEY_ID
			else:
				hive["product"] = ApiaryCatalog.WAX_ID
			hive["phase"] = ApiaryCatalog.PHASE_HARVEST
		else:
			hive["product"] = ""
			hive["phase"] = ApiaryCatalog.PHASE_TEND
		hive["wait_until"] = 0.0
		hive["wait_from"] = -1.0
		hive["wait_need"] = 0.0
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
	hive["wait_from"] = at
	hive["wait_need"] = seconds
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
		var from := float(hive.get("wait_from", -1.0))
		if from >= 0.0:
			best = minf(best, circle_ready_wall(from, float(hive.get("wait_need", 0.0)), CircleBuffs.APIARY))
		else:
			best = minf(best, float(hive.get("wait_until", 0.0)))
	return best


func _apiary_randf(rng: Variant) -> float:
	if rng is RandomNumberGenerator:
		return (rng as RandomNumberGenerator).randf()
	return randf()


func drying_slot_count() -> int:
	return get_workshop_table_count("dry") * WorkshopCatalog.SLOTS_PER_TABLE


func _ensure_drying_slots() -> void:
	var need := maxi(drying_slot_count(), drying_slots.size())
	while drying_slots.size() < need:
		drying_slots.append({})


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
	return _workshop_span_done(float(slot.get("hung_at", 0.0)), at, seconds)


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
	return _workshop_span_left(float(slot.get("hung_at", 0.0)), at, total)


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
		best = minf(best, _workshop_span_ready(float(slot.get("hung_at", 0.0)), WorkshopCatalog.drying_seconds(plant) * mult))
	return best


## Takes one `plant_id` from the bag and hangs it. `hung_at` < 0 means now.
func try_hang_plant(index: int, plant_id: String, hung_at: float = -1.0) -> bool:
	if not RenownUnlocks.drying_unlocked(get_renown_level()):
		return false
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


## The recipe chosen for one workshop hook or table, or "".
## `kind` is "dry", "tincture", "candle", or "jar".
func get_craft_assignment(kind: String, slot: int) -> String:
	if not _craft_kind_unlocked(kind):
		return ""
	_ensure_craft_assignments()
	var list := _assignment_list(kind)
	if slot < 0 or slot >= list.size() or slot >= _assignment_limit(kind):
		return ""
	return list[slot]


## Remembers what that hook or table should make next. An unknown recipe is ignored.
func set_craft_assignment(kind: String, slot: int, recipe: String) -> void:
	if not _craft_kind_unlocked(kind):
		return
	_ensure_craft_assignments()
	var list := _assignment_list(kind)
	if slot < 0 or slot >= list.size() or slot >= _assignment_limit(kind):
		return
	recipe = _valid_assignment(kind, recipe)
	if list[slot] == recipe:
		return
	list[slot] = recipe
	save()


## True when that hook or table is empty, has a chosen recipe, and the bag can start it.
func craft_slot_can_start(kind: String, slot: int) -> bool:
	var recipe := get_craft_assignment(kind, slot)
	if recipe.is_empty():
		return false
	var level := get_renown_level()
	match kind:
		"dry":
			return (
				RenownUnlocks.drying_unlocked(level)
				and get_drying_slot(slot).is_empty()
				and count_item(recipe) > 0
			)
		"tincture":
			return (
				RenownUnlocks.tincture_unlocked(level)
				and get_tincture_slot(slot).is_empty()
				and count_item(WorkshopCatalog.dried_id(recipe)) > 0
			)
		"candle":
			return (
				RenownUnlocks.candle_unlocked(level)
				and get_candle_slot(slot).is_empty()
				and candles_makeable(recipe) > 0
			)
		"jar":
			return (
				RenownUnlocks.jar_unlocked(level)
				and get_jar_slot(slot).is_empty()
				and jars_makeable(recipe) > 0
			)
	return false


func _assignment_limit(kind: String) -> int:
	if kind == "dry":
		return drying_slot_count()
	return get_workshop_table_count(kind)


func _assignment_list(kind: String) -> Array[String]:
	match kind:
		"tincture":
			return tincture_assignments
		"candle":
			return candle_assignments
		"jar":
			return jar_assignments
		_:
			return drying_assignments


func _valid_assignment(kind: String, recipe: String) -> String:
	if recipe.is_empty():
		return ""
	var level := get_renown_level()
	match kind:
		"dry", "tincture":
			if WorkshopCatalog.is_plant(recipe) and RenownUnlocks.has_item(level, recipe):
				return recipe
		"candle":
			recipe = _normalize_candle_id(recipe)
			if not recipe.is_empty() and RenownUnlocks.has_item(level, recipe):
				return recipe
		"jar":
			if WorkshopCatalog.is_jar(recipe) and RenownUnlocks.has_item(level, recipe):
				return recipe
	return ""


func _ensure_craft_assignments() -> void:
	_pad_assignments(drying_assignments, maxi(drying_slot_count(), drying_assignments.size()))
	_pad_assignments(tincture_assignments, maxi(get_workshop_table_count("tincture"), tincture_assignments.size()))
	_pad_assignments(candle_assignments, maxi(get_workshop_table_count("candle"), candle_assignments.size()))
	_pad_assignments(jar_assignments, maxi(get_workshop_table_count("jar"), jar_assignments.size()))


func _pad_assignments(list: Array[String], limit: int) -> void:
	while list.size() < limit:
		list.append("")
	if list.size() > limit:
		list.resize(limit)


func _load_craft_assignments(data: Dictionary, key: String, list: Array[String], limit: int, kind: String) -> void:
	list.clear()
	var raw: Variant = data.get(key, [])
	if raw is Array:
		for id in raw:
			list.append(_valid_assignment(kind, str(id)))
			if list.size() >= limit:
				break
	_pad_assignments(list, limit)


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
	if not RenownUnlocks.drying_unlocked(get_renown_level()):
		return ""
	var ticked := drying_priority_order().filter(is_drying_checked)
	return _pick_by_priority(ticked, drying_priority_random)


func set_drying_priority_random(random: bool) -> void:
	if random == drying_priority_random:
		return
	drying_priority_random = random
	save()


func _ensure_tincture_slots() -> void:
	var need := maxi(get_workshop_table_count("tincture"), tincture_slots.size())
	while tincture_slots.size() < need:
		tincture_slots.append({})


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
	return _workshop_span_done(float(slot.get("started_at", 0.0)), at, seconds)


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
	return _workshop_span_left(float(slot.get("started_at", 0.0)), at, total)


func next_tincture_ready_time() -> float:
	_ensure_tincture_slots()
	var best := INF
	var uid := str(get_workshop_pet().get("uid", ""))
	var mult := PetLevels.drying_time_mult(uid)
	for slot in tincture_slots:
		var plant := str(slot.get("plant_id", ""))
		if plant.is_empty():
			continue
		best = minf(best, _workshop_span_ready(float(slot.get("started_at", 0.0)), WorkshopCatalog.brew_seconds(plant) * mult))
	return best


## Spends one dried herb and starts that tincture on table `index`.
func try_start_tincture(index: int, plant_id: String, started_at: float = -1.0) -> bool:
	if not RenownUnlocks.tincture_unlocked(get_renown_level()):
		return false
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
	if not RenownUnlocks.tincture_unlocked(get_renown_level()):
		return ""
	var ticked := tincture_priority_order().filter(is_tincture_checked)
	return _pick_by_priority(ticked, tincture_priority_random)


func set_tincture_priority_random(random: bool) -> void:
	if random == tincture_priority_random:
		return
	tincture_priority_random = random
	save()


func _ensure_candle_slots() -> void:
	var need := maxi(get_workshop_table_count("candle"), candle_slots.size())
	while candle_slots.size() < need:
		candle_slots.append({})


func get_candle_slot(index: int) -> Dictionary:
	_ensure_candle_slots()
	if index < 0 or index >= candle_slots.size():
		return {}
	return candle_slots[index]


## A jar id or candle id. Older slots stored a candle color instead.
func _craft_recipe_of(slot: Dictionary) -> String:
	var recipe := str(slot.get("recipe", ""))
	if not recipe.is_empty():
		return _normalize_craft_id(recipe)
	return _normalize_craft_id(str(slot.get("color", "")))


func get_candle_recipe(index: int) -> String:
	return _candle_recipe_of(get_candle_slot(index))


## A candle id, or "" when the slot is empty or holds something else.
func _candle_recipe_of(slot: Dictionary) -> String:
	var recipe := _craft_recipe_of(slot)
	if WorkshopCatalog.color_from_candle(recipe).is_empty():
		return ""
	return recipe


## Accepts a candle id or a bare candle color from an older save.
func _normalize_candle_id(raw: String) -> String:
	if not WorkshopCatalog.color_from_candle(raw).is_empty():
		return raw
	if WorkshopCatalog.is_candle_color(raw):
		return WorkshopCatalog.candle_id(raw)
	return ""


## Accepts a jar id, a candle id, or a bare candle color from an older save.
func _normalize_craft_id(raw: String) -> String:
	if WorkshopCatalog.is_jar(raw):
		return raw
	return _normalize_candle_id(raw)


func candle_ready_at(index: int, at: float) -> bool:
	var slot := get_candle_slot(index)
	var recipe := _candle_recipe_of(slot)
	if recipe.is_empty():
		return false
	var uid := str(get_workshop_pet().get("uid", ""))
	var seconds := WorkshopCatalog.craft_set_seconds(recipe) * PetLevels.drying_time_mult(uid)
	return _workshop_span_done(float(slot.get("started_at", 0.0)), at, seconds)


## Seconds until the craft on table `index` is done, 0 if it is, or -1 if the
## table is empty. `at` < 0 means now.
func candle_seconds_left(index: int, at: float = -1.0) -> float:
	var slot := get_candle_slot(index)
	var recipe := _candle_recipe_of(slot)
	if recipe.is_empty():
		return -1.0
	if at < 0.0:
		at = Time.get_unix_time_from_system()
	var uid := str(get_workshop_pet().get("uid", ""))
	var total := WorkshopCatalog.craft_set_seconds(recipe) * PetLevels.drying_time_mult(uid)
	return _workshop_span_left(float(slot.get("started_at", 0.0)), at, total)


func next_candle_ready_time() -> float:
	_ensure_candle_slots()
	var best := INF
	var uid := str(get_workshop_pet().get("uid", ""))
	var mult := PetLevels.drying_time_mult(uid)
	for slot in candle_slots:
		var recipe := _candle_recipe_of(slot)
		if recipe.is_empty():
			continue
		best = minf(best, _workshop_span_ready(float(slot.get("started_at", 0.0)), WorkshopCatalog.craft_set_seconds(recipe) * mult))
	return best


func is_candle_checked(recipe: String) -> bool:
	return _normalize_candle_id(recipe) in candle_checks


func set_candle_checked(recipe: String, checked: bool) -> void:
	recipe = _normalize_candle_id(recipe)
	if recipe.is_empty() or checked == is_candle_checked(recipe):
		return
	if checked:
		candle_checks.append(recipe)
	else:
		candle_checks.erase(recipe)
	save()


## Every candle, saved drag order first.
func candle_priority_order() -> Array[String]:
	return _full_candle_order()


func _full_candle_order() -> Array[String]:
	var out: Array[String] = []
	for id in candle_order:
		var recipe := _normalize_candle_id(str(id))
		if not recipe.is_empty() and recipe not in out:
			out.append(recipe)
	for color in WorkshopCatalog.CANDLE_COLORS:
		var recipe := WorkshopCatalog.candle_id(color)
		if recipe not in out:
			out.append(recipe)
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


## How many of `recipe` the bag can pour right now.
func candles_makeable(recipe: String) -> int:
	recipe = _normalize_candle_id(recipe)
	if recipe.is_empty():
		return 0
	var color := WorkshopCatalog.color_from_candle(recipe)
	var wax_count := count_item(WorkshopCatalog.WAX_ID)
	for dye in WorkshopCatalog.dyes_for(color):
		wax_count = mini(wax_count, tincture_count_of_color(dye))
	return wax_count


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


## The crafting recipe the crafter makes next, or "" if none is checked and stocked.
func pick_candle_to_pour() -> String:
	if not RenownUnlocks.candle_unlocked(get_renown_level()):
		return ""
	var ticked: Array[String] = []
	for recipe in candle_priority_order():
		if is_candle_checked(recipe) and candles_makeable(recipe) > 0:
			ticked.append(recipe)
	return _pick_by_priority(ticked, candle_priority_random)


## Spends one wax (and the candle's tinctures) and starts `recipe` on table `index`.
## Uses the cheapest tincture of each dye color.
func try_start_candle(index: int, recipe: String, started_at: float = -1.0) -> bool:
	if not RenownUnlocks.candle_unlocked(get_renown_level()):
		return false
	_ensure_candle_slots()
	recipe = _normalize_candle_id(recipe)
	if index < 0 or index >= candle_slots.size() or not candle_slots[index].is_empty():
		return false
	if recipe.is_empty() or candles_makeable(recipe) <= 0:
		return false
	var spent: Array[String] = []
	var color := WorkshopCatalog.color_from_candle(recipe)
	if remove_item(WorkshopCatalog.WAX_ID, 1) != 1:
		return false
	spent.append(WorkshopCatalog.WAX_ID)
	for dye in WorkshopCatalog.dyes_for(color):
		var dye_id := cheapest_tincture_of_color(dye)
		if dye_id.is_empty() or remove_item(dye_id, 1) != 1:
			for back in spent:
				add_item(back, 1)
			return false
		spent.append(dye_id)
	if started_at < 0.0:
		started_at = Time.get_unix_time_from_system()
	candle_slots[index] = {"recipe": recipe, "started_at": started_at}
	save()
	return true


## Puts a finished candle in the bag and clears the table.
func try_collect_candle(index: int, at: float) -> bool:
	if not candle_ready_at(index, at):
		return false
	var recipe := get_candle_recipe(index)
	if recipe.is_empty() or add_item(recipe, 1) > 0:
		return false
	candle_slots[index] = {}
	save()
	return true


func _ensure_jar_slots() -> void:
	var need := maxi(get_workshop_table_count("jar"), jar_slots.size())
	while jar_slots.size() < need:
		jar_slots.append({})


func get_jar_slot(index: int) -> Dictionary:
	_ensure_jar_slots()
	if index < 0 or index >= jar_slots.size():
		return {}
	return jar_slots[index]


func get_jar_recipe(index: int) -> String:
	var recipe := str(get_jar_slot(index).get("recipe", ""))
	return recipe if WorkshopCatalog.is_jar(recipe) else ""


func jar_ready_at(index: int, at: float) -> bool:
	var slot := get_jar_slot(index)
	var recipe := get_jar_recipe(index)
	if recipe.is_empty():
		return false
	var uid := str(get_workshop_pet().get("uid", ""))
	var seconds := WorkshopCatalog.craft_set_seconds(recipe) * PetLevels.drying_time_mult(uid)
	return _workshop_span_done(float(slot.get("started_at", 0.0)), at, seconds)


func jar_seconds_left(index: int, at: float = -1.0) -> float:
	var slot := get_jar_slot(index)
	var recipe := get_jar_recipe(index)
	if recipe.is_empty():
		return -1.0
	if at < 0.0:
		at = Time.get_unix_time_from_system()
	var uid := str(get_workshop_pet().get("uid", ""))
	var total := WorkshopCatalog.craft_set_seconds(recipe) * PetLevels.drying_time_mult(uid)
	return _workshop_span_left(float(slot.get("started_at", 0.0)), at, total)


func next_jar_ready_time() -> float:
	_ensure_jar_slots()
	var best := INF
	var uid := str(get_workshop_pet().get("uid", ""))
	var mult := PetLevels.drying_time_mult(uid)
	for slot in jar_slots:
		var recipe := str(slot.get("recipe", ""))
		if not WorkshopCatalog.is_jar(recipe):
			continue
		best = minf(best, _workshop_span_ready(float(slot.get("started_at", 0.0)), WorkshopCatalog.craft_set_seconds(recipe) * mult))
	return best


func is_jar_checked(jar_id: String) -> bool:
	return WorkshopCatalog.is_jar(jar_id) and jar_id in jar_checks


func set_jar_checked(jar_id: String, checked: bool) -> void:
	if not WorkshopCatalog.is_jar(jar_id) or checked == is_jar_checked(jar_id):
		return
	if checked:
		jar_checks.append(jar_id)
	else:
		jar_checks.erase(jar_id)
	save()


func jar_priority_order() -> Array[String]:
	var out: Array[String] = []
	for id in jar_order:
		if WorkshopCatalog.is_jar(id) and id not in out:
			out.append(id)
	for jar_id in WorkshopCatalog.JAR_IDS:
		if jar_id not in out:
			out.append(jar_id)
	return out


func set_jar_priority_order(shown: Array[String]) -> void:
	jar_order = _merge_order(jar_priority_order(), shown)
	save()


func set_jar_priority_random(random: bool) -> void:
	if random == jar_priority_random:
		return
	jar_priority_random = random
	save()


func jars_makeable(jar_id: String) -> int:
	if not WorkshopCatalog.is_jar(jar_id):
		return 0
	var need := {}
	for item_id in WorkshopCatalog.jar_ingredients(jar_id):
		need[item_id] = int(need.get(item_id, 0)) + 1
	var have := 999999
	for item_id in need.keys():
		var req := int(need[item_id])
		if req <= 0:
			continue
		have = mini(have, int(count_item(str(item_id)) / req))
	if have >= 999999:
		return 0
	return have


func pick_jar_to_seal() -> String:
	if not RenownUnlocks.jar_unlocked(get_renown_level()):
		return ""
	var ticked: Array[String] = []
	for jar_id in jar_priority_order():
		if is_jar_checked(jar_id) and jars_makeable(jar_id) > 0:
			ticked.append(jar_id)
	return _pick_by_priority(ticked, jar_priority_random)


func try_start_jar(index: int, jar_id: String, started_at: float = -1.0) -> bool:
	if not RenownUnlocks.jar_unlocked(get_renown_level()):
		return false
	_ensure_jar_slots()
	if not WorkshopCatalog.is_jar(jar_id):
		return false
	if index < 0 or index >= jar_slots.size() or not jar_slots[index].is_empty():
		return false
	if jars_makeable(jar_id) <= 0:
		return false
	var spent: Array[String] = []
	for item_id in WorkshopCatalog.jar_ingredients(jar_id):
		if remove_item(item_id, 1) != 1:
			for back in spent:
				add_item(back, 1)
			return false
		spent.append(item_id)
	if started_at < 0.0:
		started_at = Time.get_unix_time_from_system()
	jar_slots[index] = {"recipe": jar_id, "started_at": started_at}
	save()
	return true


func try_collect_jar(index: int, at: float) -> bool:
	if not jar_ready_at(index, at):
		return false
	var recipe := get_jar_recipe(index)
	if recipe.is_empty() or add_item(recipe, 1) > 0:
		return false
	jar_slots[index] = {}
	save()
	return true


## Older saves kept jars on the candle tables. Move those onto the jar row.
func _move_jars_off_candle_tables() -> void:
	var kept: Array[Dictionary] = []
	for slot in candle_slots:
		var recipe := _craft_recipe_of(slot)
		if WorkshopCatalog.is_jar(recipe):
			if jar_slots.size() < WorkshopCatalog.JAR_TABLE_COUNT:
				jar_slots.append({
					"recipe": recipe,
					"started_at": float(slot.get("started_at", 0.0)),
				})
		else:
			kept.append(slot)
	candle_slots = kept


func get_shop_table_count() -> int:
	return clampi(shop_table_count, ItemShopCatalog.START_TABLES, ItemShopCatalog.TABLE_COUNT)


## Buys the next table for TABLE_PRICE. False when the grid is full or gold is short.
func try_buy_shop_table() -> bool:
	if get_shop_table_count() >= ItemShopCatalog.TABLE_COUNT:
		return false
	if not try_spend_gold(ItemShopCatalog.TABLE_PRICE):
		return false
	shop_table_count = get_shop_table_count() + 1
	save()
	shop_tables_changed.emit()
	return true


## Drops every bought table and puts anything on those tables back in the bag.
## The first two tables stay, and every table forgets what it was set to sell.
## A table whose item will not fit in the bag stays too.
func reset_shop_tables() -> void:
	begin_save_batch()
	_shrink_shop_tables(ItemShopCatalog.START_TABLES)
	for i in shop_assignments.size():
		shop_assignments[i] = ""
	save()
	end_save_batch()
	shop_tables_changed.emit()


## Puts the farm back to its first four plots and forgets every planting choice.
## Crops on the extra plots go back into the bag as seeds. A crop that will not
## fit stays, and that plot stays too. Crops on the first four plots stay put.
func reset_farm_plots() -> void:
	begin_save_batch()
	for i in farm_assignments.size():
		farm_assignments[i] = ""
	_shrink_farm_plots(FarmCatalog.START_PLOTS)
	save()
	end_save_batch()
	farm_plots_changed.emit()


func _shrink_farm_plots(keep: int) -> void:
	var owned := keep
	for i in range(keep, farm_plots.size()):
		var seed_id := str(farm_plots[i].get("seed", ""))
		if seed_id.is_empty():
			continue
		var planted: Dictionary = farm_plots[i].duplicate()
		farm_plots[i] = {}
		if add_item(seed_id, 1) > 0:
			farm_plots[i] = planted
			owned = i + 1
	farm_plot_count = clampi(owned, FarmCatalog.START_PLOTS, FarmCatalog.PLOT_COUNT)


func workshop_station_unlocked(kind: String) -> bool:
	var level := get_renown_level()
	match kind:
		"tincture":
			return RenownUnlocks.tincture_unlocked(level)
		"candle":
			return RenownUnlocks.candle_unlocked(level)
		"jar":
			return RenownUnlocks.jar_unlocked(level)
		_:
			return RenownUnlocks.drying_unlocked(level)


func get_workshop_table_count(kind: String) -> int:
	return clampi(_workshop_count_of(kind), 0, WorkshopCatalog.GRID_COUNT)


func get_workshop_cell(kind: String, index: int) -> int:
	var cells := _workshop_cells_of(kind)
	if index < 0 or index >= cells.size():
		return -1
	return int(cells[index])


func workshop_open_cells() -> int:
	return WorkshopCatalog.GRID_COUNT - _workshop_occupied_count()


func try_buy_workshop_table(kind: String) -> bool:
	if not workshop_station_unlocked(kind):
		return false
	var cell := _first_free_workshop_cell()
	if cell < 0:
		return false
	if not try_spend_gold(WorkshopCatalog.TABLE_PRICE):
		return false
	_append_workshop_table(kind, cell)
	_set_workshop_gifted(kind, true)
	save()
	workshop_tables_changed.emit()
	return true


## Removes one table and pays TABLE_SELL_PRICE. In-progress work goes back to the
## bag. Returns false when the bag cannot hold it, and leaves the table as it was.
func try_sell_workshop_table(kind: String, index: int) -> bool:
	if index < 0 or index >= get_workshop_table_count(kind):
		return false
	if not _refund_workshop_table(kind, index):
		return false
	_remove_workshop_table(kind, index)
	add_gold(WorkshopCatalog.TABLE_SELL_PRICE)
	workshop_tables_changed.emit()
	return true


## Moves a table onto `cell`. A table already standing there takes the old spot.
func move_workshop_table(kind: String, index: int, cell: int) -> void:
	if index < 0 or index >= get_workshop_table_count(kind):
		return
	if cell < 0 or cell >= WorkshopCatalog.GRID_COUNT:
		return
	var cells := _workshop_cells_of(kind)
	var old_cell := int(cells[index])
	if old_cell == cell:
		return
	var other := _workshop_table_at(cell)
	cells[index] = cell
	if not other.is_empty():
		var other_cells := _workshop_cells_of(str(other.get("kind", "")))
		other_cells[int(other.get("index", 0))] = old_cell
	save()
	workshop_tables_changed.emit()


## Each unlocked station goes back to one table, and every recipe choice is forgotten.
## Work on the tables that go away returns to the bag. A table that will not fit stays.
func reset_workshop_tables() -> void:
	begin_save_batch()
	for kind in ["dry", "tincture", "candle", "jar"]:
		_clear_workshop_assignments(kind)
		var keep := 1 if workshop_station_unlocked(kind) else 0
		_shrink_workshop_station(kind, keep)
		_set_workshop_gifted(kind, workshop_station_unlocked(kind))
	_repair_workshop_cells()
	save()
	end_save_batch()
	workshop_tables_changed.emit()


func _workshop_count_of(kind: String) -> int:
	match kind:
		"tincture":
			return tincture_table_count
		"candle":
			return candle_table_count
		"jar":
			return jar_table_count
		_:
			return drying_table_count


func _workshop_cells_of(kind: String) -> Array[int]:
	match kind:
		"tincture":
			return tincture_cells
		"candle":
			return candle_cells
		"jar":
			return jar_cells
		_:
			return drying_cells


func _workshop_gifted(kind: String) -> bool:
	match kind:
		"tincture":
			return tincture_gifted
		"candle":
			return candle_gifted
		"jar":
			return jar_gifted
		_:
			return drying_gifted


func _set_workshop_gifted(kind: String, gifted: bool) -> void:
	match kind:
		"tincture":
			tincture_gifted = gifted
		"candle":
			candle_gifted = gifted
		"jar":
			jar_gifted = gifted
		_:
			drying_gifted = gifted


func _workshop_occupied_count() -> int:
	return (
		get_workshop_table_count("dry")
		+ get_workshop_table_count("tincture")
		+ get_workshop_table_count("candle")
		+ get_workshop_table_count("jar")
	)


func _first_free_workshop_cell() -> int:
	var used := {}
	for kind in ["dry", "tincture", "candle", "jar"]:
		var cells := _workshop_cells_of(kind)
		var count := get_workshop_table_count(kind)
		for i in mini(count, cells.size()):
			used[int(cells[i])] = true
	for i in WorkshopCatalog.GRID_COUNT:
		if not used.has(i):
			return i
	return -1


func _workshop_table_at(cell: int) -> Dictionary:
	for kind in ["dry", "tincture", "candle", "jar"]:
		var cells := _workshop_cells_of(kind)
		var count := get_workshop_table_count(kind)
		for i in mini(count, cells.size()):
			if int(cells[i]) == cell:
				return {"kind": kind, "index": i}
	return {}


func _append_workshop_table(kind: String, cell: int) -> void:
	match kind:
		"tincture":
			tincture_table_count += 1
			tincture_cells.append(cell)
			tincture_slots.append({})
			tincture_assignments.append("")
		"candle":
			candle_table_count += 1
			candle_cells.append(cell)
			candle_slots.append({})
			candle_assignments.append("")
		"jar":
			jar_table_count += 1
			jar_cells.append(cell)
			jar_slots.append({})
			jar_assignments.append("")
		_:
			drying_table_count += 1
			drying_cells.append(cell)
			drying_slots.append({})
			drying_slots.append({})
			drying_assignments.append("")
			drying_assignments.append("")


func _remove_workshop_table(kind: String, index: int) -> void:
	if kind == "dry":
		if index >= 0 and index < drying_cells.size():
			drying_cells.remove_at(index)
		var slot := index * WorkshopCatalog.SLOTS_PER_TABLE
		if slot >= 0 and slot < drying_slots.size():
			drying_slots.remove_at(slot)
		if slot >= 0 and slot < drying_slots.size():
			drying_slots.remove_at(slot)
		if slot >= 0 and slot < drying_assignments.size():
			drying_assignments.remove_at(slot)
		if slot >= 0 and slot < drying_assignments.size():
			drying_assignments.remove_at(slot)
		drying_table_count = maxi(0, drying_table_count - 1)
		return
	var cells := _workshop_cells_of(kind)
	if index >= 0 and index < cells.size():
		cells.remove_at(index)
	if kind == "tincture":
		if index >= 0 and index < tincture_slots.size():
			tincture_slots.remove_at(index)
		if index >= 0 and index < tincture_assignments.size():
			tincture_assignments.remove_at(index)
		tincture_table_count = maxi(0, tincture_table_count - 1)
	elif kind == "candle":
		if index >= 0 and index < candle_slots.size():
			candle_slots.remove_at(index)
		if index >= 0 and index < candle_assignments.size():
			candle_assignments.remove_at(index)
		candle_table_count = maxi(0, candle_table_count - 1)
	else:
		if index >= 0 and index < jar_slots.size():
			jar_slots.remove_at(index)
		if index >= 0 and index < jar_assignments.size():
			jar_assignments.remove_at(index)
		jar_table_count = maxi(0, jar_table_count - 1)


func _clear_workshop_assignments(kind: String) -> void:
	var list := _assignment_list(kind)
	for i in list.size():
		list[i] = ""


func _shrink_workshop_station(kind: String, keep: int) -> void:
	var count := get_workshop_table_count(kind)
	for i in range(count - 1, keep - 1, -1):
		if not _refund_workshop_table(kind, i):
			break
		_remove_workshop_table(kind, i)


func _refund_workshop_table(kind: String, index: int) -> bool:
	var added: Array[String] = []
	for item_id in _workshop_refund_ids(kind, index):
		if add_item(item_id, 1) > 0:
			for back in added:
				remove_item(back, 1)
			return false
		added.append(item_id)
	return true


func _workshop_refund_ids(kind: String, index: int) -> Array[String]:
	var ids: Array[String] = []
	var now := Time.get_unix_time_from_system()
	if kind == "dry":
		for slot_i in WorkshopCatalog.SLOTS_PER_TABLE:
			var slot := get_drying_slot(index * WorkshopCatalog.SLOTS_PER_TABLE + slot_i)
			var plant := str(slot.get("plant_id", ""))
			if plant.is_empty():
				continue
			if drying_ready_at(index * WorkshopCatalog.SLOTS_PER_TABLE + slot_i, now):
				ids.append(WorkshopCatalog.dried_id(plant))
			else:
				ids.append(plant)
		return ids
	if kind == "tincture":
		var brew := get_tincture_slot(index)
		var plant := str(brew.get("plant_id", ""))
		if plant.is_empty():
			return ids
		if tincture_ready_at(index, now):
			ids.append(WorkshopCatalog.tincture_id(plant))
		else:
			ids.append(WorkshopCatalog.dried_id(plant))
		return ids
	if kind == "candle":
		var recipe := get_candle_recipe(index)
		if recipe.is_empty():
			return ids
		if candle_ready_at(index, now):
			ids.append(recipe)
			return ids
		ids.append(WorkshopCatalog.WAX_ID)
		var color := WorkshopCatalog.color_from_candle(recipe)
		for dye in WorkshopCatalog.dyes_for(color):
			var dye_id := _refund_tincture_for_color(dye)
			if not dye_id.is_empty():
				ids.append(dye_id)
		return ids
	var jar_id := get_jar_recipe(index)
	if jar_id.is_empty():
		return ids
	if jar_ready_at(index, now):
		ids.append(jar_id)
		return ids
	for item_id in WorkshopCatalog.jar_ingredients(jar_id):
		ids.append(item_id)
	return ids


func _refund_tincture_for_color(color: String) -> String:
	for plant_id in ForageCatalog.HERBS:
		if WorkshopCatalog.tincture_color(plant_id) == color:
			return WorkshopCatalog.tincture_id(plant_id)
	return ""


func _fit_workshop_to_grid() -> void:
	var order: Array[String] = ["jar", "candle", "tincture", "dry"]
	var guard := 0
	while _raw_workshop_total() > WorkshopCatalog.GRID_COUNT and guard < 40:
		guard += 1
		var shrunk := false
		for kind in order:
			var last := _workshop_count_of(kind) - 1
			if last < 0:
				continue
			if not _refund_workshop_table(kind, last):
				continue
			_remove_workshop_table(kind, last)
			shrunk = true
			break
		if not shrunk:
			return


func _raw_workshop_total() -> int:
	return (
		_workshop_count_of("dry")
		+ _workshop_count_of("tincture")
		+ _workshop_count_of("candle")
		+ _workshop_count_of("jar")
	)


func _repair_workshop_cells() -> void:
	var used := {}
	for kind in ["dry", "tincture", "candle", "jar"]:
		var count := get_workshop_table_count(kind)
		var cells := _workshop_cells_of(kind)
		while cells.size() < count:
			cells.append(-1)
		if cells.size() > count:
			cells.resize(count)
		for i in count:
			var cell := int(cells[i])
			if cell < 0 or cell >= WorkshopCatalog.GRID_COUNT or used.has(cell):
				cell = -1
				for n in WorkshopCatalog.GRID_COUNT:
					if not used.has(n):
						cell = n
						break
			cells[i] = cell
			if cell >= 0:
				used[cell] = true
		_trim_workshop_station(kind)


func _trim_workshop_station(kind: String) -> void:
	if kind == "dry":
		var slots := drying_slot_count()
		if drying_slots.size() > slots:
			drying_slots.resize(slots)
		if drying_assignments.size() > slots:
			drying_assignments.resize(slots)
		return
	var count := get_workshop_table_count(kind)
	if kind == "tincture":
		if tincture_slots.size() > count:
			tincture_slots.resize(count)
		if tincture_assignments.size() > count:
			tincture_assignments.resize(count)
	elif kind == "candle":
		if candle_slots.size() > count:
			candle_slots.resize(count)
		if candle_assignments.size() > count:
			candle_assignments.resize(count)
	else:
		if jar_slots.size() > count:
			jar_slots.resize(count)
		if jar_assignments.size() > count:
			jar_assignments.resize(count)


## The first time a station unlocks, the player gets one table of that kind.
func _gift_workshop_tables(save_now: bool) -> void:
	var changed := false
	for kind in ["dry", "tincture", "candle", "jar"]:
		if not workshop_station_unlocked(kind) or _workshop_gifted(kind):
			continue
		_set_workshop_gifted(kind, true)
		changed = true
		if get_workshop_table_count(kind) == 0:
			var cell := _first_free_workshop_cell()
			if cell >= 0:
				_append_workshop_table(kind, cell)
	if not changed:
		return
	workshop_tables_changed.emit()
	if save_now:
		save()


func _migrate_workshop_tables(data: Dictionary) -> void:
	if data.has("drying_table_count"):
		drying_table_count = int(data.get("drying_table_count", 0))
		tincture_table_count = int(data.get("tincture_table_count", 0))
		candle_table_count = int(data.get("candle_table_count", 0))
		jar_table_count = int(data.get("jar_table_count", 0))
		drying_gifted = bool(data.get("drying_gifted", false))
		tincture_gifted = bool(data.get("tincture_gifted", false))
		candle_gifted = bool(data.get("candle_gifted", false))
		jar_gifted = bool(data.get("jar_gifted", false))
		_load_cell_list(data, "drying_cells", drying_cells)
		_load_cell_list(data, "tincture_cells", tincture_cells)
		_load_cell_list(data, "candle_cells", candle_cells)
		_load_cell_list(data, "jar_cells", jar_cells)
	else:
		drying_table_count = mini(4, drying_slots.size() / WorkshopCatalog.SLOTS_PER_TABLE)
		tincture_table_count = mini(4, tincture_slots.size())
		candle_table_count = mini(4, candle_slots.size())
		jar_table_count = mini(4, jar_slots.size())
		for kind in ["dry", "tincture", "candle", "jar"]:
			var keep := 1 if workshop_station_unlocked(kind) else 0
			_shrink_workshop_station(kind, keep)
			_set_workshop_gifted(kind, workshop_station_unlocked(kind))
	_fit_workshop_to_grid()
	_repair_workshop_cells()
	_gift_workshop_tables(false)


func _load_cell_list(data: Dictionary, key: String, into: Array[int]) -> void:
	into.clear()
	var raw: Variant = data.get(key, [])
	if raw is Array:
		for n in raw:
			into.append(int(n))


func get_shop_table(index: int) -> Dictionary:
	if index < 0 or index >= shop_tables.size():
		return {}
	return shop_tables[index]


## `table` is {} (empty) or { item_id, placed_at, rolls } — see shop_tables.
func set_shop_table(index: int, table: Dictionary) -> void:
	if index < 0 or index >= get_shop_table_count():
		return
	while shop_tables.size() <= index:
		shop_tables.append({})
	shop_tables[index] = table.duplicate()
	save()


func get_shop_assignment(index: int) -> String:
	if index < 0 or index >= shop_assignments.size():
		return ""
	return shop_assignments[index]


## Remembers which item table `index` should sell. Pass "" to clear it.
## An item this renown cannot produce is ignored. Changing the assignment
## puts whatever is sitting on the table back in the bag and clears the
## table, so the shopkeeper can stock the new item.
func set_shop_assignment(index: int, item_id: String) -> bool:
	if index < 0 or index >= get_shop_table_count():
		return false
	if not item_id.is_empty() and not ItemShopCatalog.is_sellable(item_id, get_renown_level()):
		return false
	while shop_assignments.size() <= index:
		shop_assignments.append("")
	if shop_assignments[index] == item_id:
		return true
	var sitting := str(get_shop_table(index).get("item_id", ""))
	if not sitting.is_empty():
		add_item(sitting, 1)
		set_shop_table(index, {})
	shop_assignments[index] = item_id
	save()
	return true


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


## True when a summoning circle is placed in the home forest.
func has_summoning_circle() -> bool:
	for entry in placed_decor:
		if str(entry.get("item_id", "")) != DecorCatalog.ITEM_CIRCLE:
			continue
		if str(entry.get("scene", "")) == HOME_DECOR_SCENE:
			return true
	return false


## First buff id active at `at`, or "" if none are.
func circle_buff_at(at: float) -> String:
	var active := circle_active_buffs(at)
	if active.is_empty():
		return ""
	return str(active[0].get("id", ""))


## Every buff running at `at`: { id, left, end }, oldest first.
func circle_active_buffs(at: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for window in _circle_windows:
		var start := float(window.get("start", 0.0))
		var end := float(window.get("end", 0.0))
		if at >= start and at < end:
			out.append({"id": str(window.get("id", "")), "left": end - at, "end": end})
	return out


## 2 while `kind` (or game speed) is buffed at `at`, otherwise 1.
## Two copies of the same buff stay at 2×. Idle sim and unix timers use this.
## Live delta already speeds up with Engine.time_scale, so those paths use
## circle_delta_pace instead.
func circle_pace(kind: String, at: float) -> float:
	for entry in circle_active_buffs(at):
		if CircleBuffs.affects(str(entry.get("id", "")), kind):
			return CircleBuffs.MULTIPLIER
	return 1.0


## 2 only for a buff that names `kind`. Game speed is Engine.time_scale.
func circle_delta_pace(kind: String) -> float:
	var now := Time.get_unix_time_from_system()
	for entry in circle_active_buffs(now):
		if str(entry.get("id", "")) == kind:
			return CircleBuffs.MULTIPLIER
	return 1.0


## 0..1 fill of the charge bar. It returns to 0 when a buff starts.
func circle_charge_ratio(now: float) -> float:
	if not has_summoning_circle() or circle_anchor <= 0.0 or now <= circle_anchor:
		return 0.0
	var elapsed := fmod(now - circle_anchor, CircleBuffs.CHARGE_SECONDS)
	if elapsed < 0.0:
		elapsed += CircleBuffs.CHARGE_SECONDS
	return clampf(elapsed / CircleBuffs.CHARGE_SECONDS, 0.0, 1.0)


## Seconds until the bar fills and the next buff starts.
func circle_charge_left(now: float) -> float:
	if not has_summoning_circle() or circle_anchor <= 0.0 or now <= circle_anchor:
		return CircleBuffs.CHARGE_SECONDS
	return CircleBuffs.CHARGE_SECONDS * (1.0 - circle_charge_ratio(now))


func circle_work_between(start: float, end: float, kind: String) -> float:
	return CircleBuffs.work_between(start, end, kind, _circle_windows)


func circle_ready_wall(start: float, duration: float, kind: String) -> float:
	return CircleBuffs.ready_wall(start, duration, kind, _circle_windows)


## Rolls any charges that finished between `from_time` and `now`, and keeps
## every buff whose minute overlaps that gap. Removing the circle clears them.
func advance_summoning_circle(from_time: float, now: float) -> void:
	var prev_anchor := circle_anchor
	var prev_sig := _circle_signature(now)
	_circle_windows.clear()
	if not has_summoning_circle():
		circle_anchor = 0.0
		circle_rolled = 0
		circle_buffs.clear()
		_finish_circle_advance(prev_anchor, prev_sig, now)
		return
	if circle_anchor <= 0.0 or now < circle_anchor:
		circle_anchor = now
		circle_rolled = 0
		circle_buffs.clear()
		_finish_circle_advance(prev_anchor, prev_sig, now)
		return
	var completed := int((now - circle_anchor) / CircleBuffs.CHARGE_SECONDS)
	while circle_rolled < completed:
		circle_rolled += 1
		var start := circle_anchor + float(circle_rolled) * CircleBuffs.CHARGE_SECONDS
		circle_buffs.append({
			"id": _roll_circle_buff(),
			"start": start,
			"end": start + CircleBuffs.BUFF_SECONDS,
		})
	var kept: Array[Dictionary] = []
	for buff in circle_buffs:
		var start := float(buff.get("start", 0.0))
		var end := float(buff.get("end", 0.0))
		if end <= from_time:
			continue
		var entry := {"id": str(buff.get("id", "")), "start": start, "end": end}
		kept.append(entry)
		if start <= now:
			_circle_windows.append(entry)
	circle_buffs = kept
	_finish_circle_advance(prev_anchor, prev_sig, now)


func _touch_circle() -> void:
	var now := Time.get_unix_time_from_system()
	advance_summoning_circle(now, now)


func _roll_circle_buff() -> String:
	if not circle_forced_buff.is_empty() and CircleBuffs.ids().find(circle_forced_buff) >= 0:
		var id := circle_forced_buff
		circle_forced_buff = ""
		return id
	circle_forced_buff = ""
	return CircleBuffs.random_id()


func _circle_signature(at: float) -> String:
	var parts := PackedStringArray()
	for entry in circle_active_buffs(at):
		parts.append("%s:%d" % [str(entry.get("id", "")), int(float(entry.get("end", 0.0)))])
	return "|".join(parts)


func _finish_circle_advance(prev_anchor: float, prev_sig: String, now: float) -> void:
	_sync_time_scale(now)
	_sync_banner(now)
	if circle_anchor == prev_anchor and _circle_signature(now) == prev_sig:
		return
	circle_buff_changed.emit()
	save()


func _sync_time_scale(now: float) -> void:
	var sped := false
	for entry in circle_active_buffs(now):
		if str(entry.get("id", "")) == CircleBuffs.SPEED:
			sped = true
			break
	var scale := CircleBuffs.MULTIPLIER if sped else 1.0
	if not is_equal_approx(Engine.time_scale, scale):
		Engine.time_scale = scale


func _sync_banner(now: float) -> void:
	var active := circle_active_buffs(now)
	if active.is_empty():
		if _buff_box != null:
			_buff_box.visible = false
		return
	_ensure_buff_banner()
	_buff_box.visible = true
	while _buff_box.get_child_count() > active.size():
		var extra := _buff_box.get_child(_buff_box.get_child_count() - 1)
		_buff_box.remove_child(extra)
		extra.free()
	while _buff_box.get_child_count() < active.size():
		_buff_box.add_child(_make_buff_card())
	for i in active.size():
		var card := _buff_box.get_child(i)
		var name_label := card.find_child("Name", true, false) as Label
		var time_label := card.find_child("Time", true, false) as Label
		name_label.text = CircleBuffs.title_of(str(active[i].get("id", "")))
		time_label.text = _buff_clock(float(active[i].get("left", 0.0)))


func _buff_clock(left: float) -> String:
	var secs := maxi(0, ceili(left))
	return "%d:%02d" % [int(float(secs) / 60.0), secs % 60]


func _make_buff_card() -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = Vector2(156, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.12, 0.1, 0.88)
	style.border_color = DecorCatalog.CIRCLE_COLOR
	style.set_border_width_all(2)
	style.set_content_margin_all(6)
	card.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	card.add_child(column)
	var name_label := Label.new()
	name_label.name = "Name"
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.add_theme_font_size_override("font_size", 15)
	name_label.add_theme_color_override("font_color", Color(1, 0.95, 0.82))
	column.add_child(name_label)
	var time_label := Label.new()
	time_label.name = "Time"
	time_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_label.add_theme_font_size_override("font_size", 14)
	time_label.add_theme_color_override("font_color", DecorCatalog.CIRCLE_COLOR)
	column.add_child(time_label)
	return card


func _ensure_buff_banner() -> void:
	if _buff_box != null:
		return
	_buff_layer = CanvasLayer.new()
	_buff_layer.name = "CircleBuffBanner"
	_buff_layer.layer = 30
	add_child(_buff_layer)
	_buff_box = VBoxContainer.new()
	_buff_box.name = "BuffStack"
	_buff_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buff_box.add_theme_constant_override("separation", 6)
	_buff_box.anchor_left = 0.0
	_buff_box.anchor_top = 0.0
	_buff_box.anchor_right = 0.0
	_buff_box.anchor_bottom = 0.0
	_buff_box.offset_left = 8.0
	_buff_box.offset_top = 78.0
	_buff_box.offset_right = 172.0
	_buff_box.grow_horizontal = Control.GROW_DIRECTION_END
	_buff_box.grow_vertical = Control.GROW_DIRECTION_END
	_buff_layer.add_child(_buff_box)


func _serialize_circle_buffs() -> Array:
	var saved: Array = []
	for buff in circle_buffs:
		saved.append({
			"id": str(buff.get("id", "")),
			"start": float(buff.get("start", 0.0)),
			"end": float(buff.get("end", 0.0)),
		})
	return saved


func _load_circle_buffs(data: Dictionary, now: float) -> void:
	circle_buffs.clear()
	if data.has("circle_rolled"):
		circle_rolled = maxi(0, int(data.get("circle_rolled", 0)))
		var raw: Variant = data.get("circle_buffs", [])
		if raw is Array:
			for entry in raw:
				if typeof(entry) != TYPE_DICTIONARY:
					continue
				var buff: Dictionary = entry
				circle_buffs.append({
					"id": str(buff.get("id", "")),
					"start": float(buff.get("start", 0.0)),
					"end": float(buff.get("end", 0.0)),
				})
		return
	## Older saves stored one buff inside a charge-then-buff cycle.
	circle_rolled = 0
	if circle_anchor <= 0.0:
		return
	var elapsed := maxf(0.0, now - circle_anchor)
	circle_rolled = int(elapsed / CircleBuffs.CHARGE_SECONDS)
	var old_cycle := int(data.get("circle_cycle", -1))
	var old_id := str(data.get("circle_buff_id", ""))
	if old_cycle < 0 or old_id.is_empty():
		return
	var start := circle_anchor + float(old_cycle) * CircleBuffs.CYCLE_SECONDS + CircleBuffs.CHARGE_SECONDS
	var end := start + CircleBuffs.BUFF_SECONDS
	if end > now:
		circle_buffs.append({"id": old_id, "start": start, "end": end})


func _workshop_span_done(started: float, at: float, total: float) -> bool:
	return circle_work_between(started, at, CircleBuffs.WORKSHOP) + 0.001 >= total


func _workshop_span_left(started: float, at: float, total: float) -> float:
	var left := total - circle_work_between(started, at, CircleBuffs.WORKSHOP)
	if left <= 0.0:
		return 0.0
	return maxf(0.0, circle_ready_wall(at, left, CircleBuffs.WORKSHOP) - at)


func _workshop_span_ready(started: float, total: float) -> float:
	return circle_ready_wall(started, total, CircleBuffs.WORKSHOP)


## Runs IdleSim up to now. A long gap since the last tick (app was closed or in
## the background) is time away: its earnings are added to away_report.
func _tick_idle() -> void:
	_release_locked_work(true)
	var now := Time.get_unix_time_from_system()
	if idle_sim_at <= 0.0:
		idle_sim_at = now
		forage_sim_cursor = now
		mine_sim_cursor = now
		farm_sim_cursor = now
		shop_sim_cursor = now
		workshop_sim_cursor = now
		apiary_sim_cursor = now
		advance_summoning_circle(now, now)
		return
	var gap := now - idle_sim_at
	var report: Variant = null
	if gap >= AWAY_REPORT_MIN_SECONDS:
		report = {"gold": 0, "sold": 0, "items": {}}
	begin_save_batch()
	advance_summoning_circle(idle_sim_at, now)
	_award_job_xp(clampf(gap, 0.0, IdleSim.OFFLINE_CAP_SECONDS), now)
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
			if location not in [PET_LOCATION_FORAGING, PET_LOCATION_FARMING, PET_LOCATION_SHOP, PET_LOCATION_WORKSHOP, PET_LOCATION_APIARY, PET_LOCATION_MINING]:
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
		"farm_plot_count": get_farm_plot_count(),
		"farm_assignments": farm_assignments.duplicate(),
		"farm_seed_checks": farm_seed_checks.duplicate(),
		"farm_priority_random": farm_priority_random,
		"farm_seed_order": farm_seed_order.duplicate(),
		"forage_level": forage_level,
		"mining_active": mining_active,
		"mine_level": mine_level,
		"requests": requests.duplicate(true),
		"shop_active": shop_active,
		"shop_tables": shop_tables.duplicate(true),
		"shop_assignments": shop_assignments.duplicate(),
		"shop_table_count": get_shop_table_count(),
		"shop_item_checks": shop_item_checks.duplicate(),
		"shop_priority_random": shop_priority_random,
		"shop_item_order": shop_item_order.duplicate(),
		"workshop_active": workshop_active,
		"drying_checks": drying_checks.duplicate(),
		"drying_assignments": drying_assignments.duplicate(),
		"drying_priority_random": drying_priority_random,
		"drying_order": drying_order.duplicate(),
		"drying_slots": drying_slots.duplicate(true),
		"tincture_checks": tincture_checks.duplicate(),
		"tincture_assignments": tincture_assignments.duplicate(),
		"tincture_priority_random": tincture_priority_random,
		"tincture_order": tincture_order.duplicate(),
		"tincture_slots": tincture_slots.duplicate(true),
		"candle_checks": candle_checks.duplicate(),
		"candle_assignments": candle_assignments.duplicate(),
		"candle_priority_random": candle_priority_random,
		"candle_order": candle_order.duplicate(),
		"candle_slots": candle_slots.duplicate(true),
		"jar_checks": jar_checks.duplicate(),
		"jar_assignments": jar_assignments.duplicate(),
		"drying_table_count": drying_table_count,
		"drying_cells": drying_cells.duplicate(),
		"drying_gifted": drying_gifted,
		"tincture_table_count": tincture_table_count,
		"tincture_cells": tincture_cells.duplicate(),
		"tincture_gifted": tincture_gifted,
		"candle_table_count": candle_table_count,
		"candle_cells": candle_cells.duplicate(),
		"candle_gifted": candle_gifted,
		"jar_table_count": jar_table_count,
		"jar_cells": jar_cells.duplicate(),
		"jar_gifted": jar_gifted,
		"jar_priority_random": jar_priority_random,
		"jar_order": jar_order.duplicate(),
		"jar_slots": jar_slots.duplicate(true),
		"idle_sim_at": idle_sim_at,
		"circle_anchor": circle_anchor,
		"circle_rolled": circle_rolled,
		"circle_buffs": _serialize_circle_buffs(),
		"forage_sim_cursor": forage_sim_cursor,
		"mine_sim_cursor": mine_sim_cursor,
		"farm_sim_cursor": farm_sim_cursor,
		"shop_sim_cursor": shop_sim_cursor,
		"workshop_sim_cursor": workshop_sim_cursor,
		"apiary_active": apiary_active,
		"apiary_hive_count": get_apiary_hive_count(),
		"apiary_hives": apiary_hives.duplicate(true),
		"apiary_plot_count": get_apiary_plot_count(),
		"apiary_plots": apiary_plots.duplicate(true),
		"apiary_sim_cursor": apiary_sim_cursor,
		"away_report": away_report.duplicate(true),
		"pending_level_ups": pending_level_ups.duplicate(true),
		"wolf_chase_endless_best_distance": wolf_chase_endless_best_distance,
		"wolf_chase_endless_best_score": wolf_chase_endless_best_score,
		"broom_endless_best_obstacles": broom_endless_best_obstacles,
		"broom_endless_best_distance": broom_endless_best_distance,
		"broom_endless_best_score": broom_endless_best_score,
		"witchy_wings_endless_best_distance": witchy_wings_endless_best_distance,
		"witchy_wings_hill_fill_mode": witchy_wings_hill_fill_mode,
		"witchy_wings_cloud_ride_layer": witchy_wings_cloud_ride_layer,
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
	farm_assignments.clear()
	var assignments_raw: Variant = data.get("farm_assignments", [])
	if assignments_raw is Array:
		for id in assignments_raw:
			farm_assignments.append(str(id))
	_migrate_farm_plot_count(data)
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
	mining_active = bool(data.get("mining_active", false))
	mine_level = str(data.get("mine_level", MineCatalog.DEFAULT_LEVEL))
	if not MineCatalog.is_unlocked(mine_level, get_renown_level()):
		mine_level = MineCatalog.highest_unlocked_id(get_renown_level())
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
	shop_assignments.clear()
	var shop_assign_raw: Variant = data.get("shop_assignments", [])
	if shop_assign_raw is Array:
		for id in shop_assign_raw:
			shop_assignments.append(str(id))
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
	circle_anchor = float(data.get("circle_anchor", 0.0))
	_load_circle_buffs(data, now)
	forage_sim_cursor = float(data.get("forage_sim_cursor", idle_sim_at))
	mine_sim_cursor = float(data.get("mine_sim_cursor", idle_sim_at))
	farm_sim_cursor = float(data.get("farm_sim_cursor", idle_sim_at))
	shop_sim_cursor = float(data.get("shop_sim_cursor", idle_sim_at))
	workshop_active = bool(data.get("workshop_active", false))
	drying_checks.clear()
	_load_craft_assignments(data, "drying_assignments", drying_assignments, WorkshopCatalog.SLOT_COUNT, "dry")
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
	_load_craft_assignments(data, "tincture_assignments", tincture_assignments, WorkshopCatalog.TINCTURE_TABLE_COUNT, "tincture")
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
	jar_checks.clear()
	_load_craft_assignments(data, "jar_assignments", jar_assignments, WorkshopCatalog.JAR_TABLE_COUNT, "jar")
	jar_order.clear()
	jar_slots.clear()
	candle_checks.clear()
	_load_craft_assignments(data, "candle_assignments", candle_assignments, WorkshopCatalog.CANDLE_TABLE_COUNT, "candle")
	var candle_checks_raw: Variant = data.get("candle_checks", [])
	if candle_checks_raw is Array:
		for id in candle_checks_raw:
			var recipe := _normalize_craft_id(str(id))
			if recipe.is_empty():
				continue
			if WorkshopCatalog.is_jar(recipe):
				if recipe not in jar_checks:
					jar_checks.append(recipe)
			elif recipe not in candle_checks:
				candle_checks.append(recipe)
	candle_priority_random = bool(data.get("candle_priority_random", false))
	candle_order.clear()
	var candle_order_raw: Variant = data.get("candle_order", [])
	if candle_order_raw is Array:
		for id in candle_order_raw:
			var recipe := _normalize_craft_id(str(id))
			if recipe.is_empty():
				continue
			if WorkshopCatalog.is_jar(recipe):
				if recipe not in jar_order:
					jar_order.append(recipe)
			elif recipe not in candle_order:
				candle_order.append(recipe)
	candle_slots.clear()
	var candle_slots_raw: Variant = data.get("candle_slots", [])
	if candle_slots_raw is Array:
		for slot in candle_slots_raw:
			candle_slots.append(slot.duplicate() if slot is Dictionary else {})
	jar_priority_random = bool(data.get("jar_priority_random", false))
	var jar_checks_raw: Variant = data.get("jar_checks", [])
	if jar_checks_raw is Array:
		for id in jar_checks_raw:
			var jar_id := str(id)
			if WorkshopCatalog.is_jar(jar_id) and jar_id not in jar_checks:
				jar_checks.append(jar_id)
	var jar_order_raw: Variant = data.get("jar_order", [])
	if jar_order_raw is Array:
		for id in jar_order_raw:
			var jar_id := str(id)
			if WorkshopCatalog.is_jar(jar_id) and jar_id not in jar_order:
				jar_order.append(jar_id)
	if data.has("jar_slots"):
		jar_slots.clear()
		var jar_slots_raw: Variant = data.get("jar_slots", [])
		if jar_slots_raw is Array:
			for slot in jar_slots_raw:
				jar_slots.append(slot.duplicate() if slot is Dictionary else {})
	else:
		_move_jars_off_candle_tables()
	_ensure_candle_slots()
	_ensure_jar_slots()
	_migrate_workshop_tables(data)
	workshop_sim_cursor = float(data.get("workshop_sim_cursor", idle_sim_at))
	apiary_active = bool(data.get("apiary_active", false))
	apiary_hive_count = int(data.get("apiary_hive_count", ApiaryCatalog.START_HIVES))
	apiary_hive_count = get_apiary_hive_count()
	apiary_hives.clear()
	var apiary_raw: Variant = data.get("apiary_hives", [])
	if apiary_raw is Array:
		for hive in apiary_raw:
			apiary_hives.append(hive.duplicate() if hive is Dictionary else {})
	apiary_plot_count = int(data.get("apiary_plot_count", 0))
	apiary_plot_count = get_apiary_plot_count()
	apiary_plots.clear()
	var plot_raw: Variant = data.get("apiary_plots", [])
	if plot_raw is Array:
		for plot in plot_raw:
			apiary_plots.append(plot.duplicate() if plot is Dictionary else {})
	_ensure_apiary_hives()
	apiary_sim_cursor = float(data.get("apiary_sim_cursor", idle_sim_at))
	var report_raw: Variant = data.get("away_report", {})
	away_report = (report_raw as Dictionary).duplicate(true) if report_raw is Dictionary else {}
	pending_level_ups.clear()
	if data.has("pending_level_ups"):
		var pending_raw: Variant = data.get("pending_level_ups", [])
		if pending_raw is Array:
			for entry in pending_raw:
				if entry is Dictionary:
					_enqueue_level_up((entry as Dictionary).duplicate(true))
	else:
		var legacy_raw: Variant = data.get("pending_renown_levels", [])
		if legacy_raw is Array:
			var current := get_renown_level()
			var order := 0
			for entry in legacy_raw:
				var level := int(entry)
				if level < 2 or level > current or level > RenownLevels.MAX_LEVEL:
					continue
				_enqueue_level_up({"kind": "renown", "at": float(order), "level": level})
				order += 1
	_refund_removed_area_decor()
	_migrate_shop_table_count(data)
	_release_locked_work(false)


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


## Older saves had the whole farm already built. Keep every plot that already
## has a crop or a chosen seed, and start a fresh farm at START_PLOTS.
func _migrate_farm_plot_count(data: Dictionary) -> void:
	if data.has("farm_plot_count"):
		farm_plot_count = int(data.get("farm_plot_count", FarmCatalog.START_PLOTS))
		farm_plot_count = get_farm_plot_count()
		return
	var keep := FarmCatalog.START_PLOTS
	for i in farm_plots.size():
		if not str(farm_plots[i].get("seed", "")).is_empty():
			keep = maxi(keep, i + 1)
	for i in farm_assignments.size():
		if not farm_assignments[i].is_empty():
			keep = maxi(keep, i + 1)
	farm_plot_count = mini(keep, FarmCatalog.PLOT_COUNT)


## Older saves had every table already built. Keep the first two, and put
## anything sitting on the rest back in the bag. A table whose item will not
## fit stays built so the goods are not lost.
func _migrate_shop_table_count(data: Dictionary) -> void:
	if data.has("shop_table_count"):
		shop_table_count = int(data.get("shop_table_count", ItemShopCatalog.START_TABLES))
		shop_table_count = get_shop_table_count()
		return
	begin_save_batch()
	_shrink_shop_tables(ItemShopCatalog.START_TABLES)
	end_save_batch()


## Keeps tables below `keep` and returns items from the rest to the bag.
func _shrink_shop_tables(keep: int) -> void:
	var owned := keep
	for i in range(keep, shop_tables.size()):
		var item_id := str(shop_tables[i].get("item_id", ""))
		if item_id.is_empty():
			if i < shop_assignments.size():
				shop_assignments[i] = ""
			continue
		shop_tables[i] = {}
		if add_item(item_id, 1) > 0:
			shop_tables[i] = {
				"item_id": item_id,
				"placed_at": Time.get_unix_time_from_system(),
				"rolls": 0,
			}
			owned = i + 1
		elif i < shop_assignments.size():
			shop_assignments[i] = ""
	for i in range(keep, shop_assignments.size()):
		if i >= shop_tables.size() or str(shop_tables[i].get("item_id", "")).is_empty():
			shop_assignments[i] = ""
	shop_table_count = owned
	shop_table_count = get_shop_table_count()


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
	farm_assignments.clear()
	farm_plot_count = FarmCatalog.START_PLOTS
	farm_seed_checks.clear()
	farm_priority_random = false
	farm_seed_order.clear()
	forage_level = ForageCatalog.DEFAULT_LEVEL
	mining_active = false
	mine_level = MineCatalog.DEFAULT_LEVEL
	requests.clear()
	shop_active = false
	shop_tables.clear()
	shop_assignments.clear()
	shop_table_count = ItemShopCatalog.START_TABLES
	shop_item_checks.clear()
	shop_priority_random = false
	shop_item_order.clear()
	workshop_active = false
	drying_checks.clear()
	drying_assignments.clear()
	drying_priority_random = false
	drying_order.clear()
	drying_slots.clear()
	tincture_checks.clear()
	tincture_assignments.clear()
	tincture_priority_random = false
	tincture_order.clear()
	tincture_slots.clear()
	candle_checks.clear()
	candle_assignments.clear()
	candle_priority_random = false
	candle_order.clear()
	candle_slots.clear()
	jar_checks.clear()
	jar_assignments.clear()
	drying_table_count = 0
	drying_cells.clear()
	drying_gifted = false
	tincture_table_count = 0
	tincture_cells.clear()
	tincture_gifted = false
	candle_table_count = 0
	candle_cells.clear()
	candle_gifted = false
	jar_table_count = 0
	jar_cells.clear()
	jar_gifted = false
	jar_priority_random = false
	jar_order.clear()
	jar_slots.clear()
	idle_sim_at = 0.0
	circle_anchor = 0.0
	circle_rolled = 0
	circle_buffs.clear()
	circle_forced_buff = ""
	_circle_windows.clear()
	Engine.time_scale = 1.0
	if _buff_box != null:
		_buff_box.visible = false
	forage_sim_cursor = 0.0
	mine_sim_cursor = 0.0
	farm_sim_cursor = 0.0
	shop_sim_cursor = 0.0
	workshop_sim_cursor = 0.0
	apiary_active = false
	apiary_hive_count = ApiaryCatalog.START_HIVES
	apiary_hives.clear()
	apiary_plot_count = 0
	apiary_plots.clear()
	apiary_sim_cursor = 0.0
	away_report = {}
	pending_level_ups.clear()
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
