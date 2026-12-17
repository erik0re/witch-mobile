class_name RenownUnlocks
extends RefCounted
## What the player can actually obtain at a renown level, and which jobs
## are open. Foraging and the fashion store are available from renown 1. After that:
##   2 farm, 3 workshop drying, 4 tinctures, 5 ranch, 6 candles,
##   7 the jar crafting station.
## Renown N also opens foraging levels 1..N (through the last herb). The mining
## place, its first level, and the smelting table open at renown 15. Each renown
## after that opens the next mining level. Fresh plants, their seeds, minerals,
## ores, and fossils can be requested as soon as they drop.
## Dried plants, tinctures, wax, honey, candles, jars, and jewelry join the list
## only once the station that makes them is open, and only from ingredients this
## renown can already get. Stone-set jewelry is checked on demand (has_item)
## rather than listed, since every piece takes every stone.

const FARM_LEVEL := 2
const FASHION_LEVEL := 1
const DRYING_LEVEL := 3
const TINCTURE_LEVEL := 4
const APIARY_LEVEL := 5
const CANDLE_LEVEL := 6
## Spell jars, the last workshop row.
const JAR_LEVEL := 7
## Mining place and mining level 1. Each later renown opens the next mine level.
const MINING_LEVEL := 15
## Smelting table: rings, necklaces, and crowns from mined metal.
const SMELT_LEVEL := 15


static func farm_unlocked(renown_level: int) -> bool:
	return renown_level >= FARM_LEVEL


static func drying_unlocked(renown_level: int) -> bool:
	return renown_level >= DRYING_LEVEL


static func tincture_unlocked(renown_level: int) -> bool:
	return renown_level >= TINCTURE_LEVEL


static func apiary_unlocked(renown_level: int) -> bool:
	return renown_level >= APIARY_LEVEL


static func candle_unlocked(renown_level: int) -> bool:
	return renown_level >= CANDLE_LEVEL


static func jar_unlocked(renown_level: int) -> bool:
	return renown_level >= JAR_LEVEL


static func smelt_unlocked(renown_level: int) -> bool:
	return renown_level >= SMELT_LEVEL


static func mining_place_level() -> int:
	return MINING_LEVEL


static func mining_unlocked(renown_level: int) -> bool:
	return renown_level >= mining_place_level()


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


static func ores(renown_level: int) -> Array[String]:
	return _entry(renown_level)["ores"]


static func fossils(renown_level: int) -> Array[String]:
	return _entry(renown_level)["fossils"]


## Plain rings, necklaces, and crowns the smelting table can make.
static func jewelry(renown_level: int) -> Array[String]:
	return _entry(renown_level)["jewelry"]


static func has_item(renown_level: int, item_id: String) -> bool:
	if JewelryCatalog.is_set(item_id):
		return JewelryCatalog.set_unlocked(renown_level, item_id)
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
	elif level == TINCTURE_LEVEL:
		lines.append("Teas")
	elif level == APIARY_LEVEL:
		lines.append("Ranch")
	elif level == CANDLE_LEVEL:
		lines.append("Candles")
	for station in WorkshopStations.recipe_stations():
		if level == station.unlock_level:
			lines.append(station.unlock_text)
	if level >= 1 and level <= ForageCatalog.level_count():
		lines.append("Foraging level %d" % level)
	if level == mining_place_level():
		lines.append("Mining")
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
		for candle in _added(candles(level), candles(prev)):
			lines.append(ItemCatalog.get_display_name(candle))
	if level > JAR_LEVEL:
		for jar_id in _added(jars(level), jars(prev)):
			lines.append(ItemCatalog.get_display_name(jar_id))
	return lines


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
	var seeds: Array[String] = []
	var dried: Array[String] = []
	var tinctures: Array[String] = []
	var dye_colors := {}
	var plant_set := {}
	var can_dry := drying_unlocked(level)
	var can_brew := tincture_unlocked(level)
	for plant in plant_list:
		plant_set[plant] = true
		seeds.append(ForageCatalog.seed_id_for(plant))
		if can_dry:
			dried.append(WorkshopCatalog.dried_id(plant))
		if can_brew:
			tinctures.append(WorkshopCatalog.tincture_id(plant))
		var color := WorkshopCatalog.tincture_color(plant)
		if not color.is_empty():
			dye_colors[color] = true

	var candles: Array[String] = []
	var candle_set := {}
	if candle_unlocked(level):
		for color in WorkshopCatalog.CANDLE_COLORS:
			var ready := true
			for dye in WorkshopCatalog.dyes_for(color):
				if not dye_colors.has(dye):
					ready = false
					break
			if not ready:
				continue
			var candle := WorkshopCatalog.candle_id(color)
			candles.append(candle)
			candle_set[candle] = true

	var minerals: Array[String] = []
	var mineral_set := {}
	for number in range(1, cap + 1):
		var mineral := ForageCatalog.mineral_for_level(number)
		if mineral_set.has(mineral):
			continue
		mineral_set[mineral] = true
		minerals.append(mineral)
	for stone_id in MineCatalog.unlocked_stones(level):
		if mineral_set.has(stone_id):
			continue
		mineral_set[stone_id] = true
		minerals.append(stone_id)

	var ore_list := MineCatalog.unlocked_ores(level)
	var fossil_list := MineCatalog.unlocked_fossils(level)

	var jars: Array[String] = []
	if jar_unlocked(level):
		for jar_id in WorkshopCatalog.JAR_IDS:
			var ready := true
			for ingredient in WorkshopCatalog.jar_ingredients(jar_id):
				if plant_set.has(ingredient) or mineral_set.has(ingredient) or candle_set.has(ingredient):
					continue
				ready = false
				break
			if ready:
				jars.append(jar_id)

	var jewelry_list: Array[String] = []
	if smelt_unlocked(level):
		jewelry_list = JewelryCatalog.pieces_for_ores(ore_list)

	var ids := {}
	for item_id in jewelry_list:
		ids[item_id] = true
	for item_id in plant_list:
		ids[item_id] = true
	for item_id in seeds:
		ids[item_id] = true
	for item_id in minerals:
		ids[item_id] = true
	for item_id in dried:
		ids[item_id] = true
	for item_id in tinctures:
		ids[item_id] = true
	for item_id in candles:
		ids[item_id] = true
	for item_id in jars:
		ids[item_id] = true
	for item_id in ore_list:
		ids[item_id] = true
	for item_id in fossil_list:
		ids[item_id] = true
	if apiary_unlocked(level):
		ids[WorkshopCatalog.WAX_ID] = true
		ids[RanchCatalog.HONEY_ID] = true
		ids[RanchCatalog.EGG_ID] = true
		for plant in plant_list:
			ids[RanchCatalog.flavored_honey_id(plant)] = true

	return {
		"plants": plant_list,
		"seeds": seeds,
		"minerals": minerals,
		"dried": dried,
		"tinctures": tinctures,
		"candles": candles,
		"jars": jars,
		"ores": ore_list,
		"fossils": fossil_list,
		"jewelry": jewelry_list,
		"ids": ids,
	}
