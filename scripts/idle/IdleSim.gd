class_name IdleSim
extends RefCounted
## Background simulation of pet jobs (foraging, farming, shop restocking +
## selling) for time the job's screen isn't showing it — while the player is
## elsewhere in the game or the app is closed. GameState calls advance() about
## once a second; offline time is capped at OFFLINE_CAP_SECONDS.
##
## Each job keeps a cursor (unix seconds) for when its pet is next free, so a
## task longer than one tick finishes on a later tick. While a job's screen is
## open (GameState.is_job_live) the screen does the work and the cursor follows
## the clock.
##
## Throughput mirrors the live screens: walk times below are rough averages of
## how long the visible pet spends walking per task.

const OFFLINE_CAP_SECONDS := 12.0 * 3600.0
const FORAGE_WALK_SECONDS_PER_ITEM := 1.7
const FARM_WALK_SECONDS := 1.0
const FARM_STEP_SECONDS := 0.6
const SHOP_RESTOCK_SECONDS := 2.0
const JOB_FORAGING := "foraging"
const JOB_FARM := "farm"
const JOB_SHOP := "shop"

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
	var t := from
	while true:
		var entry := ForageCatalog.pick(_rng)
		var per := float(entry["gather_seconds"]) + FORAGE_WALK_SECONDS_PER_ITEM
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
	var t := from
	for _guard in 200000:
		if t >= to:
			return to
		var ready := _find_plot(gs, FarmCatalog.Stage.READY, t)
		if ready >= 0:
			var done := t + FARM_WALK_SECONDS + FarmCatalog.HARVEST_SECONDS
			if done > to:
				return t
			var seed_id := str(gs.get_farm_plot(ready).get("seed", ""))
			gs.set_farm_plot(ready, {})
			_credit(gs, report, FarmCatalog.crop_for(seed_id))
			if _rng.randf() < FarmCatalog.seed_chance(seed_id):
				_credit(gs, report, seed_id)
			t = done
			continue
		var dry := _find_plot(gs, FarmCatalog.Stage.DRY, t)
		if dry >= 0:
			var done := t + FARM_WALK_SECONDS + FARM_STEP_SECONDS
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
			var done := t + FARM_WALK_SECONDS + FARM_STEP_SECONDS * 2.0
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
	for seed_id in gs.farm_seed_checks:
		if FarmCatalog.is_seed(seed_id) and gs.count_item(seed_id) > 0:
			return seed_id
	return ""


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
	var cur := from
	var sold_any := false
	for _guard in 200000:
		if restock:
			while cur + SHOP_RESTOCK_SECONDS <= to:
				var empty := _first_empty_table(gs)
				if empty < 0:
					break
				var item_id := _take_shop_item(gs)
				if item_id.is_empty():
					break
				cur += SHOP_RESTOCK_SECONDS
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


## Removes one checked item from the bag; returns its id, or "" if none left.
static func _take_shop_item(gs: Node) -> String:
	for item_id in gs.shop_item_checks:
		if gs.remove_item(item_id, 1) == 1:
			return item_id
	return ""


static func _next_shop_item(gs: Node) -> String:
	for item_id in gs.shop_item_checks:
		if gs.count_item(item_id) > 0:
			return item_id
	return ""
