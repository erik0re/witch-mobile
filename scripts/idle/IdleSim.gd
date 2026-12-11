class_name IdleSim
extends RefCounted
## Background simulation of pet jobs (foraging, farming, shop restocking +
## selling, workshop drying) for time the job's screen isn't showing it — while the player is
## elsewhere in the game or the app is closed. GameState calls advance() about
## once a second; offline time is capped at OFFLINE_CAP_SECONDS.
##
## Each job keeps a cursor (unix seconds) for when its pet is next free, so a
## task longer than one tick finishes on a later tick. While a job's screen is
## open (GameState.is_job_live) the screen does the work and the cursor follows
## the clock.
##
## Throughput mirrors the live screens: walk times below are rough averages of
## how long the visible pet spends walking per task. The job pet's level
## bonuses apply (PetLevels): shop level shortens walks, farming level shortens
## harvests, and foraging level (a wider radius reaches more of each path)
## shortens the walk per foraged item.

const OFFLINE_CAP_SECONDS := 12.0 * 3600.0
const FORAGE_WALK_SECONDS_PER_ITEM := 1.7
const FARM_WALK_SECONDS := 1.0
const FARM_STEP_SECONDS := 0.6
const SHOP_RESTOCK_SECONDS := 2.0
const WORKSHOP_ACTION_SECONDS := 1.2
const JOB_FORAGING := "foraging"
const JOB_FARM := "farm"
const JOB_SHOP := "shop"
const JOB_CRAFTING := "crafting"
const JOB_BEEKEEPING := "beekeeping"
const APIARY_WALK_SECONDS := 0.6

static var _rng := RandomNumberGenerator.new()
static var _rng_ready := false


## `report` (or null) collects { gold, sold, items: { item_id: count } }.
static func advance(gs: Node, now: float, report: Variant) -> void:
	if not _rng_ready:
		_rng.randomize()
		_rng_ready = true
	var oldest := now - OFFLINE_CAP_SECONDS

	if gs.is_job_live(JOB_FORAGING) or not gs.is_foraging_active():
		gs.forage_sim_cursor = now
	else:
		gs.forage_sim_cursor = _sim_forage(gs, maxf(gs.forage_sim_cursor, oldest), now, report)

	if gs.is_job_live(JOB_FARM) or not gs.is_farm_active():
		gs.farm_sim_cursor = now
	else:
		gs.farm_sim_cursor = _sim_farm(gs, maxf(gs.farm_sim_cursor, oldest), now, report)

	var restock: bool = gs.is_shop_active() and not gs.is_job_live(JOB_SHOP)
	gs.shop_sim_cursor = _sim_shop(gs, maxf(gs.shop_sim_cursor, oldest), now, restock, report)

	if gs.is_job_live(JOB_CRAFTING) or not gs.is_workshop_active():
		gs.workshop_sim_cursor = now
	else:
		gs.workshop_sim_cursor = _sim_workshop(gs, maxf(gs.workshop_sim_cursor, oldest), now, report)

	if not gs.is_apiary_active():
		gs.apiary_sim_cursor = now
		gs.pause_apiary_waits(now)
	elif gs.is_job_live(JOB_BEEKEEPING):
		gs.apiary_sim_cursor = now
	else:
		gs.resume_apiary_waits(now)
		gs.apiary_sim_cursor = _sim_apiary(gs, maxf(gs.apiary_sim_cursor, oldest), now, report)


static func _credit(gs: Node, report: Variant, item_id: String) -> void:
	if item_id.is_empty():
		return
	if gs.add_item(item_id, 1) > 0:
		return
	if report != null:
		var items: Dictionary = report["items"]
		items[item_id] = int(items.get(item_id, 0)) + 1


## --- Foraging -------------------------------------------------------------------


static func _sim_forage(gs: Node, from: float, to: float, report: Variant) -> float:
	var uid := str(gs.get_foraging_pet().get("uid", ""))
	var harvest_mult := PetLevels.harvest_time_mult(uid)
	var walk := FORAGE_WALK_SECONDS_PER_ITEM / (PetLevels.walk_speed_mult(uid) * PetLevels.gather_radius_mult(uid))
	var t := from
	while true:
		var entry := ForageCatalog.pick(_rng, gs.forage_level)
		var per := PlantCatalog.harvest_seconds(str(entry["item_id"])) * harvest_mult + walk
		if t + per > to:
			return t
		t += per
		_credit(gs, report, str(entry["item_id"]))
		var seed_id := str(entry.get("seed_item_id", ""))
		if not seed_id.is_empty() and _rng.randf() < float(entry.get("seed_chance", 0.0)):
			_credit(gs, report, seed_id)
	return t


## --- Farm -----------------------------------------------------------------------


## Same priorities as FarmField: harvest, then water, then plant a checked seed.
static func _sim_farm(gs: Node, from: float, to: float, report: Variant) -> float:
	var uid := str(gs.get_farm_pet().get("uid", ""))
	var harvest_mult := PetLevels.harvest_time_mult(uid)
	var walk := FARM_WALK_SECONDS / PetLevels.walk_speed_mult(uid)
	var t := from
	for _guard in 200000:
		if t >= to:
			return to
		var ready := _find_plot(gs, FarmCatalog.Stage.READY, t)
		if ready >= 0:
			var seed_id := str(gs.get_farm_plot(ready).get("seed", ""))
			var harvest := PlantCatalog.harvest_seconds(FarmCatalog.crop_for(seed_id)) * harvest_mult
			var done := t + walk + harvest
			if done > to:
				return t
			gs.set_farm_plot(ready, {})
			_credit(gs, report, FarmCatalog.crop_for(seed_id))
			if _rng.randf() < FarmCatalog.seed_chance(seed_id):
				_credit(gs, report, seed_id)
			t = done
			continue
		var dry := _find_plot(gs, FarmCatalog.Stage.DRY, t)
		if dry >= 0:
			var done := t + walk + FARM_STEP_SECONDS
			if done > to:
				return t
			var plot: Dictionary = gs.get_farm_plot(dry).duplicate()
			plot["watered_at"] = done
			gs.set_farm_plot(dry, plot)
			t = done
			continue
		var seed := _next_seed(gs)
		var empty := _find_plot(gs, FarmCatalog.Stage.EMPTY, t)
		if not seed.is_empty() and empty >= 0:
			var done := t + walk + FARM_STEP_SECONDS * 2.0
			if done > to:
				return t
			if gs.remove_item(seed, 1) == 1:
				gs.set_farm_plot(empty, {"seed": seed, "watered_at": done})
			t = done
			continue
		var next := _next_ripe_time(gs)
		if next >= to:
			return to
		t = maxf(t, next)
	return t


static func _find_plot(gs: Node, stage: FarmCatalog.Stage, t: float) -> int:
	for i in FarmCatalog.PLOT_COUNT:
		if FarmCatalog.stage_of(gs.get_farm_plot(i), t) == stage:
			return i
	return -1


static func _next_seed(gs: Node) -> String:
	return gs.pick_seed_to_plant()


## When the next watered plot turns READY, or INF if none is growing.
static func _next_ripe_time(gs: Node) -> float:
	var best := INF
	var ripe_after := FarmCatalog.STAGE_SECONDS * 4.0 + 0.001
	for i in FarmCatalog.PLOT_COUNT:
		var plot: Dictionary = gs.get_farm_plot(i)
		if str(plot.get("seed", "")).is_empty():
			continue
		var watered_at := float(plot.get("watered_at", -1.0))
		if watered_at >= 0.0:
			best = minf(best, watered_at + ripe_after)
	return best


## --- Shop -----------------------------------------------------------------------


## Rolls every table's sale chances up to `to`; with `restock`, the shopkeeper
## also refills empty tables from checked items (SHOP_RESTOCK_SECONDS each).
static func _sim_shop(gs: Node, from: float, to: float, restock: bool, report: Variant) -> float:
	var interval := ItemShopCatalog.SALE_INTERVAL_SECONDS
	## Sale chances older than the offline cap are forfeited, not rolled.
	for table in gs.shop_tables:
		if table.is_empty():
			continue
		var placed_at := float(table.get("placed_at", to))
		if placed_at < from:
			var skipped := int((from - placed_at) / interval)
			table["rolls"] = maxi(int(table.get("rolls", 0)), skipped)
	var sale_at: Array[float] = []
	for i in ItemShopCatalog.TABLE_COUNT:
		sale_at.append(_next_sale_at(gs.get_shop_table(i)))
	var restock_seconds := SHOP_RESTOCK_SECONDS / PetLevels.walk_speed_mult(str(gs.get_shop_pet().get("uid", "")))
	var cur := from
	var sold_any := false
	for _guard in 200000:
		if restock:
			while cur + restock_seconds <= to:
				var empty := _first_empty_table(gs)
				if empty < 0:
					break
				var item_id := _take_shop_item(gs)
				if item_id.is_empty():
					break
				cur += restock_seconds
				gs.set_shop_table(empty, {"item_id": item_id, "placed_at": cur, "rolls": 0})
				sale_at[empty] = _next_sale_at(gs.get_shop_table(empty))
		var best := -1
		var best_t := INF
		for i in sale_at.size():
			if sale_at[i] < best_t:
				best_t = sale_at[i]
				best = i
		if best < 0 or best_t > to:
			break
		cur = maxf(cur, best_t)
		sale_at[best] = INF
		var sold_id := str(gs.get_shop_table(best).get("item_id", ""))
		var price := ItemShopCatalog.price_for(sold_id)
		gs.shop_tables[best] = {}
		gs.gold += price
		gs.add_renown_xp(RenownLevels.XP_PER_SALE, false)
		sold_any = true
		if report != null:
			report["gold"] = int(report["gold"]) + price
			report["sold"] = int(report["sold"]) + 1
		gs.shop_item_sold.emit(best, sold_id, price)
	## Unsold items failed every chance up to `to`; the next tick draws afresh.
	for table in gs.shop_tables:
		if not table.is_empty():
			var marks := int((to - float(table.get("placed_at", to))) / interval)
			table["rolls"] = maxi(int(table.get("rolls", 0)), marks)
	if sold_any:
		gs.save()
	var can_restock := restock and _first_empty_table(gs) >= 0 and not _next_shop_item(gs).is_empty()
	return cur if can_restock else to


## When the item on `table` sells: each SALE_INTERVAL_SECONDS mark after its
## rolls so far is an independent SALE_CHANCE, so the number of marks until a
## sale is drawn in one go (geometric distribution). INF for an empty table.
static func _next_sale_at(table: Dictionary) -> float:
	if table.is_empty():
		return INF
	var u := 1.0 - _rng.randf()
	var marks := 1 + int(floor(log(u) / log(1.0 - ItemShopCatalog.SALE_CHANCE)))
	var rolls := int(table.get("rolls", 0)) + marks
	return float(table.get("placed_at", 0.0)) + float(rolls) * ItemShopCatalog.SALE_INTERVAL_SECONDS


static func _first_empty_table(gs: Node) -> int:
	for i in ItemShopCatalog.TABLE_COUNT:
		if gs.get_shop_table(i).is_empty():
			return i
	return -1


## Removes the next ticked item (by the Items menu's priority) from the bag;
## returns its id, or "" if none left.
static func _take_shop_item(gs: Node) -> String:
	var item_id: String = gs.pick_shop_item()
	if item_id.is_empty() or gs.remove_item(item_id, 1) != 1:
		return ""
	return item_id


static func _next_shop_item(gs: Node) -> String:
	return gs.pick_shop_item()


## --- Workshop --------------------------------------------------------------------


## Hangs checked plants, collects them once dried, brews checked tinctures
## from those dried herbs, and pours checked candles from wax and tinctures.
## Timers are timestamps, so a long gap finishes work without walking it one
## second at a time.
static func _sim_workshop(gs: Node, from: float, to: float, report: Variant) -> float:
	var t := from
	var speed := PetLevels.walk_speed_mult(str(gs.get_workshop_pet().get("uid", "")))
	var collect := WORKSHOP_ACTION_SECONDS / speed
	var hang := WorkshopCatalog.HANG_WORK_SECONDS / speed
	var setup := WorkshopCatalog.BREW_SETUP_SECONDS / speed
	var done := 0.0
	for _guard in 200000:
		if t >= to:
			return to
		var ready := _ready_drying_slot(gs, t)
		if ready >= 0:
			done = t + collect
			if done > to:
				return t
			var dried := WorkshopCatalog.dried_id(str(gs.get_drying_slot(ready).get("plant_id", "")))
			if not gs.try_collect_dried(ready, t):
				return t
			t = done
			_note_item(report, dried)
			continue
		var bottled := _ready_tincture_slot(gs, t)
		if bottled >= 0:
			done = t + collect
			if done > to:
				return t
			var made := WorkshopCatalog.tincture_id(str(gs.get_tincture_slot(bottled).get("plant_id", "")))
			if not gs.try_collect_tincture(bottled, t):
				return t
			t = done
			_note_item(report, made)
			continue
		var lifted := _ready_candle_slot(gs, t)
		if lifted >= 0:
			done = t + collect
			if done > to:
				return t
			var poured := WorkshopCatalog.candle_id(str(gs.get_candle_slot(lifted).get("color", "")))
			if not gs.try_collect_candle(lifted, t):
				return t
			t = done
			_note_item(report, poured)
			continue
		var brew_plant: String = gs.pick_tincture_to_brew()
		var brew_table := _empty_tincture_slot(gs)
		if brew_table >= 0 and not brew_plant.is_empty():
			done = t + setup
			if done > to:
				return t
			if not gs.try_start_tincture(brew_table, brew_plant, done):
				return t
			t = done
			continue
		var pour_color: String = gs.pick_candle_to_pour()
		var pour_table := _empty_candle_slot(gs)
		if pour_table >= 0 and not pour_color.is_empty():
			done = t + WorkshopCatalog.pour_setup_seconds(pour_color) / speed
			if done > to:
				return t
			if not gs.try_start_candle(pour_table, pour_color, done):
				return t
			t = done
			continue
		var empty := _empty_drying_slot(gs)
		var plant_id: String = gs.pick_plant_to_dry()
		if empty >= 0 and not plant_id.is_empty():
			done = t + hang
			if done > to:
				return t
			if not gs.try_hang_plant(empty, plant_id, done):
				return t
			t = done
			continue
		var next: float = minf(gs.next_drying_ready_time(), gs.next_tincture_ready_time())
		next = minf(next, gs.next_candle_ready_time())
		if next >= to:
			return to
		t = maxf(t, next)
	return t


## Tends and harvests one hive at a time. Waits on the two hives run together.
## A harvest is followed by a tend, the same as the apiary screen.
static func _sim_apiary(gs: Node, from: float, to: float, report: Variant) -> float:
	var uid := str(gs.get_apiary_pet().get("uid", ""))
	var cycle := ApiaryCatalog.TEND_SECONDS * PetLevels.beekeeping_time_mult(uid)
	var walk := APIARY_WALK_SECONDS / PetLevels.walk_speed_mult(uid)
	var t := from
	## The tend that follows a harvest is at the same hive, so it skips the walk.
	var stay_hive := -1
	for _guard in 200000:
		if t >= to:
			return to
		gs.resolve_apiary_waits(t, _rng)
		var harvest := _apiary_hive(gs, ApiaryCatalog.PHASE_HARVEST)
		var tend := _apiary_hive(gs, ApiaryCatalog.PHASE_TEND)
		var index := harvest if harvest >= 0 else tend
		if index >= 0:
			var step := cycle
			if harvest >= 0 or index != stay_hive:
				step += walk
			var done := t + step
			if done > to:
				return t
			if harvest >= 0:
				var product := str(gs.get_apiary_hive(index).get("product", ""))
				if not gs.finish_apiary_harvest(index):
					return t
				_note_item(report, product)
				stay_hive = index
			else:
				gs.finish_apiary_tend(index, done)
				stay_hive = -1
			t = done
			continue
		stay_hive = -1
		var next: float = gs.next_apiary_wait_time()
		if next >= to:
			return to
		t = maxf(t, next)
	return t


static func _apiary_hive(gs: Node, phase_name: String) -> int:
	for i in ApiaryCatalog.HIVE_COUNT:
		if str(gs.get_apiary_hive(i).get("phase", "")) == phase_name:
			return i
	return -1


static func _note_item(report: Variant, item_id: String) -> void:
	if report == null or item_id.is_empty():
		return
	var items: Dictionary = report["items"]
	items[item_id] = int(items.get(item_id, 0)) + 1


static func _ready_drying_slot(gs: Node, at: float) -> int:
	for i in WorkshopCatalog.SLOT_COUNT:
		if gs.drying_ready_at(i, at):
			return i
	return -1


static func _empty_drying_slot(gs: Node) -> int:
	for i in WorkshopCatalog.SLOT_COUNT:
		if gs.get_drying_slot(i).is_empty():
			return i
	return -1


static func _ready_tincture_slot(gs: Node, at: float) -> int:
	for i in WorkshopCatalog.TINCTURE_TABLE_COUNT:
		if gs.tincture_ready_at(i, at):
			return i
	return -1


static func _empty_tincture_slot(gs: Node) -> int:
	for i in WorkshopCatalog.TINCTURE_TABLE_COUNT:
		if gs.get_tincture_slot(i).is_empty():
			return i
	return -1


static func _ready_candle_slot(gs: Node, at: float) -> int:
	for i in WorkshopCatalog.CANDLE_TABLE_COUNT:
		if gs.candle_ready_at(i, at):
			return i
	return -1


static func _empty_candle_slot(gs: Node) -> int:
	for i in WorkshopCatalog.CANDLE_TABLE_COUNT:
		if gs.get_candle_slot(i).is_empty():
			return i
	return -1
