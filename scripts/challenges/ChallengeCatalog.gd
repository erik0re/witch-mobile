class_name ChallengeCatalog
extends RefCounted
## 500 challenges in a fixed order. Counting goals track progress made while
## that challenge is active. Ownership goals complete if already met.
## Each finished challenge awards 1 point.
## Amounts come from a baseline production rate, and the target time grows
## from a few minutes to about a day and a half.

const COUNT := 500
const BENEFIT_STEP := 1
const BENEFIT_CAP := 500
## First challenge target, in seconds. The last is EARLY_SECONDS * TIME_SPAN.
const EARLY_SECONDS := 180.0
const TIME_SPAN := 720.0

const BENEFITS: Array[Dictionary] = [
	{"id": "sale", "name": "Sale price"},
	{"id": "renown", "name": "Renown earned"},
	{"id": "craft", "name": "Workshop speed"},
	{"id": "forage", "name": "Foraging speed"},
	{"id": "mine", "name": "Mining speed"},
	{"id": "farm", "name": "Farm growth"},
	{"id": "ranch", "name": "Ranch speed"},
	{"id": "pet", "name": "Pet experience"},
	{"id": "boon", "name": "Boon offering XP"},
]

static var _challenges: Array[Dictionary] = []


static func challenges() -> Array[Dictionary]:
	_ensure()
	return _challenges


static func challenge_at(index: int) -> Dictionary:
	_ensure()
	if index < 0 or index >= _challenges.size():
		return {}
	return _challenges[index]


static func benefit_percent(level: int) -> int:
	return 100 + clampi(level, 0, BENEFIT_CAP) * BENEFIT_STEP


static func benefit_mult(level: int) -> float:
	return float(benefit_percent(level)) / 100.0


## Seconds a counting challenge is meant to take at its unlock.
static func target_seconds(index: int) -> float:
	var t := float(clampi(index, 0, COUNT - 1)) / float(COUNT - 1)
	return EARLY_SECONDS * pow(TIME_SPAN, t)


static func _ensure() -> void:
	if not _challenges.is_empty():
		return
	var built: Array[Dictionary] = []
	var seen := {}
	var guard := 0
	while built.size() < COUNT and guard < COUNT * 8:
		var index := built.size()
		var renown := _content_renown(index)
		var goal := {}
		for step in 8:
			goal = _goal_for(index + step, renown)
			if goal.is_empty():
				continue
			var key := "%s:%s:%d" % [goal.get("kind", ""), goal.get("item", ""), int(goal.get("count", 0))]
			if _is_ownership(str(goal.get("kind", ""))) and seen.has(key):
				goal = {}
				continue
			break
		if not goal.is_empty():
			seen["%s:%s:%d" % [goal.get("kind", ""), goal.get("item", ""), int(goal.get("count", 0))]] = true
			built.append(goal)
		guard += 1
	_place_examples(built)
	if built.size() > COUNT:
		built.resize(COUNT)
	_harden(built)
	_raise_families(built)
	_pin_early_challenges(built)
	_challenges = built


## Renown the list expects by this challenge. It rises slowly and reaches
## the last mining level before the final stretch of late-game goals.
static func _content_renown(index: int) -> int:
	return clampi(1 + int(float(index) * 78.0 / 430.0), 1, RenownLevels.MAX_LEVEL)


static func _goal_for(index: int, renown: int) -> Dictionary:
	var kinds := _kinds_for(renown)
	var kind := str(kinds[index % kinds.size()])
	var seconds := target_seconds(index)
	match kind:
		"forage":
			return _item_goal(index, "forage", _forage_item(index, renown), renown, seconds, "Collect")
		"farm":
			return _item_goal(index, "farm", _farm_item(index, renown), renown, seconds, "Harvest")
		"mine":
			return _item_goal(index, "mine", _mine_item(index, renown), renown, seconds, "Mine")
		"craft":
			return _item_goal(index, "craft", _craft_item(index, renown), renown, seconds, "Craft")
		"ranch":
			return _item_goal(index, "ranch", _ranch_item(index, renown), renown, seconds, "Collect")
		"sell":
			var sold := _amount(seconds, _sell_rate(renown))
			var sold_word := "item" if sold == 1 else "items"
			return _goal("sell", "", sold, 1, "Sell %d %s" % [sold, sold_word], seconds)
		"gold":
			var earned := _amount(seconds, _gold_rate(renown))
			return _goal("gold", "", earned, 1, "Earn %d gold" % earned, seconds)
		"shop_upgrade":
			var ups := clampi(1 + int(seconds / 1800.0), 1, 40)
			var word := "time" if ups == 1 else "times"
			return _goal("shop_upgrade", "", ups, 1, "Upgrade a shop table %d %s" % [ups, word], float(ups) * 600.0)
		"workshop_upgrade":
			var buys := clampi(1 + int(seconds / 3600.0), 1, 20)
			var buy_word := "time" if buys == 1 else "times"
			return _goal("workshop_upgrade", "", buys, RenownUnlocks.DRYING_LEVEL, "Upgrade a workshop table %d %s" % [buys, buy_word], float(buys) * 900.0)
		"pet_skill":
			var xp := _amount(seconds, _pet_xp_rate(renown))
			return _goal("pet_skill", "", xp, 1, "Train pets for %d skill XP" % xp, seconds)
		"boon":
			var offers := _amount(seconds, 4.0)
			var offer_word := "offering" if offers == 1 else "offerings"
			return _goal("boon", "", offers, RenownUnlocks.BOONS_LEVEL, "Make %d boon %s" % [offers, offer_word], float(offers) * 900.0)
		"pets":
			var pet_goal := clampi(2 + int(index / 40), 2, PetCatalog.MAX_OWNED_PETS)
			return _goal("pets", "", pet_goal, 1, "Have %d pets" % pet_goal, 0.0)
		"shop_tables":
			var tables := clampi(6 + int(index / 30), 6, ItemShopCatalog.TABLE_COUNT)
			return _goal("shop_tables", "", tables, 1, "Have %d shop tables" % tables, 0.0)
		"workshop_tables":
			var craft_tables := clampi(2 + int(index / 50), 2, 12)
			return _goal("workshop_tables", "", craft_tables, RenownUnlocks.DRYING_LEVEL, "Have %d workshop tables" % craft_tables, 0.0)
		"farm_plots":
			var plots := clampi(6 + int(index / 40), 6, FarmCatalog.PLOT_COUNT)
			return _goal("farm_plots", "", plots, RenownUnlocks.FARM_LEVEL, "Have %d farm plots" % plots, 0.0)
		"ranch_animals":
			var animals := clampi(2 + int(index / 45), 2, RanchCatalog.MAX_ANIMALS)
			return _goal("ranch_animals", "", animals, RenownUnlocks.APIARY_LEVEL, "Have %d ranch animals" % animals, 0.0)
		"renown":
			var level := clampi(renown, 2, RenownLevels.MAX_LEVEL)
			return _goal("renown", "", level, level, "Reach renown %d" % level, 0.0)
		_:
			return {}


static func _kinds_for(renown: int) -> Array[String]:
	var kinds: Array[String] = ["forage", "sell", "gold", "shop_upgrade", "pets", "pet_skill", "shop_tables", "renown"]
	if renown >= RenownUnlocks.FARM_LEVEL:
		kinds.append("farm")
		kinds.append("farm_plots")
	if renown >= RenownUnlocks.DRYING_LEVEL:
		kinds.append("craft")
		kinds.append("workshop_upgrade")
		kinds.append("workshop_tables")
	if renown >= RenownUnlocks.APIARY_LEVEL:
		kinds.append("ranch")
		kinds.append("ranch_animals")
	if renown >= RenownUnlocks.MINING_LEVEL:
		kinds.append("mine")
	if renown >= RenownUnlocks.BOONS_LEVEL:
		kinds.append("boon")
	return kinds


static func _item_goal(index: int, kind: String, item_id: String, renown: int, seconds: float, verb: String) -> Dictionary:
	if item_id.is_empty():
		return {}
	var count := _amount(seconds, _item_rate(kind, item_id, renown))
	var unlock := _unlock_for(kind, item_id)
	return _goal(kind, item_id, count, unlock, "%s %d %s" % [verb, count, ItemCatalog.get_display_name(item_id)], seconds)


static func _is_ownership(kind: String) -> bool:
	return kind in ["pets", "shop_tables", "workshop_tables", "farm_plots", "ranch_animals", "renown"]


static func _goal(kind: String, item_id: String, count: int, unlock: int, text: String, seconds: float) -> Dictionary:
	return {
		"kind": kind,
		"item": item_id,
		"count": maxi(1, count),
		"unlock": maxi(1, unlock),
		"text": text,
		"seconds": seconds,
	}


static func _amount(seconds: float, per_hour: float) -> int:
	var raw := per_hour * seconds / 3600.0
	if raw < 8.0:
		return maxi(1, roundi(raw))
	if raw < 40.0:
		return maxi(1, int(round(raw / 5.0)) * 5)
	if raw < 200.0:
		return maxi(1, int(round(raw / 10.0)) * 10)
	return maxi(1, int(round(raw / 50.0)) * 50)


static func _forage_item(index: int, renown: int) -> String:
	var plants := RenownUnlocks.plants(renown)
	if plants.is_empty():
		return "wheat"
	## Late challenges stay on plants this renown can still find often.
	var pick := plants[index % plants.size()]
	if renown >= 20 and plants.size() > 4:
		pick = plants[plants.size() - 1 - (index % 4)]
	return pick


static func _farm_item(index: int, renown: int) -> String:
	var plants := RenownUnlocks.plants(renown)
	if plants.is_empty():
		return "wheat"
	if renown >= 20 and plants.size() > 6:
		return plants[plants.size() - 1 - (index % 6)]
	if index % 5 == 0:
		return "wheat"
	return plants[index % plants.size()]


static func _mine_item(index: int, renown: int) -> String:
	var ores := MineCatalog.unlocked_ores(renown)
	if ores.is_empty():
		return ""
	if renown >= 40:
		return ores[ores.size() - 1 - (index % mini(3, ores.size()))]
	return ores[index % ores.size()]


static func _craft_item(index: int, renown: int) -> String:
	var options: Array[String] = []
	if renown >= RenownUnlocks.DRYING_LEVEL:
		var plants := RenownUnlocks.plants(renown)
		if not plants.is_empty():
			options.append(WorkshopCatalog.dried_id(plants[index % plants.size()]))
	if renown >= RenownUnlocks.TINCTURE_LEVEL:
		options.append(DyeCatalog.id_for(DyeCatalog.DYE_COLORS[index % DyeCatalog.DYE_COLORS.size()]))
	if renown >= RenownUnlocks.CANDLE_LEVEL:
		options.append("candle_%s" % DyeCatalog.DYE_COLORS[index % DyeCatalog.DYE_COLORS.size()])
	if renown >= RenownUnlocks.CHICKEN_LEVEL:
		options.append("bread")
	if renown >= RenownUnlocks.SMUDGE_LEVEL:
		options.append(SmudgeCatalog.id_for("lavender"))
	if renown >= RenownUnlocks.BATH_LEVEL:
		options.append(BathCatalog.id_for("lavender"))
	if renown >= RenownUnlocks.OIL_LEVEL:
		options.append(OilCatalog.id_for_plant("lavender"))
	if renown >= RenownUnlocks.POULTICE_LEVEL:
		options.append("poultice_peppermint")
	if renown >= RenownUnlocks.JAR_LEVEL:
		options.append("jar_love")
	if renown >= RenownUnlocks.RUNE_LEVEL:
		options.append(RuneCatalog.id_for("salt"))
	if renown >= RenownUnlocks.SMELT_LEVEL:
		options.append("ingot_copper")
	if options.is_empty():
		return ""
	## Prefer the newest station so late crafts are late-game goods.
	if renown >= 17:
		return options[options.size() - 1 - (index % mini(3, options.size()))]
	return options[index % options.size()]


static func _ranch_item(index: int, renown: int) -> String:
	var options: Array[String] = ["wax", "honey"]
	if renown >= RenownUnlocks.CHICKEN_LEVEL:
		options.append("egg")
	if renown >= RenownUnlocks.COW_LEVEL:
		options.append("milk")
	return options[index % options.size()]


static func _unlock_for(kind: String, item_id: String) -> int:
	if kind == "mine":
		return RenownUnlocks.MINING_LEVEL
	if kind == "farm":
		var plant_unlock := 1
		if item_id in ForageCatalog.HERBS:
			plant_unlock = maxi(1, ForageCatalog.HERBS.find(item_id) - 1)
		return maxi(RenownUnlocks.FARM_LEVEL, plant_unlock)
	if kind == "ranch":
		if item_id == "egg":
			return RenownUnlocks.CHICKEN_LEVEL
		if item_id == "milk":
			return RenownUnlocks.COW_LEVEL
		return RenownUnlocks.APIARY_LEVEL
	if kind == "craft":
		if item_id.begins_with("dried_"):
			return RenownUnlocks.DRYING_LEVEL
		if item_id.begins_with("dye_"):
			return RenownUnlocks.TINCTURE_LEVEL
		if item_id.begins_with("candle_"):
			return RenownUnlocks.CANDLE_LEVEL
		if item_id == "bread":
			return RenownUnlocks.CHICKEN_LEVEL
		if item_id.begins_with("smudge_"):
			return RenownUnlocks.SMUDGE_LEVEL
		if item_id.begins_with("bath_"):
			return RenownUnlocks.BATH_LEVEL
		if item_id.begins_with("oil_"):
			return RenownUnlocks.OIL_LEVEL
		if item_id.begins_with("poultice"):
			return RenownUnlocks.POULTICE_LEVEL
		if item_id.begins_with("jar_"):
			return RenownUnlocks.JAR_LEVEL
		if item_id.begins_with("rune_"):
			return RenownUnlocks.RUNE_LEVEL
		if item_id.begins_with("ingot_"):
			return RenownUnlocks.SMELT_LEVEL
	if item_id in ForageCatalog.HERBS:
		return maxi(1, ForageCatalog.HERBS.find(item_id) - 1)
	if item_id in ForageCatalog.MINERALS:
		var stone := ForageCatalog.MINERALS.find(item_id)
		return clampi(1 + stone * ForageCatalog.STONE_LEVELS, 1, RenownLevels.MAX_LEVEL)
	return 1


static func _item_rate(kind: String, item_id: String, renown: int) -> float:
	match kind:
		"forage":
			return _forage_rate(item_id, renown)
		"farm":
			var plots := float(clampi(4 + int(renown / 3), FarmCatalog.START_PLOTS, FarmCatalog.PLOT_COUNT))
			var cycle := FarmCatalog.STAGE_SECONDS * 4.0 + PlantCatalog.harvest_seconds(item_id) * PetLevels.WORK_TIME_BASE
			return plots * 3600.0 / maxf(cycle, 1.0)
		"mine":
			var miners := 1.0 if renown < 30 else 2.0
			var each := PlantCatalog.harvest_seconds(item_id) * PetLevels.WORK_TIME_BASE + IdleSim.FORAGE_WALK_SECONDS_PER_ITEM / PetLevels.WALK_SPEED_BASE
			return miners * 0.28 * 3600.0 / maxf(each, 1.0)
		"craft":
			return _craft_rate(item_id)
		"ranch":
			var animals := 1.0
			if renown >= RenownUnlocks.CHICKEN_LEVEL:
				animals = 2.0
			if renown >= RenownUnlocks.COW_LEVEL:
				animals = 3.0
			if renown >= 30:
				animals = 6.0
			var cycle := (RanchCatalog.TEND_SECONDS + RanchCatalog.WAIT_SECONDS + RanchCatalog.TEND_SECONDS) * PetLevels.WORK_TIME_BASE
			var share := 0.5 if item_id in ["wax", "honey"] else 1.0
			return animals * RanchCatalog.PRODUCE_CHANCE * share * 3600.0 / maxf(cycle, 1.0)
		_:
			return 1.0


static func _forage_rate(item_id: String, renown: int) -> float:
	var pets := 1.0
	if renown >= RenownUnlocks.FORAGE_SLOT2_LEVEL:
		pets = 2.0
	if renown >= RenownUnlocks.FORAGE_SLOT3_LEVEL:
		pets = 3.0
	var chance := 0.08
	if item_id in ForageCatalog.MINERALS:
		chance = ForageCatalog.MINERAL_CHANCE / 100.0
	else:
		var slot := ForageCatalog.HERBS.find(item_id)
		var level_plant := clampi(renown - 1, 0, ForageCatalog.HERBS.size() - 1)
		if slot == level_plant:
			chance = ForageCatalog.PLANT_CHANCES[0] / 100.0
		elif slot == level_plant + 1:
			chance = ForageCatalog.PLANT_CHANCES[1] / 100.0
	var each := PlantCatalog.harvest_seconds(item_id) * PetLevels.WORK_TIME_BASE + IdleSim.FORAGE_WALK_SECONDS_PER_ITEM / PetLevels.WALK_SPEED_BASE
	return pets * chance * 3600.0 / maxf(each, 1.0)


static func _craft_rate(item_id: String) -> float:
	var seconds := 30.0
	if item_id.begins_with("dried_"):
		seconds = WorkshopCatalog.drying_seconds(WorkshopCatalog.plant_id_from_dried(item_id))
	elif item_id.begins_with("dye_"):
		seconds = WorkshopCatalog.BASE_BREW_SECONDS
	elif item_id.begins_with("candle_"):
		seconds = 40.0
	elif item_id.begins_with("jar_") or item_id.begins_with("rune_") or item_id.begins_with("ingot_"):
		seconds = 50.0
	else:
		seconds = 35.0
	var slots := 2.0 if item_id.begins_with("dried_") else 1.0
	return slots * 3600.0 / maxf(seconds * PetLevels.WORK_TIME_BASE, 1.0)


static func _sell_rate(renown: int) -> float:
	var tables := float(clampi(ItemShopCatalog.START_TABLES + int(renown / 8), ItemShopCatalog.START_TABLES, 16))
	var rolls := 3600.0 / ItemShopCatalog.SALE_INTERVAL_SECONDS
	return tables * rolls * ItemShopCatalog.sale_chance(renown)


static func _gold_rate(renown: int) -> float:
	var price := float(ItemShopCatalog.base_price("wheat")) * RenownLevels.sale_multiplier(renown)
	return _sell_rate(renown) * maxf(price, 1.0)


static func _pet_xp_rate(renown: int) -> float:
	var pets := 1.0
	if renown >= 10:
		pets = 2.0
	if renown >= 20:
		pets = 3.0
	return pets * 60.0 * PetLevels.XP_PER_MINUTE


static func _place_examples(built: Array[Dictionary]) -> void:
	_replace_near(built, 8, _goal("shop_upgrade", "", 1, 1, "Upgrade a shop table 1 time", 600.0))
	_replace_near(built, 36, _goal("pets", "", 6, 10, "Have 6 pets", 0.0))
	_replace_near(built, 70, _goal("shop_upgrade", "", 10, 1, "Upgrade a shop table 10 times", 6000.0))
	var hemp_seconds := 1000.0 / maxf(_item_rate("farm", "wheat", 12), 1.0) * 3600.0
	_replace_near(built, 90, _goal("farm", "wheat", 1000, RenownUnlocks.FARM_LEVEL, "Harvest 1000 Hemp", hemp_seconds))
	var quartz_unlock := _unlock_for("forage", "quartz")
	var quartz_seconds := 1000.0 / maxf(_forage_rate("quartz", quartz_unlock), 1.0) * 3600.0
	_replace_near(built, 430, _goal("forage", "quartz", 1000, quartz_unlock, "Collect 1000 Quartz", quartz_seconds))
	var mine_id := "ore_copper"
	var mine_seconds := 1000.0 / maxf(_item_rate("mine", mine_id, RenownUnlocks.MINING_LEVEL), 1.0) * 3600.0
	_replace_near(built, 300, _goal("mine", mine_id, 1000, RenownUnlocks.MINING_LEVEL, "Mine 1000 %s" % ItemCatalog.get_display_name(mine_id), mine_seconds))


static func _replace_near(built: Array[Dictionary], index: int, goal: Dictionary) -> void:
	if built.is_empty() or goal.is_empty():
		return
	var at := clampi(index, 0, built.size() - 1)
	built[at] = goal


## Early challenges Erika set by hand. These sit after the 10x pass so the
## amounts stay exactly as written, and later goals of the same kind stay put.
static func _pin_early_challenges(built: Array[Dictionary]) -> void:
	if built.size() > 2:
		built[2] = _goal("adventure_gold", "", 200, 1, "Earn 200 gold from adventuring", 0.0)
	if built.size() > 3:
		built[3] = _goal("shop_upgrade", "", 1, 1, "Upgrade a shop table 1 time", 600.0)
	if built.size() > 5:
		built[5] = _goal("pet_level", "", 2, 1, "Have a level 2 pet", 0.0)
	if built.size() > 6:
		built[6] = _goal("shop_table_buy", "", 1, 1, "Buy 1 new shop table", 0.0)
	if built.size() > 7:
		built[7] = _goal("renown", "", 5, 5, "Reach renown 5", 0.0)
	if built.size() > 8:
		built[8] = _goal("shop_upgrade", "", 3, 1, "Upgrade a shop table 3 times", 1800.0)
	if built.size() > 9:
		built[9] = _goal("shop_tables", "", 6, 1, "Have 6 shop tables", 0.0)
	if built.size() > 10:
		built[10] = _goal("forage", "lavender", 150, 1, "Collect 150 Lavender", 0.0)
	if built.size() > 12:
		built[12] = _goal("workshop_tables", "", 10, RenownUnlocks.DRYING_LEVEL, "Have 10 workshop tables", 0.0)
	if built.size() > 13:
		built[13] = _goal("forage", "thyme", 150, 2, "Collect 150 Thyme", 0.0)
	if built.size() > 15:
		built[15] = _goal("shop_gold", "", 1000, 1, "Earn 1000 gold from the shop", 0.0)
	if built.size() > 17:
		built[17] = _goal("pet_level_count", "", 2, 1, "Have 2 level 2 pets", 0.0)
	_keep_renown_rising(built)


## A later renown goal must not ask for less than an earlier one.
static func _keep_renown_rising(built: Array[Dictionary]) -> void:
	var floor_level := 0
	for i in built.size():
		var goal: Dictionary = built[i]
		if str(goal.get("kind", "")) != "renown":
			continue
		var level := int(goal.get("count", 2))
		if level < floor_level:
			level = floor_level
			goal["count"] = level
			goal["unlock"] = level
			goal["text"] = _goal_text(goal)
			built[i] = goal
		floor_level = level


## Counting goals and most ownership goals become 10 times larger.
## Pet counts stay as they are. Ownership stops at the game's cap.
static func _harden(built: Array[Dictionary]) -> void:
	for i in built.size():
		var goal: Dictionary = built[i]
		var kind := str(goal.get("kind", ""))
		var count := int(goal.get("count", 1))
		if kind == "pets":
			count = clampi(count, 1, PetCatalog.MAX_OWNED_PETS)
		else:
			count *= 10
			count = _cap_goal(kind, count)
		goal["count"] = count
		if kind == "renown":
			goal["unlock"] = count
		goal["text"] = _goal_text(goal)
		built[i] = goal


static func _cap_goal(kind: String, count: int) -> int:
	match kind:
		"shop_tables":
			return mini(count, ItemShopCatalog.TABLE_COUNT)
		"workshop_tables":
			return mini(count, WorkshopCatalog.GRID_COUNT)
		"farm_plots":
			return mini(count, FarmCatalog.PLOT_COUNT)
		"ranch_animals":
			return mini(count, RanchCatalog.MAX_ANIMALS)
		"renown":
			return clampi(count, 2, RenownLevels.MAX_LEVEL)
		_:
			return maxi(1, count)


## Each goal family keeps its places in the list, but its targets rise.
static func _raise_families(built: Array[Dictionary]) -> void:
	var slots := {}
	for i in built.size():
		var key := _family_key(built[i])
		if not slots.has(key):
			slots[key] = []
		(slots[key] as Array).append(i)
	for key in slots:
		var indexes: Array = slots[key]
		var counts: Array[int] = []
		for index in indexes:
			counts.append(int(built[index].get("count", 1)))
		counts.sort()
		for n in indexes.size():
			var index := int(indexes[n])
			var goal: Dictionary = built[index]
			goal["count"] = counts[n]
			if str(goal.get("kind", "")) == "renown":
				goal["unlock"] = counts[n]
			goal["text"] = _goal_text(goal)
			built[index] = goal


static func _family_key(goal: Dictionary) -> String:
	var kind := str(goal.get("kind", ""))
	var item_id := str(goal.get("item", ""))
	if item_id.is_empty():
		return kind
	return "%s:%s" % [kind, item_id]


static func _goal_text(goal: Dictionary) -> String:
	var kind := str(goal.get("kind", ""))
	var count := int(goal.get("count", 1))
	var item_id := str(goal.get("item", ""))
	var item_name := ItemCatalog.get_display_name(item_id) if not item_id.is_empty() else ""
	match kind:
		"forage", "ranch":
			return "Collect %d %s" % [count, item_name]
		"farm":
			return "Harvest %d %s" % [count, item_name]
		"mine":
			return "Mine %d %s" % [count, item_name]
		"craft":
			return "Craft %d %s" % [count, item_name]
		"sell":
			return "Sell %d %s" % [count, "item" if count == 1 else "items"]
		"gold":
			return "Earn %d gold" % count
		"adventure_gold":
			return "Earn %d gold from adventuring" % count
		"shop_gold":
			return "Earn %d gold from the shop" % count
		"shop_upgrade":
			return "Upgrade a shop table %d %s" % [count, "time" if count == 1 else "times"]
		"workshop_upgrade":
			return "Upgrade a workshop table %d %s" % [count, "time" if count == 1 else "times"]
		"pet_skill":
			return "Train pets for %d skill XP" % count
		"boon":
			return "Make %d boon %s" % [count, "offering" if count == 1 else "offerings"]
		"pets":
			return "Have %d pets" % count
		"pet_level":
			return "Have a level %d pet" % count
		"pet_level_count":
			return "Have %d level 2 pets" % count
		"shop_table_buy":
			return "Buy %d new shop table%s" % [count, "" if count == 1 else "s"]
		"shop_tables":
			return "Have %d shop tables" % count
		"workshop_tables":
			return "Have %d workshop tables" % count
		"farm_plots":
			return "Have %d farm plots" % count
		"ranch_animals":
			return "Have %d ranch animals" % count
		"renown":
			return "Reach renown %d" % count
		_:
			return str(goal.get("text", ""))
