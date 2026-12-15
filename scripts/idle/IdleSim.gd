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
const JOB_MINING := "mining"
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

	if gs.is_job_live(JOB_MINING) or not gs.is_mining_active():
		gs.mine_sim_cursor = now
	else:
		gs.mine_sim_cursor = _sim_mine(gs, maxf(gs.mine_sim_cursor, oldest), now, report)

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


static func _circle_pace(gs: Node, kind: String, at: float) -> float:
	return float(gs.circle_pace(kind, at))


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
		var per := (PlantCatalog.harvest_seconds(str(entry["item_id"])) * harvest_mult + walk) / _circle_pace(gs, CircleBuffs.FORAGE, t)
		if t + per > to:
			return t
		t += per
		_credit(gs, report, str(entry["item_id"]))
		var seed_id := str(entry.get("seed_item_id", ""))
		if not seed_id.is_empty() and _rng.randf() < float(entry.get("seed_chance", 0.0)):
			_credit(gs, report, seed_id)
	return t


static func _sim_mine(gs: Node, from: float, to: float, report: Variant) -> float:
	var uid := str(gs.get_mining_pet().get("uid", ""))
	var harvest_mult := PetLevels.harvest_time_mult(uid)
	var walk := FORAGE_WALK_SECONDS_PER_ITEM / (PetLevels.walk_speed_mult(uid) * PetLevels.mining_gather_radius_mult(uid))
	var t := from
	while true:
		var entry := MineCatalog.pick(_rng, gs.mine_level)
		var per := (PlantCatalog.harvest_seconds(str(entry["item_id"])) * harvest_mult + walk) / _circle_pace(gs, CircleBuffs.MINE, t)
		if t + per > to:
			return t
		t += per
		_credit(gs, report, str(entry["item_id"]))
	return t


## --- Farm -----------------------------------------------------------------------


## Same priorities as FarmField: harvest, then water, then plant a plot's chosen seed.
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
			var done := t + (walk + harvest) / _circle_pace(gs, CircleBuffs.FARM, t)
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
			var done := t + (walk + FARM_STEP_SECONDS) / _circle_pace(gs, CircleBuffs.FARM, t)
			if done > to:
				return t
			var plot: Dictionary = gs.get_farm_plot(dry).duplicate()
			plot["watered_at"] = done
			gs.set_farm_plot(dry, plot)
			t = done
			continue
		var plant_at := _assigned_empty_plot(gs, t)
		if plant_at >= 0:
			var done := t + (walk + FARM_STEP_SECONDS * 2.0) / _circle_pace(gs, CircleBuffs.FARM, t)
			if done > to:
				return t
			var seed := str(gs.get_farm_assignment(plant_at))
			if gs.remove_item(seed, 1) == 1:
				gs.set_farm_plot(plant_at, {"seed": seed, "watered_at": done})
			t = done
			continue
		var next := _next_ripe_time(gs)
		if next >= to:
			return to
		t = maxf(t, next)
	return t


static func _find_plot(gs: Node, stage: FarmCatalog.Stage, t: float) -> int:
	for i in gs.get_farm_plot_count():
		if FarmCatalog.stage_of(gs.get_farm_plot(i), t) == stage:
			return i
	return -1


static func _assigned_empty_plot(gs: Node, t: float) -> int:
	for i in gs.get_farm_plot_count():
		if FarmCatalog.stage_of(gs.get_farm_plot(i), t) != FarmCatalog.Stage.EMPTY:
			continue
		var seed := str(gs.get_farm_assignment(i))
		if seed.is_empty() or gs.count_item(seed) <= 0:
			continue
		return i
	return -1


## When the next watered plot turns READY, or INF if none is growing.
static func _next_ripe_time(gs: Node) -> float:
	var best := INF
	var ripe_after := FarmCatalog.STAGE_SECONDS * 4.0 + 0.001
	for i in gs.get_farm_plot_count():
		var plot: Dictionary = gs.get_farm_plot(i)
		if str(plot.get("seed", "")).is_empty():
			continue
		var watered_at := float(plot.get("watered_at", -1.0))
		if watered_at >= 0.0:
			best = minf(best, watered_at + ripe_after)
	return best


## --- Shop -----------------------------------------------------------------------


## Rolls every table's sale chances up to `to`; with `restock`, the shopkeeper
## also refills an empty table with the item chosen for it (SHOP_RESTOCK_SECONDS
## each), once the bag has one.
static func _sim_shop(gs: Node, from: float, to: float, restock: bool, report: Variant) -> float:
	var interval := ItemShopCatalog.SALE_INTERVAL_SECONDS
	## Sale chances older than the offline cap are forfeited, not rolled.
	var owned: int = gs.get_shop_table_count()
	for i in owned:
		var table: Dictionary = gs.get_shop_table(i)
		if table.is_empty():
			continue
		var placed_at := float(table.get("placed_at", to))
		if placed_at < from:
			var skipped := int((from - placed_at) / interval)
			table["rolls"] = maxi(int(table.get("rolls", 0)), skipped)
			gs.shop_tables[i] = table
	var sale_at: Array[float] = []
	for i in owned:
		sale_at.append(_next_sale_at(gs, gs.get_shop_table(i)))
	var restock_seconds := SHOP_RESTOCK_SECONDS / PetLevels.walk_speed_mult(str(gs.get_shop_pet().get("uid", "")))
	var cur := from
	var sold_any := false
	for _guard in 200000:
		if restock:
			while cur + restock_seconds <= to:
				var empty := _stockable_table(gs)
				if empty < 0:
					break
				var item_id := str(gs.get_shop_assignment(empty))
				if gs.remove_item(item_id, 1) != 1:
					break
				cur += restock_seconds
				gs.set_shop_table(empty, {"item_id": item_id, "placed_at": cur, "rolls": 0})
				sale_at[empty] = _next_sale_at(gs, gs.get_shop_table(empty))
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
		if _circle_pace(gs, CircleBuffs.SHOP, cur) > 1.0:
			price *= 2
		gs.shop_tables[best] = {}
		gs.gold += price
		gs.add_renown_xp(RenownLevels.xp_for_item(sold_id), false, cur)
		sold_any = true
		if report != null:
			report["gold"] = int(report["gold"]) + price
			report["sold"] = int(report["sold"]) + 1
		gs.shop_item_sold.emit(best, sold_id, price)
	## Unsold items failed every chance up to `to`; the next tick draws afresh.
	for i in owned:
		var unsold: Dictionary = gs.get_shop_table(i)
		if unsold.is_empty():
			continue
		var marks := int((to - float(unsold.get("placed_at", to))) / interval)
		unsold["rolls"] = maxi(int(unsold.get("rolls", 0)), marks)
	if sold_any:
		gs.save()
	var can_restock := restock and _stockable_table(gs) >= 0
	return cur if can_restock else to


## When the item on `table` sells: each SALE_INTERVAL_SECONDS mark after its
## rolls so far is an independent sale chance at the current renown, so the
## number of marks until a sale is drawn in one go (geometric distribution).
## INF for an empty table.
static func _next_sale_at(gs: Node, table: Dictionary) -> float:
	if table.is_empty():
		return INF
	var chance := clampf(ItemShopCatalog.sale_chance(gs.get_renown_level()), 0.001, 0.99)
	var u := 1.0 - _rng.randf()
	var marks := 1 + int(floor(log(u) / log(1.0 - chance)))
	var rolls := int(table.get("rolls", 0)) + marks
	return float(table.get("placed_at", 0.0)) + float(rolls) * ItemShopCatalog.SALE_INTERVAL_SECONDS


## First empty table whose chosen item is in the bag, or -1.
static func _stockable_table(gs: Node) -> int:
	for i in gs.get_shop_table_count():
		if not gs.get_shop_table(i).is_empty():
			continue
		var item_id := str(gs.get_shop_assignment(i))
		if item_id.is_empty() or gs.count_item(item_id) <= 0:
			continue
		if not ItemShopCatalog.is_sellable(item_id, gs.get_renown_level()):
			continue
		return i
	return -1


## --- Workshop --------------------------------------------------------------------


## Hangs each drying hook's assigned plant, collects it once dried, brews each
## tincture table's assigned recipe, pours each candle table's candle, and
## seals each jar table's jar, once the bag has the ingredients.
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
			done = t + collect / _circle_pace(gs, CircleBuffs.WORKSHOP, t)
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
			done = t + collect / _circle_pace(gs, CircleBuffs.WORKSHOP, t)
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
			done = t + collect / _circle_pace(gs, CircleBuffs.WORKSHOP, t)
			if done > to:
				return t
			var poured: String = gs.get_candle_recipe(lifted)
			if not gs.try_collect_candle(lifted, t):
				return t
			t = done
			_note_item(report, poured)
			continue
		var claimed := _ready_jar_slot(gs, t)
		if claimed >= 0:
			done = t + collect / _circle_pace(gs, CircleBuffs.WORKSHOP, t)
			if done > to:
				return t
			var sealed: String = gs.get_jar_recipe(claimed)
			if not gs.try_collect_jar(claimed, t):
				return t
			t = done
			_note_item(report, sealed)
			continue
		var brew_table := _assigned_craft_slot(gs, "tincture", gs.get_workshop_table_count("tincture"))
		if brew_table >= 0:
			var brew_plant := str(gs.get_craft_assignment("tincture", brew_table))
			done = t + setup / _circle_pace(gs, CircleBuffs.WORKSHOP, t)
			if done > to:
				return t
			if not gs.try_start_tincture(brew_table, brew_plant, done):
				return t
			t = done
			continue
		var pour_table := _assigned_craft_slot(gs, "candle", gs.get_workshop_table_count("candle"))
		if pour_table >= 0:
			var pour_color := str(gs.get_craft_assignment("candle", pour_table))
			done = t + WorkshopCatalog.craft_setup_seconds(pour_color) / speed / _circle_pace(gs, CircleBuffs.WORKSHOP, t)
			if done > to:
				return t
			if not gs.try_start_candle(pour_table, pour_color, done):
				return t
			t = done
			continue
		var jar_table := _assigned_craft_slot(gs, "jar", gs.get_workshop_table_count("jar"))
		if jar_table >= 0:
			var jar_id := str(gs.get_craft_assignment("jar", jar_table))
			done = t + WorkshopCatalog.craft_setup_seconds(jar_id) / speed / _circle_pace(gs, CircleBuffs.WORKSHOP, t)
			if done > to:
				return t
			if not gs.try_start_jar(jar_table, jar_id, done):
				return t
			t = done
			continue
		var empty := _assigned_craft_slot(gs, "dry", gs.drying_slot_count())
		var plant_id := str(gs.get_craft_assignment("dry", empty)) if empty >= 0 else ""
		if empty >= 0 and not plant_id.is_empty():
			done = t + hang / _circle_pace(gs, CircleBuffs.WORKSHOP, t)
			if done > to:
				return t
			if not gs.try_hang_plant(empty, plant_id, done):
				return t
			t = done
			continue
		var next: float = minf(gs.next_drying_ready_time(), gs.next_tincture_ready_time())
		next = minf(next, gs.next_candle_ready_time())
		next = minf(next, gs.next_jar_ready_time())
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
			var step := cycle / _circle_pace(gs, CircleBuffs.APIARY, t)
			if harvest >= 0 or index != stay_hive:
				step += walk / _circle_pace(gs, CircleBuffs.APIARY, t)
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
	for i in gs.get_apiary_hive_count():
		if str(gs.get_apiary_hive(i).get("phase", "")) == phase_name:
			return i
	return -1


static func _note_item(report: Variant, item_id: String) -> void:
	if report == null or item_id.is_empty():
		return
	var items: Dictionary = report["items"]
	items[item_id] = int(items.get(item_id, 0)) + 1


static func _ready_drying_slot(gs: Node, at: float) -> int:
	for i in gs.drying_slot_count():
		if gs.drying_ready_at(i, at):
			return i
	return -1


static func _assigned_craft_slot(gs: Node, kind: String, count: int) -> int:
	for i in count:
		if gs.craft_slot_can_start(kind, i):
			return i
	return -1


static func _empty_drying_slot(gs: Node) -> int:
	for i in gs.drying_slot_count():
		if gs.get_drying_slot(i).is_empty():
			return i
	return -1


static func _ready_tincture_slot(gs: Node, at: float) -> int:
	for i in gs.get_workshop_table_count("tincture"):
		if gs.tincture_ready_at(i, at):
			return i
	return -1


static func _empty_tincture_slot(gs: Node) -> int:
	for i in gs.get_workshop_table_count("tincture"):
		if gs.get_tincture_slot(i).is_empty():
			return i
	return -1


static func _ready_candle_slot(gs: Node, at: float) -> int:
	for i in gs.get_workshop_table_count("candle"):
		if gs.candle_ready_at(i, at):
			return i
	return -1


static func _empty_candle_slot(gs: Node) -> int:
	for i in gs.get_workshop_table_count("candle"):
		if gs.get_candle_slot(i).is_empty():
			return i
	return -1


static func _ready_jar_slot(gs: Node, at: float) -> int:
	for i in gs.get_workshop_table_count("jar"):
		if gs.jar_ready_at(i, at):
			return i
	return -1


static func _empty_jar_slot(gs: Node) -> int:
	for i in gs.get_workshop_table_count("jar"):
		if gs.get_jar_slot(i).is_empty():
			return i
	return -1
