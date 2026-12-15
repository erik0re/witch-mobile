class_name ForageCatalog
extends RefCounted
## Items a foraging pet can find. `item_id` is the ItemDefinition added to the
## bag; how long it takes to pick is the plant's PlantCatalog harvest time.
## Optional `seed_item_id` is also added to the bag with probability `seed_chance`.
##
## Foraging levels (picked in the Levels drop-up). Level 1 is the three most
## common herbs at 58% / 28% / 8%, plus a 6% mineral. Each later level drops
## the 58% herb, shifts the other two up a slot, and adds the next herb in the
## 8% slot. One stone is the 6% find for five levels in a row, common stones
## first. Stones past that stay in the mines. Renown N unlocks levels 1..N.
## Herbs are listed common to rare. Placeholder plant art is a recolor of an
## existing plant; minerals are colored ovals until they have their own drawings.
## Sale prices (written into data/items) rise exponentially with rarity.
## A plant is PLANT_PRICE_BASE × PLANT_PRICE_RATIO^index. A seed is
## SEED_PRICE_FRACTION of that plant. A mineral is MINERAL_PREMIUM times the
## common herb of the foraging level where that mineral first appears.

## `tex` (the plant or mineral art) is drawn at ITEM_ART_SCALE.
const ITEM_ART_SCALE := 2
## Common first, rare last.
const HERBS: Array[String] = [
	"wheat", "dandelion", "lavender", "thyme", "basil", "peppermint", "lemon_balm",
	"lemongrass", "catnip", "garlic", "black_pepper", "aloe", "ginger",
	"turmeric", "chamomile", "marjoram", "bay_leaf", "poppy", "sage",
	"rosemary", "cayenne", "marigold", "lantana", "nettle", "eucalyptus",
	"honeysuckle", "jasmine", "rose", "poinsettia", "hibiscus", "yarrow",
	"echinacea", "st_johns_wort", "elderflower", "bergamot",
	"lily_of_the_valley", "juniper", "clove", "cinnamon", "star_anise",
	"patchouli", "mugwort", "sweet_grass", "vervain", "willow", "fly_agaric",
	"foxglove", "nightshade", "hemlock", "belladonna", "angelica",
	"frankincense", "myrrh", "wolfsbane", "rue", "oleander", "lotus",
	"mandrake",
]
## Salt first, diamond last.
const MINERALS: Array[String] = [
	"salt", "quartz", "agate", "smoky_quartz", "jasper", "red_jasper",
	"pink_jasper", "howlite", "hematite", "orange_calcite", "obsidian", "onyx",
	"tigers_eye", "bloodstone", "citrine", "fluorite", "carnelian",
	"blue_lace_agate", "pyrite", "sunstone", "amber", "rose_quartz",
	"aventurine", "amazonite", "malachite", "chrysocolla", "turquoise",
	"sodalite", "rhodonite", "jade", "azurite", "amethyst", "ametrine",
	"garnet", "selenite", "peridot", "topaz", "aquamarine", "tourmaline",
	"cats_eye", "labradorite", "lapis_lazuli", "moonstone", "black_tourmaline",
	"iolite", "kunzite", "emerald", "sapphire", "ruby", "sugilite", "opal",
	"diamond",
]
## Each plant slot is 2% under the old 60/30/10, leaving 6% for one mineral.
const PLANT_CHANCES: Array[float] = [58.0, 28.0, 8.0]
const MINERAL_CHANCE := 6.0
## How many foraging levels share one stone before the next stone takes over.
const STONE_LEVELS := 5

const DEFAULT_LEVEL := "level_1"
## Common herb sells for this much. Each step up HERBS multiplies the price.
const PLANT_PRICE_BASE := 2.0
const PLANT_PRICE_RATIO := 1.12
## Seeds are a byproduct, so they sell for this fraction of the fresh plant.
const SEED_PRICE_FRACTION := 0.4
## Minerals are the rare drop on a level, so they sell for more than its common herb.
const MINERAL_PREMIUM := 2.5

static var ITEMS: Array[Dictionary] = []

static var _by_id: Dictionary = {}


static func level_count() -> int:
	return HERBS.size() - (PLANT_CHANCES.size() - 1)


static func level_id_for(number: int) -> String:
	return "level_%d" % number


static func level_ids() -> Array[String]:
	_ensure_levels()
	var out: Array[String] = []
	for n in level_count():
		out.append(level_id_for(n + 1))
	return out


## Levels the player may pick: 1 through their renown level.
static func unlocked_level_ids(renown_level: int) -> Array[String]:
	var out: Array[String] = []
	for n in mini(level_count(), maxi(1, renown_level)):
		out.append(level_id_for(n + 1))
	return out


static func is_unlocked(level_id: String, renown_level: int) -> bool:
	return level_id in unlocked_level_ids(renown_level)


static func highest_unlocked_id(renown_level: int) -> String:
	var ids := unlocked_level_ids(renown_level)
	return ids[ids.size() - 1]


static func has_level(level_id: String) -> bool:
	return not _level(level_id).is_empty()


static func level_name(level_id: String) -> String:
	return str(_level(level_id).get("name", level_id))


## Random item entry using `level_id`'s % chances. A locked level uses the
## highest one this renown allows.
static func pick(rng: RandomNumberGenerator, level_id: String) -> Dictionary:
	if not is_unlocked(level_id, GameState.get_renown_level()):
		level_id = highest_unlocked_id(GameState.get_renown_level())
	var chances: Dictionary = _level(level_id).get("chances", {})
	var total := 0.0
	for item_id in chances:
		total += float(chances[item_id])
	var roll := rng.randf() * total
	for item_id in chances:
		roll -= float(chances[item_id])
		if roll <= 0.0:
			return _item(str(item_id))
	return ITEMS[0]


static func _ensure_levels() -> void:
	if not _by_id.is_empty():
		return
	for n in level_count():
		var number := n + 1
		var id := level_id_for(number)
		_by_id[id] = {
			"id": id,
			"name": "Level %d" % number,
			"chances": _chances_for(number),
		}


static func _level(level_id: String) -> Dictionary:
	_ensure_levels()
	return _by_id.get(level_id, {})


## Level `number` is three herbs in a row at 58/28/8, plus one mineral at 6%.
static func _chances_for(number: int) -> Dictionary:
	var start := number - 1
	var chances := {}
	for slot in PLANT_CHANCES.size():
		chances[HERBS[start + slot]] = PLANT_CHANCES[slot]
	chances[mineral_for_level(number)] = MINERAL_CHANCE
	return chances


## How many common stones fit on the herb ladder at STONE_LEVELS each.
static func forage_stone_count() -> int:
	return mini(MINERALS.size(), int(float(level_count()) / float(STONE_LEVELS)))


static func forage_stones() -> Array[String]:
	var out: Array[String] = []
	for i in forage_stone_count():
		out.append(MINERALS[i])
	return out


## Rarer stones, in the same common-to-rare order, found only in the mines.
static func mine_stones() -> Array[String]:
	var out: Array[String] = []
	for i in range(forage_stone_count(), MINERALS.size()):
		out.append(MINERALS[i])
	return out


## The same stone for STONE_LEVELS levels. Level 1 is salt.
static func mineral_for_level(number: int) -> String:
	var stones := forage_stones()
	if stones.is_empty():
		return MINERALS[0]
	var index := int(float(number - 1) / float(STONE_LEVELS))
	return stones[mini(index, stones.size() - 1)]


static func is_mineral(item_id: String) -> bool:
	return item_id in MINERALS


## Fresh-plant sale price. Index 0 is the most common herb.
static func plant_sale_at(index: int) -> int:
	if index < 0:
		return roundi(PLANT_PRICE_BASE)
	return maxi(2, roundi(PLANT_PRICE_BASE * pow(PLANT_PRICE_RATIO, float(index))))


static func plant_sale(plant_id: String) -> int:
	return plant_sale_at(HERBS.find(plant_id))


static func seed_sale(plant_id: String) -> int:
	return maxi(1, roundi(float(plant_sale(plant_id)) * SEED_PRICE_FRACTION))


## First foraging level that drops this mineral, or 0 when it is mined instead.
static func mineral_debut_level(mineral_id: String) -> int:
	var index := forage_stones().find(mineral_id)
	if index < 0:
		return 0
	return index * STONE_LEVELS + 1


static func mineral_sale(mineral_id: String) -> int:
	var debut := mineral_debut_level(mineral_id)
	if debut >= 1:
		var common := plant_sale_at(debut - 1)
		return maxi(common + 1, roundi(float(common) * MINERAL_PREMIUM))
	var mined := mine_stones().find(mineral_id)
	if mined >= 0:
		var common := plant_sale_at(level_count() + mined)
		return maxi(common + 1, roundi(float(common) * MINERAL_PREMIUM))
	return plant_sale_at(0)


static func _ensure_items() -> void:
	if not ITEMS.is_empty():
		return
	for plant in HERBS:
		ITEMS.append({
			"item_id": plant,
			"tex": load("res://assets/plants/%s_3.png" % plant),
			"seed_item_id": "%s_seed" % plant,
			"seed_chance": 0.5,
		})
	for mineral in MINERALS:
		ITEMS.append({
			"item_id": mineral,
			"tex": load("res://assets/minerals/%s.png" % mineral),
		})


static func _item(item_id: String) -> Dictionary:
	_ensure_items()
	for item in ITEMS:
		if item["item_id"] == item_id:
			return item
	return ITEMS[0]


static func seed_id_for(plant_id: String) -> String:
	return str(_item(plant_id).get("seed_item_id", ""))


## "lavender_seed" -> "lavender"; a plant id is returned unchanged.
static func plant_id_for_item(item_id: String) -> String:
	if item_id.ends_with("_seed"):
		return item_id.substr(0, item_id.length() - 5)
	return item_id


static func is_seed_item(item_id: String) -> bool:
	var plant := plant_id_for_item(item_id)
	return item_id.ends_with("_seed") and seed_id_for(plant) == item_id


## First foraging level whose drop table includes this plant (0 if none).
static func first_level_for(plant_id: String) -> int:
	for n in level_count():
		var chances: Dictionary = _level(level_id_for(n + 1)).get("chances", {})
		if float(chances.get(plant_id, 0.0)) > 0.0:
			return n + 1
	return 0


## Foraging level where this plant is the most common find.
static func peak_level_for(plant_id: String) -> int:
	var best_level := 0
	var best := -1.0
	for n in level_count():
		var chance := float(_level(level_id_for(n + 1)).get("chances", {}).get(plant_id, 0.0))
		if chance > best:
			best = chance
			best_level = n + 1
	return best_level


## Plants that show up on some foraging level this renown has unlocked,
## cheapest first.
static func unlocked_plants(renown_level: int) -> Array[String]:
	var cap := mini(level_count(), maxi(1, renown_level))
	var out: Array[String] = []
	for plant in HERBS:
		var first := first_level_for(plant)
		if first >= 1 and first <= cap:
			out.append(plant)
	return out
