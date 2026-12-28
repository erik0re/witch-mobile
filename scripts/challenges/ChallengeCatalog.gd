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
## Challenge indexes whose kind or item changed when a duplicate was replaced.
static var _progress_reset: Dictionary = {}
## How many later copies were replaced, and which capped families had to change goal.
static var duplicate_replacements: int = 0
static var capped_families_replaced: Array[String] = []


static func challenges() -> Array[Dictionary]:
	_ensure()
	return _challenges


static func challenge_at(index: int) -> Dictionary:
	_ensure()
	if index < 0 or index >= _challenges.size():
		return {}
	return _challenges[index]


## True when this slot used to be a different kind or item, so old progress should not carry over.
static func progress_kind_changed(index: int) -> bool:
	_ensure()
	return _progress_reset.has(index)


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
	_dedupe_texts(built)
	_rebalance_categories(built)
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
			var level := 2
			if item_id.is_valid_int():
				level = int(item_id)
			return "Have %d level %d pets" % [count, level]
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


## Keep the first copy of each exact goal text. Later copies become a new unique goal.
static func _dedupe_texts(built: Array[Dictionary]) -> void:
	_progress_reset.clear()
	duplicate_replacements = 0
	capped_families_replaced.clear()
	var original: Array[String] = []
	var first_at := {}
	for i in built.size():
		var text := str(built[i].get("text", ""))
		original.append(text)
		if not first_at.has(text):
			first_at[text] = i
	var used := {}
	for text in first_at:
		used[text] = true
	for i in built.size():
		if int(first_at.get(original[i], -1)) == i:
			continue
		if _hand_edited(i):
			continue
		var before: Dictionary = built[i]
		var replacement := _replacement_goal(built, i, original, first_at, used)
		if replacement.is_empty():
			continue
		built[i] = replacement
		used[str(replacement.get("text", ""))] = true
		duplicate_replacements += 1
		if str(before.get("kind", "")) != str(replacement.get("kind", "")) or str(before.get("item", "")) != str(replacement.get("item", "")):
			_progress_reset[i] = true
		if _at_family_cap(before):
			var family := str(before.get("kind", ""))
			if family not in capped_families_replaced:
				capped_families_replaced.append(family)


static func _hand_edited(index: int) -> bool:
	return index in [2, 3, 5, 6, 7, 8, 9, 10, 12, 13, 15, 17]


static func _at_family_cap(goal: Dictionary) -> bool:
	var cap := _family_cap(str(goal.get("kind", "")))
	return cap > 0 and int(goal.get("count", 0)) >= cap


static func _family_cap(kind: String) -> int:
	match kind:
		"shop_tables":
			return ItemShopCatalog.TABLE_COUNT
		"workshop_tables":
			return WorkshopCatalog.GRID_COUNT
		"farm_plots":
			return FarmCatalog.PLOT_COUNT
		"ranch_animals":
			return RanchCatalog.MAX_ANIMALS
		"renown":
			return RenownLevels.MAX_LEVEL
		"pets":
			return PetCatalog.MAX_OWNED_PETS
		"shop_upgrade":
			return ItemShopCatalog.TABLE_UPGRADE_MAX_LEVEL
		"pet_level":
			return PetLevels.MAX_LEVEL
		_:
			return 0


static func _replacement_goal(built: Array[Dictionary], index: int, original: Array[String], first_at: Dictionary, used: Dictionary) -> Dictionary:
	var raised := _raise_same_family(built, index, original, first_at, used)
	if not raised.is_empty():
		return raised
	return _different_goal(built, index, original, first_at, used)


static func _raise_same_family(built: Array[Dictionary], index: int, original: Array[String], first_at: Dictionary, used: Dictionary) -> Dictionary:
	var goal: Dictionary = built[index]
	var kind := str(goal.get("kind", ""))
	if _at_family_cap(goal):
		return {}
	var prev := _family_prev_count(built, index)
	var next := _family_next_kept_count(built, index, original, first_at)
	var cap := _family_cap(kind)
	var count := prev + 1
	while count > prev and (cap <= 0 or count <= cap) and (next <= 0 or count < next):
		var candidate := _with_count(goal, count)
		var text := str(candidate.get("text", ""))
		if not used.has(text):
			return candidate
		count += 1
	return {}


static func _different_goal(built: Array[Dictionary], index: int, original: Array[String], first_at: Dictionary, used: Dictionary) -> Dictionary:
	var renown := _content_renown(index)
	var kinds := _kinds_for(renown)
	for kind in kinds:
		if kind in ["shop_tables", "farm_plots", "workshop_tables", "ranch_animals", "renown", "pets", "pet_level", "pet_level_count"]:
			continue
		var goal := _goal_for_kind(index, renown, kind)
		if goal.is_empty():
			continue
		goal = _with_count(goal, int(goal.get("count", 1)) * 10)
		var fitted := _fit_family_count(built, index, goal, original, first_at, used)
		if not fitted.is_empty() and int(fitted.get("unlock", 1)) <= maxi(renown, 1):
			return fitted
	for kind in ["sell", "gold", "pet_skill", "shop_upgrade"]:
		var goal := _with_count(_goal_for_kind(index, maxi(renown, 1), kind), int(_goal_for_kind(index, maxi(renown, 1), kind).get("count", 1)) * 10)
		var fitted := _fit_family_count(built, index, goal, original, first_at, used)
		if not fitted.is_empty():
			return fitted
	return {}


static func _goal_for_kind(index: int, renown: int, kind: String) -> Dictionary:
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
			return _goal("sell", "", 1, 1, "Sell 1 item", seconds)
		"gold":
			return _goal("gold", "", 1, 1, "Earn 1 gold", seconds)
		"shop_upgrade":
			return _goal("shop_upgrade", "", 1, 1, "Upgrade a shop table 1 time", 600.0)
		"workshop_upgrade":
			return _goal("workshop_upgrade", "", 1, RenownUnlocks.DRYING_LEVEL, "Upgrade a workshop table 1 time", 900.0)
		"pet_skill":
			return _goal("pet_skill", "", 1, 1, "Train pets for 1 skill XP", seconds)
		"boon":
			return _goal("boon", "", 1, RenownUnlocks.BOONS_LEVEL, "Make 1 boon offering", 900.0)
		_:
			return {}


static func _fit_family_count(built: Array[Dictionary], index: int, goal: Dictionary, original: Array[String], first_at: Dictionary, used: Dictionary) -> Dictionary:
	var prev := _family_prev_count_for(built, index, goal)
	var next := _family_next_kept_count_for(built, index, goal, original, first_at)
	var cap := _family_cap(str(goal.get("kind", "")))
	var count := maxi(int(goal.get("count", 1)), prev + 1)
	var guard := 0
	while guard < 5000:
		if cap > 0 and count > cap:
			return {}
		if next > 0 and count >= next:
			return {}
		var candidate := _with_count(goal, count)
		if not used.has(str(candidate.get("text", ""))):
			return candidate
		count += 1
		guard += 1
	return {}


static func _with_count(goal: Dictionary, count: int) -> Dictionary:
	var next: Dictionary = goal.duplicate()
	next["count"] = count
	if str(next.get("kind", "")) == "renown":
		next["unlock"] = count
	next["text"] = _goal_text(next)
	return next


static func _family_prev_count(built: Array[Dictionary], index: int) -> int:
	return _family_prev_count_for(built, index, built[index])


static func _family_prev_count_for(built: Array[Dictionary], index: int, goal: Dictionary) -> int:
	var key := _family_key(goal)
	var prev := 0
	for i in index:
		if _family_key(built[i]) == key:
			prev = maxi(prev, int(built[i].get("count", 0)))
	return prev


static func _family_next_kept_count(built: Array[Dictionary], index: int, original: Array[String], first_at: Dictionary) -> int:
	return _family_next_kept_count_for(built, index, built[index], original, first_at)


static func _family_next_kept_count_for(built: Array[Dictionary], index: int, goal: Dictionary, original: Array[String], first_at: Dictionary) -> int:
	var key := _family_key(goal)
	var next := 0
	for i in range(index + 1, built.size()):
		if int(first_at.get(original[i], -1)) != i:
			continue
		if _family_key(built[i]) != key:
			continue
		var count := int(built[i].get("count", 0))
		if next <= 0 or count < next:
			next = count
	return next


## Spread the 500 challenges across the progression categories.
## Pet counts stop at 19 because each pet-count goal has to be a new higher count.
static func _rebalance_categories(built: Array[Dictionary]) -> void:
	var before: Array[Dictionary] = []
	for goal in built:
		before.append(goal.duplicate())
	var cats := _category_ids()
	var quota := {}
	for cat in cats:
		quota[cat] = 25
	quota["pets"] = 19
	for cat in ["pet_skill", "sell", "gold", "shop_upgrade", "collect", "farm"]:
		quota[cat] = 26
	var taken := {}
	for cat in cats:
		taken[cat] = 0
	for i in built.size():
		if _hand_edited(i):
			var kept := _category_of(built[i])
			taken[kept] = int(taken.get(kept, 0)) + 1
	var open: Array[int] = []
	for i in built.size():
		if not _hand_edited(i):
			open.append(i)
	## Place the categories with the latest unlocks first so they still get their share.
	var order: Array[String] = ["boon", "mine", "ranch_animals", "ranch", "workshop_tables", "workshop_upgrade", "craft", "farm", "farm_plots", "renown", "pets", "pet_level", "pet_skill", "sell", "gold", "adventure_gold", "shop_gold", "shop_table_buy", "shop_tables", "shop_upgrade", "forage"]
	for cat in order:
		var need := int(quota.get(cat, 0)) - int(taken.get(cat, 0))
		if need <= 0:
			continue
		var eligible: Array[int] = []
		for index in open:
			if _category_fits_slot(cat, index):
				eligible.append(index)
		if eligible.is_empty():
			continue
		var step := float(eligible.size()) / float(need)
		for n in need:
			var pick := int(floor(float(n) * step))
			pick = clampi(pick, 0, eligible.size() - 1)
			var chosen := eligible[pick]
			var guard := 0
			while chosen not in open and guard < eligible.size():
				pick = (pick + 1) % eligible.size()
				chosen = eligible[pick]
				guard += 1
			if chosen not in open:
				continue
			open.erase(chosen)
			built[chosen] = _category_stub(cat, chosen)
			taken[cat] = int(taken.get(cat, 0)) + 1
	## Any slot left over takes a category that is still short and already unlocked.
	for index in open:
		var fallback := ""
		for cat in cats:
			if int(taken.get(cat, 0)) >= int(quota.get(cat, 0)):
				continue
			if not _category_fits_slot(cat, index):
				continue
			fallback = cat
			break
		if fallback.is_empty():
			for cat in cats:
				if int(taken.get(cat, 0)) < int(quota.get(cat, 0)) + 1 and _category_fits_slot(cat, index):
					fallback = cat
					break
		if fallback.is_empty():
			fallback = "gold"
		built[index] = _category_stub(fallback, index)
		taken[fallback] = int(taken.get(fallback, 0)) + 1
	_assign_rising_counts(built)
	for i in built.size():
		if str(before[i].get("kind", "")) != str(built[i].get("kind", "")) or str(before[i].get("item", "")) != str(built[i].get("item", "")):
			_progress_reset[i] = true


static func _category_ids() -> Array[String]:
	return ["renown", "pets", "pet_level", "pet_skill", "sell", "adventure_gold", "shop_gold", "gold", "shop_table_buy", "shop_tables", "shop_upgrade", "workshop_tables", "workshop_upgrade", "farm_plots", "ranch_animals", "boon", "forage", "farm", "mine", "craft"]


static func _category_of(goal: Dictionary) -> String:
	var kind := str(goal.get("kind", ""))
	if kind in ["pet_level", "pet_level_count"]:
		return "pet_level"
	if kind in ["forage", "ranch"]:
		return "forage"
	return kind


static func _category_fits_slot(cat: String, index: int) -> bool:
	if _content_renown(index) < _category_unlock(cat):
		return false
	if cat == "pet_level" and index < 18:
		return false
	if cat == "shop_table_buy" and index < 7:
		return false
	if cat == "pets" and index < 4:
		return false
	if index < 2 and cat not in ["forage", "sell", "gold", "pet_skill"]:
		return false
	return true


static func _category_unlock(cat: String) -> int:
	match cat:
		"farm", "farm_plots":
			return RenownUnlocks.FARM_LEVEL
		"workshop_tables", "workshop_upgrade", "craft":
			return RenownUnlocks.DRYING_LEVEL
		"ranch", "ranch_animals":
			return RenownUnlocks.APIARY_LEVEL
		"mine":
			return RenownUnlocks.MINING_LEVEL
		"boon":
			return RenownUnlocks.BOONS_LEVEL
		"renown":
			return 2
		_:
			return 1


static func _category_stub(cat: String, index: int) -> Dictionary:
	var renown := maxi(_content_renown(index), _category_unlock(cat))
	match cat:
		"renown":
			return _goal("renown", "", 2, 2, "Reach renown 2", 0.0)
		"pets":
			return _goal("pets", "", 2, 1, "Have 2 pets", 0.0)
		"pet_level":
			return _goal("pet_level", "", 2, 1, "Have a level 2 pet", 0.0)
		"shop_table_buy":
			return _goal("shop_table_buy", "", 1, 1, "Buy 1 new shop table", 0.0)
		"shop_tables":
			return _goal("shop_tables", "", 5, 1, "Have 5 shop tables", 0.0)
		"workshop_tables":
			return _goal("workshop_tables", "", 2, RenownUnlocks.DRYING_LEVEL, "Have 2 workshop tables", 0.0)
		"farm_plots":
			return _goal("farm_plots", "", 5, RenownUnlocks.FARM_LEVEL, "Have 5 farm plots", 0.0)
		"ranch_animals":
			return _goal("ranch_animals", "", 2, RenownUnlocks.APIARY_LEVEL, "Have 2 ranch animals", 0.0)
		"adventure_gold":
			var adventure := _amount(target_seconds(index), _gold_rate(renown))
			return _goal("adventure_gold", "", adventure, 1, "Earn %d gold from adventuring" % adventure, 0.0)
		"shop_gold":
			var shop := _amount(target_seconds(index), _gold_rate(renown))
			return _goal("shop_gold", "", shop, 1, "Earn %d gold from the shop" % shop, 0.0)
		"forage":
			if renown >= RenownUnlocks.APIARY_LEVEL and index % 4 == 0:
				return _item_goal(index, "ranch", _ranch_item(index, renown), renown, target_seconds(index), "Collect")
			return _item_goal(index, "forage", _forage_item(index, renown), renown, target_seconds(index), "Collect")
		"farm":
			return _item_goal(index, "farm", _farm_item(index, renown), renown, target_seconds(index), "Harvest")
		"mine":
			return _item_goal(index, "mine", _mine_item(index, renown), renown, target_seconds(index), "Mine")
		"craft":
			return _item_goal(index, "craft", _craft_item(index, renown), renown, target_seconds(index), "Craft")
		"sell":
			var sold := _amount(target_seconds(index), _sell_rate(renown))
			return _goal("sell", "", sold, 1, "Sell %d %s" % [sold, "item" if sold == 1 else "items"], 0.0)
		"gold":
			var earned := _amount(target_seconds(index), _gold_rate(renown))
			return _goal("gold", "", earned, 1, "Earn %d gold" % earned, 0.0)
		"pet_skill":
			var xp := _amount(target_seconds(index), _pet_xp_rate(renown))
			return _goal("pet_skill", "", xp, 1, "Train pets for %d skill XP" % xp, 0.0)
		"shop_upgrade":
			var ups := clampi(1 + int(target_seconds(index) / 1800.0), 1, 40)
			return _goal("shop_upgrade", "", ups, 1, "Upgrade a shop table %d %s" % [ups, "time" if ups == 1 else "times"], 0.0)
		"workshop_upgrade":
			var craft_ups := clampi(1 + int(target_seconds(index) / 3600.0), 1, 20)
			return _goal("workshop_upgrade", "", craft_ups, RenownUnlocks.DRYING_LEVEL, "Upgrade a workshop table %d %s" % [craft_ups, "time" if craft_ups == 1 else "times"], 0.0)
		"boon":
			var offers := _amount(target_seconds(index), 4.0)
			return _goal("boon", "", offers, RenownUnlocks.BOONS_LEVEL, "Make %d boon %s" % [offers, "offering" if offers == 1 else "offerings"], 0.0)
		_:
			return _goal_for_kind(index, renown, cat)


static func _assign_rising_counts(built: Array[Dictionary]) -> void:
	var used := {}
	for i in built.size():
		if _hand_edited(i):
			used[str(built[i].get("text", ""))] = true
	var groups := {}
	for i in built.size():
		var cat := _category_of(built[i])
		if not groups.has(cat):
			groups[cat] = []
		(groups[cat] as Array).append(i)
	for cat in groups:
		var indexes: Array = groups[cat]
		if str(cat) == "pet_level":
			_assign_pet_level_counts(built, indexes, used)
		else:
			_assign_category_counts(built, str(cat), indexes, used)


static func _assign_pet_level_counts(built: Array[Dictionary], indexes: Array, used: Dictionary) -> void:
	var level := 2
	var pets := 2
	for index_variant in indexes:
		var index := int(index_variant)
		if _hand_edited(index):
			continue
		pets += 1
		if pets > PetCatalog.MAX_OWNED_PETS:
			level += 1
			pets = 2
		var item_id := "" if level == 2 else str(level)
		var goal := _goal("pet_level_count", item_id, pets, 1, "Have %d level %d pets" % [pets, level], 0.0)
		built[index] = goal
		used[str(goal.get("text", ""))] = true


static func _assign_category_counts(built: Array[Dictionary], cat: String, indexes: Array, used: Dictionary) -> void:
	var prev := 0
	for n in indexes.size():
		var index := int(indexes[n])
		if _hand_edited(index):
			prev = maxi(prev, _rise_value(built[index]))
			continue
		var goal: Dictionary = built[index]
		var want := prev + 1
		if cat in ["sell", "gold", "adventure_gold", "shop_gold", "pet_skill", "shop_upgrade", "workshop_upgrade", "boon", "forage", "farm", "mine", "craft"]:
			var scaled := int(goal.get("count", 1)) * 10
			want = maxi(want, scaled)
			if scaled <= prev:
				var step := maxi(1, int(round(float(prev) * 0.1)))
				if step < 2 and prev >= 10:
					step = 2
				want = prev + step
		var ceiling := _next_hand_rise(built, cat, index)
		want = _cap_rise(cat, prev, want)
		if ceiling > 0 and want >= ceiling:
			want = ceiling - 1
		var guard := 0
		while guard < 4000:
			if ceiling > 0 and want >= ceiling:
				break
			if want <= prev:
				break
			var candidate := _goal_with_rise(goal, cat, want)
			var text := str(candidate.get("text", ""))
			if not used.has(text) and _rise_value(candidate) > prev:
				built[index] = candidate
				used[text] = true
				prev = _rise_value(candidate)
				break
			want += 1
			want = _cap_rise(cat, prev, want)
			guard += 1


static func _rise_value(goal: Dictionary) -> int:
	var kind := str(goal.get("kind", ""))
	if kind == "pet_level_count":
		var level := 2
		var item_id := str(goal.get("item", ""))
		if item_id.is_valid_int():
			level = int(item_id)
		return level * 100 + int(goal.get("count", 1))
	if kind == "pet_level":
		return int(goal.get("count", 1))
	return int(goal.get("count", 1))


static func _next_hand_rise(built: Array[Dictionary], cat: String, index: int) -> int:
	for i in range(index + 1, built.size()):
		if _hand_edited(i) and _category_of(built[i]) == cat:
			return _rise_value(built[i])
	return 0


static func _cap_rise(cat: String, prev: int, want: int) -> int:
	if cat == "pet_level" and prev >= 100:
		return clampi(want, prev + 1, 100 + PetCatalog.MAX_OWNED_PETS)
	if cat == "pet_level" and want >= 100:
		return want
	return _cap_category_count(cat, {}, want)


static func _cap_category_count(cat: String, goal: Dictionary, count: int) -> int:
	match cat:
		"renown":
			return clampi(count, 2, RenownLevels.MAX_LEVEL)
		"pets":
			return clampi(count, 2, PetCatalog.MAX_OWNED_PETS)
		"pet_level":
			return clampi(count, 2, PetLevels.MAX_LEVEL)
		"shop_tables":
			return clampi(count, 5, ItemShopCatalog.TABLE_COUNT)
		"workshop_tables":
			return clampi(count, 2, WorkshopCatalog.GRID_COUNT)
		"farm_plots":
			return clampi(count, 5, FarmCatalog.PLOT_COUNT)
		"ranch_animals":
			return clampi(count, 2, RanchCatalog.MAX_ANIMALS)
		"shop_upgrade":
			return clampi(count, 1, ItemShopCatalog.TABLE_UPGRADE_MAX_LEVEL)
		"shop_table_buy":
			return clampi(count, 1, ItemShopCatalog.TABLE_COUNT - ItemShopCatalog.START_TABLES)
		_:
			return maxi(1, count)


static func _goal_with_rise(goal: Dictionary, cat: String, want: int) -> Dictionary:
	if cat == "pet_level":
		if want >= 100:
			var pets := want - 100
			return _goal("pet_level_count", "", pets, 1, "Have %d level 2 pets" % pets, 0.0)
		return _goal("pet_level", "", want, 1, "Have a level %d pet" % want, 0.0)
	var next := _with_count(goal, want)
	if cat == "renown":
		next["unlock"] = want
		next["text"] = _goal_text(next)
	return next
