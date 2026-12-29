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
## harvests, and foraging or mining level shortens the walk to the next
## nearest find. Each foraging pet keeps its own cursor.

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

static func ensure_rng() -> void:
	if not _rng_ready:
		_rng.randomize()
		_rng_ready = true


static func rng_state() -> int:
	ensure_rng()
	return _rng.state


static func set_rng_state(value: int) -> void:
	ensure_rng()
	_rng.state = value


static func reset_catchup_slice() -> void:
	_job_step = 0
	_job_now = -1.0
	_shop_open = false
	_shop_sale_at.clear()
	_paused = false
## Shop sale times drawn for the catch-up in progress. Kept across slices so a
## paused shop does not roll the same tables again.
static var _shop_open := false
static var _shop_sale_at: Array[float] = []
static var _shop_cur := 0.0
static var _shop_sold_any := false
static var _shop_to := 0.0
static var _shop_restock := false
## Which job the sliced catch-up is on. A finished job can leave its cursor
## short of `now` when the next action does not fit, so the cursor alone
## cannot tell a paused job from a finished one.
static var _job_step := 0
static var _job_now := -1.0
## Set when a job stops because the frame budget ran out, not because the
## away window is finished. A finished job may still leave its cursor short of now.
static var _paused := false

## `report` (or null) collects { gold, sold, items: { item_id: count } }.
## `deadline_usec` > 0 stops after that Time.get_ticks_usec() and returns false
## so the caller can continue on a later frame. 0 runs to `now`.
static func advance(gs: Node, now: float, report: Variant, deadline_usec: int = 0) -> bool:
	ensure_rng()
	if _job_now != now:
		_job_step = 0
		_job_now = now
		_shop_open = false
	var oldest := now - OFFLINE_CAP_SECONDS

	if _job_step <= 0:
		if gs.is_job_live(JOB_FORAGING) or not gs.is_foraging_active():
			gs.sync_forage_sim_cursors(now)
		else:
			if not _sim_forage(gs, oldest, now, report, deadline_usec):
				return false
		_job_step = 1

	if _job_step <= 1:
		if gs.is_job_live(JOB_MINING) or not gs.is_mining_active():
			gs.sync_mine_sim_cursors(now)
		else:
			if not _sim_mine(gs, oldest, now, report, deadline_usec):
				return false
		_job_step = 2

	if _job_step <= 2:
		if gs.is_job_live(JOB_FARM) or not gs.is_farm_active():
			gs.farm_sim_cursor = now
		else:
			gs.farm_sim_cursor = _sim_farm(gs, maxf(gs.farm_sim_cursor, oldest), now, report, deadline_usec)
			if _paused:
				return false
		_job_step = 3

	if _job_step <= 3:
		var restock: bool = gs.is_shop_active() and not gs.is_job_live(JOB_SHOP)
		gs.shop_sim_cursor = _sim_shop(gs, maxf(gs.shop_sim_cursor, oldest), now, restock, report, deadline_usec)
		if _shop_open:
			return false
		_job_step = 4

	if _job_step <= 4:
		if gs.is_job_live(JOB_CRAFTING) or not gs.is_workshop_active():
			gs.workshop_sim_cursor = now
		else:
			gs.workshop_sim_cursor = _sim_workshop(gs, maxf(gs.workshop_sim_cursor, oldest), now, report, deadline_usec)
			if _paused:
				return false
		_job_step = 5

	if _job_step <= 5:
		if not gs.is_apiary_active():
			gs.apiary_sim_cursor = now
			gs.pause_apiary_waits(now)
		elif gs.is_job_live(JOB_BEEKEEPING):
			gs.apiary_sim_cursor = now
		else:
			gs.resume_apiary_waits(now)
			gs.apiary_sim_cursor = _sim_apiary(gs, maxf(gs.apiary_sim_cursor, oldest), now, report, deadline_usec)
			if _paused:
				return false
		_job_step = 6

	_job_step = 0
	_job_now = -1.0
	gs.advance_spell_orders(now)
	return true


static func _late(deadline_usec: int) -> bool:
	return deadline_usec > 0 and Time.get_ticks_usec() >= deadline_usec


static func _loop_end(t: float, to: float) -> float:
	if t < to:
		_paused = true
	return t


static func _circle_pace(gs: Node, kind: String, at: float) -> float:
	return float(gs.circle_pace(kind, at))


static func _credit(gs: Node, report: Variant, item_id: String, amount: int = 1, kind: String = "") -> void:
	if item_id.is_empty() or amount <= 0:
		return
	gs.add_item(item_id, amount)
	if not kind.is_empty():
		gs.note_challenge_gain(kind, item_id, amount)
	if report != null:
		var items: Dictionary = report["items"]
		items[item_id] = int(items.get(item_id, 0)) + amount


## --- Foraging -------------------------------------------------------------------


## Each forager walks to one nearest find, harvests it, then the next.
## Returns false when the frame budget runs out mid-window.
static func _sim_forage(gs: Node, oldest: float, to: float, report: Variant, deadline_usec: int = 0) -> bool:
	_paused = false
	for entry in gs.get_foraging_pets():
		var uid := str(entry.get("uid", ""))
		var from := maxf(float(gs.forage_sim_cursor_for(uid)), oldest)
		var walk := FORAGE_WALK_SECONDS_PER_ITEM / PetLevels.walk_speed_mult(uid)
		var t := from
		while true:
			if _late(deadline_usec):
				_paused = true
				gs.set_forage_sim_cursor(uid, t)
				return false
			gs.advance_spell_orders(t)
			var find := ForageCatalog.pick(_rng, gs.forage_level)
			var forage_id := str(find["item_id"])
			var harvest_mult := PetLevels.gather_time_mult(uid, forage_id)
			var pace := _circle_pace(gs, CircleBuffs.FORAGE, t)
			var harvest_sec := PlantCatalog.harvest_seconds(forage_id) * harvest_mult / pace / float(gs.challenge_mult("forage"))
			var walk_sec := walk / pace
			var per := harvest_sec + walk_sec
			if t + per > to:
				break
			t += per
			gs.award_pet_skill_xp(uid, PetLevels.SKILL_MOVE, walk_sec, t)
			gs.award_pet_skill_xp(uid, PetLevels.gather_skill_for(forage_id), harvest_sec, t)
			_credit(gs, report, forage_id, gs.forage_harvest_count(forage_id), "forage")
			var seed_id := str(find.get("seed_item_id", ""))
			if not seed_id.is_empty() and _rng.randf() < float(find.get("seed_chance", 0.0)):
				_credit(gs, report, seed_id, 1, "forage")
		gs.set_forage_sim_cursor(uid, t)
	return true


## Each miner walks to one nearest find, harvests it, then the next.
static func _sim_mine(gs: Node, oldest: float, to: float, report: Variant, deadline_usec: int = 0) -> bool:
	_paused = false
	for entry in gs.get_mining_pets():
		var uid := str(entry.get("uid", ""))
		var from := maxf(float(gs.mine_sim_cursor_for(uid)), oldest)
		var harvest_mult := PetLevels.mining_time_mult(uid)
		var walk := FORAGE_WALK_SECONDS_PER_ITEM / PetLevels.walk_speed_mult(uid)
		var t := from
		while true:
			if _late(deadline_usec):
				_paused = true
				gs.set_mine_sim_cursor(uid, t)
				return false
			gs.advance_spell_orders(t)
			var find := MineCatalog.pick(_rng, gs.mine_level)
			var pace := _circle_pace(gs, CircleBuffs.MINE, t)
			var harvest_sec := PlantCatalog.harvest_seconds(str(find["item_id"])) * harvest_mult / pace / float(gs.challenge_mult("mine"))
			var walk_sec := walk / pace
			var per := harvest_sec + walk_sec
			if t + per > to:
				break
			t += per
			gs.award_pet_skill_xp(uid, PetLevels.SKILL_MOVE, walk_sec, t)
			gs.award_pet_skill_xp(uid, PetLevels.SKILL_MINING, harvest_sec, t)
			_credit(gs, report, str(find["item_id"]), 1, "mine")
		gs.set_mine_sim_cursor(uid, t)
	return true


## --- Farm -----------------------------------------------------------------------


## Same priorities as FarmField: harvest, then water, then plant a plot's chosen seed.
static func _sim_farm(gs: Node, from: float, to: float, report: Variant, deadline_usec: int = 0) -> float:
	var farmers: Array = gs.get_farm_pets()
	var hands := maxi(1, farmers.size())
	var uid := str(gs.get_farm_pet().get("uid", ""))
	var harvest_mult := 0.0
	var walk_speed := 0.0
	for farmer in farmers:
		var farmer_uid := str(farmer.get("uid", ""))
		harvest_mult += PetLevels.harvest_time_mult(farmer_uid)
		walk_speed += PetLevels.walk_speed_mult(farmer_uid)
	harvest_mult = harvest_mult / float(hands) if not farmers.is_empty() else PetLevels.harvest_time_mult(uid)
	walk_speed = walk_speed / float(hands) if not farmers.is_empty() else PetLevels.walk_speed_mult(uid)
	var walk := (FARM_WALK_SECONDS / walk_speed) / float(hands)
	var t := from
	_paused = false
	for _guard in 200000:
		if t >= to:
			return to
		if _late(deadline_usec):
			_paused = true
			return t
		gs.advance_spell_orders(t)
		var ready := _find_plot(gs, FarmCatalog.Stage.READY, t)
		if ready >= 0:
			var seed_id := str(gs.get_farm_plot(ready).get("seed", ""))
			var harvest := PlantCatalog.harvest_seconds(FarmCatalog.crop_for(seed_id)) * harvest_mult / float(hands) / float(gs.challenge_mult("farm"))
			var pace := _circle_pace(gs, CircleBuffs.FARM, t)
			var done := t + (walk + harvest) / pace
			if done > to:
				return t
			for farmer in farmers:
				var farmer_uid := str(farmer.get("uid", ""))
				gs.award_pet_skill_xp(farmer_uid, PetLevels.SKILL_MOVE, walk / pace, done)
				gs.award_pet_skill_xp(farmer_uid, PetLevels.SKILL_HARVEST, harvest / pace, done)
			gs.set_farm_plot(ready, {})
			_credit(gs, report, FarmCatalog.crop_for(seed_id), gs.farm_harvest_count(), "farm")
			if _rng.randf() < FarmCatalog.seed_chance(seed_id):
				_credit(gs, report, seed_id)
			t = done
			continue
		var dry := _find_plot(gs, FarmCatalog.Stage.DRY, t)
		if dry >= 0:
			var pace := _circle_pace(gs, CircleBuffs.FARM, t)
			var done := t + (walk + FARM_STEP_SECONDS / float(hands)) / pace
			if done > to:
				return t
			for farmer in farmers:
				gs.award_pet_skill_xp(str(farmer.get("uid", "")), PetLevels.SKILL_MOVE, walk / pace, done)
			var plot: Dictionary = gs.get_farm_plot(dry).duplicate()
			plot["watered_at"] = done
			gs.set_farm_plot(dry, plot)
			t = done
			continue
		var plant_at := _assigned_empty_plot(gs, t)
		if plant_at >= 0:
			var pace := _circle_pace(gs, CircleBuffs.FARM, t)
			var done := t + (walk + FARM_STEP_SECONDS * 2.0 / float(hands)) / pace
			if done > to:
				return t
			for farmer in farmers:
				gs.award_pet_skill_xp(str(farmer.get("uid", "")), PetLevels.SKILL_MOVE, walk / pace, done)
			var seed_id := str(gs.get_farm_assignment(plant_at))
			if gs.remove_item(seed_id, 1) == 1:
				gs.set_farm_plot(plant_at, {"seed": seed_id, "watered_at": done})
			t = done
			continue
		var next := _next_ripe_time(gs)
		if next >= to:
			return to
		t = maxf(t, next)
	return _loop_end(t, to)


## Lowest index in `stage`, same plot the old full scan returned.
static func _find_plot(gs: Node, stage: FarmCatalog.Stage, t: float) -> int:
	var growth := float(gs.challenge_mult("farm"))
	for i in gs.get_farm_plot_count():
		var plot: Dictionary = gs.get_farm_plot(i)
		if str(plot.get("seed", "")).is_empty():
			continue
		if FarmCatalog.stage_of(plot, t, growth) == stage:
			return i
	return -1


static func _assigned_empty_plot(gs: Node, t: float) -> int:
	for i in gs.get_farm_plot_count():
		if FarmCatalog.stage_of(gs.get_farm_plot(i), t, float(gs.challenge_mult("farm"))) != FarmCatalog.Stage.EMPTY:
			continue
		var seed_id := str(gs.get_farm_assignment(i))
		if seed_id.is_empty() or gs.count_item(seed_id) <= 0:
			continue
		return i
	return -1


## When the next watered plot turns READY, or INF if none is growing.
static func _next_ripe_time(gs: Node) -> float:
	var best := INF
	var ripe_after := FarmCatalog.STAGE_SECONDS * 4.0 / float(gs.challenge_mult("farm")) + 0.001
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
static func _sim_shop(gs: Node, from: float, to: float, restock: bool, report: Variant, deadline_usec: int = 0) -> float:
	var interval := ItemShopCatalog.SALE_INTERVAL_SECONDS
	var owned: int = gs.get_shop_table_count()
	var sale_at: Array[float] = []
	var cur := from
	var sold_any := false
	if _shop_open and _shop_to == to and _shop_sale_at.size() == owned:
		sale_at = _shop_sale_at
		cur = _shop_cur
		sold_any = _shop_sold_any
		restock = _shop_restock
	else:
		## Sale chances older than the offline cap are forfeited, not rolled.
		for i in owned:
			var table: Dictionary = gs.get_shop_table(i)
			if table.is_empty():
				continue
			var placed_at := float(table.get("placed_at", to))
			if placed_at < from:
				var skipped := int((from - placed_at) / interval)
				table["rolls"] = maxi(int(table.get("rolls", 0)), skipped)
				gs.shop_tables[i] = table
		for i in owned:
			sale_at.append(_next_sale_at(gs, gs.get_shop_table(i)))
		_shop_open = true
		_shop_to = to
		_shop_restock = restock
	var restock_seconds := SHOP_RESTOCK_SECONDS / PetLevels.walk_speed_mult(str(gs.get_shop_pet().get("uid", "")))
	var paused := false
	for _guard in 200000:
		if _late(deadline_usec):
			paused = true
			break
		if restock:
			while cur + restock_seconds <= to:
				if _late(deadline_usec):
					paused = true
					break
				gs.advance_spell_orders(cur)
				var empty := _stockable_table(gs)
				if empty < 0:
					break
				var item_id := str(gs.get_shop_assignment(empty))
				if gs.remove_item(item_id, 1) != 1:
					break
				cur += restock_seconds
				gs.award_pet_skill_xp(str(gs.get_shop_pet().get("uid", "")), PetLevels.SKILL_MOVE, restock_seconds, cur)
				gs.set_shop_table(empty, {"item_id": item_id, "placed_at": cur, "rolls": 0})
				sale_at[empty] = _next_sale_at(gs, gs.get_shop_table(empty))
			if paused:
				break
		var best := -1
		var best_t := INF
		for i in sale_at.size():
			if sale_at[i] >= INF:
				continue
			if sale_at[i] < best_t:
				best_t = sale_at[i]
				best = i
		if best < 0 or best_t > to:
			break
		cur = maxf(cur, best_t)
		gs.advance_spell_orders(cur)
		sale_at[best] = INF
		var sold_id := str(gs.get_shop_table(best).get("item_id", ""))
		var price: int = gs.shop_sale_price(best, sold_id)
		if _circle_pace(gs, CircleBuffs.SHOP, cur) > 1.0:
			price *= 2
		gs.shop_tables[best] = {}
		if gs.boon_doubled(BoonCatalog.GOD_SHOP):
			price *= 2
		gs.gold += price
		gs.credit_shop_sale_gold(price)
		gs.grant_shop_sale_renown(best, sold_id, false, cur)
		sold_any = true
		if report != null:
			report["gold"] = int(report["gold"]) + price
			report["sold"] = int(report["sold"]) + 1
		gs.notify_shop_item_sold(best, sold_id, price)
	if paused:
		_shop_sale_at = sale_at
		_shop_cur = cur
		_shop_sold_any = sold_any
		_shop_open = true
		return cur
	_shop_open = false
	_shop_sale_at.clear()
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


## First empty table whose chosen item is in the bag and whose side a path
## can reach, or -1. The shopkeeper is treated as starting on the first open cell.
static func _stockable_table(gs: Node) -> int:
	var occupied: Dictionary = gs.shop_occupied_cells()
	var start := ItemShopCatalog.first_open_cell(occupied)
	if start.x < 0:
		return -1
	for i in gs.get_shop_table_count():
		if not gs.get_shop_table(i).is_empty():
			continue
		var item_id := str(gs.get_shop_assignment(i))
		if item_id.is_empty() or gs.count_item(item_id) <= 0:
			continue
		if not ItemShopCatalog.is_sellable(item_id, gs.get_renown_level()):
			continue
		if not ItemShopCatalog.can_work_from(occupied, gs.get_shop_cell(i), start):
			continue
		return i
	return -1


## --- Workshop --------------------------------------------------------------------


## Works the workshop task list in the order jobs became ready: collect a
## finished item, or start the assigned recipe once the bag has the ingredients.
## Collects are scheduled when a craft starts, and starts join the list when
## the bag or the slot changes. Timers are timestamps, so a long gap finishes
## work without walking it one second at a time.
static func _sim_workshop(gs: Node, from: float, to: float, report: Variant, deadline_usec: int = 0) -> float:
	var t := from
	_paused = false
	var speed := 0.0
	var crafters: Array = gs.get_workshop_pets()
	for crafter in crafters:
		speed += PetLevels.walk_speed_mult(str(crafter.get("uid", "")))
	if crafters.is_empty():
		speed = 1.0
	else:
		speed = (speed / float(crafters.size())) * float(crafters.size())
	## Recipe squares for jewelry and incense are filled under the same budget.
	## A cold scan of those lists used to hitch the first workshop tick.
	if not WorkshopRecipes.continue_warm(gs.get_renown_level(), deadline_usec):
		_paused = true
		return t
	for _guard in 200000:
		if t >= to:
			return to
		if _late(deadline_usec):
			_paused = true
			return t
		gs.refresh_workshop_tasks(t)
		gs.advance_spell_orders(t)
		var task := _next_workshop_task(gs, t)
		if task.is_empty():
			var next: float = minf(gs.next_drying_ready_time(), gs.next_tincture_ready_time())
			next = minf(next, gs.next_candle_ready_time())
			next = minf(next, gs.next_recipe_ready_time())
			if next >= to:
				return to
			t = maxf(t, next)
			continue
		var pace := _circle_pace(gs, CircleBuffs.WORKSHOP, t)
		var task_seconds := _workshop_task_seconds(gs, task, speed) / pace
		var done := t + task_seconds
		if done > to:
			return t
		## Task time is tend time divided by walk speed. Split that back out.
		var walk_speed := maxf(speed, 0.001)
		var tend_seconds := task_seconds * minf(walk_speed, 1.0)
		var walk_seconds := maxf(0.0, task_seconds - tend_seconds)
		for crafter in crafters:
			var crafter_uid := str(crafter.get("uid", ""))
			gs.award_pet_skill_xp(crafter_uid, PetLevels.SKILL_WORKSHOP, tend_seconds, done)
			gs.award_pet_skill_xp(crafter_uid, PetLevels.SKILL_MOVE, walk_seconds, done)
		var produced := _workshop_task_product(gs, task)
		var before: int = 0 if produced.is_empty() else int(gs.count_item(produced))
		if not _perform_workshop_task(gs, task, t, done):
			return t
		gs.complete_workshop_task(task)
		t = done
		if not produced.is_empty():
			_note_item(report, produced, gs.count_item(produced) - before)
	return _loop_end(t, to)


static func _next_workshop_task(gs: Node, at: float) -> Dictionary:
	for task in gs.workshop_tasks:
		if gs.workshop_task_is_ready(task, at):
			return task
	return {}


static func _workshop_task_seconds(gs: Node, task: Dictionary, speed: float) -> float:
	var tend := 1.0
	var crafters: Array = gs.get_workshop_pets()
	if not crafters.is_empty():
		tend = 0.0
		for crafter in crafters:
			tend += PetLevels.workshop_time_mult(str(crafter.get("uid", "")))
		tend /= float(crafters.size())
	var base := WORKSHOP_ACTION_SECONDS
	if str(task.get("action", "")) != "collect":
		var kind := str(task.get("kind", ""))
		var slot := int(task.get("slot", -1))
		var recipe := str(gs.get_craft_assignment(kind, slot))
		if kind == "dry":
			base = WorkshopCatalog.HANG_WORK_SECONDS
		elif kind == "tincture":
			base = WorkshopCatalog.brew_setup_seconds(recipe)
		elif kind == "candle":
			base = WorkshopCatalog.craft_setup_seconds(recipe)
		else:
			var station: RecipeStation = WorkshopStations.station(kind)
			if station != null:
				base = station.setup_seconds(recipe)
	return base * tend / speed


static func _workshop_task_product(gs: Node, task: Dictionary) -> String:
	if str(task.get("action", "")) != "collect":
		return ""
	var kind := str(task.get("kind", ""))
	var slot := int(task.get("slot", -1))
	match kind:
		"dry":
			return WorkshopCatalog.dried_id(str(gs.get_drying_slot(slot).get("plant_id", "")))
		"tincture":
			return DyeCatalog.output_id(str(gs.get_tincture_slot(slot).get("plant_id", "")))
		"candle":
			return str(gs.get_candle_recipe(slot))
		_:
			return str(gs.get_table_recipe(kind, slot))


static func _perform_workshop_task(gs: Node, task: Dictionary, at: float, done: float) -> bool:
	var kind := str(task.get("kind", ""))
	var slot := int(task.get("slot", -1))
	if str(task.get("action", "")) == "collect":
		match kind:
			"dry":
				return gs.try_collect_dried(slot, at)
			"tincture":
				return gs.try_collect_tincture(slot, at)
			"candle":
				return gs.try_collect_candle(slot, at)
			_:
				return gs.try_collect_table_recipe(kind, slot, at)
	var recipe := str(gs.get_craft_assignment(kind, slot))
	match kind:
		"dry":
			return gs.try_hang_plant(slot, recipe, done)
		"tincture":
			return gs.try_start_tincture(slot, recipe, done)
		"candle":
			return gs.try_start_candle(slot, recipe, done)
		_:
			return gs.try_start_table_recipe(kind, slot, recipe, done)


## Tends and collects from one ranch animal at a time. Waits on all the animals
## run together. A collect is followed by a tend, the same as the ranch screen.
static func _sim_apiary(gs: Node, from: float, to: float, report: Variant, deadline_usec: int = 0) -> float:
	var uid := str(gs.get_apiary_pet().get("uid", ""))
	var cycle := RanchCatalog.TEND_SECONDS * PetLevels.beekeeping_time_mult(uid) / float(gs.challenge_mult("ranch"))
	var walk := APIARY_WALK_SECONDS / PetLevels.walk_speed_mult(uid)
	var t := from
	_paused = false
	## The tend that follows a harvest is at the same hive, so it skips the walk.
	var stay_hive := -1
	for _guard in 200000:
		if t >= to:
			return to
		if _late(deadline_usec):
			_paused = true
			return t
		gs.advance_spell_orders(t)
		gs.resolve_apiary_waits(t, _rng)
		var index := _ranch_ready(gs)
		if index >= 0:
			var harvest_ready := str(gs.get_ranch_animal(index).get("phase", "")) == RanchCatalog.PHASE_HARVEST
			var step := cycle / _circle_pace(gs, CircleBuffs.APIARY, t)
			if harvest_ready or index != stay_hive:
				step += walk / _circle_pace(gs, CircleBuffs.APIARY, t)
			var done := t + step
			if done > to:
				return t
			var pace := _circle_pace(gs, CircleBuffs.APIARY, t)
			var harvest := str(gs.get_ranch_animal(index).get("phase", "")) == RanchCatalog.PHASE_HARVEST
			if harvest or index != stay_hive:
				gs.award_pet_skill_xp(uid, PetLevels.SKILL_MOVE, walk / pace, done)
			gs.award_pet_skill_xp(uid, PetLevels.SKILL_RANCH, cycle / pace, done)
			if harvest:
				var product := str(gs.get_ranch_animal(index).get("product", ""))
				var before: int = int(gs.count_item(product))
				if not gs.finish_apiary_harvest(index):
					return t
				_note_item(report, product, gs.count_item(product) - before)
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
	return _loop_end(t, to)


## Ready animals only. Harvest before tend, then lowest index, same as the old scan.
## Waiting and empty animals are skipped. Finish-time order would change which
## animal is worked first and would change the produce rolls.
static func _ranch_ready(gs: Node) -> int:
	var tend := -1
	for i in gs.get_ranch_animal_count():
		var phase := str(gs.get_ranch_animal(i).get("phase", ""))
		if phase == RanchCatalog.PHASE_HARVEST:
			return i
		if tend < 0 and phase == RanchCatalog.PHASE_TEND:
			tend = i
	return tend


static func _note_item(report: Variant, item_id: String, amount: int = 1) -> void:
	if report == null or item_id.is_empty() or amount <= 0:
		return
	var items: Dictionary = report["items"]
	items[item_id] = int(items.get(item_id, 0)) + amount
