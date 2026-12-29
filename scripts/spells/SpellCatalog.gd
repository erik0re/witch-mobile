class_name SpellCatalog
extends RefCounted
## Six spells, one ingredient type each. A cast spends five different items of
## that type. Each item adds seconds from the level where the game first offers it.

const STONES := "stones"
const PLANTS := "plants"
const FOSSILS := "fossils"
const METALS := "metals"
const CANDLES := "candles"
const INCENSE := "incense"

const TYPES: Array[String] = [STONES, PLANTS, FOSSILS, METALS, CANDLES, INCENSE]
const SLOT_COUNT := 5
## Same 2× pace the summoning circle uses. Overlap stays at 2×.
const MULTIPLIER := 2.0
const BASE_SECONDS := 8
const SECONDS_PER_LEVEL := 4


static func title_of(spell_id: String) -> String:
	match spell_id:
		STONES:
			return "Spell of stones"
		PLANTS:
			return "Spell of plants"
		FOSSILS:
			return "Spell of fossils"
		METALS:
			return "Spell of metals"
		CANDLES:
			return "Spell of candles"
		INCENSE:
			return "Spell of incense"
		_:
			return ""


static func type_label(spell_id: String) -> String:
	match spell_id:
		STONES:
			return "stone"
		PLANTS:
			return "plant"
		FOSSILS:
			return "fossil"
		METALS:
			return "metal"
		CANDLES:
			return "candle"
		INCENSE:
			return "incense"
		_:
			return "any"


static func benefit_of(spell_id: String) -> String:
	match spell_id:
		STONES:
			return "2× mining speed"
		PLANTS:
			return "2× foraging speed"
		FOSSILS:
			return "2× farming speed"
		METALS:
			return "2× workshop speed"
		CANDLES:
			return "2× shop gold"
		INCENSE:
			return "2× movement speed"
		_:
			return ""


static func buff_kind(spell_id: String) -> String:
	match spell_id:
		STONES:
			return CircleBuffs.MINE
		PLANTS:
			return CircleBuffs.FORAGE
		FOSSILS:
			return CircleBuffs.FARM
		METALS:
			return CircleBuffs.WORKSHOP
		CANDLES:
			return CircleBuffs.SHOP
		INCENSE:
			return "move"
		_:
			return ""


static func spell_for_item(item_id: String) -> String:
	if item_id.is_empty():
		return ""
	if ForageCatalog.is_mineral(item_id):
		return STONES
	if WorkshopCatalog.is_plant(item_id):
		return PLANTS
	if item_id in MineCatalog.FOSSILS:
		return FOSSILS
	if _is_metal(item_id):
		return METALS
	if CandleCatalog.is_candle(item_id):
		return CANDLES
	if SmudgeCatalog.is_smudge(item_id):
		return INCENSE
	return ""


static func rarity_level(item_id: String) -> int:
	var spell_id := spell_for_item(item_id)
	match spell_id:
		PLANTS:
			return maxi(1, ForageCatalog.first_level_for(item_id))
		STONES:
			var forage := ForageCatalog.mineral_debut_level(item_id)
			if item_id in ForageCatalog.forage_stones():
				return maxi(1, forage)
			return maxi(1, MineCatalog.first_level_for(item_id))
		FOSSILS:
			var index := MineCatalog.FOSSILS.find(item_id)
			if index < 0:
				return 1
			return index * MineCatalog.FOSSIL_LEVELS + 1
		METALS:
			var ore := item_id
			if IngotCatalog.is_ingot(item_id):
				ore = IngotCatalog.ore_of(item_id)
			return maxi(1, MineCatalog.first_level_for_ore(ore))
		CANDLES:
			var level := RenownUnlocks.CANDLE_LEVEL
			var plant := CandleCatalog.oil_plant_of(item_id)
			if not plant.is_empty():
				level = maxi(level, RenownUnlocks.OIL_LEVEL)
				level = maxi(level, ForageCatalog.first_level_for(plant))
			return level
		INCENSE:
			var level := RenownUnlocks.SMUDGE_LEVEL
			for plant in SmudgeCatalog.plants_of(item_id):
				level = maxi(level, ForageCatalog.first_level_for(plant))
			return level
		_:
			return 1


static func seconds_for(item_id: String) -> int:
	return BASE_SECONDS + rarity_level(item_id) * SECONDS_PER_LEVEL


static func seconds_for_items(item_ids: Array) -> int:
	var total := 0
	for item_id in item_ids:
		total += seconds_for(str(item_id))
	return total


static func obtainable_ids(spell_id: String) -> Array[String]:
	var out: Array[String] = []
	match spell_id:
		PLANTS:
			out.assign(ForageCatalog.HERBS)
		STONES:
			out.assign(ForageCatalog.MINERALS)
		FOSSILS:
			out.assign(MineCatalog.FOSSILS)
		METALS:
			for ore_id in MineCatalog.ORES:
				if ore_id == "ore_marble":
					continue
				out.append(ore_id)
			for ingot_id in IngotCatalog.ids_for_ores(MineCatalog.ORES):
				out.append(ingot_id)
		CANDLES:
			out.assign(CandleCatalog.recipe_ids())
		INCENSE:
			out.assign(SmudgeCatalog.recipe_ids())
	return out


static func _is_metal(item_id: String) -> bool:
	if IngotCatalog.is_ingot(item_id):
		return true
	return item_id in MineCatalog.ORES and item_id != "ore_marble"
