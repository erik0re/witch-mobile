class_name RenownUnlocks
extends RefCounted
## What the player can actually obtain at a renown level, and which jobs
## are open. Foraging and the fashion store are available from renown 1. After that:
##   2 farm, 3 workshop drying, 5 teas, 6 the ranch, 7 candles, 8 chickens and the oven,
##   9 incense, 10 a second foraging pet, 11 bath bombs, 13 oils, 15 poultices and cows,
##   17 spell jars, 19 rune sets, 20 a third foraging pet.
## Renown N also opens foraging levels 1..N (through the last herb). The mining
## place, its first level, the smelting table, and the jewelry table open at renown 25. Each renown
## after that opens the next mining level. Boons opens at renown 50. Fresh plants, their seeds, minerals,
## ores, and fossils can be requested as soon as they drop.
## Dried plants, tinctures, wax, honey, eggs, milk, candles, jars, incense, oils, rune sets, pancakes, breads, cakes, ingots, and jewelry join the list
## only once the station that makes them is open, and only from ingredients this
## renown can already get. Finished jewelry (a set ring or crown, a necklace,
## a beaded bracelet, or a pendulum) is checked on demand (has_item)
## rather than listed, since every piece takes every stone.

const FARM_LEVEL := 2
## Gold to buy one extra pet slot after that slot's renown unlock.
const PET_SLOT_PRICE := 1000
## Second foraging pet slot. Foraging itself is open from renown 1.
const FORAGE_SLOT2_LEVEL := 10
## Third foraging pet slot.
const FORAGE_SLOT3_LEVEL := 20
const FASHION_LEVEL := 1
const DRYING_LEVEL := 3
const TINCTURE_LEVEL := 5
const APIARY_LEVEL := 6
const CANDLE_LEVEL := 7
const CHICKEN_LEVEL := 8
const COW_LEVEL := 15
const SMUDGE_LEVEL := 9
const BATH_LEVEL := 11
const OIL_LEVEL := 13
const POULTICE_LEVEL := 15
const JAR_LEVEL := 17
const RUNE_LEVEL := 19
## Mining place and mining level 1. Each later renown opens the next mine level.
const MINING_LEVEL := 25
## Smelting and stone setting share the jewelry table at renown 25.
const SMELT_LEVEL := 25
## Home-menu Boons page.
const BOONS_LEVEL := 50


## How many pets can work one job at once. One once the job is open, then a
## second at renown 10 and a third at renown 20. A job that opens later keeps
## those extra slots locked until the job itself is open.
static func job_slot_limit(renown_level: int, job_level: int) -> int:
	if renown_level < job_level:
		return 0
	if renown_level >= maxi(FORAGE_SLOT3_LEVEL, job_level) and renown_level >= FORAGE_SLOT3_LEVEL:
		return 3
	if renown_level >= FORAGE_SLOT2_LEVEL and job_level <= FORAGE_SLOT2_LEVEL:
		return 2
	return 1


## Renown shown on a slot row. The slot's own unlock, or the job's unlock if
## that comes later.
static func job_slot_renown(slot: int, job_level: int) -> int:
	var need := FORAGE_SLOT2_LEVEL if slot <= 2 else FORAGE_SLOT3_LEVEL
	return maxi(need, job_level)


## How many pets can forage at once. One at the start, then one more at each
## slot unlock.
static func forage_slot_limit(renown_level: int) -> int:
	return job_slot_limit(renown_level, 1)


static func farm_unlocked(renown_level: int) -> bool:
	return renown_level >= FARM_LEVEL


static func drying_unlocked(renown_level: int) -> bool:
	return renown_level >= DRYING_LEVEL


static func tincture_unlocked(renown_level: int) -> bool:
	return renown_level >= TINCTURE_LEVEL


static func apiary_unlocked(renown_level: int) -> bool:
	return renown_level >= APIARY_LEVEL


static func chicken_unlocked(renown_level: int) -> bool:
	return renown_level >= CHICKEN_LEVEL


static func cow_unlocked(renown_level: int) -> bool:
	return renown_level >= COW_LEVEL


static func candle_unlocked(renown_level: int) -> bool:
	return renown_level >= CANDLE_LEVEL


static func smudge_unlocked(renown_level: int) -> bool:
	return renown_level >= SMUDGE_LEVEL


static func bath_unlocked(renown_level: int) -> bool:
	return renown_level >= BATH_LEVEL


static func oil_unlocked(renown_level: int) -> bool:
	return renown_level >= OIL_LEVEL


static func poultice_unlocked(renown_level: int) -> bool:
	return renown_level >= POULTICE_LEVEL


static func jar_unlocked(renown_level: int) -> bool:
	return renown_level >= JAR_LEVEL


static func rune_unlocked(renown_level: int) -> bool:
	return renown_level >= RUNE_LEVEL


## The oven opens with chickens, once wheat and eggs can both be had.
static func oven_level() -> int:
	return CHICKEN_LEVEL


static func oven_unlocked(renown_level: int) -> bool:
	return renown_level >= oven_level()


static func smelt_unlocked(renown_level: int) -> bool:
	return renown_level >= SMELT_LEVEL


static func mining_place_level() -> int:
	return MINING_LEVEL


static func mining_unlocked(renown_level: int) -> bool:
	return renown_level >= mining_place_level()


static func boons_unlocked(renown_level: int) -> bool:
	return renown_level >= BOONS_LEVEL


## Renown required to open a home-menu place, or 0 if it is never locked.
static func place_level(id: StringName) -> int:
	var key := String(id)
	if key == "farm":
		return FARM_LEVEL
	if key == "fashion":
		return FASHION_LEVEL
	if key == "workshop":
		return DRYING_LEVEL
	if key == "apiary":
		return APIARY_LEVEL
	if key == "mining":
		return mining_place_level()
	if key == "boons":
		return BOONS_LEVEL
	return 0

static var _cache: Dictionary = {}


static func plants(renown_level: int) -> Array[String]:
	return _entry(renown_level)["plants"]


static func seeds(renown_level: int) -> Array[String]:
	return _entry(renown_level)["seeds"]


static func minerals(renown_level: int) -> Array[String]:
	return _entry(renown_level)["minerals"]


static func dried(renown_level: int) -> Array[String]:
	return _entry(renown_level)["dried"]


static func tinctures(renown_level: int) -> Array[String]:
	return _entry(renown_level)["tinctures"]


static func candles(renown_level: int) -> Array[String]:
	return _entry(renown_level)["candles"]


static func jars(renown_level: int) -> Array[String]:
	return _entry(renown_level)["jars"]


static func baths(renown_level: int) -> Array[String]:
	return _entry(renown_level)["baths"]


static func poultices(renown_level: int) -> Array[String]:
	return _entry(renown_level)["poultices"]


static func smudges(renown_level: int) -> Array[String]:
	return _entry(renown_level)["smudges"]


static func oils(renown_level: int) -> Array[String]:
	return _entry(renown_level)["oils"]


static func runes(renown_level: int) -> Array[String]:
	return _entry(renown_level)["runes"]


static func pancakes(renown_level: int) -> Array[String]:
	return _entry(renown_level)["pancakes"]


static func breads(renown_level: int) -> Array[String]:
	return _entry(renown_level)["breads"]


static func cakes(renown_level: int) -> Array[String]:
	return _entry(renown_level)["cakes"]


static func ores(renown_level: int) -> Array[String]:
	return _entry(renown_level)["ores"]


## Metal ingots the smelting table can make from ores this renown can find.
static func ingots(renown_level: int) -> Array[String]:
	return _entry(renown_level)["ingots"]


static func fossils(renown_level: int) -> Array[String]:
	return _entry(renown_level)["fossils"]


## Plain rings, base chains, and crowns the jewelry table can shape.
static func jewelry(renown_level: int) -> Array[String]:
	return _entry(renown_level)["jewelry"]


static func has_item(renown_level: int, item_id: String) -> bool:
	if JewelryCatalog.is_finished(item_id):
		return JewelryCatalog.finished_unlocked(renown_level, item_id)
	return bool(_entry(renown_level)["ids"].has(item_id))


## What reaching `level` newly gives, for the level-up popup. Sale prices and
## harvest speed always move. A station is named on the level that opens it. Foraging
## names the new level plus the plant and mineral it adds. Candles and jars
## that first become craftable on a later level are named then.
static func level_up_benefits(level: int) -> PackedStringArray:
	var lines: PackedStringArray = []
	var prev := level - 1
	lines.append("Sale prices %s" % RenownLevels.multiplier_text(RenownLevels.sale_multiplier(level)))
	lines.append("Harvest speed %s" % RenownLevels.harvest_speed_text(RenownLevels.harvest_speed(level)))
	if level == FARM_LEVEL:
		lines.append("Farm")
	if level == DRYING_LEVEL:
		lines.append("Drying station")
	if level == TINCTURE_LEVEL:
		lines.append("Dyes")
	if level == APIARY_LEVEL:
		lines.append("Ranch")
	for tier in range(1, ItemShopCatalog.TIER_COUNT):
		if level == ItemShopCatalog.tier_unlock(tier):
			lines.append(ItemShopCatalog.tier_name(tier))
	if level == CANDLE_LEVEL:
		lines.append("Candles")
	if level == CHICKEN_LEVEL:
		lines.append("Chickens")
	if level == COW_LEVEL:
		lines.append("Cows")
	for station in WorkshopStations.recipe_stations():
		if level == station.unlock_level:
			lines.append(station.unlock_text)
	if level >= 1 and level <= ForageCatalog.level_count():
		lines.append("Foraging level %d" % level)
	if level == mining_place_level():
		lines.append("Mining")
	if level == BOONS_LEVEL:
		lines.append("Boons")
	var mining_number := level - MINING_LEVEL + 1
	if mining_number >= 1 and mining_number <= MineCatalog.level_count():
		lines.append("Mining level %d" % mining_number)
	for ore_id in _added(ores(level), ores(prev)):
		lines.append(ItemCatalog.get_display_name(ore_id))
	for fossil_id in _added(fossils(level), fossils(prev)):
		lines.append(ItemCatalog.get_display_name(fossil_id))
	for plant in _added(plants(level), plants(prev)):
		lines.append(ItemCatalog.get_display_name(plant))
	for mineral in _added(minerals(level), minerals(prev)):
		lines.append(ItemCatalog.get_display_name(mineral))
	if level > CANDLE_LEVEL:
		var named_scent := false
		for candle in _added(candles(level), candles(prev)):
			if not CandleCatalog.oil_plant_of(candle).is_empty():
				if not named_scent:
					lines.append("Scented candles")
					named_scent = true
				continue
			lines.append(ItemCatalog.get_display_name(candle))
	if level > JAR_LEVEL:
		for jar_id in _added(jars(level), jars(prev)):
			lines.append(ItemCatalog.get_display_name(jar_id))
	if level > BATH_LEVEL:
		for bath_id in _added(baths(level), baths(prev)):
			lines.append(ItemCatalog.get_display_name(bath_id))
	if level > SMUDGE_LEVEL:
		var new_pairs := 0
		for smudge_id in _added(smudges(level), smudges(prev)):
			if SmudgeCatalog.plants_of(smudge_id).size() > 1:
				new_pairs += 1
			else:
				lines.append(ItemCatalog.get_display_name(smudge_id))
		if new_pairs == 1:
			lines.append("1 two-scent incense")
		elif new_pairs > 1:
			lines.append("%d two-scent incense" % new_pairs)
	if level > OIL_LEVEL:
		for oil_id in _added(oils(level), oils(prev)):
			lines.append(ItemCatalog.get_display_name(oil_id))
	if level > POULTICE_LEVEL:
		for poultice_id in _added(poultices(level), poultices(prev)):
			lines.append(ItemCatalog.get_display_name(poultice_id))
	if level > RUNE_LEVEL:
		for rune_id in _added(runes(level), runes(prev)):
			lines.append(ItemCatalog.get_display_name(rune_id))
	return lines


## A jar ingredient is ready when this renown can already make or find it.
static func _jar_ingredient_ready(item_id: String, plant_set: Dictionary, mineral_set: Dictionary, candle_set: Dictionary, level: int) -> bool:
	if mineral_set.has(item_id) or candle_set.has(item_id):
		return true
	var dried_plant := WorkshopCatalog.plant_id_from_dried(item_id)
	if not dried_plant.is_empty():
		return drying_unlocked(level) and plant_set.has(dried_plant)
	var incense_plant := SmudgeCatalog.plant_of(item_id)
	if not incense_plant.is_empty():
		return smudge_unlocked(level) and plant_set.has(SmudgeCatalog.HEMP_ID) and plant_set.has(incense_plant)
	return plant_set.has(item_id)


static func _plants_ready(item_id: String, plant_set: Dictionary) -> bool:
	for plant_id in OvenCatalog.plants_of(item_id):
		if not plant_set.has(plant_id):
			return false
	return true


static func _added(now: Array, before: Array) -> Array[String]:
	var seen := {}
	for item_id in before:
		seen[str(item_id)] = true
	var out: Array[String] = []
	for item_id in now:
		var key := str(item_id)
		if seen.has(key):
			continue
		out.append(key)
	return out


static func _entry(renown_level: int) -> Dictionary:
	var level := clampi(renown_level, 1, RenownLevels.MAX_LEVEL)
	if _cache.has(level):
		return _cache[level]
	var built := _build(level)
	_cache[level] = built
	return built


static func _build(level: int) -> Dictionary:
	var cap := mini(ForageCatalog.level_count(), level)
	var plant_list := ForageCatalog.unlocked_plants(cap)
	var seed_list: Array[String] = []
	var dried_list: Array[String] = []
	var tincture_list: Array[String] = []
	var dye_colors := {}
	var plant_set := {}
	var can_dry := drying_unlocked(level)
	var can_brew := tincture_unlocked(level)
	for plant in plant_list:
		plant_set[plant] = true
		seed_list.append(ForageCatalog.seed_id_for(plant))
		if can_dry:
			dried_list.append(WorkshopCatalog.dried_id(plant))
		var color := DyeCatalog.plant_color(plant)
		if can_brew and not color.is_empty():
			dye_colors[color] = true
	if can_brew:
		for color in DyeCatalog.DYE_COLORS:
			if dye_colors.has(color):
				tincture_list.append(DyeCatalog.id_for(color))

	var candle_list: Array[String] = []
	var candle_set := {}
	if candle_unlocked(level):
		for color in WorkshopCatalog.CRAFT_CANDLE_COLORS:
			var ready := true
			for dye in WorkshopCatalog.dyes_for(color):
				if not dye_colors.has(dye):
					ready = false
					break
			if not ready:
				continue
			var candle := WorkshopCatalog.candle_id(color)
			candle_list.append(candle)
			candle_set[candle] = true
		if oil_unlocked(level):
			for plant in OilCatalog.scent_plants():
				if not plant_set.has(plant):
					continue
				for color in WorkshopCatalog.CRAFT_CANDLE_COLORS:
					var ready := true
					for dye in WorkshopCatalog.dyes_for(color):
						if not dye_colors.has(dye):
							ready = false
							break
					if not ready:
						continue
					var scented := CandleCatalog.scent_id(color, plant)
					candle_list.append(scented)
					candle_set[scented] = true

	var mineral_list: Array[String] = []
	var mineral_set := {}
	for number in range(1, cap + 1):
		var mineral := ForageCatalog.mineral_for_level(number)
		if mineral_set.has(mineral):
			continue
		mineral_set[mineral] = true
		mineral_list.append(mineral)
	for stone_id in MineCatalog.unlocked_stones(level):
		if mineral_set.has(stone_id):
			continue
		mineral_set[stone_id] = true
		mineral_list.append(stone_id)

	var ore_list := MineCatalog.unlocked_ores(level)
	var fossil_list := MineCatalog.unlocked_fossils(level)

	var jar_list: Array[String] = []
	if jar_unlocked(level):
		for jar_id in WorkshopCatalog.JAR_IDS:
			var ready := true
			for ingredient in WorkshopCatalog.jar_ingredients(jar_id):
				if _jar_ingredient_ready(ingredient, plant_set, mineral_set, candle_set, level):
					continue
				ready = false
				break
			if ready:
				jar_list.append(jar_id)

	var bath_list: Array[String] = []
	if bath_unlocked(level) and mineral_set.has(BathCatalog.SALT_ID):
		for plant in BathCatalog.PLANTS:
			if plant_set.has(plant):
				bath_list.append(BathCatalog.id_for(plant))

	var smudge_list: Array[String] = []
	if smudge_unlocked(level) and plant_set.has(SmudgeCatalog.HEMP_ID):
		for plant in SmudgeCatalog.PLANTS:
			if plant_set.has(plant):
				smudge_list.append(SmudgeCatalog.id_for(plant))
		for recipe in SmudgeCatalog.pair_ids():
			var pair := SmudgeCatalog.plants_of(recipe)
			if pair.size() == 2 and plant_set.has(pair[0]) and plant_set.has(pair[1]):
				smudge_list.append(recipe)

	var oil_list: Array[String] = []
	if oil_unlocked(level) and plant_set.has(OilCatalog.HEMP_ID):
		oil_list.append(OilCatalog.PLAIN_ID)
		for oil_id in OilCatalog.ids():
			if oil_id == OilCatalog.PLAIN_ID:
				continue
			var scent := OilCatalog.scent_plant_of(oil_id)
			if not scent.is_empty() and plant_set.has(scent):
				oil_list.append(oil_id)

	var poultice_list: Array[String] = []
	if poultice_unlocked(level) and apiary_unlocked(level):
		for poultice_id in PoulticeCatalog.IDS:
			var poultice_ready := true
			for plant_id in PoulticeCatalog.plants_of(poultice_id):
				if not plant_set.has(plant_id):
					poultice_ready = false
					break
			if poultice_ready:
				poultice_list.append(poultice_id)

	var rune_list: Array[String] = []
	if rune_unlocked(level):
		for stone_id in mineral_list:
			rune_list.append(RuneCatalog.id_for(stone_id))

	var pancake_list: Array[String] = []
	var bread_list: Array[String] = []
	var cake_list: Array[String] = []
	if oven_unlocked(level) and chicken_unlocked(level) and drying_unlocked(level):
		for bread_id in OvenCatalog.BREAD_IDS:
			if _plants_ready(bread_id, plant_set):
				bread_list.append(bread_id)
		if cow_unlocked(level):
			for pancake_id in OvenCatalog.PANCAKE_IDS:
				if _plants_ready(pancake_id, plant_set):
					pancake_list.append(pancake_id)
			for cake_id in OvenCatalog.CAKE_IDS:
				if _plants_ready(cake_id, plant_set):
					cake_list.append(cake_id)

	var ingot_list: Array[String] = []
	if smelt_unlocked(level):
		ingot_list = IngotCatalog.ids_for_ores(ore_list)

	var jewelry_list: Array[String] = []
	if smelt_unlocked(level):
		jewelry_list = JewelryCatalog.pieces_for_ores(ore_list)

	var ids := {}
	for item_id in jewelry_list:
		ids[item_id] = true
	for item_id in plant_list:
		ids[item_id] = true
	for item_id in seed_list:
		ids[item_id] = true
	for item_id in mineral_list:
		ids[item_id] = true
	for item_id in dried_list:
		ids[item_id] = true
	for item_id in tincture_list:
		ids[item_id] = true
	for item_id in candle_list:
		ids[item_id] = true
	for item_id in jar_list:
		ids[item_id] = true
	for item_id in bath_list:
		ids[item_id] = true
	for item_id in smudge_list:
		ids[item_id] = true
	for item_id in oil_list:
		ids[item_id] = true
	for item_id in poultice_list:
		ids[item_id] = true
	for item_id in rune_list:
		ids[item_id] = true
	for item_id in pancake_list:
		ids[item_id] = true
	for item_id in bread_list:
		ids[item_id] = true
	for item_id in cake_list:
		ids[item_id] = true
	for item_id in ore_list:
		ids[item_id] = true
	for item_id in ingot_list:
		ids[item_id] = true
	for item_id in fossil_list:
		ids[item_id] = true
	if apiary_unlocked(level):
		ids[WorkshopCatalog.WAX_ID] = true
		ids[RanchCatalog.HONEY_ID] = true
		if chicken_unlocked(level):
			ids[RanchCatalog.EGG_ID] = true
		if cow_unlocked(level):
			ids[RanchCatalog.MILK_ID] = true
		for plant in plant_list:
			ids[RanchCatalog.flavored_honey_id(plant)] = true

	return {
		"plants": plant_list,
		"seeds": seed_list,
		"minerals": mineral_list,
		"dried": dried_list,
		"tinctures": tincture_list,
		"candles": candle_list,
		"jars": jar_list,
		"baths": bath_list,
		"smudges": smudge_list,
		"oils": oil_list,
		"poultices": poultice_list,
		"runes": rune_list,
		"pancakes": pancake_list,
		"breads": bread_list,
		"cakes": cake_list,
		"ores": ore_list,
		"ingots": ingot_list,
		"fossils": fossil_list,
		"jewelry": jewelry_list,
		"ids": ids,
	}
