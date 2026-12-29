extends Node

## An item on shop table `table_index` sold for `price` gold (already in `gold`).
signal shop_item_sold(table_index: int, item_id: String, price: int)
## A shop table was bought (shop_table_count grew).
signal shop_tables_changed
## A farm plot was bought (farm_plot_count grew).
signal farm_plots_changed
## A ranch animal was bought.
signal apiary_upgrades_changed
## The summoning circle started charging, granted a buff, or went quiet.
signal circle_buff_changed
## A workshop table was bought, sold, moved, or granted.
signal workshop_tables_changed
## A pet's hat was put on or taken off (CottagePet nodes update themselves).
signal pet_hat_changed(uid: String)
## renown_xp changed (see RenownLevels).
signal renown_changed
## A boon level or XP changed after an offering.
signal boons_changed
signal forage_level_changed
## Bag slots were cleared (settings). Open lists refresh from this.
signal bag_changed
## tutorial_step moved on, started, or ended.
signal tutorial_changed
## A job's bought pet-slot count changed.
signal job_slots_changed
## Challenge progress, points, or a bought benefit changed.
signal challenges_changed

const SAVE_PATH := "user://save.json"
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

## Pet "location" values. Home = outside the stump house in Forest One.
const PET_LOCATION_HOME := "home"
const PET_LOCATION_FORAGING := "foraging"
const PET_LOCATION_FARMING := "farming"
const PET_LOCATION_SHOP := "shop"
const PET_LOCATION_WORKSHOP := "workshop"
const PET_LOCATION_APIARY := "apiary"
const PET_LOCATION_MINING := "mining"

# Player
var player_name: String = ""
var player_appearance: String = "default"
var character_customization: Dictionary = {}
var gold: int = 0
## Running total of renown XP (RenownLevels turns it into a level).
var renown_xp: int = 0
## Boon level and leftover XP for gods 1..6 (BoonCatalog). Missing on old saves.
var boon_levels: Array[int] = [0, 0, 0, 0, 0, 0]
var boon_xp: Array[int] = [0, 0, 0, 0, 0, 0]
## Stone already offered toward each goddess statue. STATUE_STONE_NEED completes it.
var boon_statue: Array[int] = [0, 0, 0, 0, 0, 0]
## Level-up popups still waiting to be shown, earliest first.
## { kind: "renown"|"pet", at: unix time, level, and for a pet: uid, job, name, pet_type }.
var pending_level_ups: Array[Dictionary] = []
## Earnings from a catch-up (time away) not yet shown to the player:
## { seconds, capped, gold, sold, items: { item_id: count } }, or {} if none.
var away_report: Dictionary = {}
## Current tutorial step (a Tutorial step id), or "" when no tutorial is running.
## Saves made before the tutorial existed start at "".
var tutorial_step: String = ""
## Unlock tutorials (Tutorial track ids) waiting for the current one to end.
var tutorial_queue: Array[String] = []
## Buttons the player chose for the hotbar, left to right (home is implicit).
var hotbar_buttons: Array[String] = []
## Cottage exploration camera: 0=1x, 1=2x, 2=3x. Persists across forest scenes.
var cottage_camera_zoom_index: int = 1
## Settings cheat: shops, pets, and other buys cost 0 gold.
var everything_free: bool = false
## Settings: FPS counter in the top HUD.
var show_fps: bool = true
## Newest spell-cast lines last. The Logs panel shows them newest first.
var game_logs: Array[String] = []
const GAME_LOG_LIMIT := 100

# Bag and placed decor
var bag_slots: Array[Dictionary] = []
## Plants, stones, and workshop recipes the player has held at least once.
## Missing from older saves; the bag and shop tables fill them in on load.
var discovered_plants: Array[String] = []
var discovered_stones: Array[String] = []
var discovered_recipes: Array[String] = []
## "kind|slot" -> {product, fills, repeat, armed}. Fills are the items in the ingredient squares.
var craft_boards: Dictionary = {}
## "kind|table" -> how many speed purchases that workshop table has.
var workshop_speed_levels: Dictionary = {}
var _discovered_plants: Dictionary = {}
var _discovered_stones: Dictionary = {}
var _discovered_recipes: Dictionary = {}
var _item_kinds: Dictionary = {}
## Placed décor: [{ uid, item_id, scene, x, y, decorations }, ...]
## Stumps in the home forest use scene HOME_DECOR_SCENE.
var placed_decor: Array[Dictionary] = []
## Set once the free starter trees have been planted in the home forest.
var starter_trees_placed: bool = false
## Where the player moved the stump house's feet in the home forest
## (forest-local px), or Vector2.INF for the map's own spot.
var home_house_feet: Vector2 = Vector2.INF

# Pets
## Legacy single-pet id (kept in sync with owned_pets[0]).
var pet_id: String = ""
## Owned companions: [{ "uid", "type", "name", "hat", "location", "xp" }, ...].
## "xp" is { job id: total XP float } (see PetLevels); the rest are Strings.
var owned_pets: Array[Dictionary] = []

# Mini games
var completed_level_ids: Array[String] = []
var current_level: LevelDefinition = null
var wolf_chase_endless_best_distance: int = 0
var broom_endless_best_obstacles: int = 0
var broom_endless_best_distance: int = 0
var witchy_wings_endless_best_distance: int = 0
var potion_pipes_best_level: int = 0
var potion_pipes_best_score: int = 0
var jelly_blobs_best_score: int = 0
var magic_pop_best_score: int = 0
var wish_maker_best_score: int = 0
var spell_seeker_best_scores: Dictionary = {}
## Last Spell Seeker factor (2 through 9). The next game picks a different one.
var spell_seeker_last_factor: int = 0

# Foraging and mining
## True once a pet has been sent foraging (see start_foraging).
var foraging_active: bool = false
## Foraging level picked in the foraging Levels menu (ForageCatalog id).
## Only levels up through the player's renown level can be picked.
var forage_level: String = ForageCatalog.DEFAULT_LEVEL
## True once a pet has been sent mining (see start_mining).
var mining_active: bool = false
## Mining level picked in the mining Levels menu (MineCatalog id).
var mine_level: String = MineCatalog.DEFAULT_LEVEL
## Pet slots owned at each multi-pet job. The first slot is free. Extra slots
## unlock with renown and are bought from Upgrades.
var forage_slot_count: int = 1
var mining_slot_count: int = 1
var farm_slot_count: int = 1
var workshop_slot_count: int = 1

# Farm
## True once a pet has been assigned to the farm (see start_farming).
var farm_active: bool = false
## One entry per farm plot (FarmCatalog.PLOT_COUNT): {} when empty, else
## { "seed": seed item id, "watered_at": unix seconds, or -1.0 while still dry }.
var farm_plots: Array[Dictionary] = []
## Plots the player owns. The rest of the grid stays hidden until bought.
var farm_plot_count: int = FarmCatalog.START_PLOTS
## Grid cell of each owned farm plot. Older saves leave this empty and plots sit on cells 0, 1, 2...
var farm_plot_cells: Array[int] = []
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

# Challenges
## Index of the current challenge in ChallengeCatalog. COUNT means every challenge is done.
var challenge_index: int = 0
## Progress on the current counting challenge. Ownership goals ignore this.
var challenge_progress: int = 0
## Points earned by finishing challenges. Each benefit purchase spends 1.
var challenge_points: int = 0
## Purchases of each challenge benefit, keyed by ChallengeCatalog benefit id.
var challenge_benefits: Dictionary = {}
## Fractional renown left over after the challenge renown bonus.
var challenge_renown_carry: float = 0.0
## Fractional boon XP left over after the challenge offering bonus.
var challenge_boon_carry: float = 0.0
## Fractional pet skill XP left over while a training challenge is active.
var challenge_skill_carry: float = 0.0

# Item shop
## True once a pet has been assigned to the item shop (see start_shop).
var shop_active: bool = false
## One entry per shop table (ItemShopCatalog.TABLE_COUNT): {} when empty, else
## { "item_id", "placed_at": unix seconds, "rolls": sale chances already rolled }.
var shop_tables: Array[Dictionary] = []
## Item id each table should stock next, or "" for a plus. Kept after a sale
## so the shopkeeper puts the same thing back when the bag has one.
var shop_assignments: Array[String] = []
## How many shop tables are built. Empty cells on the 6×8 floor stay paths.
var shop_table_count: int = ItemShopCatalog.START_TABLES
## Grid cell of each shop table, same order as shop_tables.
var shop_cells: Array[int] = []
## Sale tier of each shop table, same order as shop_tables. 0 is the original table.
var shop_table_tiers: Array[int] = []
## Sale-price upgrade level of each shop table. 0 is 100%.
var shop_sale_levels: Array[int] = []
## Renown-per-sale upgrade level of each shop table. 0 is 100%.
var shop_renown_levels: Array[int] = []
## Fractional renown left over from shop sales, so a 1% bonus still counts.
var shop_renown_carry: float = 0.0
## Item ids ticked in the shop's Items menu (put out for sale when a table frees up).
var shop_item_checks: Array[String] = []
## Items menu "Priority": false = stock the first checked item
## (shop_priority_order), true = pick evenly among the checked items.
var shop_priority_random: bool = false
## Checked item ids, top to bottom sale priority. Unchecked items are listed
## A to Z and are not part of this order (see shop_priority_order).
var shop_item_order: Array[String] = []

# Ranch (saved under the old "apiary" keys)
## True once a pet has been assigned to the ranch (see start_apiary).
var apiary_active: bool = false
## One entry per animal, in grid order:
## { kind: hive/chicken, phase: tend/wait/harvest, wait_until, remaining, product }.
## A waiting animal stores wait_until while a rancher is assigned, and remaining
## while the job is paused so it doesn't finish with nobody tending it.
var apiary_hives: Array[Dictionary] = []
## Grid cell of each ranch animal. Older saves leave this empty and animals sit on cells 0, 1, 2...
var ranch_animal_cells: Array[int] = []
## Column count those cells were saved with. 0 means the save predates this field.
var ranch_cell_cols: int = 0

# Workshop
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
## Bag totals by item id, kept in step with bag_slots so recipe checks
## do not scan the bag. Rebuilt after a load or any direct bag rewrite.
var _bag_counts: Dictionary = {}
var _bag_counts_ready := false
## Tincture totals by candle color. Rebuilt when the bag counts change.
var _tincture_color_counts: Dictionary = {}
var _tincture_color_ready := false
var _makeable_cache: Dictionary = {}
## Cached RenownLevels.level_for(renown_xp). -1 means stale.
var _renown_level_cached := -1
## During away catch-up, spell casts do not start before this time. 0 when idle.
var _spell_away_floor := 0.0
## When the current catch-up started, in ticks. 0 when idle.
var _catchup_started_msec := 0
## Spell catch-up reruns from this snapshot so every job sees the casts.
var _catchup_snapshot: Dictionary = {}
var _catchup_rng_state := 0
var _catchup_spell_pass := 0
var _catchup_spell_sig := ""
## Windows the jobs should see on a spell rerun. Casts are recorded separately.
var _catchup_seed_buffs: Array[Dictionary] = []
var _spell_record_only := false
var _spell_recorded: Array[Dictionary] = []
## Pace windows stay until a circle buff or spell window changes.
var _pace_windows_cache: Array = []
var _pace_windows_ready := false
## Workshop queue upkeep. A full scan runs after a load or a table change.
## Otherwise only slots touched by a bag or slot change are rechecked.
var _workshop_full_scan := true
var _craft_assignments_ready := false
var _workshop_dirty: Dictionary = {}
## item id -> slot keys ("kind|slot") whose start can change when that item does.
var _workshop_waiters: Dictionary = {}
## item id -> slot key -> how many of that item the slot needs to start.
var _workshop_waiter_need: Dictionary = {}
## "kind|slot" -> wall time the running craft finishes. Rebuilt when the circle
## or the workshop pet changes, and updated when that one slot starts or clears.
var _workshop_ready_at: Dictionary = {}
var _workshop_ready_stale := true
## Occupied slot keys, earliest cached finish first.
var _workshop_ready_order: Array[String] = []
var _workshop_collect_scan: Dictionary = {}
var _workshop_start_scan: Dictionary = {}
var _workshop_refresh_at := -1.0
## "kind|slot" -> whether that slot can start. Cleared when the slot or its ingredients change.
var _workshop_can_start: Dictionary = {}
## Task keys currently on `workshop_tasks`.
var _workshop_queued: Dictionary = {}
## Recipe tables (jars, smelting, and any other WorkshopStations kind), by kind.
var recipe_tables: Dictionary = {}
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
## Workshop jobs in the order they became ready. Each entry is
## { "action": "collect" or "start", "kind", "slot" }.
var workshop_tasks: Array[Dictionary] = []
## First time each start job was seen ready, keyed by action:kind:slot.
var _workshop_start_seen: Dictionary = {}

# Idle sim
## Idle progress (see IdleSim): unix seconds the background sim last ran up to,
## and each job pet's "free again at" cursor. 0 = not started yet.
var idle_sim_at: float = 0.0
var forage_sim_cursor: float = 0.0
## Per foraging pet "free again at" cursor, keyed by pet uid. A save from
## before extra forage slots uses forage_sim_cursor for every forager.
var forage_sim_cursors: Dictionary = {}
var mine_sim_cursor: float = 0.0
## Per mining pet cursor, keyed by pet uid. Older saves use mine_sim_cursor.
var mine_sim_cursors: Dictionary = {}
var farm_sim_cursor: float = 0.0
var shop_sim_cursor: float = 0.0
var workshop_sim_cursor: float = 0.0
var apiary_sim_cursor: float = 0.0

# Summoning circle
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
## Cast spells still running or not yet caught up: { id, start, end }.
## `id` is a SpellCatalog spell. Overlap stays at 2×. A later window can cover
## the same spell while an earlier one is still running.
var spell_buffs: Array[Dictionary] = []
## The room's one spell order: fills, count, repeat, armed, and the cast in progress.
## Older saves stored one order per floor circle. Load keeps a single order.
var spell_orders: Array[Dictionary] = []
var _buff_layer: CanvasLayer
var _buff_box: VBoxContainer

# Session and saving
var active_slot_id: String = ""
var _in_session := false
var _autosave_elapsed := 0.0
var _idle_tick_left := 0.0
## Job screens currently on screen doing their own work (IdleSim skips them).
var _live_jobs: Dictionary = {}
## While > 0, save() only marks a save as pending (see begin_save_batch).
var _save_batch_depth := 0
var _save_pending := false
## Long catch-up is split across frames. idle_sim_at stays put until it finishes.
var _catchup_active := false
var _catchup_now := 0.0
var _catchup_gap := 0.0
var _catchup_report: Variant = null
var _catchup_renown_before := 0
## Idle catch-up asks for a save, then the next frame writes it.
var _save_queued := false
## Generated items, icons, and the shop sellable list, a few per frame.
const ITEM_WARM_BUDGET_USEC := 800
var _warm_ids: Array[String] = []
var _warm_index := 0
var _warm_level := -1
const CATCHUP_BUDGET_USEC := 4000
## Gaps at least this long are sliced. Shorter ticks finish in the same frame.
const CATCHUP_SLICE_SECONDS := 2.0
## False while a save is loading, so refunds don't record discoveries twice.
var _discoveries_live := true
## True after the ranch has been given its starting hive, so selling the last
## animal does not put a free hive back.
var _ranch_seeded := false
var _slot_index: Array[Dictionary] = []


## --- Lifecycle and idle ticking ----------------------------------------------

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	PetLevels.ensure_curve()
	RenownLevels.ensure_curve()
	BoonCatalog.ensure_curve()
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
	if not _catchup_active:
		advance_spell_orders(now)
	_sync_banner(now)
	if not _save_queued:
		_warm_generated_items()
	if _catchup_active:
		_continue_catchup(CATCHUP_BUDGET_USEC)
		return
	_idle_tick_left -= delta
	if _idle_tick_left <= 0.0:
		_idle_tick_left = IDLE_TICK_SECONDS
		_begin_idle_tick()
		if _catchup_active:
			_continue_catchup(CATCHUP_BUDGET_USEC)
			return
	if _save_queued:
		_save_queued = false
		save()
		return
	_autosave_elapsed += delta
	if _autosave_elapsed < AUTOSAVE_SECONDS:
		return
	_autosave_elapsed = 0.0
	## Write on the next frame so the autosave does not share this one.
	_save_queued = true


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			if is_in_session():
				finish_catchup()
				save()


func set_job_live(job: String, live: bool) -> void:
	if live:
		_live_jobs[job] = true
	else:
		_live_jobs.erase(job)


func is_job_live(job: String) -> bool:
	return _live_jobs.has(job)


func has_away_report() -> bool:
	return not away_report.is_empty()


func clear_away_report() -> void:
	away_report = {}


## Runs IdleSim up to now. A long gap since the last tick (app was closed or in
## the background) is time away: its earnings are added to away_report.
## Direct callers finish the whole catch-up before returning.
func _tick_idle() -> void:
	_begin_idle_tick()
	finish_catchup()


func is_catching_up() -> bool:
	return _catchup_active


## True after catch-up has been running for about a second.
func catchup_show_message() -> bool:
	return _catchup_active and _catchup_started_msec > 0 and Time.get_ticks_msec() - _catchup_started_msec >= 1000


## True after a load when the coming idle tick still has a long gap to cover.
func catchup_pending() -> bool:
	if not is_in_session() or idle_sim_at <= 0.0:
		return false
	return Time.get_unix_time_from_system() - idle_sim_at >= CATCHUP_SLICE_SECONDS


## Finish a sliced catch-up now. Used when the app pauses or closes, so the
## save written afterwards includes the whole away gap.
func finish_catchup() -> void:
	while _catchup_active:
		_continue_catchup(0)


## Builds generated shop items and icons under a small frame budget, then
## the sorted sellable list. Lookups still finish immediately if asked early.
func _warm_generated_items() -> void:
	if _catchup_active:
		return
	var level := get_renown_level()
	if level != _warm_level:
		_warm_level = level
		_warm_ids = ItemShopCatalog.sellable_warm_ids(level)
		_warm_index = 0
	var deadline := Time.get_ticks_usec() + ITEM_WARM_BUDGET_USEC
	## Stone colors are read once, before rune icons, so later frames do not stall.
	if not ForageCatalog.MINERALS.is_empty():
		JewelryCatalog.stone_color(ForageCatalog.MINERALS[0])
	## Recipe lookups run first so the first idle tick does not scan every jewelry recipe.
	if not WorkshopRecipes.continue_warm(level, deadline):
		return
	FieldGuide.achievement_lines()
	while _warm_index < _warm_ids.size():
		var item_id := _warm_ids[_warm_index]
		_warm_index += 1
		ItemCatalog.get_icon(item_id)
		if Time.get_ticks_usec() >= deadline:
			return
	ItemShopCatalog.warm_sellable(level, deadline)


func _begin_idle_tick() -> void:
	_begin_idle_tick_at(Time.get_unix_time_from_system())


func _begin_idle_tick_at(now: float) -> void:
	if _catchup_active:
		return
	_release_locked_work(true)
	if idle_sim_at <= 0.0:
		idle_sim_at = now
		forage_sim_cursor = now
		forage_sim_cursors.clear()
		mine_sim_cursor = now
		mine_sim_cursors.clear()
		farm_sim_cursor = now
		shop_sim_cursor = now
		workshop_sim_cursor = now
		apiary_sim_cursor = now
		advance_summoning_circle(now, now)
		advance_spells(now, now)
		return
	var gap := now - idle_sim_at
	var report: Variant = null
	if gap >= AWAY_REPORT_MIN_SECONDS:
		report = {"gold": 0, "sold": 0, "items": {}}
		_catchup_renown_before = renown_xp
	_catchup_active = true
	_catchup_now = now
	_catchup_gap = gap
	_catchup_report = report
	_catchup_started_msec = Time.get_ticks_msec()
	begin_save_batch()
	## Away progress stops at 12 hours, including the circle and spells.
	var away_from := maxf(idle_sim_at, now - IdleSim.OFFLINE_CAP_SECONDS)
	_spell_away_floor = away_from
	if gap > IdleSim.OFFLINE_CAP_SECONDS:
		_skip_circle_charges_before(away_from)
	advance_summoning_circle(away_from, now)
	advance_spells(away_from, now)
	prune_spell_buffs_before(away_from)
	_settle_spell_order_before(away_from)
	IdleSim.ensure_rng()
	_catchup_rng_state = IdleSim.rng_state()
	_catchup_snapshot = save_payload()
	_catchup_spell_pass = 0
	_catchup_spell_sig = ""
	_catchup_seed_buffs = spell_buffs.duplicate(true)
	_spell_record_only = false
	_spell_recorded.clear()


## Advance catch-up by at most `budget_usec`. 0 means finish it.
func _continue_catchup(budget_usec: int) -> void:
	if not _catchup_active:
		return
	var deadline := 0
	if budget_usec > 0:
		deadline = Time.get_ticks_usec() + budget_usec
	if not IdleSim.advance(self, _catchup_now, _catchup_report, deadline):
		return
	if _spell_catchup_needs_rerun():
		return
	idle_sim_at = _catchup_now
	advance_spell_orders(_catchup_now)
	_spell_away_floor = 0.0
	var report: Variant = _catchup_report
	var gap := _catchup_gap
	_catchup_active = false
	_catchup_report = null
	_catchup_started_msec = 0
	_catchup_snapshot = {}
	_catchup_spell_pass = 0
	_catchup_spell_sig = ""
	_catchup_seed_buffs.clear()
	_spell_record_only = false
	_spell_recorded.clear()
	if report != null:
		report["renown"] = maxi(0, renown_xp - _catchup_renown_before)
		report["tables"] = away_workshop_notes()
		var tables: Array = report["tables"]
		if int(report["gold"]) > 0 or not (report["items"] as Dictionary).is_empty() or int(report["renown"]) > 0 or not tables.is_empty():
			_merge_away_report(report, minf(gap, IdleSim.OFFLINE_CAP_SECONDS), gap > IdleSim.OFFLINE_CAP_SECONDS)
	## Close the catch-up batch without writing on this frame.
	_save_batch_depth = maxi(0, _save_batch_depth - 1)
	_save_pending = false
	_save_queued = true


func _merge_away_report(report: Dictionary, seconds: float, capped: bool) -> void:
	if away_report.is_empty():
		away_report = {"seconds": 0.0, "capped": false, "gold": 0, "sold": 0, "renown": 0, "items": {}, "tables": []}
	away_report["seconds"] = float(away_report["seconds"]) + seconds
	away_report["capped"] = bool(away_report["capped"]) or capped
	away_report["gold"] = int(away_report["gold"]) + int(report["gold"])
	away_report["sold"] = int(away_report["sold"]) + int(report["sold"])
	away_report["renown"] = int(away_report.get("renown", 0)) + int(report.get("renown", 0))
	var items: Dictionary = away_report["items"]
	var gained: Dictionary = report["items"]
	for item_id in gained:
		items[item_id] = int(items.get(item_id, 0)) + int(gained[item_id])
	var notes: Array = away_report.get("tables", [])
	for note in report.get("tables", []):
		var line := str(note)
		if not line.is_empty() and not notes.has(line):
			notes.append(line)
	away_report["tables"] = notes


## --- Player and settings -----------------------------------------------------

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


## One short line, kept with the save. Oldest lines drop past 100.
func add_game_log(line: String) -> void:
	var text := line.strip_edges()
	if text.is_empty():
		return
	game_logs.append(text)
	while game_logs.size() > GAME_LOG_LIMIT:
		game_logs.remove_at(0)
	save()


## "3:42 PM Spell of plants cast", using the time the cast happened.
func log_spell_cast(spell_id: String, at: float) -> void:
	var title := SpellCatalog.title_of(spell_id)
	if title.is_empty():
		return
	add_game_log("%s %s cast" % [_log_clock(at), title])


func _log_clock(at: float) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	var clock := Time.get_datetime_dict_from_unix_time(int(at) + bias * 60)
	var hour := int(clock.get("hour", 0))
	var minute := int(clock.get("minute", 0))
	var suffix := "AM" if hour < 12 else "PM"
	var hour12 := hour % 12
	if hour12 == 0:
		hour12 = 12
	return "%d:%02d %s" % [hour12, minute, suffix]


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


func set_tutorial_step(step: String) -> void:
	if tutorial_step == step:
		return
	tutorial_step = step
	save()
	tutorial_changed.emit()


func queue_tutorial_track(track: String) -> void:
	if tutorial_queue.has(track):
		return
	tutorial_queue.append(track)
	save()


## The next waiting tutorial track, removed from the queue, or "".
func pop_tutorial_track() -> String:
	if tutorial_queue.is_empty():
		return ""
	var track := tutorial_queue[0]
	tutorial_queue.remove_at(0)
	return track


func set_hotbar_buttons(ids: Array[String]) -> void:
	if hotbar_buttons == ids:
		return
	hotbar_buttons = ids.duplicate()
	save()


## --- Gold and renown ---------------------------------------------------------

## Adds renown XP (capped at the last level). `save_now` = false when the caller
## saves afterwards (IdleSim batches its sales).
func add_renown_xp(amount: int, save_now := true, at := -1.0) -> void:
	if amount > 0:
		var raw := float(amount) * challenge_mult("renown") + challenge_renown_carry
		amount = int(floor(raw))
		challenge_renown_carry = raw - float(amount)
	var before := RenownLevels.level_for(renown_xp)
	var next := clampi(renown_xp + amount, 0, RenownLevels.max_xp())
	if next == renown_xp:
		return
	renown_xp = next
	_renown_level_cached = -1
	var when := at if at >= 0.0 else Time.get_unix_time_from_system()
	for level in range(before + 1, RenownLevels.level_for(renown_xp) + 1):
		_enqueue_level_up({"kind": "renown", "at": when, "level": level})
	var leveled := RenownLevels.level_for(renown_xp) > before
	if save_now:
		save()
	renown_changed.emit()
	if leveled:
		_workshop_full_scan = true
		_gift_workshop_tables(save_now)
		for level in range(before + 1, RenownLevels.level_for(renown_xp) + 1):
			Tutorial.unlock_level(level)
		refresh_challenges()


func get_renown_level() -> int:
	if _renown_level_cached < 0:
		_renown_level_cached = RenownLevels.level_for(renown_xp)
	return _renown_level_cached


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


## Shop sale price multiplier from the renown level and the challenge sale bonus.
func get_sale_multiplier() -> float:
	return RenownLevels.sale_multiplier(get_renown_level()) * challenge_mult("sale")


## The player's harvest speed from the renown level (1 at level 1).
func get_harvest_speed() -> float:
	return RenownLevels.harvest_speed(get_renown_level())


func _load_boons(data: Dictionary) -> void:
	boon_levels = [0, 0, 0, 0, 0, 0]
	boon_xp = [0, 0, 0, 0, 0, 0]
	boon_statue = [0, 0, 0, 0, 0, 0]
	var levels_raw: Variant = data.get("boon_levels", [])
	var xp_raw: Variant = data.get("boon_xp", [])
	var statue_raw: Variant = data.get("boon_statue", [])
	if levels_raw is Array:
		for i in mini(BoonCatalog.GOD_COUNT, (levels_raw as Array).size()):
			boon_levels[i] = int((levels_raw as Array)[i])
	if xp_raw is Array:
		for i in mini(BoonCatalog.GOD_COUNT, (xp_raw as Array).size()):
			boon_xp[i] = int((xp_raw as Array)[i])
	if statue_raw is Array:
		for i in mini(BoonCatalog.GOD_COUNT, (statue_raw as Array).size()):
			boon_statue[i] = int((statue_raw as Array)[i])
	var curve_version := int(data.get("xp_curve", 1))
	if curve_version < RenownLevels.CURVE_VERSION:
		for i in BoonCatalog.GOD_COUNT:
			boon_xp[i] = BoonCatalog.remap_saved_xp(boon_levels[i], boon_xp[i], curve_version)
	_ensure_boons()
	## Saves from before statues treat a goddess who already has levels or XP as complete.
	if not data.has("boon_statue"):
		for i in BoonCatalog.GOD_COUNT:
			if boon_levels[i] > 0 or boon_xp[i] > 0:
				boon_statue[i] = BoonCatalog.STATUE_STONE_NEED


func _ensure_boons() -> void:
	while boon_levels.size() < BoonCatalog.GOD_COUNT:
		boon_levels.append(0)
	while boon_xp.size() < BoonCatalog.GOD_COUNT:
		boon_xp.append(0)
	while boon_statue.size() < BoonCatalog.GOD_COUNT:
		boon_statue.append(0)
	boon_levels.resize(BoonCatalog.GOD_COUNT)
	boon_xp.resize(BoonCatalog.GOD_COUNT)
	boon_statue.resize(BoonCatalog.GOD_COUNT)
	for i in BoonCatalog.GOD_COUNT:
		boon_levels[i] = BoonCatalog.clamp_level(boon_levels[i])
		boon_xp[i] = BoonCatalog.clamp_xp(boon_levels[i], boon_xp[i])
		boon_statue[i] = BoonCatalog.clamp_statue(boon_statue[i])


func get_boon_level(god: int) -> int:
	_ensure_boons()
	if god < 0 or god >= BoonCatalog.GOD_COUNT:
		return 0
	return boon_levels[god]


func get_boon_xp(god: int) -> int:
	_ensure_boons()
	if god < 0 or god >= BoonCatalog.GOD_COUNT:
		return 0
	return boon_xp[god]


func get_boon_statue(god: int) -> int:
	_ensure_boons()
	if god < 0 or god >= BoonCatalog.GOD_COUNT:
		return 0
	return boon_statue[god]


func is_boon_statue_complete(god: int) -> bool:
	return get_boon_statue(god) >= BoonCatalog.STATUE_STONE_NEED


## True once this goddess's statue stone can be harvested.
func is_boon_statue_stone_unlocked(god: int) -> bool:
	return get_renown_level() >= BoonCatalog.statue_stone_renown(god)


## Offers up to `amount` of this goddess's statue stone. Returns how many were spent.
func try_offer_statue(god: int, amount: int) -> int:
	_ensure_boons()
	if god < 0 or god >= BoonCatalog.GOD_COUNT or amount <= 0:
		return 0
	if not is_boon_statue_stone_unlocked(god):
		return 0
	if is_boon_statue_complete(god):
		return 0
	var stone := BoonCatalog.statue_stone(god)
	var have := count_item(stone)
	var room := BoonCatalog.STATUE_STONE_NEED - boon_statue[god]
	var spend := mini(amount, mini(have, room))
	if spend <= 0:
		return 0
	begin_save_batch()
	if remove_item(stone, spend) != spend:
		end_save_batch()
		return 0
	boon_statue[god] += spend
	end_save_batch()
	boons_changed.emit()
	return spend


func boon_chance(god: int) -> float:
	return BoonCatalog.chance_at(get_boon_level(god))


func boon_doubled(god: int) -> bool:
	var chance := boon_chance(god)
	if chance <= 0.0:
		return false
	if chance >= 1.0:
		return true
	return randf() < chance


func boon_count(god: int, base: int = 1) -> int:
	return base * 2 if boon_doubled(god) else base


## Workshop table seconds after Aphrodite's 2x-speed roll stored on `slot`.
func _workshop_boon_seconds(slot: Dictionary, seconds: float) -> float:
	if bool(slot.get("boon_fast", false)):
		return seconds * 0.5
	return seconds


## Drying stores two hooks on each table. Other stations use the table index.
func workshop_table_index_for_slot(kind: String, slot: int) -> int:
	if kind == "dry":
		return int(floor(float(slot) / float(WorkshopCatalog.SLOTS_PER_TABLE)))
	return slot


func workshop_speed_level(kind: String, table: int) -> int:
	return maxi(0, int(workshop_speed_levels.get("%s|%d" % [kind, table], 0)))


## Crafting speed of the table that owns `slot`. 1 is the unupgraded time.
func workshop_speed_mult(kind: String, slot: int) -> float:
	var level := workshop_speed_level(kind, workshop_table_index_for_slot(kind, slot))
	return 1.0 + WorkshopCatalog.SPEED_BONUS_PER_BUY * float(level)


func workshop_speed_cost(kind: String, table: int) -> int:
	return WorkshopCatalog.speed_upgrade_cost(workshop_speed_level(kind, table))


func try_buy_workshop_speed(kind: String, table: int) -> bool:
	if table < 0 or table >= get_workshop_table_count(kind):
		return false
	var cost := workshop_speed_cost(kind, table)
	if not try_spend_gold(cost):
		return false
	workshop_speed_levels["%s|%d" % [kind, table]] = workshop_speed_level(kind, table) + 1
	note_challenge_gain("workshop_upgrade", "", 1)
	_workshop_ready_at.clear()
	_workshop_ready_order.clear()
	_workshop_full_scan = true
	save()
	workshop_tables_changed.emit()
	return true


## Seconds this craft takes on its table, after the speed upgrade and Aphrodite.
func workshop_craft_seconds(kind: String, slot: int, base_seconds: float, craft_slot: Dictionary = {}) -> float:
	var mult := workshop_speed_mult(kind, slot) * challenge_mult("craft")
	return _workshop_boon_seconds(craft_slot, base_seconds) / maxf(mult, 0.01)


func _reindex_workshop_speed_after_remove(kind: String, index: int) -> void:
	var kept: Dictionary = {}
	for key in workshop_speed_levels:
		var parts := str(key).split("|")
		if parts.size() != 2 or parts[0] != kind:
			kept[key] = workshop_speed_levels[key]
			continue
		var table := int(parts[1])
		if table == index:
			continue
		if table > index:
			table -= 1
		kept["%s|%d" % [kind, table]] = workshop_speed_levels[key]
	workshop_speed_levels = kept


func _workshop_slot_start(fields: Dictionary) -> Dictionary:
	fields["boon_fast"] = boon_doubled(BoonCatalog.GOD_APHRODITE)
	return fields


func forage_harvest_count(item_id: String) -> int:
	if ForageCatalog.is_mineral(item_id):
		return boon_count(BoonCatalog.GOD_ROCKS)
	if item_id in ForageCatalog.HERBS:
		return boon_count(BoonCatalog.GOD_PLANTS)
	return 1


func farm_harvest_count() -> int:
	return boon_count(BoonCatalog.GOD_PLANTS)


func ranch_harvest_count() -> int:
	return boon_count(BoonCatalog.GOD_RANCH)


func workshop_harvest_count() -> int:
	return boon_count(BoonCatalog.GOD_WORKSHOP)


## Spends one bundle of `item_id` on `god` and adds offering XP. False if the
## item is not that god's favorite or the bag has fewer than 100.
func try_offer_boon(god: int, item_id: String) -> bool:
	_ensure_boons()
	if god < 0 or god >= BoonCatalog.GOD_COUNT:
		return false
	if not is_boon_statue_complete(god):
		return false
	if not BoonCatalog.is_favorite(god, item_id):
		return false
	if count_item(item_id) < BoonCatalog.OFFERING_QTY:
		return false
	begin_save_batch()
	if remove_item(item_id, BoonCatalog.OFFERING_QTY) != BoonCatalog.OFFERING_QTY:
		end_save_batch()
		return false
	var raw := float(BoonCatalog.offering_xp(item_id)) * challenge_mult("boon") + challenge_boon_carry
	var whole := int(floor(raw))
	challenge_boon_carry = raw - float(whole)
	_add_boon_xp(god, whole)
	note_challenge_gain("boon", "", 1)
	end_save_batch()
	boons_changed.emit()
	return true


func _add_boon_xp(god: int, amount: int) -> void:
	if amount <= 0 or get_boon_level(god) >= BoonCatalog.MAX_LEVEL:
		return
	boon_xp[god] += amount
	while boon_levels[god] < BoonCatalog.MAX_LEVEL:
		var need := BoonCatalog.xp_to_next_level(boon_levels[god])
		if boon_xp[god] < need:
			break
		boon_xp[god] -= need
		boon_levels[god] += 1
	if boon_levels[god] >= BoonCatalog.MAX_LEVEL:
		boon_xp[god] = 0


func add_gold(amount: int) -> void:
	gold += amount
	if amount > 0:
		note_challenge_gain("gold", "", amount)
	save()


func set_gold(amount: int) -> void:
	var next := maxi(0, amount)
	if next == gold:
		return
	gold = next
	save()


## Sets renown to `level` (1 through RenownLevels.MAX_LEVEL) at the start of that level.
## Going up acts like just reaching `level` (its level-up popup and unlock
## tutorial); going down drops popups and tutorials for levels above it.
func set_renown_level(level: int) -> void:
	var clamped := clampi(level, 1, RenownLevels.MAX_LEVEL)
	var xp := RenownLevels.total_xp_for(clamped)
	if xp == renown_xp:
		return
	var before := get_renown_level()
	renown_xp = xp
	_renown_level_cached = -1
	_release_locked_work(false)
	if clamped > before:
		_enqueue_level_up({"kind": "renown", "at": Time.get_unix_time_from_system(), "level": clamped})
	else:
		pending_level_ups.assign(pending_level_ups.filter(func(entry: Dictionary) -> bool:
			return str(entry.get("kind", "")) != "renown" or int(entry.get("level", 0)) <= clamped))
		Tutorial.relock_above(clamped)
	save()
	renown_changed.emit()
	clamp_forage_level()
	clamp_mine_level()
	_gift_workshop_tables(true)
	if clamped > before:
		Tutorial.unlock_level(clamped)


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


## Buys one fashion-store decor piece into the bag. Copies are not unique.
func try_buy_decor(item_id: String) -> bool:
	if not DecorCatalog.is_sold(item_id):
		return false
	if not DecorCatalog.is_unlocked(item_id, get_renown_level()):
		return false
	if not try_spend_gold(DecorCatalog.buy_price(item_id)):
		return false
	add_item(item_id, 1)
	return true


## --- Bag ---------------------------------------------------------------------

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


## Adds to the bag. The bag grows past BAG_SLOT_COUNT, so this always fits.
func add_item(item_id: String, amount: int) -> void:
	if item_id.is_empty() or amount <= 0:
		return
	ensure_bag_initialized()
	_ensure_bag_counts()
	_put_in_bag(item_id, amount)
	_workshop_full_scan = true
	save()


func remove_item(item_id: String, amount: int) -> int:
	## Removes up to `amount`. Returns how many were actually removed.
	if item_id.is_empty() or amount <= 0:
		return 0
	ensure_bag_initialized()
	_ensure_bag_counts()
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
		_adjust_bag_count(item_id, -removed)
		_workshop_full_scan = true
		save()
	return removed


func count_item(item_id: String) -> int:
	if item_id.is_empty():
		return 0
	_ensure_bag_counts()
	return int(_bag_counts.get(item_id, 0))


func _ensure_bag_counts() -> void:
	if _bag_counts_ready:
		return
	_bag_counts.clear()
	for slot in bag_slots:
		var item_id := str(slot.get("item_id", ""))
		var quantity := int(slot.get("quantity", 0))
		if item_id.is_empty() or quantity <= 0:
			continue
		_bag_counts[item_id] = int(_bag_counts.get(item_id, 0)) + quantity
	_bag_counts_ready = true
	_tincture_color_ready = false
	_makeable_cache.clear()


func _adjust_bag_count(item_id: String, delta: int) -> void:
	if not _bag_counts_ready or item_id.is_empty() or delta == 0:
		return
	var before := int(_bag_counts.get(item_id, 0))
	var next := before + delta
	if next <= 0:
		_bag_counts.erase(item_id)
	else:
		_bag_counts[item_id] = next
	_workshop_note_item(item_id, before, maxi(next, 0))
	_tincture_color_ready = false
	_makeable_cache.clear()


## Stacks onto an existing slot or fills the first empty one. Doesn't save.
func _put_in_bag(item_id: String, amount: int) -> void:
	_ensure_bag_counts()
	var index := _stack_slot_index(item_id)
	if index >= 0:
		bag_slots[index]["quantity"] = int(bag_slots[index].get("quantity", 0)) + amount
	else:
		bag_slots[_first_empty_slot_index()] = {"item_id": item_id, "quantity": amount}
	_adjust_bag_count(item_id, amount)
	_note_discovery(item_id)


## Index of the slot already stacking `item_id`, or -1.
func _stack_slot_index(item_id: String) -> int:
	for i in bag_slots.size():
		var slot := bag_slots[i]
		if slot.get("item_id", "") == item_id and int(slot.get("quantity", 0)) > 0:
			return i
	return -1


## First empty slot, appending one when the bag is full.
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
	_bag_counts_ready = false
	_workshop_full_scan = true
	save()
	bag_changed.emit()


## --- Placed decor --------------------------------------------------------------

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


## Plants the free starter trees in one save. Runs once per save file.
func place_starter_trees(entries: Array[Dictionary]) -> void:
	if starter_trees_placed:
		return
	for entry in entries:
		placed_decor.append(entry.duplicate(true))
	starter_trees_placed = true
	save()


func set_home_house_feet(feet: Vector2) -> void:
	home_house_feet = feet
	save()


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


## --- Mini games --------------------------------------------------------------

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


func record_jelly_blobs_run(run_score: int) -> bool:
	var new_high_score := run_score > jelly_blobs_best_score
	var changed := false
	if new_high_score:
		jelly_blobs_best_score = run_score
		changed = true
	if "jelly_blobs" not in completed_level_ids:
		completed_level_ids.append("jelly_blobs")
		changed = true
	var gold_earned := gold_for_score(run_score)
	if gold_earned > 0:
		_credit_adventure_gold(gold_earned)
		changed = true
	if changed:
		save()
	return new_high_score


func record_magic_pop_run(run_score: int) -> bool:
	var new_high_score := run_score > magic_pop_best_score
	var changed := false
	if new_high_score:
		magic_pop_best_score = run_score
		changed = true
	if "magic_pop" not in completed_level_ids:
		completed_level_ids.append("magic_pop")
		changed = true
	var gold_earned := gold_for_magic_pop_score(run_score)
	if gold_earned > 0:
		_credit_adventure_gold(gold_earned)
		changed = true
	if changed:
		save()
	return new_high_score


func record_wish_maker_run(run_score: int) -> bool:
	var new_high_score := run_score > wish_maker_best_score
	var changed := false
	if new_high_score:
		wish_maker_best_score = run_score
		changed = true
	if "wish_maker" not in completed_level_ids:
		completed_level_ids.append("wish_maker")
		changed = true
	var gold_earned := gold_for_score(run_score)
	if gold_earned > 0:
		_credit_adventure_gold(gold_earned)
		changed = true
	if changed:
		save()
	return new_high_score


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
		_credit_adventure_gold(gold_earned)
		changed = true
	if changed:
		save()
	return new_high_score


## The broom score is the distance flown, so the best score is the best distance.
func record_broom_endless_run(obstacles: int, distance_m: int) -> bool:
	var new_high_score := distance_m > broom_endless_best_distance
	var changed := false
	if obstacles > broom_endless_best_obstacles:
		broom_endless_best_obstacles = obstacles
		changed = true
	if new_high_score:
		broom_endless_best_distance = distance_m
		changed = true
	if "broom_flight" not in completed_level_ids:
		completed_level_ids.append("broom_flight")
		changed = true
	var gold_earned := gold_for_distance_m(distance_m)
	if gold_earned > 0:
		_credit_adventure_gold(gold_earned)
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
	var gold_earned := gold_for_witchy_wings_distance_m(distance_m)
	if gold_earned > 0:
		_credit_adventure_gold(gold_earned)
		changed = true
	if changed:
		save()
	return new_best


func record_wolf_chase_endless_run(distance_m: int) -> bool:
	var new_high_score := distance_m > wolf_chase_endless_best_distance
	var changed := false
	if new_high_score:
		wolf_chase_endless_best_distance = distance_m
		changed = true
	if "forest_wolf_chase" not in completed_level_ids:
		completed_level_ids.append("forest_wolf_chase")
		changed = true
	var gold_earned := gold_for_wolf_chase_distance_m(distance_m)
	if gold_earned > 0:
		_credit_adventure_gold(gold_earned)
		changed = true
	if changed:
		save()
	return new_high_score


func gold_for_score(run_score: int) -> int:
	## 1 gold per 10 score points. Pipes, spells, and jelly pay this every run.
	## The renown sale multiplier raises the payout after renown 1.
	return _minigame_gold(maxi(0, int(float(run_score) / 10.0)))


func gold_for_magic_pop_score(run_score: int) -> int:
	## 1 gold per 10 score points, same as the other score games.
	return gold_for_score(run_score)


func gold_for_distance_m(distance_m: int) -> int:
	## 1 gold per 100 meters traveled (broom).
	return _minigame_gold(maxi(0, int(float(distance_m) / 100.0)))


func gold_for_witchy_wings_distance_m(distance_m: int) -> int:
	## 1 gold per 200 meters traveled.
	return _minigame_gold(maxi(0, int(float(distance_m) / 200.0)))


func gold_for_wolf_chase_distance_m(distance_m: int) -> int:
	## 1 gold per 10 meters.
	return _minigame_gold(maxi(0, int(float(distance_m) / 10.0)))


## Applies the shop's renown sale multiplier. Renown 1 leaves `base` unchanged.
func _minigame_gold(base: int) -> int:
	if base <= 0:
		return 0
	return maxi(0, roundi(float(base) * get_sale_multiplier()))


func get_spell_seeker_best_score(level_id: String) -> int:
	return int(spell_seeker_best_scores.get(level_id, 0))


## Picks 2 through 9, never the same factor as the previous game.
func pick_spell_seeker_factor() -> int:
	var choices: Array[int] = []
	for factor in range(2, 10):
		if factor != spell_seeker_last_factor:
			choices.append(factor)
	var picked := choices[randi_range(0, choices.size() - 1)]
	spell_seeker_last_factor = picked
	save()
	return picked


func record_spell_seeker_run(level_id: String, run_score: int) -> bool:
	var gold_earned := gold_for_score(run_score)
	if gold_earned > 0:
		_credit_adventure_gold(gold_earned)
	var best := get_spell_seeker_best_score(level_id)
	if run_score <= best:
		if gold_earned > 0:
			save()
		return false
	spell_seeker_best_scores[level_id] = run_score
	save()
	return true


## --- Pets --------------------------------------------------------------------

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


func has_pet() -> bool:
	return not owned_pets.is_empty()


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
	refresh_challenges()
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


## Gives `uid` `seconds` of XP in `skill`. Live work and IdleSim both call this.
func award_pet_skill_xp(uid: String, skill: String, seconds: float, at := -1.0) -> void:
	if uid.is_empty() or seconds <= 0.0 or skill not in PetLevels.JOBS:
		return
	var idx := _find_pet_index(uid)
	if idx < 0:
		return
	var entry: Dictionary = owned_pets[idx]
	var gained := seconds / 60.0 * PetLevels.XP_PER_MINUTE * challenge_mult("pet")
	var cap := float(PetLevels.max_xp())
	var xp: Dictionary = entry.get("xp", {})
	var before_xp := float(xp.get(skill, 0.0))
	var after_xp := minf(cap, before_xp + gained)
	if is_equal_approx(after_xp, before_xp):
		return
	xp[skill] = after_xp
	entry["xp"] = xp
	owned_pets[idx] = entry
	_note_challenge_skill_xp(after_xp - before_xp)
	var before_level := PetLevels.level_for(before_xp)
	var after_level := PetLevels.level_for(after_xp)
	var when := at if at >= 0.0 else Time.get_unix_time_from_system()
	for level in range(before_level + 1, after_level + 1):
		_enqueue_level_up({
			"kind": "pet",
			"at": when,
			"level": level,
			"uid": uid,
			"job": skill,
			"name": str(entry.get("name", "")),
			"pet_type": str(entry.get("type", "")),
		})
	if after_level > before_level:
		refresh_challenges()


func _send_pets_home(location: String) -> bool:
	var changed := false
	for entry in owned_pets:
		if get_pet_location(entry) != location:
			continue
		entry["location"] = PET_LOCATION_HOME
		changed = true
	if changed and location == PET_LOCATION_WORKSHOP:
		_workshop_ready_stale = true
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


## Moves `uid` to `location`; whoever worked there before goes home.
func _assign_pet(uid: String, location: String) -> bool:
	var idx := _find_pet_index(uid)
	if idx < 0:
		return false
	var previous := get_pet_location(owned_pets[idx])
	for entry in owned_pets:
		if get_pet_location(entry) == location:
			entry["location"] = PET_LOCATION_HOME
	owned_pets[idx]["location"] = location
	if location == PET_LOCATION_WORKSHOP or previous == PET_LOCATION_WORKSHOP:
		_workshop_ready_stale = true
	return true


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
		add_item(current, 1)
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
	add_item(current, 1)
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
				xp = PetLevels.migrated_xp(raw_xp, int(data.get("xp_curve", 1)))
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


## --- Pet jobs: shared rules and priority lists -------------------------------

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
	return workshop_station_unlocked(kind)


## A locked job has no worker, no saved table or plot choice, and no pet XP.
func _release_locked_work(save_now: bool) -> void:
	var level := get_renown_level()
	var changed := false
	changed = _clamp_job_slots(PET_LOCATION_FORAGING, forage_slot_limit()) or changed
	changed = _clamp_job_slots(PET_LOCATION_MINING, mining_slot_limit()) or changed
	changed = _clamp_job_slots(PET_LOCATION_FARMING, farm_slot_limit()) or changed
	changed = _clamp_job_slots(PET_LOCATION_WORKSHOP, workshop_slot_limit()) or changed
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
		for kind in WorkshopStations.all_kinds():
			changed = _blank_craft_assignments(kind) or changed
		changed = _clear_job_progress(IdleSim.JOB_CRAFTING) or changed
	else:
		for kind in WorkshopStations.all_kinds():
			if not workshop_station_unlocked(kind):
				changed = _blank_craft_assignments(kind) or changed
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
		var animal: Dictionary = apiary_hives[i]
		var idle := str(animal.get("phase", "")) == RanchCatalog.PHASE_TEND and str(animal.get("product", "")).is_empty() and float(animal.get("wait_until", 0.0)) <= 0.0
		if idle:
			continue
		apiary_hives[i] = _blank_animal(str(animal.get("kind", RanchCatalog.KIND_HIVE)))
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


## --- Foraging and mining -----------------------------------------------------

func get_foraging_pet() -> Dictionary:
	return get_pet_at(PET_LOCATION_FORAGING)


func get_foraging_pets() -> Array[Dictionary]:
	return get_pets_at(PET_LOCATION_FORAGING)


func forage_slot_limit() -> int:
	return job_slot_limit_for("foraging")


func forage_slots_free() -> int:
	return maxi(0, forage_slot_limit() - get_foraging_pets().size())


func is_foraging_active() -> bool:
	return foraging_active and not get_foraging_pet().is_empty()


## Sends `uid` foraging if a slot is free, or leaves it there if it already
## forages. A full set of slots refuses a new pet. Activates foraging.
func start_foraging(uid: String) -> bool:
	var idx := _find_pet_index(uid)
	if idx < 0:
		return false
	if get_pet_location(owned_pets[idx]) == PET_LOCATION_FORAGING:
		foraging_active = true
		save()
		return true
	if get_foraging_pets().size() >= forage_slot_limit():
		return false
	owned_pets[idx]["location"] = PET_LOCATION_FORAGING
	foraging_active = true
	_touch_forage_cursor(uid)
	save()
	return true


## Swaps the forager `old_uid` for `new_uid`. The new pet takes that slot.
func replace_foraging_pet(old_uid: String, new_uid: String) -> bool:
	if old_uid == new_uid:
		return start_foraging(new_uid)
	var new_idx := _find_pet_index(new_uid)
	var old_idx := _find_pet_index(old_uid)
	if new_idx < 0 or old_idx < 0:
		return false
	if get_pet_location(owned_pets[old_idx]) != PET_LOCATION_FORAGING:
		return false
	if get_pet_location(owned_pets[new_idx]) == PET_LOCATION_FORAGING:
		return true
	owned_pets[old_idx]["location"] = PET_LOCATION_HOME
	owned_pets[new_idx]["location"] = PET_LOCATION_FORAGING
	forage_sim_cursors.erase(old_uid)
	_touch_forage_cursor(new_uid)
	foraging_active = true
	save()
	return true


func forage_sim_cursor_for(uid: String) -> float:
	if forage_sim_cursors.has(uid):
		return float(forage_sim_cursors[uid])
	return forage_sim_cursor


func set_forage_sim_cursor(uid: String, at: float) -> void:
	forage_sim_cursors[uid] = at
	forage_sim_cursor = at


func sync_forage_sim_cursors(now: float) -> void:
	forage_sim_cursor = now
	var keep: Dictionary = {}
	for entry in get_foraging_pets():
		var uid := str(entry.get("uid", ""))
		keep[uid] = now
	forage_sim_cursors = keep


func _touch_forage_cursor(uid: String) -> void:
	var now := Time.get_unix_time_from_system()
	forage_sim_cursors[uid] = now
	forage_sim_cursor = now


## How many pet slots renown has opened for `job`, bought or not.
func job_slot_unlocked_count(job: String) -> int:
	var level := get_renown_level()
	match job:
		"foraging":
			return RenownUnlocks.forage_slot_limit(level)
		"mining":
			return RenownUnlocks.job_slot_limit(level, RenownUnlocks.MINING_LEVEL)
		"farm":
			return RenownUnlocks.job_slot_limit(level, RenownUnlocks.FARM_LEVEL)
		"workshop":
			return RenownUnlocks.job_slot_limit(level, RenownUnlocks.DRYING_LEVEL)
		_:
			return 0


## Bought pet slots for `job`, including the free first slot.
func job_slot_owned_count(job: String) -> int:
	match job:
		"foraging":
			return clampi(forage_slot_count, 1, 3)
		"mining":
			return clampi(mining_slot_count, 1, 3)
		"farm":
			return clampi(farm_slot_count, 1, 3)
		"workshop":
			return clampi(workshop_slot_count, 1, 3)
		_:
			return 0


## Slots a pet can actually fill: bought, and still open at this renown.
func job_slot_limit_for(job: String) -> int:
	var unlocked := job_slot_unlocked_count(job)
	if unlocked <= 0:
		return 0
	return mini(job_slot_owned_count(job), unlocked)


## True when `slot` is the next extra slot, renown has opened it, and the
## earlier extra slot is already owned.
func job_slot_can_buy(job: String, slot: int) -> bool:
	if slot < 2 or slot > 3:
		return false
	if job_slot_unlocked_count(job) < slot:
		return false
	return job_slot_owned_count(job) == slot - 1


## True when Upgrades has an extra pet slot the player can buy right now.
func job_has_buyable_slot(job: String) -> bool:
	return job_slot_can_buy(job, 2) or job_slot_can_buy(job, 3)


## Buys extra pet slot `slot` for `job`. False when it is locked, already
## owned, out of order, or gold is short.
func try_buy_job_slot(job: String, slot: int) -> bool:
	if not job_slot_can_buy(job, slot):
		return false
	if gold < buy_price(RenownUnlocks.PET_SLOT_PRICE):
		return false
	_set_job_slot_count(job, slot)
	if not try_spend_gold(RenownUnlocks.PET_SLOT_PRICE):
		_set_job_slot_count(job, slot - 1)
		return false
	job_slots_changed.emit()
	save()
	return true


## Old saves kept every renown-opened slot. A save that already has extra pets
## on a job keeps those slots; otherwise extra slots start unbought.
func _migrate_job_slots(data: Dictionary) -> void:
	forage_slot_count = _migrated_slot_count(data, "forage_slot_count", PET_LOCATION_FORAGING)
	mining_slot_count = _migrated_slot_count(data, "mining_slot_count", PET_LOCATION_MINING)
	farm_slot_count = _migrated_slot_count(data, "farm_slot_count", PET_LOCATION_FARMING)
	workshop_slot_count = _migrated_slot_count(data, "workshop_slot_count", PET_LOCATION_WORKSHOP)


func _migrated_slot_count(data: Dictionary, key: String, location: String) -> int:
	if data.has(key):
		return clampi(int(data.get(key, 1)), 1, 3)
	return clampi(maxi(1, get_pets_at(location).size()), 1, 3)


func _set_job_slot_count(job: String, count: int) -> void:
	var owned := clampi(count, 1, 3)
	match job:
		"foraging":
			forage_slot_count = owned
		"mining":
			mining_slot_count = owned
		"farm":
			farm_slot_count = owned
		"workshop":
			workshop_slot_count = owned


## Sends the job pet `uid` home. The job stays open for whoever is left.
func send_job_pet_home(uid: String) -> bool:
	var idx := _find_pet_index(uid)
	if idx < 0:
		return false
	var location := get_pet_location(owned_pets[idx])
	if location == PET_LOCATION_HOME:
		return false
	owned_pets[idx]["location"] = PET_LOCATION_HOME
	if location == PET_LOCATION_FORAGING:
		forage_sim_cursors.erase(uid)
	elif location == PET_LOCATION_MINING:
		mine_sim_cursors.erase(uid)
	elif location == PET_LOCATION_WORKSHOP:
		_workshop_ready_stale = true
	if get_pets_at(location).is_empty():
		_set_job_active_for_location(location, false)
	save()
	return true


func _set_job_active_for_location(location: String, active: bool) -> void:
	match location:
		PET_LOCATION_FORAGING:
			foraging_active = active
		PET_LOCATION_MINING:
			mining_active = active
		PET_LOCATION_FARMING:
			farm_active = active
		PET_LOCATION_WORKSHOP:
			workshop_active = active
		PET_LOCATION_SHOP:
			shop_active = active
		PET_LOCATION_APIARY:
			apiary_active = active


## Extra workers past the bought slot count go home.
func _clamp_job_slots(location: String, limit: int) -> bool:
	var pets := get_pets_at(location)
	if pets.size() <= limit:
		return false
	var changed := false
	for i in range(maxi(limit, 0), pets.size()):
		var uid := str(pets[i].get("uid", ""))
		var idx := _find_pet_index(uid)
		if idx < 0:
			continue
		owned_pets[idx]["location"] = PET_LOCATION_HOME
		if location == PET_LOCATION_FORAGING:
			forage_sim_cursors.erase(uid)
		elif location == PET_LOCATION_MINING:
			mine_sim_cursors.erase(uid)
		changed = true
	return changed


## Adds `uid` to `location` when a slot is free. A pet already there stays.
func _add_job_pet(uid: String, location: String, limit: int) -> bool:
	var idx := _find_pet_index(uid)
	if idx < 0 or limit <= 0:
		return false
	if get_pet_location(owned_pets[idx]) == location:
		return true
	if get_pets_at(location).size() >= limit:
		return false
	var previous := get_pet_location(owned_pets[idx])
	owned_pets[idx]["location"] = location
	if location == PET_LOCATION_WORKSHOP or previous == PET_LOCATION_WORKSHOP:
		_workshop_ready_stale = true
	return true


## Swaps the worker `old_uid` at `location` for `new_uid`.
func _replace_job_pet(old_uid: String, new_uid: String, location: String) -> bool:
	if old_uid == new_uid:
		return _find_pet_index(new_uid) >= 0 and get_pet_location(owned_pets[_find_pet_index(new_uid)]) == location
	var new_idx := _find_pet_index(new_uid)
	var old_idx := _find_pet_index(old_uid)
	if new_idx < 0 or old_idx < 0:
		return false
	if get_pet_location(owned_pets[old_idx]) != location:
		return false
	if get_pet_location(owned_pets[new_idx]) == location:
		return true
	var previous := get_pet_location(owned_pets[new_idx])
	owned_pets[old_idx]["location"] = PET_LOCATION_HOME
	owned_pets[new_idx]["location"] = location
	if location == PET_LOCATION_WORKSHOP or previous == PET_LOCATION_WORKSHOP:
		_workshop_ready_stale = true
	return true


func get_mining_pet() -> Dictionary:
	return get_pet_at(PET_LOCATION_MINING)


func get_mining_pets() -> Array[Dictionary]:
	return get_pets_at(PET_LOCATION_MINING)


func mining_slot_limit() -> int:
	return job_slot_limit_for("mining")


func mining_slots_free() -> int:
	return maxi(0, mining_slot_limit() - get_mining_pets().size())


func is_mining_active() -> bool:
	return mining_active and not get_mining_pet().is_empty() and RenownUnlocks.mining_unlocked(get_renown_level())


func start_mining(uid: String) -> bool:
	if not RenownUnlocks.mining_unlocked(get_renown_level()):
		return false
	if not _add_job_pet(uid, PET_LOCATION_MINING, mining_slot_limit()):
		return false
	mining_active = true
	_touch_mine_cursor(uid)
	save()
	return true


func replace_mining_pet(old_uid: String, new_uid: String) -> bool:
	if not RenownUnlocks.mining_unlocked(get_renown_level()):
		return false
	if not _replace_job_pet(old_uid, new_uid, PET_LOCATION_MINING):
		return false
	mine_sim_cursors.erase(old_uid)
	_touch_mine_cursor(new_uid)
	mining_active = true
	save()
	return true


func mine_sim_cursor_for(uid: String) -> float:
	if mine_sim_cursors.has(uid):
		return float(mine_sim_cursors[uid])
	return mine_sim_cursor


func set_mine_sim_cursor(uid: String, at: float) -> void:
	mine_sim_cursors[uid] = at
	mine_sim_cursor = at


func sync_mine_sim_cursors(now: float) -> void:
	mine_sim_cursor = now
	var keep: Dictionary = {}
	for entry in get_mining_pets():
		keep[str(entry.get("uid", ""))] = now
	mine_sim_cursors = keep


func _touch_mine_cursor(uid: String) -> void:
	var now := Time.get_unix_time_from_system()
	mine_sim_cursors[uid] = now
	mine_sim_cursor = now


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


## --- Farm --------------------------------------------------------------------

func get_farm_pet() -> Dictionary:
	return get_pet_at(PET_LOCATION_FARMING)


func get_farm_pets() -> Array[Dictionary]:
	return get_pets_at(PET_LOCATION_FARMING)


func farm_slot_limit() -> int:
	return job_slot_limit_for("farm")


func farm_slots_free() -> int:
	return maxi(0, farm_slot_limit() - get_farm_pets().size())


func is_farm_active() -> bool:
	return farm_active and not get_farm_pet().is_empty() and RenownUnlocks.farm_unlocked(get_renown_level())


## Sends `uid` farming if a slot is free. Activates the farm.
func start_farming(uid: String) -> bool:
	if not RenownUnlocks.farm_unlocked(get_renown_level()):
		return false
	if not _add_job_pet(uid, PET_LOCATION_FARMING, farm_slot_limit()):
		return false
	farm_active = true
	save()
	return true


func replace_farm_pet(old_uid: String, new_uid: String) -> bool:
	if not RenownUnlocks.farm_unlocked(get_renown_level()):
		return false
	if not _replace_job_pet(old_uid, new_uid, PET_LOCATION_FARMING):
		return false
	farm_active = true
	save()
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
	_repair_farm_cells()
	refresh_challenges()
	save()
	farm_plots_changed.emit()
	return true


## Grid cell of owned plot `index`, or -1.
func get_farm_plot_cell(index: int) -> int:
	_repair_farm_cells()
	if index < 0 or index >= farm_plot_cells.size():
		return -1
	return farm_plot_cells[index]


## Plot standing on `cell`, or -1 when that cell is empty.
func farm_plot_at_cell(cell: int) -> int:
	_repair_farm_cells()
	return farm_plot_cells.find(cell)


## Moves a plot onto `cell`. A plot already there takes the old cell.
func move_farm_plot(index: int, cell: int) -> void:
	_repair_farm_cells()
	if index < 0 or index >= get_farm_plot_count():
		return
	if cell < 0 or cell >= FarmCatalog.PLOT_COUNT:
		return
	var old_cell := farm_plot_cells[index]
	if old_cell == cell:
		return
	var other := farm_plot_cells.find(cell)
	farm_plot_cells[index] = cell
	if other >= 0:
		farm_plot_cells[other] = old_cell
	save()
	farm_plots_changed.emit()


func _repair_farm_cells() -> void:
	var owned := get_farm_plot_count()
	var kept: Array[int] = []
	var used := {}
	for i in owned:
		var cell := farm_plot_cells[i] if i < farm_plot_cells.size() else -1
		if cell < 0 or cell >= FarmCatalog.PLOT_COUNT or used.has(cell):
			cell = -1
		else:
			used[cell] = true
		kept.append(cell)
	for i in kept.size():
		if kept[i] >= 0:
			continue
		for cell in FarmCatalog.PLOT_COUNT:
			if used.has(cell):
				continue
			kept[i] = cell
			used[cell] = true
			break
	farm_plot_cells = kept


## Trades the crop and seed choice of two owned plots.
func swap_farm_plots(a: int, b: int) -> void:
	var owned := get_farm_plot_count()
	if a < 0 or b < 0 or a >= owned or b >= owned or a == b:
		return
	while farm_plots.size() < owned:
		farm_plots.append({})
	while farm_assignments.size() < owned:
		farm_assignments.append("")
	var plot := farm_plots[a]
	farm_plots[a] = farm_plots[b]
	farm_plots[b] = plot
	var seed_id := farm_assignments[a]
	farm_assignments[a] = farm_assignments[b]
	farm_assignments[b] = seed_id
	save()
	farm_plots_changed.emit()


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
	var seed_id: String = farm_assignments[index]
	return seed_id if FarmCatalog.is_seed(seed_id) else ""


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


func set_farm_priority_random(random: bool) -> void:
	if random == farm_priority_random:
		return
	farm_priority_random = random
	save()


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
	for i in range(keep, farm_plots.size()):
		add_item(str(farm_plots[i].get("seed", "")), 1)
		farm_plots[i] = {}
	farm_plot_count = clampi(keep, FarmCatalog.START_PLOTS, FarmCatalog.PLOT_COUNT)
	_repair_farm_cells()


## --- Challenges --------------------------------------------------------------

func challenge_benefit_level(id: String) -> int:
	return clampi(int(challenge_benefits.get(id, 0)), 0, ChallengeCatalog.BENEFIT_CAP)


## 1.0 plus 1% for each point spent on this benefit.
func challenge_mult(id: String) -> float:
	return ChallengeCatalog.benefit_mult(challenge_benefit_level(id))


func challenge_waiting() -> bool:
	var challenge := ChallengeCatalog.challenge_at(challenge_index)
	if challenge.is_empty():
		return false
	return get_renown_level() < int(challenge.get("unlock", 1))


func challenge_progress_value() -> int:
	var challenge := ChallengeCatalog.challenge_at(challenge_index)
	if challenge.is_empty():
		return 0
	match str(challenge.get("kind", "")):
		"pets":
			return owned_pets.size()
		"pet_level":
			return _highest_pet_skill_level()
		"pet_level_count":
			var need_level := 2
			var level_item := str(challenge.get("item", ""))
			if level_item.is_valid_int():
				need_level = int(level_item)
			return _pets_at_skill_level(need_level)
		"shop_table_buy":
			## Buying while this challenge is active counts. Tables already
			## bought past the starting shop also count.
			var extra := maxi(0, get_shop_table_count() - ItemShopCatalog.START_TABLES)
			return maxi(challenge_progress, extra)
		"shop_tables":
			return get_shop_table_count()
		"workshop_tables":
			return _challenge_workshop_tables()
		"farm_plots":
			return get_farm_plot_count()
		"ranch_animals":
			return get_ranch_animal_count()
		"renown":
			return get_renown_level()
		_:
			return challenge_progress


## Keeps progress when the current goal is still the same kind and item.
## A replaced duplicate of a different kind starts over.
func _reconcile_challenge_progress(data: Dictionary) -> void:
	var challenge := ChallengeCatalog.challenge_at(challenge_index)
	if challenge.is_empty():
		challenge_progress = 0
		return
	if data.has("challenge_kind"):
		var same_kind := str(data.get("challenge_kind", "")) == str(challenge.get("kind", ""))
		var same_item := str(data.get("challenge_item", "")) == str(challenge.get("item", ""))
		if not same_kind or not same_item:
			challenge_progress = 0
		return
	if ChallengeCatalog.progress_kind_changed(challenge_index):
		challenge_progress = 0


## Finishes the current challenge when it is unlocked and its goal is met.
## Ownership goals complete from the current count. Counting goals use
## progress made while this challenge is active.
func refresh_challenges() -> void:
	var changed := false
	while true:
		var challenge := ChallengeCatalog.challenge_at(challenge_index)
		if challenge.is_empty() or challenge_waiting():
			break
		if challenge_progress_value() < int(challenge.get("count", 1)):
			break
		challenge_index += 1
		challenge_progress = 0
		challenge_points += 1
		changed = true
	if changed:
		save()
		challenges_changed.emit()


func try_buy_challenge_benefit(id: String) -> bool:
	var known := false
	for benefit in ChallengeCatalog.BENEFITS:
		if str(benefit.get("id", "")) == id:
			known = true
			break
	if not known or challenge_points < 1:
		return false
	var level := challenge_benefit_level(id)
	if level >= ChallengeCatalog.BENEFIT_CAP:
		return false
	challenge_points -= 1
	challenge_benefits[id] = level + 1
	_workshop_ready_at.clear()
	_workshop_ready_order.clear()
	_workshop_full_scan = true
	save()
	challenges_changed.emit()
	return true


## Adventure payouts count toward both a general gold goal and the
## Adventure-only gold goal. Shop sales and other gold use add_gold instead.
func _credit_adventure_gold(amount: int) -> void:
	if amount <= 0:
		return
	gold += amount
	note_challenge_gain("gold", "", amount)
	note_challenge_gain("adventure_gold", "", amount)


## Shop item sales count toward both a general gold goal and the shop-only gold goal.
func credit_shop_sale_gold(amount: int) -> void:
	if amount <= 0:
		return
	note_challenge_gain("gold", "", amount)
	note_challenge_gain("shop_gold", "", amount)


## Counts production, sales, gold, upgrades, offerings, and skill XP toward
## the active challenge. `item_id` is empty when the goal is not item-specific.
func note_challenge_gain(kind: String, item_id: String, amount: int) -> void:
	if amount <= 0:
		return
	var challenge := ChallengeCatalog.challenge_at(challenge_index)
	if challenge.is_empty() or challenge_waiting():
		return
	if str(challenge.get("kind", "")) != kind:
		return
	var want := str(challenge.get("item", ""))
	if not want.is_empty() and want != item_id:
		return
	challenge_progress += amount
	refresh_challenges()
	challenges_changed.emit()


func _note_challenge_count(kind: String, amount: int = 1) -> void:
	note_challenge_gain(kind, "", amount)


func _note_challenge_skill_xp(gained: float) -> void:
	if gained <= 0.0:
		return
	var raw := gained + challenge_skill_carry
	var whole := int(floor(raw))
	challenge_skill_carry = raw - float(whole)
	if whole > 0:
		note_challenge_gain("pet_skill", "", whole)


## Highest skill level on any owned pet. Pets start at level 1.
func _highest_pet_skill_level() -> int:
	var best := 0
	for entry in owned_pets:
		best = maxi(best, _pet_skill_level(str(entry.get("uid", ""))))
	return best


## A pet counts at `level` when any of its skills has reached that level.
func _pet_skill_level(uid: String) -> int:
	var best := 0
	for skill in PetLevels.JOBS:
		best = maxi(best, get_pet_job_level(uid, skill))
	return best


func _pets_at_skill_level(level: int) -> int:
	var total := 0
	for entry in owned_pets:
		if _pet_skill_level(str(entry.get("uid", ""))) >= level:
			total += 1
	return total


func _challenge_workshop_tables() -> int:
	var total := 0
	for kind in WorkshopStations.all_kinds():
		total += get_workshop_table_count(str(kind))
	return total


## --- Item shop ---------------------------------------------------------------

## Bag items for the Items menu: checked ones first (shop_item_order), then
## unchecked ones A to Z.
func shop_priority_order() -> Array[String]:
	return _checked_then_name(_items_in_bag(), shop_item_order, is_shop_item_checked)


## Each item id in the bag once.
func bag_item_ids() -> Array[String]:
	return _items_in_bag()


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


func set_shop_priority_random(random: bool) -> void:
	if random == shop_priority_random:
		return
	shop_priority_random = random
	save()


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


func get_shop_table_count() -> int:
	return clampi(shop_table_count, 0, ItemShopCatalog.TABLE_COUNT)


func get_shop_cell(index: int) -> int:
	_repair_shop_cells()
	if index < 0 or index >= shop_cells.size():
		return -1
	return int(shop_cells[index])


## Buys the next table of `tier`. False when the grid is full, the tier is locked, or gold is short.
func try_buy_shop_table(tier: int = 0) -> bool:
	_repair_shop_cells()
	var goal := ItemShopCatalog.clamp_tier(tier)
	if not ItemShopCatalog.tier_unlocked(goal, get_renown_level()):
		return false
	var cell := _first_free_shop_cell()
	if cell < 0:
		return false
	if not try_spend_gold(ItemShopCatalog.tier_price(goal)):
		return false
	shop_table_count = get_shop_table_count() + 1
	shop_cells.append(cell)
	shop_tables.append({})
	shop_assignments.append("")
	shop_table_tiers.append(goal)
	shop_sale_levels.append(0)
	shop_renown_levels.append(0)
	note_challenge_gain("shop_table_buy", "", 1)
	refresh_challenges()
	save()
	shop_tables_changed.emit()
	return true


func get_shop_table_tier(index: int) -> int:
	_repair_shop_cells()
	if index < 0 or index >= shop_table_tiers.size():
		return 0
	return ItemShopCatalog.clamp_tier(shop_table_tiers[index])


func get_shop_sale_level(index: int) -> int:
	_repair_shop_cells()
	if index < 0 or index >= shop_sale_levels.size():
		return 0
	return ItemShopCatalog.clamp_table_upgrade_level(shop_sale_levels[index])


func get_shop_renown_level(index: int) -> int:
	_repair_shop_cells()
	if index < 0 or index >= shop_renown_levels.size():
		return 0
	return ItemShopCatalog.clamp_table_upgrade_level(shop_renown_levels[index])


## Sale gold for the item on this table, including tier and sale-price upgrades.
func shop_sale_price(index: int, item_id: String) -> int:
	return ItemShopCatalog.price_for_shop_table(item_id, get_shop_table_tier(index), get_shop_sale_level(index))


func try_upgrade_shop_sale(index: int) -> bool:
	return _try_upgrade_shop_table(index, true)


func try_upgrade_shop_renown(index: int) -> bool:
	return _try_upgrade_shop_table(index, false)


func _try_upgrade_shop_table(index: int, sale: bool) -> bool:
	_repair_shop_cells()
	if index < 0 or index >= get_shop_table_count():
		return false
	var level := get_shop_sale_level(index) if sale else get_shop_renown_level(index)
	var cost := ItemShopCatalog.table_upgrade_cost(level)
	if cost < 0:
		return false
	if not try_spend_gold(cost):
		return false
	if sale:
		shop_sale_levels[index] = level + 1
	else:
		shop_renown_levels[index] = level + 1
	_note_challenge_count("shop_upgrade")
	save()
	shop_tables_changed.emit()
	return true


## Renown from one shop sale, including this table's bonus. Leftover fractions stay for the next sale.
func grant_shop_sale_renown(table_index: int, item_id: String, save_now := true, at := -1.0) -> int:
	var base := RenownLevels.xp_for_item(item_id)
	var percent := ItemShopCatalog.table_upgrade_percent(get_shop_renown_level(table_index))
	var raw := float(base) * float(percent) / 100.0 + shop_renown_carry
	var whole := int(floor(raw))
	shop_renown_carry = raw - float(whole)
	if whole > 0:
		add_renown_xp(whole, save_now, at)
	elif save_now:
		save()
	return whole


## Removes one table and pays half that tier's price. Anything on it goes back to the bag.
func try_sell_shop_table(index: int) -> bool:
	_repair_shop_cells()
	if index < 0 or index >= get_shop_table_count():
		return false
	var sitting := str(get_shop_table(index).get("item_id", ""))
	if not sitting.is_empty():
		add_item(sitting, 1)
	if index < shop_tables.size():
		shop_tables.remove_at(index)
	if index < shop_assignments.size():
		shop_assignments.remove_at(index)
	if index < shop_cells.size():
		shop_cells.remove_at(index)
	var tier := 0
	if index < shop_table_tiers.size():
		tier = shop_table_tiers[index]
		shop_table_tiers.remove_at(index)
	if index < shop_sale_levels.size():
		shop_sale_levels.remove_at(index)
	if index < shop_renown_levels.size():
		shop_renown_levels.remove_at(index)
	shop_table_count = maxi(0, get_shop_table_count() - 1)
	add_gold(ItemShopCatalog.tier_sell_price(tier))
	save()
	shop_tables_changed.emit()
	return true


## Moves a table onto `cell`. A table already standing there takes the old spot.
func move_shop_table(index: int, cell: int) -> void:
	_repair_shop_cells()
	if index < 0 or index >= get_shop_table_count():
		return
	if cell < 0 or cell >= ItemShopCatalog.GRID_COUNT:
		return
	var old_cell := int(shop_cells[index])
	if old_cell == cell:
		return
	var other := _shop_table_at(cell)
	shop_cells[index] = cell
	if other >= 0:
		shop_cells[other] = old_cell
	save()
	shop_tables_changed.emit()


## Drops every bought table and puts anything on those tables back in the bag.
## The starting tables stay, and every table forgets what it was set to sell.
## A table whose item will not fit in the bag stays too.
func reset_shop_tables() -> void:
	begin_save_batch()
	_shrink_shop_tables(ItemShopCatalog.START_TABLES)
	for i in shop_assignments.size():
		shop_assignments[i] = ""
	for i in shop_table_tiers.size():
		shop_table_tiers[i] = 0
	for i in shop_sale_levels.size():
		shop_sale_levels[i] = 0
	for i in shop_renown_levels.size():
		shop_renown_levels[i] = 0
	shop_renown_carry = 0.0
	_place_shop_tables_in_order()
	save()
	end_save_batch()
	shop_tables_changed.emit()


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


## IdleSim sells straight off the table, then tells the shop screens from here.
func notify_shop_item_sold(table_index: int, item_id: String, price: int) -> void:
	_note_challenge_count("sell")
	shop_item_sold.emit(table_index, item_id, price)


func get_shop_assignment(index: int) -> String:
	if index < 0 or index >= shop_assignments.size():
		return ""
	return shop_assignments[index]


## Expected shop gold in an hour from the tables that are stocked or assigned.
func shop_gold_per_hour() -> float:
	var chance := ItemShopCatalog.sale_chance(get_renown_level())
	var rolls := 3600.0 / ItemShopCatalog.SALE_INTERVAL_SECONDS
	var total := 0.0
	for i in get_shop_table_count():
		var item_id := str(get_shop_table(i).get("item_id", ""))
		if item_id.is_empty():
			item_id = get_shop_assignment(i)
		if item_id.is_empty():
			continue
		total += rolls * chance * float(shop_sale_price(i, item_id))
	return total


## Items this job can bring in during an hour with the pets and stations it has now.
func job_items_per_hour(location: String) -> float:
	match location:
		PET_LOCATION_FORAGING:
			var herb := str(ForageCatalog.HERBS[0]) if not ForageCatalog.HERBS.is_empty() else ""
			return _gather_items_per_hour(get_foraging_pets(), herb, false)
		PET_LOCATION_MINING:
			return _gather_items_per_hour(get_mining_pets(), _first_mine_item(), true)
		PET_LOCATION_FARMING:
			if get_farm_pets().is_empty():
				return 0.0
			var herb := str(ForageCatalog.HERBS[0]) if not ForageCatalog.HERBS.is_empty() else ""
			var farm := challenge_mult("farm")
			var cycle := FarmCatalog.STAGE_SECONDS * 4.0 / farm + PlantCatalog.harvest_seconds(herb) / farm
			return float(get_farm_plot_count()) * float(farm_harvest_count()) * 3600.0 / maxf(cycle, 1.0)
		PET_LOCATION_APIARY:
			if get_apiary_pet().is_empty():
				return 0.0
			var cycle := (RanchCatalog.TEND_SECONDS + RanchCatalog.WAIT_SECONDS + RanchCatalog.TEND_SECONDS) / challenge_mult("ranch")
			return float(get_ranch_animal_count()) * RanchCatalog.PRODUCE_CHANCE * float(ranch_harvest_count()) * 3600.0 / maxf(cycle, 1.0)
		PET_LOCATION_WORKSHOP:
			return _workshop_items_per_hour()
		_:
			return 0.0


func job_rate_text(location: String) -> String:
	if location == PET_LOCATION_SHOP:
		return "About %dg / hour" % roundi(shop_gold_per_hour())
	return "About %d items / hour" % roundi(job_items_per_hour(location))


func _first_mine_item() -> String:
	if MineCatalog.ORES.is_empty():
		return ""
	return str(MineCatalog.ORES[0])


func _gather_items_per_hour(pets: Array[Dictionary], item_id: String, mining: bool) -> float:
	if pets.is_empty() or item_id.is_empty():
		return 0.0
	var total := 0.0
	for pet in pets:
		var uid := str(pet.get("uid", ""))
		var walk := IdleSim.FORAGE_WALK_SECONDS_PER_ITEM / maxf(PetLevels.walk_speed_mult(uid), 0.01)
		var harvest_mult := PetLevels.mining_time_mult(uid) if mining else PetLevels.gather_time_mult(uid, item_id)
		var pace := challenge_mult("mine" if mining else "forage")
		var each := PlantCatalog.harvest_seconds(item_id) * harvest_mult / pace + walk
		var count := 1.0 if mining else float(forage_harvest_count(item_id))
		total += count * 3600.0 / maxf(each, 0.1)
	return total


func _workshop_items_per_hour() -> float:
	var total := 0.0
	for kind in WorkshopStations.all_kinds():
		if not workshop_station_unlocked(kind):
			continue
		var slots := drying_slot_count() if kind == "dry" else get_workshop_table_count(kind)
		for slot in slots:
			var seconds := _workshop_slot_craft_seconds(kind, slot)
			if seconds > 0.0:
				total += 3600.0 / seconds
	return total


func _workshop_slot_craft_seconds(kind: String, slot: int) -> float:
	var board := get_craft_board(kind, slot)
	var recipe := WorkshopRecipes.match_board(kind, board)
	if recipe.is_empty():
		recipe = get_craft_assignment(kind, slot)
	if recipe.is_empty():
		return 0.0
	match kind:
		"dry":
			var plant := WorkshopCatalog.plant_id_from_dried(recipe)
			if plant.is_empty():
				plant = recipe
			return workshop_craft_seconds(kind, slot, WorkshopCatalog.drying_seconds(plant))
		"tincture":
			var brew := WorkshopCatalog.plant_id_from_tincture(recipe)
			if brew.is_empty():
				brew = recipe
			return workshop_craft_seconds(kind, slot, WorkshopCatalog.brew_seconds(brew))
		"candle":
			return workshop_craft_seconds(kind, slot, WorkshopCatalog.craft_set_seconds(recipe))
		_:
			var station := WorkshopStations.station(kind)
			if station == null or not station.is_recipe(recipe):
				return 0.0
			return workshop_craft_seconds(kind, slot, station.craft_seconds(recipe))


## Tables that stopped, or that are repeating and waiting for ingredients.
func away_workshop_notes() -> Array:
	var notes: Array = []
	var seen := {}
	for kind in WorkshopStations.all_kinds():
		if not workshop_station_unlocked(kind):
			continue
		var slots := drying_slot_count() if kind == "dry" else get_workshop_table_count(kind)
		for slot in slots:
			var board := get_craft_board(kind, slot)
			var recipe := WorkshopRecipes.match_board(kind, board)
			if recipe.is_empty():
				continue
			var table := workshop_table_index_for_slot(kind, slot)
			var key := "%s|%d" % [kind, table]
			if seen.has(key):
				continue
			var label := "%s %d" % [WorkshopStations.table_name(kind), table + 1]
			if craft_waiting_for_ingredients(kind, slot):
				notes.append("%s is waiting for ingredients" % label)
				seen[key] = true
				continue
			if craft_is_running(kind, slot):
				continue
			var fills: Array = WorkshopRecipes.expanded_fills(kind, board, get_renown_level())
			if not WorkshopRecipes.bag_has_fills(fills):
				notes.append("%s stopped: missing ingredients" % label)
				seen[key] = true
			elif not bool(board.get("repeat", false)) and craft_count(kind, slot) <= 0:
				notes.append("%s stopped" % label)
				seen[key] = true
	return notes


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


## Keeps tables below `keep` and returns items from the rest to the bag.
func _shrink_shop_tables(keep: int) -> void:
	for i in range(keep, shop_tables.size()):
		add_item(str(shop_tables[i].get("item_id", "")), 1)
		shop_tables[i] = {}
	for i in range(keep, shop_assignments.size()):
		shop_assignments[i] = ""
	if shop_tables.size() > keep:
		shop_tables.resize(keep)
	if shop_assignments.size() > keep:
		shop_assignments.resize(keep)
	if shop_cells.size() > keep:
		shop_cells.resize(keep)
	if shop_table_tiers.size() > keep:
		shop_table_tiers.resize(keep)
	if shop_sale_levels.size() > keep:
		shop_sale_levels.resize(keep)
	if shop_renown_levels.size() > keep:
		shop_renown_levels.resize(keep)
	shop_table_count = keep
	shop_table_count = get_shop_table_count()
	_repair_shop_cells()


## --- Ranch -------------------------------------------------------------------
## Save keys, the pet location, and the job id still say "apiary" / "beekeeping"
## so older saves keep loading.

func get_apiary_pet() -> Dictionary:
	return get_pet_at(PET_LOCATION_APIARY)


func is_apiary_active() -> bool:
	return (
		apiary_active
		and not get_apiary_pet().is_empty()
		and RenownUnlocks.apiary_unlocked(get_renown_level())
	)


## Assigns `uid` to the ranch (any previous rancher goes home).
func start_apiary(uid: String) -> bool:
	if not RenownUnlocks.apiary_unlocked(get_renown_level()):
		return false
	if not _assign_pet(uid, PET_LOCATION_APIARY):
		return false
	_ensure_ranch()
	resume_apiary_waits(Time.get_unix_time_from_system())
	apiary_active = true
	save()
	return true


func apiary_tend_seconds() -> float:
	var uid := str(get_apiary_pet().get("uid", ""))
	return RanchCatalog.TEND_SECONDS * PetLevels.beekeeping_time_mult(uid) / challenge_mult("ranch")


func apiary_wait_seconds() -> float:
	var uid := str(get_apiary_pet().get("uid", ""))
	return RanchCatalog.WAIT_SECONDS * PetLevels.beekeeping_time_mult(uid) / challenge_mult("ranch")


func _blank_animal(kind: String) -> Dictionary:
	return {
		"kind": kind,
		"phase": RanchCatalog.PHASE_TEND,
		"wait_until": 0.0,
		"remaining": RanchCatalog.WAIT_SECONDS,
		"product": "",
	}


func _ensure_ranch() -> void:
	if not _ranch_seeded:
		_ranch_seeded = true
		while apiary_hives.size() < RanchCatalog.START_HIVES:
			apiary_hives.append(_blank_animal(RanchCatalog.KIND_HIVE))
	if apiary_hives.size() > RanchCatalog.MAX_ANIMALS:
		apiary_hives.resize(RanchCatalog.MAX_ANIMALS)
	for i in apiary_hives.size():
		if apiary_hives[i].is_empty():
			apiary_hives[i] = _blank_animal(RanchCatalog.KIND_HIVE)
		elif str(apiary_hives[i].get("kind", "")) not in RanchCatalog.KINDS:
			apiary_hives[i]["kind"] = RanchCatalog.KIND_HIVE
	_repair_ranch_cells()


func get_ranch_animal_count() -> int:
	_ensure_ranch()
	return apiary_hives.size()


func get_ranch_kind_count(kind: String) -> int:
	_ensure_ranch()
	var count := 0
	for animal in apiary_hives:
		if str(animal.get("kind", "")) == kind:
			count += 1
	return count


## Buys one more animal of `kind` into the next open cell of the grid.
func try_buy_ranch_animal(kind: String) -> bool:
	if kind not in RanchCatalog.KINDS or get_ranch_animal_count() >= RanchCatalog.MAX_ANIMALS:
		return false
	if not RanchCatalog.animal_unlocked(kind, get_renown_level()):
		return false
	if not try_spend_gold(RanchCatalog.animal_price(kind)):
		return false
	apiary_hives.append(_blank_animal(kind))
	_repair_ranch_cells()
	refresh_challenges()
	save()
	apiary_upgrades_changed.emit()
	return true


## Grid cell of ranch animal `index`, or -1.
func get_ranch_animal_cell(index: int) -> int:
	_repair_ranch_cells()
	if index < 0 or index >= ranch_animal_cells.size():
		return -1
	return ranch_animal_cells[index]


## Animal standing on `cell`, or -1 when that cell is empty.
func ranch_animal_at_cell(cell: int) -> int:
	_repair_ranch_cells()
	return ranch_animal_cells.find(cell)


## Moves an animal onto `cell`. An animal already there takes the old cell.
func move_ranch_animal(index: int, cell: int) -> void:
	_ensure_ranch()
	_repair_ranch_cells()
	if index < 0 or index >= apiary_hives.size():
		return
	if cell < 0 or cell >= RanchCatalog.MAX_ANIMALS:
		return
	var old_cell := ranch_animal_cells[index]
	if old_cell == cell:
		return
	var other := ranch_animal_cells.find(cell)
	ranch_animal_cells[index] = cell
	if other >= 0:
		ranch_animal_cells[other] = old_cell
	save()
	apiary_upgrades_changed.emit()


## Older saves stored cells on the 6×7 grid. Keep each animal on the same row
## and column when that cell still exists. A cell on the removed right column,
## or past the new grid, is left empty so repair can place the animal.
func _remap_ranch_cells() -> void:
	var from_cols := ranch_cell_cols if ranch_cell_cols > 0 else RanchCatalog.LEGACY_COLS
	if ranch_animal_cells.is_empty():
		for i in apiary_hives.size():
			ranch_animal_cells.append(i)
		from_cols = RanchCatalog.LEGACY_COLS if ranch_cell_cols <= 0 else ranch_cell_cols
	if from_cols == RanchCatalog.COLS:
		ranch_cell_cols = RanchCatalog.COLS
		return
	var remapped: Array[int] = []
	for i in apiary_hives.size():
		var cell := ranch_animal_cells[i] if i < ranch_animal_cells.size() else -1
		if cell < 0 or from_cols <= 0:
			remapped.append(-1)
			continue
		var col := cell % from_cols
		var row := int(cell / from_cols)
		if col < 0 or col >= RanchCatalog.COLS or row < 0 or row >= RanchCatalog.ROWS:
			remapped.append(-1)
			continue
		remapped.append(row * RanchCatalog.COLS + col)
	ranch_animal_cells = remapped
	ranch_cell_cols = RanchCatalog.COLS


func _repair_ranch_cells() -> void:
	_remap_ranch_cells()
	var kept: Array[int] = []
	var used := {}
	for i in apiary_hives.size():
		var cell := ranch_animal_cells[i] if i < ranch_animal_cells.size() else -1
		if cell < 0 or cell >= RanchCatalog.MAX_ANIMALS or used.has(cell):
			cell = -1
		else:
			used[cell] = true
		kept.append(cell)
	for i in kept.size():
		if kept[i] >= 0:
			continue
		for cell in RanchCatalog.MAX_ANIMALS:
			if used.has(cell):
				continue
			kept[i] = cell
			used[cell] = true
			break
	ranch_animal_cells = kept


## Trades two animals' places on the ranch grid.
func swap_ranch_animals(a: int, b: int) -> void:
	_ensure_ranch()
	if a < 0 or b < 0 or a >= apiary_hives.size() or b >= apiary_hives.size() or a == b:
		return
	var animal := apiary_hives[a]
	apiary_hives[a] = apiary_hives[b]
	apiary_hives[b] = animal
	save()
	apiary_upgrades_changed.emit()


## Removes one animal and pays ANIMAL_SELL_PRICE. A ready product goes back to the bag.
func try_sell_ranch_animal(index: int) -> bool:
	_ensure_ranch()
	if index < 0 or index >= apiary_hives.size():
		return false
	var animal: Dictionary = apiary_hives[index]
	var product := str(animal.get("product", ""))
	if str(animal.get("phase", "")) == RanchCatalog.PHASE_HARVEST and not product.is_empty():
		add_item(product, ranch_harvest_count())
	apiary_hives.remove_at(index)
	if index < ranch_animal_cells.size():
		ranch_animal_cells.remove_at(index)
	_repair_ranch_cells()
	add_gold(RanchCatalog.ANIMAL_SELL_PRICE)
	save()
	apiary_upgrades_changed.emit()
	return true


func get_ranch_animal(index: int) -> Dictionary:
	_ensure_ranch()
	if index < 0 or index >= apiary_hives.size():
		return {}
	return apiary_hives[index].duplicate()


## Freezes waiting animals as remaining seconds so they don't finish unmanned.
func pause_apiary_waits(now: float) -> void:
	_ensure_ranch()
	var changed := false
	for i in apiary_hives.size():
		var animal: Dictionary = apiary_hives[i]
		if str(animal.get("phase", "")) != RanchCatalog.PHASE_WAIT:
			continue
		if float(animal.get("wait_until", 0.0)) <= 0.0 and float(animal.get("wait_from", -1.0)) < 0.0:
			continue
		var from := float(animal.get("wait_from", -1.0))
		var need := float(animal.get("wait_need", animal.get("remaining", 0.0)))
		if from >= 0.0:
			animal["remaining"] = maxf(0.0, need - circle_work_between(from, now, CircleBuffs.APIARY))
		else:
			animal["remaining"] = maxf(0.0, float(animal["wait_until"]) - now)
		animal["wait_until"] = 0.0
		animal["wait_from"] = -1.0
		animal["wait_need"] = float(animal["remaining"])
		apiary_hives[i] = animal
		changed = true
	if changed:
		save()


## Puts paused waits back on the clock. No-op for animals already counting.
func resume_apiary_waits(now: float) -> void:
	_ensure_ranch()
	var changed := false
	for i in apiary_hives.size():
		var animal: Dictionary = apiary_hives[i]
		if str(animal.get("phase", "")) != RanchCatalog.PHASE_WAIT:
			continue
		if float(animal.get("wait_until", 0.0)) > 0.0:
			continue
		animal["wait_from"] = now
		animal["wait_need"] = float(animal.get("remaining", 0.0))
		animal["wait_until"] = now + float(animal["wait_need"])
		apiary_hives[i] = animal
		changed = true
	if changed:
		save()


## When a wait has finished, 25% of the time the animal has something to
## collect: a beehive honey (25%) or wax (75%), a chicken an egg, a cow milk. Otherwise it
## is ready to be tended again. `rng` is the idle sim's generator; the live
## screen uses the global one.
func resolve_apiary_waits(at: float, rng: Variant = null) -> void:
	_ensure_ranch()
	var changed := false
	for i in apiary_hives.size():
		var animal: Dictionary = apiary_hives[i]
		if str(animal.get("phase", "")) != RanchCatalog.PHASE_WAIT:
			continue
		var from := float(animal.get("wait_from", -1.0))
		var need := float(animal.get("wait_need", 0.0))
		if from >= 0.0:
			if circle_work_between(from, at, CircleBuffs.APIARY) + 0.001 < need:
				continue
		elif at < float(animal.get("wait_until", 0.0)):
			continue
		if _apiary_randf(rng) < RanchCatalog.PRODUCE_CHANCE:
			if str(animal.get("kind", "")) == RanchCatalog.KIND_CHICKEN:
				animal["product"] = RanchCatalog.EGG_ID
			elif str(animal.get("kind", "")) == RanchCatalog.KIND_COW:
				animal["product"] = RanchCatalog.MILK_ID
			elif _apiary_randf(rng) < RanchCatalog.HONEY_CHANCE:
				animal["product"] = RanchCatalog.HONEY_ID
			else:
				animal["product"] = RanchCatalog.WAX_ID
			animal["phase"] = RanchCatalog.PHASE_HARVEST
		else:
			animal["product"] = ""
			animal["phase"] = RanchCatalog.PHASE_TEND
		animal["wait_until"] = 0.0
		animal["wait_from"] = -1.0
		animal["wait_need"] = 0.0
		apiary_hives[i] = animal
		changed = true
	if changed:
		save()


func finish_apiary_tend(index: int, at: float) -> void:
	_ensure_ranch()
	if index < 0 or index >= apiary_hives.size():
		return
	var animal: Dictionary = apiary_hives[index]
	if str(animal.get("phase", "")) != RanchCatalog.PHASE_TEND:
		return
	var seconds := apiary_wait_seconds()
	animal["phase"] = RanchCatalog.PHASE_WAIT
	animal["wait_from"] = at
	animal["wait_need"] = seconds
	animal["wait_until"] = at + seconds
	animal["remaining"] = seconds
	animal["product"] = ""
	apiary_hives[index] = animal
	save()


## Puts the animal's honey, wax, egg, or milk in the bag and leaves it ready to tend.
## Every ranch kind uses this collect, including hives, chickens, and cows.
func finish_apiary_harvest(index: int) -> bool:
	_ensure_ranch()
	if index < 0 or index >= apiary_hives.size():
		return false
	var animal: Dictionary = apiary_hives[index]
	if str(animal.get("phase", "")) != RanchCatalog.PHASE_HARVEST:
		return false
	var product := str(animal.get("product", ""))
	if product.is_empty():
		return false
	add_item(product, ranch_harvest_count())
	note_challenge_gain("ranch", product, ranch_harvest_count())
	animal["product"] = ""
	animal["phase"] = RanchCatalog.PHASE_TEND
	apiary_hives[index] = animal
	save()
	return true


func next_apiary_wait_time() -> float:
	_ensure_ranch()
	var best := INF
	for animal in apiary_hives:
		if str(animal.get("phase", "")) != RanchCatalog.PHASE_WAIT:
			continue
		var from := float(animal.get("wait_from", -1.0))
		if from >= 0.0:
			best = minf(best, circle_ready_wall(from, float(animal.get("wait_need", 0.0)), CircleBuffs.APIARY))
		else:
			best = minf(best, float(animal.get("wait_until", 0.0)))
	return best


func _apiary_randf(rng: Variant) -> float:
	if rng is RandomNumberGenerator:
		return (rng as RandomNumberGenerator).randf()
	return randf()


## Older saves: a hive count above the hives saved so far adds blank hives, and
## seeds planted on the removed apiary flower plots go back in the bag.
func _load_ranch(data: Dictionary) -> void:
	apiary_hives.clear()
	var raw: Variant = data.get("apiary_hives", [])
	if raw is Array:
		for animal in raw:
			apiary_hives.append(animal.duplicate() if animal is Dictionary else {})
	var old_count := mini(int(data.get("apiary_hive_count", 0)), RanchCatalog.MAX_ANIMALS)
	while apiary_hives.size() < old_count:
		apiary_hives.append(_blank_animal(RanchCatalog.KIND_HIVE))
	## A save that already has ranch data keeps the animals the player still owns.
	_ranch_seeded = data.has("apiary_hives") or data.has("apiary_hive_count") or not apiary_hives.is_empty()
	ranch_animal_cells.clear()
	var ranch_cells_raw: Variant = data.get("ranch_animal_cells", [])
	if ranch_cells_raw is Array:
		for cell in ranch_cells_raw:
			ranch_animal_cells.append(int(cell))
	ranch_cell_cols = int(data.get("ranch_cell_cols", 0))
	_ensure_ranch()
	var plots: Variant = data.get("apiary_plots", [])
	if plots is Array:
		ensure_bag_initialized()
		for plot in plots:
			var seed_id := str(plot.get("seed", "")) if plot is Dictionary else ""
			if not seed_id.is_empty():
				_put_in_bag(seed_id, 1)


## --- Workshop: tables and grid -----------------------------------------------

func get_workshop_pet() -> Dictionary:
	return get_pet_at(PET_LOCATION_WORKSHOP)


func get_workshop_pets() -> Array[Dictionary]:
	return get_pets_at(PET_LOCATION_WORKSHOP)


func workshop_slot_limit() -> int:
	return job_slot_limit_for("workshop")


func workshop_slots_free() -> int:
	return maxi(0, workshop_slot_limit() - get_workshop_pets().size())


func is_workshop_active() -> bool:
	return (
		workshop_active
		and not get_workshop_pet().is_empty()
		and RenownUnlocks.drying_unlocked(get_renown_level())
	)


## Sends `uid` to the workshop if a slot is free.
func start_workshop(uid: String) -> bool:
	if not RenownUnlocks.drying_unlocked(get_renown_level()):
		return false
	if not _add_job_pet(uid, PET_LOCATION_WORKSHOP, workshop_slot_limit()):
		return false
	workshop_active = true
	save()
	return true


func replace_workshop_pet(old_uid: String, new_uid: String) -> bool:
	if not RenownUnlocks.drying_unlocked(get_renown_level()):
		return false
	if not _replace_job_pet(old_uid, new_uid, PET_LOCATION_WORKSHOP):
		return false
	workshop_active = true
	save()
	return true


## Older saves kept jars on the candle tables. Move those onto the jar row.
func _move_jars_off_candle_tables() -> void:
	var kept: Array[Dictionary] = []
	for slot in candle_slots:
		var recipe := _craft_recipe_of(slot)
		if WorkshopCatalog.is_jar(recipe):
			var jar_slots := _recipe_table("jar").slots
			if jar_slots.size() < WorkshopCatalog.GRID_COUNT:
				jar_slots.append({
					"recipe": recipe,
					"started_at": float(slot.get("started_at", 0.0)),
				})
		else:
			kept.append(slot)
	candle_slots = kept


func workshop_station_unlocked(kind: String) -> bool:
	var level := get_renown_level()
	var station := WorkshopStations.station(kind)
	if station != null:
		return RenownUnlocks.drying_unlocked(level) and station.unlocked(level)
	match kind:
		"tincture":
			return RenownUnlocks.tincture_unlocked(level)
		"candle":
			return RenownUnlocks.candle_unlocked(level)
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
	_workshop_full_scan = true
	refresh_challenges()
	save()
	workshop_tables_changed.emit()
	return true


## Removes one table and pays TABLE_SELL_PRICE. In-progress work goes back to the
## bag. Returns false when the bag cannot hold it, and leaves the table as it was.
func try_sell_workshop_table(kind: String, index: int) -> bool:
	if index < 0 or index >= get_workshop_table_count(kind):
		return false
	_refund_workshop_table(kind, index)
	_remove_workshop_table(kind, index)
	_reindex_workshop_speed_after_remove(kind, index)
	_workshop_full_scan = true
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
	for kind in WorkshopStations.all_kinds():
		_clear_workshop_assignments(kind)
		var keep := 1 if workshop_station_unlocked(kind) else 0
		_shrink_workshop_station(kind, keep)
		_set_workshop_gifted(kind, workshop_station_unlocked(kind))
	_repair_workshop_cells()
	workshop_tasks.clear()
	_workshop_queued.clear()
	_workshop_start_seen.clear()
	_workshop_full_scan = true
	save()
	end_save_batch()
	workshop_tables_changed.emit()


func _workshop_count_of(kind: String) -> int:
	if WorkshopStations.is_recipe_kind(kind):
		return _recipe_table(kind).count
	match kind:
		"tincture":
			return tincture_table_count
		"candle":
			return candle_table_count
		_:
			return drying_table_count


func _workshop_cells_of(kind: String) -> Array[int]:
	if WorkshopStations.is_recipe_kind(kind):
		return _recipe_table(kind).cells
	match kind:
		"tincture":
			return tincture_cells
		"candle":
			return candle_cells
		_:
			return drying_cells


func _workshop_gifted(kind: String) -> bool:
	if WorkshopStations.is_recipe_kind(kind):
		return _recipe_table(kind).gifted
	match kind:
		"tincture":
			return tincture_gifted
		"candle":
			return candle_gifted
		_:
			return drying_gifted


func _set_workshop_gifted(kind: String, gifted: bool) -> void:
	if WorkshopStations.is_recipe_kind(kind):
		_recipe_table(kind).gifted = gifted
		return
	match kind:
		"tincture":
			tincture_gifted = gifted
		"candle":
			candle_gifted = gifted
		_:
			drying_gifted = gifted


func _workshop_occupied_count() -> int:
	var total := 0
	for kind in WorkshopStations.all_kinds():
		total += get_workshop_table_count(kind)
	return total


func _first_free_workshop_cell() -> int:
	var used := {}
	for kind in WorkshopStations.all_kinds():
		var cells := _workshop_cells_of(kind)
		var count := get_workshop_table_count(kind)
		for i in mini(count, cells.size()):
			used[int(cells[i])] = true
	for i in WorkshopCatalog.GRID_COUNT:
		if not used.has(i):
			return i
	return -1


func _workshop_table_at(cell: int) -> Dictionary:
	for kind in WorkshopStations.all_kinds():
		var cells := _workshop_cells_of(kind)
		var count := get_workshop_table_count(kind)
		for i in mini(count, cells.size()):
			if int(cells[i]) == cell:
				return {"kind": kind, "index": i}
	return {}


func _append_workshop_table(kind: String, cell: int) -> void:
	_craft_assignments_ready = false
	if WorkshopStations.is_recipe_kind(kind):
		var table := _recipe_table(kind)
		table.count += 1
		table.cells.append(cell)
		table.slots.append({})
		table.assignments.append("")
		return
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
		_:
			drying_table_count += 1
			drying_cells.append(cell)
			drying_slots.append({})
			drying_slots.append({})
			drying_assignments.append("")
			drying_assignments.append("")


func _remove_workshop_table(kind: String, index: int) -> void:
	_craft_assignments_ready = false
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
		_reindex_workshop_tasks_after_remove(kind, index)
		return
	var cells := _workshop_cells_of(kind)
	if index >= 0 and index < cells.size():
		cells.remove_at(index)
	if WorkshopStations.is_recipe_kind(kind):
		var table := _recipe_table(kind)
		if index >= 0 and index < table.slots.size():
			table.slots.remove_at(index)
		if index >= 0 and index < table.assignments.size():
			table.assignments.remove_at(index)
		table.count = maxi(0, table.count - 1)
	elif kind == "tincture":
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
	_reindex_workshop_tasks_after_remove(kind, index)


func _clear_workshop_assignments(kind: String) -> void:
	var list := _assignment_list(kind)
	for i in list.size():
		list[i] = ""


func _shrink_workshop_station(kind: String, keep: int) -> void:
	_craft_assignments_ready = false
	var count := get_workshop_table_count(kind)
	for i in range(count - 1, keep - 1, -1):
		_refund_workshop_table(kind, i)
		_remove_workshop_table(kind, i)


func _refund_workshop_table(kind: String, index: int) -> void:
	for item_id in _workshop_refund_ids(kind, index):
		add_item(item_id, 1)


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
			ids.append(DyeCatalog.output_id(plant))
		else:
			var spent: Variant = brew.get("spent", [])
			if spent is Array and not (spent as Array).is_empty():
				for item_id in spent:
					ids.append(str(item_id))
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
		var spent: Variant = get_candle_slot(index).get("spent", [])
		if spent is Array and not (spent as Array).is_empty():
			for item_id in spent:
				ids.append(str(item_id))
			return ids
		ids.append(WorkshopCatalog.WAX_ID)
		var color := WorkshopCatalog.color_from_candle(recipe)
		for dye in WorkshopCatalog.dyes_for(color):
			var dye_id := DyeCatalog.id_for(dye)
			if not dye_id.is_empty():
				ids.append(dye_id)
		return ids
	var station := WorkshopStations.station(kind)
	var made := get_table_recipe(kind, index)
	if station == null or made.is_empty():
		return ids
	if table_recipe_ready_at(kind, index, now):
		ids.append(made)
		return ids
	ids.append_array(station.ingredients(made))
	return ids


func _refund_tincture_for_color(color: String) -> String:
	if color in DyeCatalog.DYE_COLORS:
		return DyeCatalog.id_for(color)
	return ""


func _fit_workshop_to_grid() -> void:
	var order := WorkshopStations.all_kinds()
	order.reverse()
	while _raw_workshop_total() > WorkshopCatalog.GRID_COUNT:
		var shrunk := false
		for kind in order:
			var last := _workshop_count_of(kind) - 1
			if last < 0:
				continue
			_refund_workshop_table(kind, last)
			_remove_workshop_table(kind, last)
			shrunk = true
			break
		if not shrunk:
			return


func _raw_workshop_total() -> int:
	var total := 0
	for kind in WorkshopStations.all_kinds():
		total += _workshop_count_of(kind)
	return total


func _repair_workshop_cells() -> void:
	var used := {}
	for kind in WorkshopStations.all_kinds():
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
		var table := _recipe_table(kind)
		if table.slots.size() > count:
			table.slots.resize(count)
		if table.assignments.size() > count:
			table.assignments.resize(count)


## The first time a station unlocks, the player gets one table of that kind.
func _gift_workshop_tables(save_now: bool) -> void:
	_craft_assignments_ready = false
	var changed := false
	for kind in WorkshopStations.all_kinds():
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


func _load_cell_list(data: Dictionary, key: String, into: Array[int]) -> void:
	into.clear()
	var raw: Variant = data.get(key, [])
	if raw is Array:
		for n in raw:
			into.append(int(n))


## --- Workshop: drying, tinctures, candles, and jars --------------------------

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
	var cached := _cached_collect_ready("dry", index, at)
	if cached >= 0:
		return cached == 1
	var slot := get_drying_slot(index)
	var plant := str(slot.get("plant_id", ""))
	if plant.is_empty():
		return false
	var seconds := workshop_craft_seconds("dry", index, WorkshopCatalog.drying_seconds(plant), slot)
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
	var total := workshop_craft_seconds("dry", index, WorkshopCatalog.drying_seconds(plant), slot)
	return _workshop_span_left(float(slot.get("hung_at", 0.0)), at, total)


## Unix time the next hanging herb finishes, or INF if nothing is drying.
func next_drying_ready_time() -> float:
	return _next_cached_ready("dry", drying_slot_count())


## Takes one `plant_id` from the bag and hangs it. `hung_at` < 0 means now.
func try_hang_plant(index: int, plant_id: String, hung_at: float = -1.0) -> bool:
	if not RenownUnlocks.drying_unlocked(get_renown_level()):
		return false
	_ensure_drying_slots()
	if index < 0 or index >= drying_slots.size() or not drying_slots[index].is_empty():
		return false
	if not craft_slot_can_start("dry", index):
		return false
	var spent := _spend_craft_fills("dry", index)
	if spent.is_empty():
		return false
	plant_id = spent[0]
	if hung_at < 0.0:
		hung_at = Time.get_unix_time_from_system()
	drying_slots[index] = _workshop_slot_start({"plant_id": plant_id, "hung_at": hung_at, "spent": spent})
	_workshop_mark_slot("dry", index)
	save()
	return true


## Puts a finished herb in the bag as its dried item and clears the hook.
func try_collect_dried(index: int, at: float) -> bool:
	if not drying_ready_at(index, at):
		return false
	var plant := str(get_drying_slot(index).get("plant_id", ""))
	var dried := WorkshopCatalog.dried_id(plant)
	add_item(dried, workshop_harvest_count())
	note_challenge_gain("craft", dried, workshop_harvest_count())
	drying_slots[index] = {}
	_after_craft_collect("dry", index, dried)
	_workshop_mark_slot("dry", index)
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
## `kind` is one of WorkshopStations.all_kinds().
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
	_workshop_full_scan = true
	save()


func _cached_slot_can_start(kind: String, slot: int) -> bool:
	var key := "%s|%d" % [kind, slot]
	if _workshop_can_start.has(key):
		return bool(_workshop_can_start[key])
	var ok := craft_slot_can_start(kind, slot)
	_workshop_can_start[key] = ok
	return ok


## True when a repeating table is armed, its slot is empty, and the bag is short.
func craft_waiting_for_ingredients(kind: String, slot: int) -> bool:
	var board := get_craft_board(kind, slot)
	if not bool(board.get("armed", false)) or not bool(board.get("repeat", false)):
		return false
	if not _craft_slot_empty(kind, slot):
		return false
	var fills: Array = WorkshopRecipes.expanded_fills(kind, board, get_renown_level())
	var recipe := WorkshopRecipes.match_board(kind, board)
	return not recipe.is_empty() and not WorkshopRecipes.bag_has_fills(fills)


## True when Start has been pressed, the squares match a recipe, and the bag still has those items.
func craft_slot_can_start(kind: String, slot: int) -> bool:
	var board := get_craft_board(kind, slot)
	if not bool(board.get("armed", false)):
		return false
	var fills: Array = WorkshopRecipes.expanded_fills(kind, board, get_renown_level())
	var recipe := WorkshopRecipes.match_board(kind, board)
	if recipe.is_empty() or not WorkshopRecipes.bag_has_fills(fills):
		return false
	if not bool(board.get("repeat", false)) and craft_count(kind, slot) <= 0:
		return false
	if not _craft_slot_empty(kind, slot):
		return false
	return _craft_kind_unlocked(kind)


func _craft_slot_empty(kind: String, slot: int) -> bool:
	match kind:
		"dry":
			return get_drying_slot(slot).is_empty()
		"tincture":
			return get_tincture_slot(slot).is_empty()
		"candle":
			return get_candle_slot(slot).is_empty()
		_:
			return get_recipe_slot(kind, slot).is_empty()


func _craft_board_key(kind: String, slot: int) -> String:
	return "%s|%d" % [kind, slot]


func get_craft_board(kind: String, slot: int) -> Dictionary:
	var key := _craft_board_key(kind, slot)
	if not craft_boards.has(key):
		craft_boards[key] = {"product": "", "fills": [], "repeat": false, "armed": false, "count": 1}
	var board: Dictionary = craft_boards[key]
	var canon := WorkshopRecipes.canonical_type(kind, str(board.get("item_type", "")), str(board.get("product", "")))
	if not canon.is_empty():
		board["item_type"] = canon
	WorkshopRecipes.normalize_fills(kind, board, get_renown_level())
	if kind == "smudge":
		WorkshopRecipes.align_smudge_fills(board)
	return board


func set_craft_item_type(kind: String, slot: int, item_type: String) -> void:
	var board := get_craft_board(kind, slot)
	if str(board.get("item_type", "")) == item_type and str(board.get("product", "")).is_empty():
		return
	board["item_type"] = item_type
	board["product"] = ""
	var fills: Array = []
	for _slot in WorkshopRecipes.slots_for_board(kind, board, get_renown_level()):
		fills.append("")
	board["fills"] = fills
	board["armed"] = false
	_workshop_full_scan = true
	save()


func set_craft_product(kind: String, slot: int, product: String) -> void:
	var board := get_craft_board(kind, slot)
	product = _valid_assignment(kind, product) if kind != "dry" else _valid_dried_product(product)
	if str(board.get("product", "")) == product:
		return
	board["product"] = product
	var fills: Array = []
	for _slot in WorkshopRecipes.slots_for(kind, product):
		fills.append("")
	board["fills"] = fills
	board["armed"] = false
	_workshop_full_scan = true
	save()


func _valid_dried_product(product: String) -> String:
	if product.is_empty():
		return ""
	if WorkshopCatalog.is_dried(product) and RenownUnlocks.has_item(get_renown_level(), product):
		return product
	return ""


func set_craft_fill(kind: String, slot: int, index: int, item_id: String) -> void:
	var board := get_craft_board(kind, slot)
	var fills: Array = board.get("fills", [])
	var slots := WorkshopRecipes.slots_shown(kind, board, get_renown_level())
	## A new board starts with no fill slots. Grow it so the first pick can land.
	while fills.size() < slots.size():
		fills.append("")
	board["fills"] = fills
	if index < 0 or index >= fills.size():
		return
	if index >= slots.size():
		return
	if not item_id.is_empty() and not WorkshopRecipes.item_fits_slot(item_id, slots[index]):
		return
	if not item_id.is_empty():
		var slot_type := str(slots[index].get("type", ""))
		for i in slots.size():
			if i == index or str(slots[i].get("type", "")) != slot_type:
				continue
			if i < fills.size() and str(fills[i]) == item_id:
				return
	fills[index] = item_id
	board["fills"] = fills
	board["armed"] = false
	## The old recipe stays only while these squares still make it.
	var matched := WorkshopRecipes.match_board(kind, board)
	var product := str(board.get("product", ""))
	if not product.is_empty() and matched != product:
		board["product"] = ""
	begin_save_batch()
	_sync_assignment_from_match(kind, slot, matched)
	end_save_batch()
	save()


## The plant in the dye square, or the plant an old tea assignment named.
func _tincture_plant_from_board(slot: int, recipe: String) -> String:
	var board := get_craft_board("tincture", slot)
	var fills: Array = board.get("fills", [])
	if not fills.is_empty():
		var plant := WorkshopCatalog.plant_id_from_dried(str(fills[0]))
		if not plant.is_empty():
			return plant
	if WorkshopCatalog.is_plant(recipe):
		return recipe
	var tea_plant := WorkshopCatalog.plant_id_from_tincture(recipe)
	if not tea_plant.is_empty():
		return tea_plant
	return DyeCatalog.cheapest_plant(DyeCatalog.color_of(recipe))


## Keeps the remembered recipe in step with the squares, so a reload does not put the old item back.
func _sync_assignment_from_match(kind: String, slot: int, recipe: String) -> void:
	var assigned := recipe
	if kind == "dry" and not recipe.is_empty():
		assigned = WorkshopCatalog.plant_id_from_dried(recipe)
	elif kind == "tincture" and not recipe.is_empty():
		assigned = _tincture_plant_from_board(slot, recipe)
	set_craft_assignment(kind, slot, assigned)


func set_craft_repeat(kind: String, slot: int, repeat: bool) -> void:
	var board := get_craft_board(kind, slot)
	if bool(board.get("repeat", false)) == repeat:
		return
	board["repeat"] = repeat
	save()


## How many crafts the 1 button asks for. Older boards with no count mean 1.
func craft_count(kind: String, slot: int) -> int:
	return maxi(0, int(get_craft_board(kind, slot).get("count", 1)))


## Sets the counted-craft quantity. The number stays at 0 or above.
func set_craft_count(kind: String, slot: int, count: int) -> void:
	var board := get_craft_board(kind, slot)
	count = maxi(0, count)
	if int(board.get("count", 1)) == count:
		return
	board["count"] = count
	save()


## Arms the table when the filled squares match the chosen recipe.
## A counted craft also needs the bag to hold those items. A repeating craft
## can start before the ingredients arrive, then waits until they do.
func request_craft_start(kind: String, slot: int) -> bool:
	var board := get_craft_board(kind, slot)
	var fills: Array = WorkshopRecipes.expanded_fills(kind, board, get_renown_level())
	var recipe := WorkshopRecipes.match_board(kind, board)
	if recipe.is_empty():
		return false
	if not bool(board.get("repeat", false)) and not WorkshopRecipes.bag_has_fills(fills):
		return false
	if not bool(board.get("repeat", false)) and craft_count(kind, slot) <= 0:
		return false
	var assigned := str(recipe)
	if kind == "dry":
		assigned = WorkshopCatalog.plant_id_from_dried(assigned)
	elif kind == "tincture":
		assigned = _tincture_plant_from_board(slot, assigned)
	set_craft_assignment(kind, slot, assigned)
	board["armed"] = true
	_workshop_full_scan = true
	save()
	return true


## Halts the craft, puts progress back to 0, and returns the ingredients.
func stop_craft(kind: String, slot: int) -> void:
	var board := get_craft_board(kind, slot)
	board["armed"] = false
	var spent := _craft_spent(kind, slot)
	_clear_craft_slot(kind, slot)
	for item_id in spent:
		add_item(str(item_id), 1)
	_workshop_mark_slot(kind, slot)
	_workshop_full_scan = true
	save()


func craft_is_running(kind: String, slot: int) -> bool:
	var board := get_craft_board(kind, slot)
	if bool(board.get("armed", false)):
		return true
	return not _craft_slot_empty(kind, slot)


func _craft_spent(kind: String, slot: int) -> Array[String]:
	var raw: Variant = []
	match kind:
		"dry":
			raw = get_drying_slot(slot).get("spent", [])
		"tincture":
			raw = get_tincture_slot(slot).get("spent", [])
		"candle":
			raw = get_candle_slot(slot).get("spent", [])
		_:
			raw = get_recipe_slot(kind, slot).get("spent", [])
	var out: Array[String] = []
	if raw is Array:
		for item_id in raw:
			out.append(str(item_id))
	return out


func _clear_craft_slot(kind: String, slot: int) -> void:
	match kind:
		"dry":
			_ensure_drying_slots()
			if slot >= 0 and slot < drying_slots.size():
				drying_slots[slot] = {}
		"tincture":
			_ensure_tincture_slots()
			if slot >= 0 and slot < tincture_slots.size():
				tincture_slots[slot] = {}
		"candle":
			_ensure_candle_slots()
			if slot >= 0 and slot < candle_slots.size():
				candle_slots[slot] = {}
		_:
			var table := _recipe_table(kind)
			if slot >= 0 and slot < table.slots.size():
				table.slots[slot] = {}


func _spend_craft_fills(kind: String, slot: int) -> Array[String]:
	var board := get_craft_board(kind, slot)
	var fills: Array = WorkshopRecipes.expanded_fills(kind, board, get_renown_level())
	var spent: Array[String] = []
	for item_id in fills:
		var id := str(item_id)
		if remove_item(id, 1) != 1:
			for back in spent:
				add_item(back, 1)
			return []
		spent.append(id)
	return spent


func discover_recipe(recipe_id: String) -> void:
	if recipe_id.is_empty() or FieldGuide.kind_of(recipe_id) != "recipe":
		return
	if _discovered_recipes.has(recipe_id):
		return
	_discovered_recipes[recipe_id] = true
	discovered_recipes.append(recipe_id)


func has_discovered_recipe(recipe_id: String) -> bool:
	return _discovered_recipes.has(recipe_id)


func _after_craft_collect(kind: String, slot: int, recipe_id: String) -> void:
	discover_recipe(recipe_id)
	var board := get_craft_board(kind, slot)
	var fills: Array = WorkshopRecipes.expanded_fills(kind, board, get_renown_level())
	var can_again := WorkshopRecipes.bag_has_fills(fills)
	if bool(board.get("repeat", false)):
		## Stay armed when the bag is short. The next start waits for ingredients.
		board["armed"] = true
	else:
		var left := maxi(0, int(board.get("count", 1)) - 1)
		board["count"] = left
		board["armed"] = left > 0 and can_again
	_workshop_full_scan = true


## Puts newly ready workshop jobs on the end of the queue.
## A collect is scheduled when its craft starts, and joins the queue once that
## finish time has arrived. A start joins when the bag or the slot changes and
## the recipe can be paid for. Jobs already waiting keep their order. New jobs
## from this look are ordered by the time they became ready, then scan order.
## Collects keep the time they finished, so a late look still queues them in
## the order they became ready. Starts are stamped with `at`.
func refresh_workshop_tasks(at: float = -1.0) -> void:
	if at < 0.0:
		at = Time.get_unix_time_from_system()
	_ensure_bag_counts()
	var full := _workshop_full_scan
	if full:
		_rebuild_workshop_waiters()
		_rebuild_workshop_scans()
		_workshop_can_start.clear()
	var rebuilt := _workshop_ready_stale
	_ensure_workshop_ready_cache()
	var recheck_all := (
		full
		or rebuilt
		or _workshop_refresh_at < 0.0
		or at + 0.01 < _workshop_refresh_at
	)
	_drop_unready_workshop_tasks(at, not recheck_all)
	_rebuild_workshop_queued()
	var fresh: Array[Dictionary] = []
	var ready_from := 0
	if _workshop_refresh_at >= 0.0 and at + 0.01 >= _workshop_refresh_at:
		ready_from = _workshop_ready_index_after(_workshop_refresh_at - 0.01)
	for ready_i in range(ready_from, _workshop_ready_order.size()):
		var slot_key := _workshop_ready_order[ready_i]
		var ready_at := float(_workshop_ready_at.get(slot_key, INF))
		if ready_at > at + 0.01:
			break
		var parsed := _parse_workshop_slot_key(slot_key)
		var kind := str(parsed[0])
		var slot := int(parsed[1])
		if not _workshop_collect_ready(kind, slot, at):
			continue
		var collect := {"action": "collect", "kind": kind, "slot": slot}
		if _workshop_queued.has(_workshop_task_key(collect)):
			continue
		collect["ready_at"] = ready_at
		collect["scan"] = int(_workshop_collect_scan.get(slot_key, 0))
		fresh.append(collect)
	var still_starting := {}
	var start_keys: Array = _workshop_start_scan.keys() if full else _workshop_dirty.keys()
	for slot_key in start_keys:
		var parsed := _parse_workshop_slot_key(str(slot_key))
		var kind := str(parsed[0])
		var slot := int(parsed[1])
		var start := {"action": "start", "kind": kind, "slot": slot}
		var start_key := _workshop_task_key(start)
		if _cached_slot_can_start(kind, slot):
			still_starting[start_key] = true
			if not _workshop_start_seen.has(start_key):
				_workshop_start_seen[start_key] = at
			if not _workshop_queued.has(start_key):
				start["ready_at"] = float(_workshop_start_seen[start_key])
				start["scan"] = int(_workshop_start_scan.get(str(slot_key), 0))
				fresh.append(start)
		else:
			_workshop_start_seen.erase(start_key)
	if full:
		for key in _workshop_start_seen.keys():
			if not still_starting.has(key):
				_workshop_start_seen.erase(key)
	_workshop_dirty.clear()
	_workshop_full_scan = false
	_workshop_refresh_at = at
	fresh.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ready_a := float(a.get("ready_at", 0.0))
		var ready_b := float(b.get("ready_at", 0.0))
		if not is_equal_approx(ready_a, ready_b):
			return ready_a < ready_b
		return int(a.get("scan", 0)) < int(b.get("scan", 0))
	)
	for task in fresh:
		var queued := {
			"action": str(task.get("action", "")),
			"kind": str(task.get("kind", "")),
			"slot": int(task.get("slot", -1)),
		}
		workshop_tasks.append(queued)
		_workshop_queued[_workshop_task_key(queued)] = true


## Drops queued jobs that can no longer be done. An ordinary look only rechecks
## slots touched by a bag or slot change. A load, table change, or rebuilt
## finish-time cache rechecks the whole queue.
func _drop_unready_workshop_tasks(at: float, only_dirty: bool) -> void:
	if only_dirty and _workshop_dirty.is_empty():
		return
	var kept: Array[Dictionary] = []
	var changed := false
	for task in workshop_tasks:
		var slot_key := "%s|%d" % [str(task.get("kind", "")), int(task.get("slot", -1))]
		if only_dirty and not _workshop_dirty.has(slot_key):
			kept.append(task)
			continue
		if workshop_task_is_ready(task, at):
			kept.append(task)
			continue
		changed = true
		if str(task.get("action", "")) == "start":
			_workshop_start_seen.erase(_workshop_task_key(task))
	if changed:
		workshop_tasks = kept


func _rebuild_workshop_queued() -> void:
	_workshop_queued.clear()
	for task in workshop_tasks:
		_workshop_queued[_workshop_task_key(task)] = true

## True when that queued job can still be done at `at`.
func workshop_task_is_ready(task: Dictionary, at: float) -> bool:
	var kind := str(task.get("kind", ""))
	var slot := int(task.get("slot", -1))
	var action := str(task.get("action", ""))
	if kind.is_empty() or slot < 0 or not workshop_station_unlocked(kind):
		return false
	if action == "collect":
		return _workshop_collect_ready(kind, slot, at)
	if action == "start":
		return _cached_slot_can_start(kind, slot)
	return false


## Collect readiness from the cached finish time when that time is not on the
## boundary. The exact circle check still decides the boundary itself.
func _cached_collect_ready(kind: String, slot: int, at: float) -> int:
	_ensure_workshop_ready_cache()
	var key := "%s|%d" % [kind, slot]
	if not _workshop_ready_at.has(key):
		return 0
	var ready_at := float(_workshop_ready_at[key])
	if ready_at > at + 0.01:
		return 0
	if ready_at <= at - 0.01:
		return 1
	return -1


## Removes the finished job. The front job is popped when it matches; a later
## job is removed in place when the live pet had to skip an unreachable table.
func complete_workshop_task(task: Dictionary) -> void:
	var key := _workshop_task_key(task)
	if workshop_tasks.is_empty():
		return
	if _workshop_task_key(workshop_tasks[0]) == key:
		workshop_tasks.remove_at(0)
		_workshop_queued.erase(key)
		return
	for i in workshop_tasks.size():
		if _workshop_task_key(workshop_tasks[i]) == key:
			workshop_tasks.remove_at(i)
			_workshop_queued.erase(key)
			return


func _workshop_task_key(task: Dictionary) -> String:
	return "%s:%s:%d" % [str(task.get("action", "")), str(task.get("kind", "")), int(task.get("slot", -1))]


## A bag count changed. Recheck a waiting slot only when that count crosses
## the amount the slot needs, so a stock of 4 falling to 3 leaves its starts alone.
func _workshop_note_item(item_id: String, old_count: int, new_count: int) -> void:
	if _workshop_full_scan or item_id.is_empty():
		return
	var keys: Array = _workshop_waiters.get(item_id, [])
	var needs: Dictionary = _workshop_waiter_need.get(item_id, {})
	for key in keys:
		var slot_key := str(key)
		var need := int(needs.get(slot_key, 1))
		if not _count_crosses_need(old_count, new_count, need):
			continue
		_workshop_dirty[slot_key] = true
		_workshop_can_start.erase(slot_key)
	if item_id == WorkshopCatalog.WAX_ID or item_id.begins_with("dye_"):
		_note_candle_waiters(item_id, old_count, new_count)


## Candle starts depend on wax and on the total tinctures of each dye color.
func _note_candle_waiters(item_id: String, old_count: int, new_count: int) -> void:
	var candle_keys: Array = _workshop_waiters.get("candle:*", [])
	if candle_keys.is_empty():
		return
	var crossed := false
	if item_id == WorkshopCatalog.WAX_ID:
		crossed = _count_crosses_need(old_count, new_count, 1)
	else:
		var color := _tincture_item_color(item_id)
		if color.is_empty():
			crossed = true
		else:
			var new_total := _tincture_color_total(color, item_id, new_count)
			var old_total := new_total - new_count + old_count
			crossed = _count_crosses_need(old_total, new_total, 1)
	if not crossed:
		return
	for key in candle_keys:
		_workshop_dirty[str(key)] = true
		_workshop_can_start.erase(str(key))


func _count_crosses_need(old_count: int, new_count: int, need: int) -> bool:
	var need_n := maxi(need, 1)
	return (old_count >= need_n) != (new_count >= need_n)


func _tincture_item_color(item_id: String) -> String:
	return DyeCatalog.color_of(item_id)


## Color total after `item_id` has `item_count`. Other tinctures use the bag.
func _tincture_color_total(color: String, item_id: String, item_count: int) -> int:
	var total := 0
	var dye_id := DyeCatalog.id_for(color)
	if dye_id == item_id:
		total += item_count
	else:
		total += count_item(dye_id)
	return total


func _workshop_mark_slot(kind: String, slot: int) -> void:
	_store_workshop_ready(kind, slot)
	_workshop_can_start.erase("%s|%d" % [kind, slot])
	if _workshop_full_scan:
		return
	_workshop_dirty["%s|%d" % [kind, slot]] = true


## Which slots care about each ingredient. Rebuilt on a full workshop scan.
func _rebuild_workshop_waiters() -> void:
	_workshop_waiters.clear()
	_workshop_waiter_need.clear()
	for kind in WorkshopStations.all_kinds():
		if not workshop_station_unlocked(kind):
			continue
		var count := drying_slot_count() if kind == "dry" else get_workshop_table_count(kind)
		for slot in count:
			var slot_key := "%s|%d" % [kind, slot]
			if kind == "candle":
				_add_workshop_waiter("candle:*", slot_key, 1)
			var board := get_craft_board(kind, slot)
			var fills: Array = WorkshopRecipes.expanded_fills(kind, board, get_renown_level())
			var needs := {}
			if not fills.is_empty():
				for item_id in fills:
					var filled := str(item_id)
					if filled.is_empty():
						continue
					needs[filled] = int(needs.get(filled, 0)) + 1
			else:
				needs = _craft_ingredient_needs(kind, get_craft_assignment(kind, slot))
			for item_id in needs:
				_add_workshop_waiter(str(item_id), slot_key, int(needs[item_id]))


func _add_workshop_waiter(item_id: String, slot_key: String, need: int) -> void:
	if item_id.is_empty():
		return
	var keys: Array = _workshop_waiters.get(item_id, [])
	if slot_key not in keys:
		keys.append(slot_key)
	_workshop_waiters[item_id] = keys
	var needs: Dictionary = _workshop_waiter_need.get(item_id, {})
	needs[slot_key] = maxi(need, 1)
	_workshop_waiter_need[item_id] = needs


## How many of each ingredient one start of `recipe` spends.
func _craft_ingredient_needs(kind: String, recipe: String) -> Dictionary:
	var needs := {}
	for item_id in _craft_ingredient_ids(kind, recipe):
		needs[item_id] = int(needs.get(item_id, 0)) + 1
	return needs


func _craft_ingredient_ids(kind: String, recipe: String) -> Array[String]:
	var ids: Array[String] = []
	if recipe.is_empty():
		return ids
	## The squares name the exact items, including the tea chosen for a candle dye.
	## Callers that only know the recipe still get the catalog list below.
	if kind == "dry":
		ids.append(recipe)
	elif kind == "tincture":
		var plant := recipe
		if not WorkshopCatalog.is_plant(plant):
			plant = DyeCatalog.cheapest_plant(DyeCatalog.color_of(recipe))
		for _n in WorkshopRecipes.TINCTURE_DRIED:
			ids.append(WorkshopCatalog.dried_id(plant))
	elif kind == "candle":
		ids.append_array(CandleCatalog.ingredients(recipe))
	else:
		var station: RecipeStation = WorkshopStations.station(kind)
		if station != null:
			for item_id in station.ingredients(recipe):
				ids.append(str(item_id))
	return ids


func _workshop_collect_ready(kind: String, slot: int, at: float) -> bool:
	var cached := _cached_collect_ready(kind, slot, at)
	if cached >= 0:
		return cached == 1
	match kind:
		"dry":
			return drying_ready_at(slot, at)
		"tincture":
			return tincture_ready_at(slot, at)
		"candle":
			return candle_ready_at(slot, at)
		_:
			return WorkshopStations.is_recipe_kind(kind) and table_recipe_ready_at(kind, slot, at)


func _ensure_workshop_ready_cache() -> void:
	if not _workshop_ready_stale:
		return
	_workshop_ready_at.clear()
	_workshop_ready_order.clear()
	_workshop_refresh_at = -1.0
	_workshop_ready_stale = false
	if _workshop_collect_scan.is_empty():
		_rebuild_workshop_scans()
	for kind in WorkshopStations.all_kinds():
		if not workshop_station_unlocked(kind):
			continue
		var count := drying_slot_count() if kind == "dry" else get_workshop_table_count(kind)
		for slot in count:
			_store_workshop_ready(kind, slot)


func _store_workshop_ready(kind: String, slot: int) -> void:
	if _workshop_ready_stale:
		return
	var key := "%s|%d" % [kind, slot]
	_workshop_ready_order.erase(key)
	if _workshop_slot_occupied(kind, slot):
		var ready_at := _workshop_collect_ready_at(kind, slot)
		_workshop_ready_at[key] = ready_at
		var insert_at := _workshop_ready_order.size()
		var lo := 0
		var hi := _workshop_ready_order.size()
		while lo < hi:
			var mid := (lo + hi) >> 1
			if ready_at < float(_workshop_ready_at.get(_workshop_ready_order[mid], INF)):
				hi = mid
			else:
				lo = mid + 1
		insert_at = lo
		_workshop_ready_order.insert(insert_at, key)
	else:
		_workshop_ready_at.erase(key)


func _rebuild_workshop_scans() -> void:
	_workshop_collect_scan.clear()
	_workshop_start_scan.clear()
	var scan := 0
	for kind in WorkshopStations.all_kinds():
		if not workshop_station_unlocked(kind):
			continue
		var count := drying_slot_count() if kind == "dry" else get_workshop_table_count(kind)
		for slot in count:
			var key := "%s|%d" % [kind, slot]
			_workshop_collect_scan[key] = scan
			scan += 1
			_workshop_start_scan[key] = scan
			scan += 1


## First ready-order index whose cached finish is after `at`.
func _workshop_ready_index_after(at: float) -> int:
	var lo := 0
	var hi := _workshop_ready_order.size()
	while lo < hi:
		var mid := (lo + hi) >> 1
		var ready_at := float(_workshop_ready_at.get(_workshop_ready_order[mid], INF))
		if ready_at <= at:
			lo = mid + 1
		else:
			hi = mid
	return lo


func _parse_workshop_slot_key(slot_key: String) -> Array:
	var cut := slot_key.rfind("|")
	if cut < 0:
		return ["", -1]
	return [slot_key.substr(0, cut), int(slot_key.substr(cut + 1))]


func _workshop_slot_occupied(kind: String, slot: int) -> bool:
	match kind:
		"dry":
			return not str(get_drying_slot(slot).get("plant_id", "")).is_empty()
		"tincture":
			return not str(get_tincture_slot(slot).get("plant_id", "")).is_empty()
		"candle":
			return not get_candle_recipe(slot).is_empty()
		_:
			return WorkshopStations.is_recipe_kind(kind) and not get_table_recipe(kind, slot).is_empty()


func _workshop_collect_ready_at(kind: String, slot: int) -> float:
	match kind:
		"dry":
			var plant := str(get_drying_slot(slot).get("plant_id", ""))
			return _workshop_span_ready(float(get_drying_slot(slot).get("hung_at", 0.0)), workshop_craft_seconds("dry", slot, WorkshopCatalog.drying_seconds(plant), get_drying_slot(slot)))
		"tincture":
			var brew := str(get_tincture_slot(slot).get("plant_id", ""))
			return _workshop_span_ready(float(get_tincture_slot(slot).get("started_at", 0.0)), workshop_craft_seconds("tincture", slot, WorkshopCatalog.brew_seconds(brew), get_tincture_slot(slot)))
		"candle":
			var recipe := get_candle_recipe(slot)
			return _workshop_span_ready(float(get_candle_slot(slot).get("started_at", 0.0)), workshop_craft_seconds("candle", slot, WorkshopCatalog.craft_set_seconds(recipe), get_candle_slot(slot)))
		_:
			var made := get_table_recipe(kind, slot)
			var started := float(get_recipe_slot(kind, slot).get("started_at", 0.0))
			return _workshop_span_ready(started, _table_recipe_seconds(kind, made, get_recipe_slot(kind, slot), slot))


func _reindex_workshop_tasks_after_remove(kind: String, index: int) -> void:
	var kept: Array[Dictionary] = []
	for task in workshop_tasks:
		if str(task.get("kind", "")) != kind:
			kept.append(task)
			continue
		var slot := int(task.get("slot", -1))
		if kind == "dry":
			var first := index * WorkshopCatalog.SLOTS_PER_TABLE
			if slot == first or slot == first + 1:
				continue
			if slot > first + 1:
				task = task.duplicate()
				task["slot"] = slot - WorkshopCatalog.SLOTS_PER_TABLE
		else:
			if slot == index:
				continue
			if slot > index:
				task = task.duplicate()
				task["slot"] = slot - 1
		kept.append(task)
	workshop_tasks = kept
	_rebuild_workshop_queued()


func _assignment_limit(kind: String) -> int:
	if kind == "dry":
		return drying_slot_count()
	return get_workshop_table_count(kind)


func _assignment_list(kind: String) -> Array[String]:
	if WorkshopStations.is_recipe_kind(kind):
		return _recipe_table(kind).assignments
	match kind:
		"tincture":
			return tincture_assignments
		"candle":
			return candle_assignments
		_:
			return drying_assignments


func _valid_assignment(kind: String, recipe: String) -> String:
	if recipe.is_empty():
		return ""
	var level := get_renown_level()
	var station := WorkshopStations.station(kind)
	if station != null:
		return recipe if station.recipe_unlocked(level, recipe) else ""
	match kind:
		"dry", "tincture":
			if WorkshopCatalog.is_plant(recipe) and RenownUnlocks.has_item(level, recipe):
				return recipe
		"candle":
			recipe = _normalize_candle_id(recipe)
			if not recipe.is_empty() and RenownUnlocks.has_item(level, recipe):
				return recipe
	return ""


func _ensure_craft_assignments() -> void:
	if _craft_assignments_ready:
		return
	if (
		drying_assignments.size() == drying_slot_count()
		and tincture_assignments.size() == get_workshop_table_count("tincture")
		and candle_assignments.size() == get_workshop_table_count("candle")
		and _recipe_assignments_sized()
	):
		_craft_assignments_ready = true
		return
	_pad_assignments(drying_assignments, maxi(drying_slot_count(), drying_assignments.size()))
	_pad_assignments(tincture_assignments, maxi(get_workshop_table_count("tincture"), tincture_assignments.size()))
	_pad_assignments(candle_assignments, maxi(get_workshop_table_count("candle"), candle_assignments.size()))
	for kind in WorkshopStations.recipe_kinds():
		var list := _assignment_list(kind)
		_pad_assignments(list, maxi(get_workshop_table_count(kind), list.size()))
	_craft_assignments_ready = true


func _recipe_assignments_sized() -> bool:
	for kind in WorkshopStations.recipe_kinds():
		if _assignment_list(kind).size() != get_workshop_table_count(kind):
			return false
	return true


func _pad_assignments(list: Array[String], limit: int) -> void:
	while list.size() < limit:
		list.append("")
	if list.size() > limit:
		list.resize(limit)


func _load_craft_assignments(data: Dictionary, key: String, list: Array[String], limit: int, kind: String, keep_raw: bool = false) -> void:
	list.clear()
	var raw: Variant = data.get(key, [])
	if raw is Array:
		for id in raw:
			if keep_raw:
				list.append(str(id))
			else:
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
	var cached := _cached_collect_ready("tincture", index, at)
	if cached >= 0:
		return cached == 1
	var slot := get_tincture_slot(index)
	var plant := str(slot.get("plant_id", ""))
	if plant.is_empty():
		return false
	var seconds := workshop_craft_seconds("tincture", index, WorkshopCatalog.brew_seconds(plant), slot)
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
	var total := workshop_craft_seconds("tincture", index, WorkshopCatalog.brew_seconds(plant), slot)
	return _workshop_span_left(float(slot.get("started_at", 0.0)), at, total)


func next_tincture_ready_time() -> float:
	return _next_cached_ready("tincture", get_workshop_table_count("tincture"))


## Spends the dried herbs for one tea and starts that tincture on table `index`.
func try_start_tincture(index: int, plant_id: String, started_at: float = -1.0) -> bool:
	if not RenownUnlocks.tincture_unlocked(get_renown_level()):
		return false
	_ensure_tincture_slots()
	if index < 0 or index >= tincture_slots.size() or not tincture_slots[index].is_empty():
		return false
	if not craft_slot_can_start("tincture", index):
		return false
	var spent := _spend_craft_fills("tincture", index)
	if spent.is_empty():
		return false
	plant_id = WorkshopCatalog.plant_id_from_dried(spent[0])
	if plant_id.is_empty():
		for back in spent:
			add_item(back, 1)
		return false
	if started_at < 0.0:
		started_at = Time.get_unix_time_from_system()
	tincture_slots[index] = _workshop_slot_start({"plant_id": plant_id, "started_at": started_at, "spent": spent})
	_workshop_mark_slot("tincture", index)
	save()
	return true


## Puts a finished brew in the bag and clears the table.
func try_collect_tincture(index: int, at: float) -> bool:
	if not tincture_ready_at(index, at):
		return false
	var plant := str(get_tincture_slot(index).get("plant_id", ""))
	var dye := DyeCatalog.output_id(plant)
	add_item(dye, workshop_harvest_count())
	note_challenge_gain("craft", dye, workshop_harvest_count())
	tincture_slots[index] = {}
	_after_craft_collect("tincture", index, dye)
	_workshop_mark_slot("tincture", index)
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
	if CandleCatalog.is_recipe(raw) or not WorkshopCatalog.color_from_candle(raw).is_empty():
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
	var cached := _cached_collect_ready("candle", index, at)
	if cached >= 0:
		return cached == 1
	var slot := get_candle_slot(index)
	var recipe := _candle_recipe_of(slot)
	if recipe.is_empty():
		return false
	var seconds := workshop_craft_seconds("candle", index, WorkshopCatalog.craft_set_seconds(recipe), slot)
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
	var total := workshop_craft_seconds("candle", index, WorkshopCatalog.craft_set_seconds(recipe), slot)
	return _workshop_span_left(float(slot.get("started_at", 0.0)), at, total)


func next_candle_ready_time() -> float:
	return _next_cached_ready("candle", get_workshop_table_count("candle"))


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


func _full_candle_order() -> Array[String]:
	var out: Array[String] = []
	for id in candle_order:
		var recipe := _normalize_candle_id(str(id))
		if not recipe.is_empty() and recipe not in out:
			out.append(recipe)
	for recipe in CandleCatalog.recipe_ids():
		if recipe not in out:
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
	if not _tincture_color_ready:
		_tincture_color_counts.clear()
		for dye_color in DyeCatalog.DYE_COLORS:
			_tincture_color_counts[dye_color] = count_item(DyeCatalog.id_for(dye_color))
		_tincture_color_ready = true
	return int(_tincture_color_counts.get(color, 0))


## How many of `recipe` the bag can pour right now.
func candles_makeable(recipe: String) -> int:
	recipe = _normalize_candle_id(recipe)
	if recipe.is_empty():
		return 0
	var cache_key := "candle:" + recipe
	if _makeable_cache.has(cache_key):
		return int(_makeable_cache[cache_key])
	var color := WorkshopCatalog.color_from_candle(recipe)
	var wax_count := int(count_item(WorkshopCatalog.WAX_ID) / float(WorkshopCatalog.CANDLE_WAX))
	if color != WorkshopCatalog.COLOR_WHITE:
		wax_count = mini(wax_count, tincture_count_of_color(color))
	_makeable_cache[cache_key] = wax_count
	return wax_count


## Cheapest tincture of `color` currently in the bag, or "".
func cheapest_tincture_of_color(color: String) -> String:
	var dye_id := DyeCatalog.id_for(color)
	if count_item(dye_id) > 0:
		return dye_id
	return ""


## Spends one wax (and the candle's tinctures) and starts `recipe` on table `index`.
## Uses the cheapest tincture of each dye color.
func try_start_candle(index: int, recipe: String, started_at: float = -1.0) -> bool:
	if not RenownUnlocks.candle_unlocked(get_renown_level()):
		return false
	_ensure_candle_slots()
	recipe = _normalize_candle_id(recipe)
	if index < 0 or index >= candle_slots.size() or not candle_slots[index].is_empty():
		return false
	if recipe.is_empty() or not craft_slot_can_start("candle", index):
		return false
	var spent := _spend_craft_fills("candle", index)
	if spent.is_empty():
		return false
	if started_at < 0.0:
		started_at = Time.get_unix_time_from_system()
	candle_slots[index] = _workshop_slot_start({"recipe": recipe, "started_at": started_at, "spent": spent})
	_workshop_mark_slot("candle", index)
	save()
	return true


## Puts a finished candle in the bag and clears the table.
func try_collect_candle(index: int, at: float) -> bool:
	if not candle_ready_at(index, at):
		return false
	var recipe := get_candle_recipe(index)
	if recipe.is_empty():
		return false
	add_item(recipe, workshop_harvest_count())
	note_challenge_gain("craft", recipe, workshop_harvest_count())
	candle_slots[index] = {}
	_after_craft_collect("candle", index, recipe)
	_workshop_mark_slot("candle", index)
	save()
	return true


## --- Recipe tables (WorkshopStations) ---------------------------------------------

## One recipe table kind's saved state.
class RecipeTables:
	var count := 0
	var cells: Array[int] = []
	## {} when empty, else {"recipe", "started_at": unix seconds it was started}.
	var slots: Array[Dictionary] = []
	## Recipe chosen for each table. "" is unassigned.
	var assignments: Array[String] = []
	var gifted := false


func _recipe_table(kind: String) -> RecipeTables:
	if not recipe_tables.has(kind):
		recipe_tables[kind] = RecipeTables.new()
	return recipe_tables[kind]


func get_recipe_slot(kind: String, index: int) -> Dictionary:
	var table := _recipe_table(kind)
	while table.slots.size() < table.count:
		table.slots.append({})
	if index < 0 or index >= table.slots.size():
		return {}
	return table.slots[index]


## The recipe `kind`'s table `index` is making, or "" when it is empty.
func get_table_recipe(kind: String, index: int) -> String:
	var recipe := str(get_recipe_slot(kind, index).get("recipe", ""))
	var station := WorkshopStations.station(kind)
	return recipe if station != null and station.is_recipe(recipe) else ""


func _table_recipe_seconds(kind: String, recipe: String, slot: Dictionary = {}, index: int = 0) -> float:
	return workshop_craft_seconds(kind, index, WorkshopStations.station(kind).craft_seconds(recipe), slot)


func table_recipe_ready_at(kind: String, index: int, at: float) -> bool:
	var cached := _cached_collect_ready(kind, index, at)
	if cached >= 0:
		return cached == 1
	var recipe := get_table_recipe(kind, index)
	if recipe.is_empty():
		return false
	var started := float(get_recipe_slot(kind, index).get("started_at", 0.0))
	return _workshop_span_done(started, at, _table_recipe_seconds(kind, recipe, get_recipe_slot(kind, index), index))


## Seconds until table `index` is done, 0 if it is, or -1 if it is empty. `at` < 0 means now.
func table_recipe_seconds_left(kind: String, index: int, at: float = -1.0) -> float:
	var recipe := get_table_recipe(kind, index)
	if recipe.is_empty():
		return -1.0
	if at < 0.0:
		at = Time.get_unix_time_from_system()
	var started := float(get_recipe_slot(kind, index).get("started_at", 0.0))
	return _workshop_span_left(started, at, _table_recipe_seconds(kind, recipe, get_recipe_slot(kind, index), index))


## Unix time the next recipe on any recipe table finishes, or INF.
func next_recipe_ready_time() -> float:
	var best := INF
	for kind in WorkshopStations.recipe_kinds():
		best = minf(best, _next_cached_ready(kind, get_workshop_table_count(kind)))
	return best


func _next_cached_ready(kind: String, count: int) -> float:
	_ensure_workshop_ready_cache()
	var best := INF
	for slot in count:
		var key := "%s|%d" % [kind, slot]
		if _workshop_ready_at.has(key):
			best = minf(best, float(_workshop_ready_at[key]))
	return best


## How many of `recipe` the bag can make on a `kind` table right now.
func recipes_makeable(kind: String, recipe: String) -> int:
	var cache_key := kind + ":" + recipe
	if _makeable_cache.has(cache_key):
		return int(_makeable_cache[cache_key])
	var station := WorkshopStations.station(kind)
	if station == null:
		return 0
	var need := {}
	for item_id in station.ingredients(recipe):
		need[item_id] = int(need.get(item_id, 0)) + 1
	if need.is_empty():
		return 0
	var have := 999999
	for item_id in need:
		have = mini(have, floori(float(count_item(str(item_id))) / float(need[item_id])))
	_makeable_cache[cache_key] = have
	return have


## Spends `recipe`'s ingredients and starts it on `kind`'s table `index`.
func try_start_table_recipe(kind: String, index: int, recipe: String, started_at: float = -1.0) -> bool:
	if not workshop_station_unlocked(kind):
		return false
	var station := WorkshopStations.station(kind)
	if station == null or not get_recipe_slot(kind, index).is_empty():
		return false
	var table := _recipe_table(kind)
	if index < 0 or index >= table.slots.size() or not craft_slot_can_start(kind, index):
		return false
	var spent := _spend_craft_fills(kind, index)
	if spent.is_empty():
		return false
	if started_at < 0.0:
		started_at = Time.get_unix_time_from_system()
	table.slots[index] = _workshop_slot_start({"recipe": recipe, "started_at": started_at, "spent": spent})
	_workshop_mark_slot(kind, index)
	save()
	return true


## Puts a finished recipe in the bag and clears the table.
func try_collect_table_recipe(kind: String, index: int, at: float) -> bool:
	if not table_recipe_ready_at(kind, index, at):
		return false
	var made := get_table_recipe(kind, index)
	add_item(made, workshop_harvest_count())
	note_challenge_gain("craft", made, workshop_harvest_count())
	_recipe_table(kind).slots[index] = {}
	_after_craft_collect(kind, index, made)
	_workshop_mark_slot(kind, index)
	save()
	return true


func _serialize_recipe_tables() -> Dictionary:
	var out := {}
	for kind in recipe_tables:
		var table: RecipeTables = recipe_tables[kind]
		out[kind] = {
			"count": table.count,
			"cells": table.cells.duplicate(),
			"slots": table.slots.duplicate(true),
			"assignments": table.assignments.duplicate(),
			"gifted": table.gifted,
		}
	return out


## Saves from before recipe_tables kept the jar table in jar_* keys.
func _load_recipe_tables(data: Dictionary) -> void:
	recipe_tables.clear()
	var saved: Variant = data.get("recipe_tables", null)
	for kind in WorkshopStations.recipe_kinds():
		var entry := {}
		if saved is Dictionary:
			var raw: Variant = (saved as Dictionary).get(kind, {})
			if raw is Dictionary:
				entry = raw
		elif kind == "jar":
			entry = {
				"count": data.get("jar_table_count", 0),
				"cells": data.get("jar_cells", []),
				"slots": data.get("jar_slots", []),
				"assignments": data.get("jar_assignments", []),
				"gifted": data.get("jar_gifted", false),
			}
		var table := _recipe_table(kind)
		table.count = int(entry.get("count", 0))
		table.gifted = bool(entry.get("gifted", false))
		_load_cell_list(entry, "cells", table.cells)
		var slots_raw: Variant = entry.get("slots", [])
		if slots_raw is Array:
			for slot in slots_raw:
				table.slots.append(slot.duplicate() if slot is Dictionary else {})
		_load_craft_assignments(entry, "assignments", table.assignments, WorkshopCatalog.GRID_COUNT, kind, kind == "jar")
	if not (saved is Dictionary) and not data.has("jar_slots"):
		_move_jars_off_candle_tables()


## Which recipe table makes `recipe`, or "" when none does.
func _recipe_home(recipe: String) -> String:
	if recipe.is_empty():
		return ""
	for recipe_station in WorkshopStations.recipe_stations():
		if recipe_station.is_recipe(recipe):
			return recipe_station.kind
	return ""


## Craft-bench saves kept baths, sticks, oils, poultices, and stone settings on
## the jar table. Move those choices and any in-progress work to their tables.
func _split_jar_table() -> void:
	var jar := _recipe_table("jar")
	for i in jar.assignments.size():
		var recipe := jar.assignments[i]
		var home := _recipe_home(recipe)
		if home.is_empty() or home == "jar":
			jar.assignments[i] = _valid_assignment("jar", recipe)
			continue
		jar.assignments[i] = ""
		_give_assignment(home, recipe)
	for i in jar.slots.size():
		var slot: Dictionary = jar.slots[i]
		var recipe := str(slot.get("recipe", ""))
		var home := _recipe_home(recipe)
		if home.is_empty() or home == "jar":
			continue
		jar.slots[i] = {}
		_give_slot(home, slot)


func _give_assignment(kind: String, recipe: String) -> void:
	var table := _recipe_table(kind)
	if table.count < 1:
		return
	while table.assignments.size() < table.count:
		table.assignments.append("")
	for i in table.count:
		if table.assignments[i].is_empty():
			table.assignments[i] = recipe
			return


func _give_slot(kind: String, slot: Dictionary) -> void:
	var table := _recipe_table(kind)
	if table.count < 1:
		_refund_recipe_slot(str(slot.get("recipe", "")))
		return
	while table.slots.size() < table.count:
		table.slots.append({})
	for i in table.count:
		if table.slots[i].is_empty():
			table.slots[i] = slot.duplicate()
			return
	_refund_recipe_slot(str(slot.get("recipe", "")))


## Ingredients already spent on a craft that no longer has a table.
func _refund_recipe_slot(recipe: String) -> void:
	var home := _recipe_home(recipe)
	var recipe_station := WorkshopStations.station(home)
	if recipe_station == null:
		return
	ensure_bag_initialized()
	for item_id in recipe_station.ingredients(recipe):
		_put_in_bag(item_id, 1)


func _workshop_span_done(started: float, at: float, total: float) -> bool:
	return circle_work_between(started, at, CircleBuffs.WORKSHOP) + 0.001 >= total


func _workshop_span_left(started: float, at: float, total: float) -> float:
	var left := total - circle_work_between(started, at, CircleBuffs.WORKSHOP)
	if left <= 0.0:
		return 0.0
	return maxf(0.0, circle_ready_wall(at, left, CircleBuffs.WORKSHOP) - at)


func _workshop_span_ready(started: float, total: float) -> float:
	return circle_ready_wall(started, total, CircleBuffs.WORKSHOP)


## --- Summoning circle --------------------------------------------------------

## True when a summoning circle is placed in the home forest.
func has_summoning_circle() -> bool:
	for entry in placed_decor:
		if str(entry.get("item_id", "")) != DecorCatalog.ITEM_CIRCLE:
			continue
		if str(entry.get("scene", "")) == HOME_DECOR_SCENE:
			return true
	return false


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
	if _spell_pace_at(kind, at) > 1.0:
		return CircleBuffs.MULTIPLIER
	return 1.0


## 2 only for a buff that names `kind`. Game speed is Engine.time_scale.
func circle_delta_pace(kind: String) -> float:
	var now := Time.get_unix_time_from_system()
	for entry in circle_active_buffs(now):
		if str(entry.get("id", "")) == kind:
			return CircleBuffs.MULTIPLIER
	if _spell_pace_at(kind, now) > 1.0:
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
	return CircleBuffs.work_between(start, end, kind, _pace_windows())


func circle_ready_wall(start: float, duration: float, kind: String) -> float:
	return CircleBuffs.ready_wall(start, duration, kind, _pace_windows())


## Starts a spell window. A spell that is already running keeps its own window.
## Overlap stays at 2×, and the benefit lasts until the later window ends.
func cast_spell(spell_id: String, seconds: int, at: float = -1.0) -> void:
	if SpellCatalog.title_of(spell_id).is_empty() or seconds <= 0:
		return
	var now := Time.get_unix_time_from_system() if at < 0.0 else at
	spell_buffs.append({"id": spell_id, "start": now, "end": now + float(seconds)})
	_invalidate_pace_windows()
	log_spell_cast(spell_id, now)
	_sync_banner(Time.get_unix_time_from_system())
	circle_buff_changed.emit()
	save()


## Spells whose window still covers `at`, with seconds left.
## The same spell shows once, until the later window ends.
func spell_active(at: float) -> Array[Dictionary]:
	var best: Dictionary = {}
	for buff in spell_buffs:
		var start := float(buff.get("start", 0.0))
		var end := float(buff.get("end", 0.0))
		if at < start or at >= end:
			continue
		var spell_id := str(buff.get("id", ""))
		if best.has(spell_id) and float(best[spell_id].get("end", 0.0)) >= end:
			continue
		best[spell_id] = {"id": spell_id, "left": end - at, "end": end}
	var out: Array[Dictionary] = []
	for spell_id in best:
		out.append(best[spell_id])
	return out


func _blank_spell_order() -> Dictionary:
	return {
		"fills": ["", "", "", "", ""],
		"count": 1,
		"repeat": false,
		"armed": false,
		"spell_id": "",
		"seconds": 0,
		"cast_start": 0.0,
		"cast_end": 0.0,
		"spent": [],
		"rainbow_start": 0.0,
	}


func _ensure_spell_orders() -> void:
	if spell_orders.is_empty():
		spell_orders.append(_blank_spell_order())
	elif spell_orders.size() > 1:
		spell_orders = [_pick_spell_order(spell_orders)]


func get_spell_order(_circle: int = 0) -> Dictionary:
	_ensure_spell_orders()
	return spell_orders[0]


func spell_order_count(_circle: int = 0) -> int:
	return maxi(0, int(get_spell_order().get("count", 1)))


func set_spell_count(_circle: int, count: int) -> void:
	var order := get_spell_order()
	count = maxi(0, count)
	if int(order.get("count", 1)) == count:
		return
	order["count"] = count
	save()


func set_spell_repeat(_circle: int, repeat: bool) -> void:
	var order := get_spell_order()
	if bool(order.get("repeat", false)) == repeat:
		return
	order["repeat"] = repeat
	save()


func set_spell_fill(_circle: int, slot: int, item_id: String) -> void:
	var order := get_spell_order()
	var fills: Array = order.get("fills", [])
	while fills.size() < SpellCatalog.SLOT_COUNT:
		fills.append("")
	if slot < 0 or slot >= SpellCatalog.SLOT_COUNT:
		return
	fills[slot] = item_id
	order["fills"] = fills
	save()
	if bool(order.get("armed", false)) and float(order.get("cast_end", 0.0)) <= 0.0:
		advance_spell_orders(Time.get_unix_time_from_system())


func spell_order_running(_circle: int = 0) -> bool:
	return bool(get_spell_order().get("armed", false))


func spell_order_waiting(_circle: int = 0) -> bool:
	var order := get_spell_order()
	return bool(order.get("armed", false)) and float(order.get("cast_end", 0.0)) <= 0.0


func spell_cast_active(at: float = -1.0) -> bool:
	if at < 0.0:
		at = Time.get_unix_time_from_system()
	var order := get_spell_order()
	return bool(order.get("armed", false)) and float(order.get("cast_end", 0.0)) > at


## Seconds since this order's rainbow started. Repeat casts keep the same start.
func spell_rainbow_elapsed(at: float = -1.0) -> float:
	if at < 0.0:
		at = Time.get_unix_time_from_system()
	var start := float(get_spell_order().get("rainbow_start", 0.0))
	if start <= 0.0:
		return 0.0
	return maxf(0.0, at - start)


func spell_fills_ready(fills: Array) -> bool:
	if fills.size() < SpellCatalog.SLOT_COUNT:
		return false
	var seen := {}
	var kind := ""
	for item_id_v in fills:
		var item_id := str(item_id_v)
		if item_id.is_empty() or seen.has(item_id):
			return false
		var item_kind := SpellCatalog.spell_for_item(item_id)
		if item_kind.is_empty():
			return false
		if kind.is_empty():
			kind = item_kind
		elif kind != item_kind:
			return false
		seen[item_id] = true
	return true


func spell_bag_has_fills(fills: Array) -> bool:
	var need := {}
	for item_id_v in fills:
		var item_id := str(item_id_v)
		if item_id.is_empty():
			return false
		need[item_id] = int(need.get(item_id, 0)) + 1
	for item_id in need:
		if count_item(str(item_id)) < int(need[item_id]):
			return false
	return true


## Counted orders need the ingredients now. A repeating order can start short
## and wait, the same way a repeating workshop table does.
func request_spell_start(_circle: int = 0) -> bool:
	var order := get_spell_order()
	if bool(order.get("armed", false)):
		return false
	var fills: Array = order.get("fills", [])
	if not spell_fills_ready(fills):
		return false
	var repeat := bool(order.get("repeat", false))
	if not repeat and spell_order_count() <= 0:
		return false
	if not repeat and not spell_bag_has_fills(fills):
		return false
	order["armed"] = true
	order["cast_end"] = 0.0
	order["spent"] = []
	advance_spell_orders(Time.get_unix_time_from_system())
	save()
	return true


## Stops the order and ends a cast still running. Ingredients already spent stay spent.
func stop_spell_order(_circle: int = 0) -> void:
	var order := get_spell_order()
	if not bool(order.get("armed", false)):
		return
	var now := Time.get_unix_time_from_system()
	var cast_end := float(order.get("cast_end", 0.0))
	if cast_end > now:
		_remove_spell_window(str(order.get("spell_id", "")), float(order.get("cast_start", 0.0)))
	order["armed"] = false
	order["cast_start"] = 0.0
	order["cast_end"] = 0.0
	order["spent"] = []
	order["rainbow_start"] = 0.0
	_sync_banner(now)
	circle_buff_changed.emit()
	save()


func _remove_spell_window(spell_id: String, start: float) -> void:
	for i in spell_buffs.size():
		var buff: Dictionary = spell_buffs[i]
		if str(buff.get("id", "")) != spell_id:
			continue
		## Unix times are too large for is_equal_approx, which would also match an earlier cast.
		if absf(float(buff.get("start", 0.0)) - start) > 0.001:
			continue
		spell_buffs.remove_at(i)
		_invalidate_pace_windows()
		return


## Finishes due casts and starts the next one. A short bag uses nothing and waits.
func advance_spell_orders(at: float) -> void:
	_ensure_spell_orders()
	var changed := false
	var order: Dictionary = spell_orders[0]
	if bool(order.get("armed", false)):
		var guard := 0
		while bool(order.get("armed", false)) and guard < 10000:
			guard += 1
			var cast_end := float(order.get("cast_end", 0.0))
			if cast_end > 0.0:
				if cast_end > at:
					break
				_finish_spell_cast(order)
				changed = true
				if not bool(order.get("armed", false)):
					break
				if not _begin_spell_cast(order, maxf(cast_end, _spell_away_floor)):
					break
				continue
			if not _begin_spell_cast(order, maxf(at, _spell_away_floor)):
				break
			changed = true
	if changed:
		_sync_banner(Time.get_unix_time_from_system())
		circle_buff_changed.emit()
		save()


## Charges that started before the 12 hour window are skipped. Their buffs
## are not granted, and the circle continues from the window.
func _skip_circle_charges_before(away_from: float) -> void:
	if circle_anchor <= 0.0 or away_from <= circle_anchor:
		return
	var ratio := (away_from - circle_anchor) / CircleBuffs.CHARGE_SECONDS
	var skip := int(ceil(ratio) - 1.0) if ratio > 0.0 else 0
	if circle_rolled < skip:
		circle_rolled = skip


## After a spell catch-up pass, rerun from the snapshot when the casts moved.
## Jobs that already finished would otherwise miss a cast that started later.
func _spell_catchup_needs_rerun() -> bool:
	var order := get_spell_order()
	## Timed catch-up already places casts with the jobs, so it does not rerun.
	if bool(order.get("armed", false)):
		return false
	if not bool(order.get("armed", false)) and _spell_recorded.is_empty() and _catchup_spell_pass == 0:
		return false
	var made: Array[Dictionary] = _spell_recorded if _spell_record_only else _casts_since_seed()
	var sig := _buff_sig(made)
	if (sig == _catchup_spell_sig and _catchup_spell_pass > 0) or _catchup_spell_pass >= 4:
		if _spell_record_only:
			spell_buffs = _catchup_seed_buffs.duplicate(true)
			for buff in made:
				spell_buffs.append(buff)
			_invalidate_pace_windows()
			_spell_record_only = false
		return false
	if made.is_empty() and _catchup_spell_pass == 0:
		return false
	_catchup_spell_sig = sig
	_catchup_spell_pass += 1
	_catchup_seed_buffs = _snapshot_spell_buffs()
	for buff in made:
		_catchup_seed_buffs.append(buff)
	var floor := _spell_away_floor
	var started := _catchup_started_msec
	var report: Variant = _catchup_report
	var now := _catchup_now
	var gap := _catchup_gap
	_apply_save_data(_catchup_snapshot)
	spell_buffs = _catchup_seed_buffs.duplicate(true)
	_invalidate_pace_windows()
	IdleSim.set_rng_state(_catchup_rng_state)
	IdleSim.reset_catchup_slice()
	_catchup_active = true
	_catchup_now = now
	_catchup_gap = gap
	_catchup_started_msec = started
	_spell_away_floor = floor
	_spell_record_only = true
	_spell_recorded.clear()
	if report != null:
		_catchup_report = {"gold": 0, "sold": 0, "items": {}}
		_catchup_renown_before = renown_xp
	else:
		_catchup_report = null
	return true


func _casts_since_seed() -> Array[Dictionary]:
	var made: Array[Dictionary] = []
	var seed_n := _snapshot_spell_buffs().size()
	for i in range(seed_n, spell_buffs.size()):
		made.append(spell_buffs[i])
	return made


func _snapshot_spell_buffs() -> Array[Dictionary]:
	var kept: Array[Dictionary] = []
	var raw: Variant = _catchup_snapshot.get("spell_buffs", [])
	if raw is Array:
		for entry in raw:
			if typeof(entry) == TYPE_DICTIONARY:
				kept.append(entry)
	return kept


func _buff_sig(buffs: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for buff in buffs:
		parts.append("%s:%.3f:%.3f" % [str(buff.get("id", "")), float(buff.get("start", 0.0)), float(buff.get("end", 0.0))])
	return "|".join(parts)


## Drop a cast that ended before the 12 hour away window, without starting
## the casts that would have happened in the skipped time.
func _settle_spell_order_before(away_from: float) -> void:
	_ensure_spell_orders()
	var order: Dictionary = spell_orders[0]
	var cast_end := float(order.get("cast_end", 0.0))
	if cast_end > 0.0 and cast_end <= away_from:
		_finish_spell_cast(order)


func _finish_spell_cast(order: Dictionary) -> void:
	order["cast_start"] = 0.0
	order["cast_end"] = 0.0
	order["spent"] = []
	if bool(order.get("repeat", false)):
		return
	var left := maxi(0, int(order.get("count", 1)) - 1)
	order["count"] = left
	if left <= 0:
		order["armed"] = false
		order["rainbow_start"] = 0.0


func _begin_spell_cast(order: Dictionary, at: float) -> bool:
	var fills: Array = order.get("fills", [])
	if not spell_fills_ready(fills) or not spell_bag_has_fills(fills):
		return false
	var ids: Array[String] = []
	for item_id in fills:
		ids.append(str(item_id))
	var spent: Array[String] = []
	for item_id in ids:
		if remove_item(item_id, 1) != 1:
			for back in spent:
				add_item(back, 1)
			return false
		spent.append(item_id)
	var kind := SpellCatalog.spell_for_item(ids[0])
	var seconds := SpellCatalog.seconds_for_items(ids)
	order["spell_id"] = kind
	order["seconds"] = seconds
	order["cast_start"] = at
	order["cast_end"] = at + float(seconds)
	order["spent"] = spent
	if float(order.get("rainbow_start", 0.0)) <= 0.0:
		order["rainbow_start"] = at
	var window := {"id": kind, "start": at, "end": at + float(seconds)}
	if _spell_record_only:
		_spell_recorded.append(window)
	else:
		spell_buffs.append(window)
		_invalidate_pace_windows()
	## A catch-up rerun restores the save, so a line written on an earlier pass
	## is discarded with it. The pass that finishes writes the casts that stayed.
	log_spell_cast(kind, at)
	return true


func _serialize_spell_orders() -> Array:
	_ensure_spell_orders()
	var saved: Array = []
	for order in spell_orders:
		saved.append({
			"fills": (order.get("fills", []) as Array).duplicate(),
			"count": int(order.get("count", 1)),
			"repeat": bool(order.get("repeat", false)),
			"armed": bool(order.get("armed", false)),
			"spell_id": str(order.get("spell_id", "")),
			"seconds": int(order.get("seconds", 0)),
			"cast_start": float(order.get("cast_start", 0.0)),
			"cast_end": float(order.get("cast_end", 0.0)),
			"spent": (order.get("spent", []) as Array).duplicate(),
			"rainbow_start": float(order.get("rainbow_start", 0.0)),
		})
	return saved


func _load_spell_orders(data: Dictionary) -> void:
	spell_orders.clear()
	var raw: Variant = data.get("spell_orders", [])
	if raw is Array:
		for entry in raw:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var order: Dictionary = _blank_spell_order()
			var fills_raw: Variant = entry.get("fills", [])
			var fills: Array = ["", "", "", "", ""]
			if fills_raw is Array:
				for i in mini(SpellCatalog.SLOT_COUNT, fills_raw.size()):
					fills[i] = str(fills_raw[i])
			order["fills"] = fills
			order["count"] = maxi(0, int(entry.get("count", 1)))
			order["repeat"] = bool(entry.get("repeat", false))
			order["armed"] = bool(entry.get("armed", false))
			order["spell_id"] = str(entry.get("spell_id", ""))
			order["seconds"] = int(entry.get("seconds", 0))
			order["cast_start"] = float(entry.get("cast_start", 0.0))
			order["cast_end"] = float(entry.get("cast_end", 0.0))
			order["rainbow_start"] = float(entry.get("rainbow_start", 0.0))
			if float(order["rainbow_start"]) <= 0.0 and bool(order["armed"]) and float(order["cast_end"]) > 0.0:
				order["rainbow_start"] = float(order["cast_start"])
			var spent_raw: Variant = entry.get("spent", [])
			var spent: Array = []
			if spent_raw is Array:
				for item_id in spent_raw:
					spent.append(str(item_id))
			order["spent"] = spent
			spell_orders.append(order)
	if spell_orders.size() > 1:
		spell_orders = [_pick_spell_order(spell_orders)]
	_ensure_spell_orders()


## Older saves kept one order per circle. Prefer a running order, then a waiting
## one, then one with squares filled. Spent ingredients stay spent.
func _pick_spell_order(orders: Array[Dictionary]) -> Dictionary:
	var now := Time.get_unix_time_from_system()
	for order in orders:
		if bool(order.get("armed", false)) and float(order.get("cast_end", 0.0)) > now:
			return order
	for order in orders:
		if bool(order.get("armed", false)):
			return order
	for order in orders:
		var fills: Array = order.get("fills", [])
		for item_id in fills:
			if not str(item_id).is_empty():
				return order
	if orders.is_empty():
		return _blank_spell_order()
	return orders[0]


## 2 while the incense spell is running, unless game speed already doubles time.
func spell_move_pace() -> float:
	if not is_in_session():
		return 1.0
	var now := Time.get_unix_time_from_system()
	if not is_equal_approx(Engine.time_scale, 1.0):
		return 1.0
	for entry in spell_active(now):
		if str(entry.get("id", "")) == SpellCatalog.INCENSE:
			return SpellCatalog.MULTIPLIER
	return 1.0


## Keeps spell windows the away sim still needs, the same way circle buffs stay.
func advance_spells(from_time: float, _now: float) -> void:
	var kept: Array[Dictionary] = []
	for buff in spell_buffs:
		if float(buff.get("end", 0.0)) <= from_time:
			continue
		kept.append({
			"id": str(buff.get("id", "")),
			"start": float(buff.get("start", 0.0)),
			"end": float(buff.get("end", 0.0)),
		})
	spell_buffs = kept
	_invalidate_pace_windows()


func _pace_windows() -> Array:
	if _pace_windows_ready:
		return _pace_windows_cache
	var windows: Array = []
	windows.append_array(_circle_windows)
	for buff in spell_buffs:
		var kind := SpellCatalog.buff_kind(str(buff.get("id", "")))
		if kind.is_empty() or kind == "move":
			continue
		windows.append({
			"id": kind,
			"start": float(buff.get("start", 0.0)),
			"end": float(buff.get("end", 0.0)),
		})
	_pace_windows_cache = windows
	_pace_windows_ready = true
	return windows


func _invalidate_pace_windows() -> void:
	_pace_windows_ready = false
	_pace_windows_cache.clear()


func _spell_pace_at(kind: String, at: float) -> float:
	## Ended windows stay until the catch-up prunes them. A job that is still
	## behind must still see a window that a later job has already passed.
	for buff in spell_buffs:
		var end := float(buff.get("end", 0.0))
		if end <= at:
			continue
		if SpellCatalog.buff_kind(str(buff.get("id", ""))) != kind:
			continue
		var start := float(buff.get("start", 0.0))
		if at >= start and at < end:
			return SpellCatalog.MULTIPLIER
	return 1.0


## Drop spell windows that ended before `at`. Call only when every job is at or past `at`.
func prune_spell_buffs_before(at: float) -> void:
	var kept: Array[Dictionary] = []
	for buff in spell_buffs:
		if float(buff.get("end", 0.0)) > at:
			kept.append(buff)
	if kept.size() != spell_buffs.size():
		spell_buffs = kept
		_invalidate_pace_windows()
	_invalidate_pace_windows()


## Rolls any charges that finished between `from_time` and `now`, and keeps
## every buff whose minute overlaps that gap. Removing the circle clears them.
func advance_summoning_circle(from_time: float, now: float) -> void:
	var prev_anchor := circle_anchor
	var prev_sig := _circle_signature(now)
	_circle_windows.clear()
	_invalidate_pace_windows()
	_workshop_ready_stale = true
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
	_invalidate_pace_windows()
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
	var spells := spell_active(now)
	if active.is_empty() and spells.is_empty():
		if _buff_box != null:
			_buff_box.visible = false
		return
	_ensure_buff_banner()
	_buff_box.visible = true
	var total := active.size() + spells.size()
	while _buff_box.get_child_count() > total:
		var extra := _buff_box.get_child(_buff_box.get_child_count() - 1)
		_buff_box.remove_child(extra)
		extra.free()
	while _buff_box.get_child_count() < total:
		_buff_box.add_child(_make_buff_card())
	for i in active.size():
		var card := _buff_box.get_child(i)
		var name_label := card.find_child("Name", true, false) as Label
		var time_label := card.find_child("Time", true, false) as Label
		name_label.text = CircleBuffs.title_of(str(active[i].get("id", "")))
		time_label.text = _buff_clock(float(active[i].get("left", 0.0)))
	for i in spells.size():
		var card := _buff_box.get_child(active.size() + i)
		var name_label := card.find_child("Name", true, false) as Label
		var time_label := card.find_child("Time", true, false) as Label
		name_label.text = SpellCatalog.title_of(str(spells[i].get("id", "")))
		time_label.text = _buff_clock(float(spells[i].get("left", 0.0)))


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


func _serialize_spell_buffs() -> Array:
	var saved: Array = []
	for buff in spell_buffs:
		saved.append({
			"id": str(buff.get("id", "")),
			"start": float(buff.get("start", 0.0)),
			"end": float(buff.get("end", 0.0)),
		})
	return saved


func _load_game_logs(data: Dictionary) -> void:
	game_logs.clear()
	var raw: Variant = data.get("game_logs", [])
	if raw is Array:
		for entry in raw:
			var line := str(entry).strip_edges()
			if not line.is_empty():
				game_logs.append(line)
	while game_logs.size() > GAME_LOG_LIMIT:
		game_logs.remove_at(0)


func _load_spell_buffs(data: Dictionary) -> void:
	spell_buffs.clear()
	var raw: Variant = data.get("spell_buffs", [])
	if raw is Array:
		for entry in raw:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var buff: Dictionary = entry
			var spell_id := str(buff.get("id", ""))
			if SpellCatalog.title_of(spell_id).is_empty():
				continue
			spell_buffs.append({
				"id": spell_id,
				"start": float(buff.get("start", 0.0)),
				"end": float(buff.get("end", 0.0)),
			})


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


## --- Saving and save slots ---------------------------------------------------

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


func is_in_session() -> bool:
	return _in_session and not active_slot_id.is_empty()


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
	_bag_counts_ready = false
	_workshop_full_scan = true
	_craft_assignments_ready = false
	_preload_character_textures()
	refresh_challenges()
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
	tutorial_step = Tutorial.FIRST_STEP
	ensure_bag_initialized()
	_seed_starter_items_if_empty()
	_purge_legacy_bag_filler()
	_preload_character_textures()
	_in_session = true
	_autosave_elapsed = 0.0
	_index_upsert_active()
	save()
	return active_slot_id


## Settings' Restart: deletes the slot being played (and the pre-slot save.json
## it came from, or the next launch would migrate it back) and leaves the
## session with fresh state. Boot then sends the player to character creation.
func delete_active_save() -> void:
	if active_slot_id.is_empty():
		return
	var slot_path := _slot_path(active_slot_id)
	if FileAccess.file_exists(slot_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_path))
	if active_slot_id == "slot_legacy" and FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	for i in range(_slot_index.size() - 1, -1, -1):
		if str(_slot_index[i].get("id", "")) == active_slot_id:
			_slot_index.remove_at(i)
	_write_slot_index()
	active_slot_id = ""
	_in_session = false
	_save_pending = false
	_reset_game_data()


## Coalesces the many save() calls a long catch-up makes into one write.
func begin_save_batch() -> void:
	_save_batch_depth += 1


func end_save_batch() -> void:
	_save_batch_depth = maxi(0, _save_batch_depth - 1)
	if _save_batch_depth == 0 and _save_pending:
		_save_pending = false
		save()


func save() -> void:
	if _catchup_active or _save_batch_depth > 0:
		_save_pending = true
		return
	_save_queued = false
	var data := save_payload()
	if active_slot_id.is_empty():
		return
	_write_json_file(_slot_path(active_slot_id), JSON.stringify(data, "\t"))
	_index_upsert_active()


## Current progress, without writing the slot. Catch-up reruns restore this.
func save_payload() -> Dictionary:
	return {
		"player_name": player_name,
		"player_appearance": player_appearance,
		"character_customization": character_customization,
		"gold": gold,
		"renown_xp": renown_xp,
		"xp_curve": RenownLevels.CURVE_VERSION,
		"boon_levels": boon_levels.duplicate(),
		"boon_xp": boon_xp.duplicate(),
		"boon_statue": boon_statue.duplicate(),
		"pet_id": pet_id,
		"owned_pets": owned_pets.duplicate(true),
		"completed_level_ids": completed_level_ids,
		"bag_slots": _serialize_bag_slots(),
		"discovered_plants": discovered_plants.duplicate(),
		"discovered_stones": discovered_stones.duplicate(),
		"discovered_recipes": discovered_recipes.duplicate(),
		"placed_decor": _serialize_placed_decor(),
		"starter_trees_placed": starter_trees_placed,
		"home_house_feet": [] if home_house_feet == Vector2.INF else [home_house_feet.x, home_house_feet.y],
		"tutorial_step": tutorial_step,
		"tutorial_queue": tutorial_queue.duplicate(),
		"hotbar_buttons": hotbar_buttons.duplicate(),
		"foraging_active": foraging_active,
		"farm_active": farm_active,
		"farm_plots": farm_plots.duplicate(true),
		"farm_plot_count": get_farm_plot_count(),
		"farm_plot_cells": farm_plot_cells.duplicate(),
		"farm_assignments": farm_assignments.duplicate(),
		"farm_seed_checks": farm_seed_checks.duplicate(),
		"farm_priority_random": farm_priority_random,
		"farm_seed_order": farm_seed_order.duplicate(),
		"forage_level": forage_level,
		"mining_active": mining_active,
		"mine_level": mine_level,
		"forage_slot_count": job_slot_owned_count("foraging"),
		"mining_slot_count": job_slot_owned_count("mining"),
		"farm_slot_count": job_slot_owned_count("farm"),
		"workshop_slot_count": job_slot_owned_count("workshop"),
		"challenge_index": challenge_index,
		"challenge_progress": challenge_progress,
		"challenge_kind": str(ChallengeCatalog.challenge_at(challenge_index).get("kind", "")),
		"challenge_item": str(ChallengeCatalog.challenge_at(challenge_index).get("item", "")),
		"challenge_points": challenge_points,
		"challenge_benefits": challenge_benefits.duplicate(),
		"challenge_renown_carry": challenge_renown_carry,
		"challenge_boon_carry": challenge_boon_carry,
		"challenge_skill_carry": challenge_skill_carry,
		"shop_active": shop_active,
		"shop_tables": shop_tables.duplicate(true),
		"shop_assignments": shop_assignments.duplicate(),
		"shop_table_count": get_shop_table_count(),
		"shop_cells": shop_cells.duplicate(),
		"shop_table_tiers": shop_table_tiers.duplicate(),
		"shop_sale_levels": shop_sale_levels.duplicate(),
		"shop_renown_levels": shop_renown_levels.duplicate(),
		"shop_renown_carry": shop_renown_carry,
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
		"craft_boards": craft_boards.duplicate(true),
		"workshop_speed_levels": workshop_speed_levels.duplicate(true),
		"craft_recipe_discovery": true,
		"recipe_tables": _serialize_recipe_tables(),
		"drying_table_count": drying_table_count,
		"drying_cells": drying_cells.duplicate(),
		"workshop_grid_rows": WorkshopCatalog.GRID_ROWS,
		"drying_gifted": drying_gifted,
		"tincture_table_count": tincture_table_count,
		"tincture_cells": tincture_cells.duplicate(),
		"tincture_gifted": tincture_gifted,
		"candle_table_count": candle_table_count,
		"candle_cells": candle_cells.duplicate(),
		"candle_gifted": candle_gifted,
		"workshop_tasks": workshop_tasks.duplicate(true),
		"idle_sim_at": idle_sim_at,
		"circle_anchor": circle_anchor,
		"circle_rolled": circle_rolled,
		"circle_buffs": _serialize_circle_buffs(),
		"spell_buffs": _serialize_spell_buffs(),
		"spell_orders": _serialize_spell_orders(),
		"forage_sim_cursor": forage_sim_cursor,
		"forage_sim_cursors": forage_sim_cursors.duplicate(),
		"mine_sim_cursor": mine_sim_cursor,
		"mine_sim_cursors": mine_sim_cursors.duplicate(),
		"farm_sim_cursor": farm_sim_cursor,
		"shop_sim_cursor": shop_sim_cursor,
		"workshop_sim_cursor": workshop_sim_cursor,
		"apiary_active": apiary_active,
		"apiary_hives": apiary_hives.duplicate(true),
		"ranch_animal_cells": ranch_animal_cells.duplicate(),
		"ranch_cell_cols": RanchCatalog.COLS,
		"apiary_sim_cursor": apiary_sim_cursor,
		"away_report": away_report.duplicate(true),
		"pending_level_ups": pending_level_ups.duplicate(true),
		"wolf_chase_endless_best_distance": wolf_chase_endless_best_distance,
		"broom_endless_best_obstacles": broom_endless_best_obstacles,
		"broom_endless_best_distance": broom_endless_best_distance,
		"witchy_wings_endless_best_distance": witchy_wings_endless_best_distance,
		"potion_pipes_best_level": potion_pipes_best_level,
		"potion_pipes_best_score": potion_pipes_best_score,
		"jelly_blobs_best_score": jelly_blobs_best_score,
		"magic_pop_best_score": magic_pop_best_score,
		"wish_maker_best_score": wish_maker_best_score,
		"spell_seeker_best_scores": spell_seeker_best_scores.duplicate(),
		"spell_seeker_last_factor": spell_seeker_last_factor,
		"everything_free": everything_free,
		"show_fps": show_fps,
		"game_logs": game_logs.duplicate(),
	}


func _apply_save_data(data: Dictionary) -> void:
	_discoveries_live = false
	player_name = str(data.get("player_name", ""))
	player_appearance = str(data.get("player_appearance", "default"))
	character_customization = CharacterAppearance.from_dict(
		data.get("character_customization", {})
	).to_dict()
	gold = int(data.get("gold", 0))
	var saved_renown := int(data.get("renown_xp", 0))
	var curve_version := int(data.get("xp_curve", 1))
	if curve_version < RenownLevels.CURVE_VERSION:
		saved_renown = RenownLevels.remap_saved_xp(saved_renown, curve_version)
	renown_xp = clampi(saved_renown, 0, RenownLevels.max_xp())
	_load_boons(data)
	_renown_level_cached = -1
	everything_free = bool(data.get("everything_free", false))
	show_fps = bool(data.get("show_fps", true))
	_load_game_logs(data)
	_load_owned_pets(data)
	completed_level_ids.assign(data.get("completed_level_ids", []))
	wolf_chase_endless_best_distance = int(data.get("wolf_chase_endless_best_distance", 0))
	broom_endless_best_obstacles = int(data.get("broom_endless_best_obstacles", 0))
	broom_endless_best_distance = int(data.get("broom_endless_best_distance", 0))
	witchy_wings_endless_best_distance = int(data.get("witchy_wings_endless_best_distance", 0))
	potion_pipes_best_level = int(data.get("potion_pipes_best_level", 0))
	potion_pipes_best_score = int(data.get("potion_pipes_best_score", 0))
	jelly_blobs_best_score = int(data.get("jelly_blobs_best_score", 0))
	magic_pop_best_score = int(data.get("magic_pop_best_score", 0))
	wish_maker_best_score = int(data.get("wish_maker_best_score", 0))
	var saved_spell_scores: Variant = data.get("spell_seeker_best_scores", {})
	spell_seeker_best_scores = saved_spell_scores if typeof(saved_spell_scores) == TYPE_DICTIONARY else {}
	spell_seeker_last_factor = int(data.get("spell_seeker_last_factor", 0))
	_load_bag_slots(data.get("bag_slots", []))
	_load_placed_decor(data.get("placed_decor", []))
	starter_trees_placed = bool(data.get("starter_trees_placed", false))
	home_house_feet = Vector2.INF
	var house_raw: Variant = data.get("home_house_feet", [])
	if house_raw is Array and (house_raw as Array).size() == 2:
		home_house_feet = Vector2(float(house_raw[0]), float(house_raw[1]))
	tutorial_step = str(data.get("tutorial_step", ""))
	if tutorial_step == "requests":
		tutorial_step = Tutorial.CHALLENGES
	if Tutorial.track_of(tutorial_step).is_empty():
		tutorial_step = ""
	tutorial_queue.clear()
	var queue_raw: Variant = data.get("tutorial_queue", [])
	if queue_raw is Array:
		for track in queue_raw:
			var track_id := str(track)
			if track_id == "requests":
				track_id = Tutorial.CHALLENGES
			if Tutorial.TRACKS.has(track_id):
				tutorial_queue.append(track_id)
	hotbar_buttons.clear()
	var hotbar_raw: Variant = data.get("hotbar_buttons", [])
	if hotbar_raw is Array:
		for id in hotbar_raw:
			var button_id := str(id)
			if button_id == "requests":
				button_id = "challenges"
			hotbar_buttons.append(button_id)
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
	farm_plot_cells.clear()
	var cells_raw: Variant = data.get("farm_plot_cells", [])
	if cells_raw is Array:
		for cell in cells_raw:
			farm_plot_cells.append(int(cell))
	_repair_farm_cells()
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
	challenge_index = clampi(int(data.get("challenge_index", 0)), 0, ChallengeCatalog.COUNT)
	challenge_progress = maxi(0, int(data.get("challenge_progress", 0)))
	_reconcile_challenge_progress(data)
	challenge_points = maxi(0, int(data.get("challenge_points", 0)))
	challenge_benefits.clear()
	var benefits_raw: Variant = data.get("challenge_benefits", {})
	if benefits_raw is Dictionary:
		for key in benefits_raw:
			challenge_benefits[str(key)] = clampi(int(benefits_raw[key]), 0, ChallengeCatalog.BENEFIT_CAP)
	challenge_renown_carry = maxf(0.0, float(data.get("challenge_renown_carry", 0.0)))
	challenge_boon_carry = maxf(0.0, float(data.get("challenge_boon_carry", 0.0)))
	challenge_skill_carry = maxf(0.0, float(data.get("challenge_skill_carry", 0.0)))
	shop_active = bool(data.get("shop_active", false))
	shop_tables.clear()
	shop_table_tiers.clear()
	shop_sale_levels.clear()
	shop_renown_levels.clear()
	shop_renown_carry = 0.0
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
	_load_spell_buffs(data)
	_invalidate_pace_windows()
	_load_spell_orders(data)
	forage_sim_cursor = float(data.get("forage_sim_cursor", idle_sim_at))
	forage_sim_cursors.clear()
	var forage_cursors_raw: Variant = data.get("forage_sim_cursors", {})
	if forage_cursors_raw is Dictionary:
		for uid in forage_cursors_raw:
			forage_sim_cursors[str(uid)] = float(forage_cursors_raw[uid])
	mine_sim_cursor = float(data.get("mine_sim_cursor", idle_sim_at))
	mine_sim_cursors.clear()
	var mine_cursors_raw: Variant = data.get("mine_sim_cursors", {})
	if mine_cursors_raw is Dictionary:
		for uid in mine_cursors_raw:
			mine_sim_cursors[str(uid)] = float(mine_cursors_raw[uid])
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
	candle_checks.clear()
	_load_craft_assignments(data, "candle_assignments", candle_assignments, WorkshopCatalog.CANDLE_TABLE_COUNT, "candle")
	var candle_checks_raw: Variant = data.get("candle_checks", [])
	if candle_checks_raw is Array:
		for id in candle_checks_raw:
			var recipe := _normalize_candle_id(str(id))
			if not recipe.is_empty() and recipe not in candle_checks:
				candle_checks.append(recipe)
	candle_priority_random = bool(data.get("candle_priority_random", false))
	candle_order.clear()
	var candle_order_raw: Variant = data.get("candle_order", [])
	if candle_order_raw is Array:
		for id in candle_order_raw:
			var recipe := _normalize_candle_id(str(id))
			if not recipe.is_empty() and recipe not in candle_order:
				candle_order.append(recipe)
	candle_slots.clear()
	var candle_slots_raw: Variant = data.get("candle_slots", [])
	if candle_slots_raw is Array:
		for slot in candle_slots_raw:
			candle_slots.append(slot.duplicate() if slot is Dictionary else {})
	_load_recipe_tables(data)
	_ensure_candle_slots()
	_migrate_workshop_tables(data)
	workshop_tasks.clear()
	_workshop_queued.clear()
	var tasks_raw: Variant = data.get("workshop_tasks", [])
	if tasks_raw is Array:
		for entry in tasks_raw:
			if entry is Dictionary:
				workshop_tasks.append({
					"action": str((entry as Dictionary).get("action", "")),
					"kind": str((entry as Dictionary).get("kind", "")),
					"slot": int((entry as Dictionary).get("slot", -1)),
				})
	refresh_workshop_tasks()
	workshop_sim_cursor = float(data.get("workshop_sim_cursor", idle_sim_at))
	apiary_active = bool(data.get("apiary_active", false))
	_load_ranch(data)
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
	_migrate_job_slots(data)
	_migrate_shop_table_count(data)
	_migrate_shop_cells(data)
	_load_shop_table_tiers(data)
	_load_shop_table_upgrades(data)
	_release_locked_work(false)
	_load_craft_boards(data)
	_load_workshop_speed_levels(data)
	_load_discoveries(data)


func _fills_blank(fills: Array) -> bool:
	for item_id in fills:
		if not str(item_id).is_empty():
			return false
	return true


func _load_craft_boards(data: Dictionary) -> void:
	craft_boards.clear()
	var raw: Variant = data.get("craft_boards", {})
	if raw is Dictionary:
		for key in raw:
			var entry: Variant = raw[key]
			if entry is Dictionary:
				craft_boards[str(key)] = (entry as Dictionary).duplicate(true)
	_migrate_craft_board_items()
	## Older saves only stored the chosen recipe. Put those ingredients in the squares.
	## A board that already has squares keeps them, even when the recipe no longer matches.
	for kind in WorkshopStations.all_kinds():
		var count := drying_slot_count() if kind == "dry" else get_workshop_table_count(kind)
		for slot in count:
			var board := get_craft_board(kind, slot)
			var fills: Array = board.get("fills", [])
			var product := str(board.get("product", ""))
			if not product.is_empty() and not WorkshopRecipes.fills_match(kind, product, fills):
				board["product"] = ""
				product = ""
			if not product.is_empty():
				continue
			if not _fills_blank(fills):
				continue
			var assigned := get_craft_assignment(kind, slot)
			if assigned.is_empty():
				continue
			product = assigned
			if kind == "dry":
				product = WorkshopCatalog.dried_id(assigned)
			elif kind == "tincture":
				product = DyeCatalog.output_id(assigned)
			board["product"] = product
			board["fills"] = WorkshopRecipes.fills_for_recipe(kind, product)
			board["armed"] = false


func _load_workshop_speed_levels(data: Dictionary) -> void:
	workshop_speed_levels.clear()
	var raw: Variant = data.get("workshop_speed_levels", {})
	if raw is Dictionary:
		for key in raw:
			var level := maxi(0, int(raw[key]))
			if level > 0:
				workshop_speed_levels[str(key)] = level
	var kept: Dictionary = {}
	for key in workshop_speed_levels:
		var parts := str(key).split("|")
		if parts.size() != 2:
			continue
		var kind := parts[0]
		var table := int(parts[1])
		if table < 0 or table >= get_workshop_table_count(kind):
			continue
		kept[str(key)] = workshop_speed_levels[key]
	workshop_speed_levels = kept


func _load_discoveries(data: Dictionary) -> void:
	_read_discovered(data, "discovered_plants", discovered_plants, "plant")
	_read_discovered(data, "discovered_stones", discovered_stones, "stone")
	_read_discovered(data, "discovered_recipes", discovered_recipes, "recipe")
	## Recipes are learned by making them. Older saves listed a recipe once the item was held.
	if not bool(data.get("craft_recipe_discovery", false)):
		discovered_recipes.clear()
	_rebuild_discovery_sets()
	for slot in bag_slots:
		_remember_discovery(str(slot.get("item_id", "")))
	for table in shop_tables:
		_remember_discovery(str(table.get("item_id", "")))
	_discoveries_live = true


func _read_discovered(data: Dictionary, key: String, into: Array[String], kind: String) -> void:
	into.clear()
	var raw: Variant = data.get(key, [])
	if raw is Array:
		for id in raw:
			var item_id := OutdatedItems.migrated_id(str(id))
			if item_id.is_empty():
				continue
			if FieldGuide.kind_of(item_id) == kind and item_id not in into:
				into.append(item_id)


func _note_discovery(item_id: String) -> void:
	if not _discoveries_live:
		return
	_remember_discovery(item_id)


func _remember_discovery(item_id: String) -> void:
	var kind := str(_item_kinds.get(item_id, ""))
	if kind.is_empty() and not _item_kinds.has(item_id):
		kind = FieldGuide.kind_of(item_id)
		_item_kinds[item_id] = kind
	match kind:
		"plant":
			if not _discovered_plants.has(item_id):
				_discovered_plants[item_id] = true
				discovered_plants.append(item_id)
		"stone":
			if not _discovered_stones.has(item_id):
				_discovered_stones[item_id] = true
				discovered_stones.append(item_id)
		"recipe":
			pass


func _rebuild_discovery_sets() -> void:
	_discovered_plants.clear()
	_discovered_stones.clear()
	_discovered_recipes.clear()
	for item_id in discovered_plants:
		_discovered_plants[item_id] = true
	for item_id in discovered_stones:
		_discovered_stones[item_id] = true
	for item_id in discovered_recipes:
		_discovered_recipes[item_id] = true


func _reset_game_data() -> void:
	player_name = ""
	player_appearance = "default"
	character_customization = {}
	gold = 0
	renown_xp = 0
	boon_levels = [0, 0, 0, 0, 0, 0]
	boon_xp = [0, 0, 0, 0, 0, 0]
	boon_statue = [0, 0, 0, 0, 0, 0]
	_renown_level_cached = -1
	pet_id = ""
	owned_pets.clear()
	completed_level_ids.clear()
	bag_slots.clear()
	discovered_plants.clear()
	discovered_stones.clear()
	discovered_recipes.clear()
	_discovered_plants.clear()
	_discovered_stones.clear()
	_discovered_recipes.clear()
	_discoveries_live = true
	placed_decor.clear()
	starter_trees_placed = false
	home_house_feet = Vector2.INF
	tutorial_step = ""
	tutorial_queue.clear()
	hotbar_buttons.clear()
	foraging_active = false
	farm_active = false
	farm_plots.clear()
	farm_assignments.clear()
	farm_plot_count = FarmCatalog.START_PLOTS
	farm_plot_cells.clear()
	farm_seed_checks.clear()
	farm_priority_random = false
	farm_seed_order.clear()
	forage_level = ForageCatalog.DEFAULT_LEVEL
	mining_active = false
	mine_level = MineCatalog.DEFAULT_LEVEL
	forage_slot_count = 1
	mining_slot_count = 1
	farm_slot_count = 1
	workshop_slot_count = 1
	challenge_index = 0
	challenge_progress = 0
	challenge_points = 0
	challenge_benefits.clear()
	challenge_renown_carry = 0.0
	challenge_boon_carry = 0.0
	challenge_skill_carry = 0.0
	shop_active = false
	shop_tables.clear()
	shop_assignments.clear()
	shop_table_count = ItemShopCatalog.START_TABLES
	shop_cells.clear()
	shop_table_tiers.clear()
	shop_sale_levels.clear()
	shop_renown_levels.clear()
	shop_renown_carry = 0.0
	_repair_shop_cells()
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
	craft_boards.clear()
	workshop_speed_levels.clear()
	candle_priority_random = false
	candle_order.clear()
	candle_slots.clear()
	recipe_tables.clear()
	drying_table_count = 0
	drying_cells.clear()
	drying_gifted = false
	tincture_table_count = 0
	tincture_cells.clear()
	tincture_gifted = false
	candle_table_count = 0
	candle_cells.clear()
	candle_gifted = false
	workshop_tasks.clear()
	_workshop_queued.clear()
	_workshop_start_seen.clear()
	_workshop_full_scan = true
	_workshop_dirty.clear()
	_workshop_waiters.clear()
	_workshop_waiter_need.clear()
	_workshop_ready_at.clear()
	_workshop_ready_order.clear()
	_workshop_collect_scan.clear()
	_workshop_start_scan.clear()
	_workshop_refresh_at = -1.0
	_workshop_can_start.clear()
	_workshop_ready_stale = true
	_craft_assignments_ready = false
	_bag_counts.clear()
	_bag_counts_ready = false
	_catchup_active = false
	idle_sim_at = 0.0
	circle_anchor = 0.0
	circle_rolled = 0
	circle_buffs.clear()
	circle_forced_buff = ""
	_circle_windows.clear()
	spell_buffs.clear()
	spell_orders.clear()
	Engine.time_scale = 1.0
	if _buff_box != null:
		_buff_box.visible = false
	forage_sim_cursor = 0.0
	forage_sim_cursors.clear()
	mine_sim_cursor = 0.0
	mine_sim_cursors.clear()
	farm_sim_cursor = 0.0
	shop_sim_cursor = 0.0
	workshop_sim_cursor = 0.0
	apiary_active = false
	apiary_hives.clear()
	ranch_animal_cells.clear()
	ranch_cell_cols = 0
	_ranch_seeded = false
	apiary_sim_cursor = 0.0
	away_report = {}
	pending_level_ups.clear()
	_live_jobs.clear()
	current_level = null
	wolf_chase_endless_best_distance = 0
	broom_endless_best_obstacles = 0
	broom_endless_best_distance = 0
	witchy_wings_endless_best_distance = 0
	potion_pipes_best_level = 0
	potion_pipes_best_score = 0
	jelly_blobs_best_score = 0
	magic_pop_best_score = 0
	wish_maker_best_score = 0
	spell_seeker_best_scores.clear()
	spell_seeker_last_factor = 0
	everything_free = false
	show_fps = true
	game_logs.clear()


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


## --- Save migrations (old saves) ---------------------------------------------

func _purge_legacy_bag_filler() -> void:
	## Drop old placeholder wood/stone stacks from early satchel seeds.
	ensure_bag_initialized()
	for i in bag_slots.size():
		var slot := bag_slots[i]
		var item_id := str(slot.get("item_id", ""))
		if item_id == "wood" or item_id == "stone":
			bag_slots[i] = _empty_slot()
	_bag_counts_ready = false


func _migrate_workshop_tables(data: Dictionary) -> void:
	if data.has("drying_table_count"):
		drying_table_count = int(data.get("drying_table_count", 0))
		tincture_table_count = int(data.get("tincture_table_count", 0))
		candle_table_count = int(data.get("candle_table_count", 0))
		drying_gifted = bool(data.get("drying_gifted", false))
		tincture_gifted = bool(data.get("tincture_gifted", false))
		candle_gifted = bool(data.get("candle_gifted", false))
		_load_cell_list(data, "drying_cells", drying_cells)
		_load_cell_list(data, "tincture_cells", tincture_cells)
		_load_cell_list(data, "candle_cells", candle_cells)
	else:
		drying_table_count = mini(4, int(drying_slots.size() / float(WorkshopCatalog.SLOTS_PER_TABLE)))
		tincture_table_count = mini(4, tincture_slots.size())
		candle_table_count = mini(4, candle_slots.size())
		var jars := _recipe_table("jar")
		jars.count = mini(4, jars.slots.size())
		for kind in WorkshopStations.all_kinds():
			var keep := 1 if workshop_station_unlocked(kind) else 0
			_shrink_workshop_station(kind, keep)
			_set_workshop_gifted(kind, workshop_station_unlocked(kind))
	_migrate_workshop_grid(data)
	_fit_workshop_to_grid()
	_repair_workshop_cells()
	_gift_workshop_tables(false)
	_split_jar_table()
	_migrate_base_chains()
	_migrate_outdated_items()


## Plain necklaces from before base chains keep their metal and become chains.
func _migrate_base_chains() -> void:
	for i in bag_slots.size():
		bag_slots[i]["item_id"] = JewelryCatalog.migrated_id(str(bag_slots[i].get("item_id", "")))
	_bag_counts_ready = false
	for i in shop_tables.size():
		var stocked := str(shop_tables[i].get("item_id", ""))
		if not stocked.is_empty():
			shop_tables[i]["item_id"] = JewelryCatalog.migrated_id(stocked)
	for i in shop_assignments.size():
		shop_assignments[i] = JewelryCatalog.migrated_id(shop_assignments[i])
	for i in shop_item_checks.size():
		shop_item_checks[i] = JewelryCatalog.migrated_id(shop_item_checks[i])
	for i in shop_item_order.size():
		shop_item_order[i] = JewelryCatalog.migrated_id(shop_item_order[i])
	var smelt := _recipe_table("smelt")
	for i in smelt.assignments.size():
		smelt.assignments[i] = JewelryCatalog.migrated_id(str(smelt.assignments[i]))
	for i in smelt.slots.size():
		if not (smelt.slots[i] is Dictionary):
			continue
		var recipe := str(smelt.slots[i].get("recipe", ""))
		if recipe.is_empty():
			continue
		smelt.slots[i]["recipe"] = JewelryCatalog.migrated_id(recipe)


## Converts leftover teas, elemental oils, dandelion incense, rainbow candles,
## and flavored honey into the closest current item.
func _migrate_outdated_items() -> void:
	ensure_bag_initialized()
	var totals := {}
	for i in bag_slots.size():
		var item_id := str(bag_slots[i].get("item_id", ""))
		var quantity := int(bag_slots[i].get("quantity", 0))
		bag_slots[i] = _empty_slot()
		if item_id.is_empty() or quantity <= 0:
			continue
		var kept := OutdatedItems.migrated_id(item_id)
		if kept.is_empty():
			continue
		totals[kept] = int(totals.get(kept, 0)) + quantity
	for item_id in totals:
		_put_in_bag(str(item_id), int(totals[item_id]))
	_bag_counts_ready = false
	for i in shop_tables.size():
		var stocked := str(shop_tables[i].get("item_id", ""))
		if not stocked.is_empty():
			shop_tables[i]["item_id"] = OutdatedItems.migrated_id(stocked)
	for i in shop_assignments.size():
		shop_assignments[i] = OutdatedItems.migrated_id(shop_assignments[i])
	for i in shop_item_checks.size():
		shop_item_checks[i] = OutdatedItems.migrated_id(shop_item_checks[i])
	for i in shop_item_order.size():
		shop_item_order[i] = OutdatedItems.migrated_id(shop_item_order[i])
	for key in craft_boards:
		var board: Variant = craft_boards[key]
		if not (board is Dictionary):
			continue
		board["product"] = OutdatedItems.migrated_id(str(board.get("product", "")))
		var fills: Variant = board.get("fills", [])
		if fills is Array:
			for i in fills.size():
				fills[i] = OutdatedItems.migrated_id(str(fills[i]))
	for kind in WorkshopStations.all_kinds():
		var list := _assignment_list(kind)
		for i in list.size():
			list[i] = OutdatedItems.migrated_id(str(list[i]))
	_migrate_discovered_recipes()


func _migrate_craft_board_items() -> void:
	for key in craft_boards:
		var board: Variant = craft_boards[key]
		if not (board is Dictionary):
			continue
		board["product"] = OutdatedItems.migrated_id(str(board.get("product", "")))
		var fills: Variant = board.get("fills", [])
		if fills is Array:
			for i in fills.size():
				fills[i] = OutdatedItems.migrated_id(str(fills[i]))


func _migrate_discovered_recipes() -> void:
	var kept: Array[String] = []
	for recipe_id in discovered_recipes:
		var migrated := OutdatedItems.migrated_id(recipe_id)
		if migrated.is_empty() or migrated in kept:
			continue
		if FieldGuide.kind_of(migrated) == "recipe":
			kept.append(migrated)
	discovered_recipes = kept
	_rebuild_discovery_sets()


## The old floor was 4 columns by 3 rows. Cells count down a column, so a wider
## grid would slide saved tables unless each one is mapped back to its column
## and row. Saves written after this change store `workshop_grid_rows`.
func _migrate_workshop_grid(data: Dictionary) -> void:
	var old_rows := int(data.get("workshop_grid_rows", 3))
	if old_rows == WorkshopCatalog.GRID_ROWS or old_rows <= 0:
		return
	for kind in WorkshopStations.all_kinds():
		var cells := _workshop_cells_of(kind)
		for i in cells.size():
			var cell := int(cells[i])
			if cell < 0:
				continue
			var col := floori(float(cell) / float(old_rows))
			var row := cell % old_rows
			if row >= WorkshopCatalog.GRID_ROWS:
				cells[i] = -1
				continue
			cells[i] = col * WorkshopCatalog.GRID_ROWS + row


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
				_put_in_bag(refund_id, 1)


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
## fit stays built so the goods are not lost. Saves that already stored a
## count keep that count, including the old start of 2.
func _migrate_shop_table_count(data: Dictionary) -> void:
	if data.has("shop_table_count"):
		shop_table_count = int(data.get("shop_table_count", ItemShopCatalog.LEGACY_START_TABLES))
		shop_table_count = get_shop_table_count()
		return
	begin_save_batch()
	_shrink_shop_tables(ItemShopCatalog.LEGACY_START_TABLES)
	end_save_batch()


## Places each table on the 6×8 floor. Older saves kept the 4×6 slot order.
func _migrate_shop_cells(data: Dictionary) -> void:
	shop_cells.clear()
	var raw: Variant = data.get("shop_cells", [])
	if raw is Array and not (raw as Array).is_empty():
		for cell in raw:
			shop_cells.append(int(cell))
	else:
		for i in get_shop_table_count():
			shop_cells.append(ItemShopCatalog.legacy_cell(i))
	_repair_shop_cells()


func _repair_shop_cells() -> void:
	var count := get_shop_table_count()
	while shop_tables.size() < count:
		shop_tables.append({})
	while shop_assignments.size() < count:
		shop_assignments.append("")
	if shop_tables.size() > count:
		shop_tables.resize(count)
	if shop_assignments.size() > count:
		shop_assignments.resize(count)
	while shop_table_tiers.size() < count:
		shop_table_tiers.append(0)
	if shop_table_tiers.size() > count:
		shop_table_tiers.resize(count)
	for i in shop_table_tiers.size():
		shop_table_tiers[i] = ItemShopCatalog.clamp_tier(shop_table_tiers[i])
	while shop_sale_levels.size() < count:
		shop_sale_levels.append(0)
	if shop_sale_levels.size() > count:
		shop_sale_levels.resize(count)
	while shop_renown_levels.size() < count:
		shop_renown_levels.append(0)
	if shop_renown_levels.size() > count:
		shop_renown_levels.resize(count)
	for i in shop_sale_levels.size():
		shop_sale_levels[i] = ItemShopCatalog.clamp_table_upgrade_level(shop_sale_levels[i])
	for i in shop_renown_levels.size():
		shop_renown_levels[i] = ItemShopCatalog.clamp_table_upgrade_level(shop_renown_levels[i])
	var used := {}
	while shop_cells.size() < count:
		shop_cells.append(-1)
	if shop_cells.size() > count:
		shop_cells.resize(count)
	for i in count:
		var cell := int(shop_cells[i])
		if cell < 0 or cell >= ItemShopCatalog.GRID_COUNT or used.has(cell):
			cell = _first_free_shop_cell_in(used)
		shop_cells[i] = cell
		if cell >= 0:
			used[cell] = true


func _load_shop_table_tiers(data: Dictionary) -> void:
	shop_table_tiers.clear()
	var raw: Variant = data.get("shop_table_tiers", [])
	if raw is Array:
		for tier in raw:
			shop_table_tiers.append(ItemShopCatalog.clamp_tier(int(tier)))
	_repair_shop_cells()


func _load_shop_table_upgrades(data: Dictionary) -> void:
	shop_sale_levels.clear()
	shop_renown_levels.clear()
	var sale_raw: Variant = data.get("shop_sale_levels", [])
	if sale_raw is Array:
		for level in sale_raw:
			shop_sale_levels.append(ItemShopCatalog.clamp_table_upgrade_level(int(level)))
	var renown_raw: Variant = data.get("shop_renown_levels", [])
	if renown_raw is Array:
		for level in renown_raw:
			shop_renown_levels.append(ItemShopCatalog.clamp_table_upgrade_level(int(level)))
	shop_renown_carry = clampf(float(data.get("shop_renown_carry", 0.0)), 0.0, 0.999999)
	_repair_shop_cells()


func _place_shop_tables_in_order() -> void:
	shop_cells.clear()
	var used := {}
	for i in get_shop_table_count():
		var cell := _first_free_shop_cell_in(used)
		shop_cells.append(cell)
		if cell >= 0:
			used[cell] = true


func _first_free_shop_cell() -> int:
	var used := {}
	for cell in shop_cells:
		used[int(cell)] = true
	return _first_free_shop_cell_in(used)


func _first_free_shop_cell_in(used: Dictionary) -> int:
	for i in ItemShopCatalog.GRID_COUNT:
		if not used.has(i):
			return i
	return -1


func _shop_table_at(cell: int) -> int:
	for i in shop_cells.size():
		if int(shop_cells[i]) == cell:
			return i
	return -1


## Occupied shop cells, for path checks.
func shop_occupied_cells() -> Dictionary:
	_repair_shop_cells()
	var used := {}
	for cell in shop_cells:
		if int(cell) >= 0:
			used[int(cell)] = true
	return used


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
