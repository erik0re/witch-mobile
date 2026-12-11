class_name ForageCatalog
extends RefCounted
## Items a foraging pet can find. `item_id` is the ItemDefinition added to the
## bag; how long it takes to pick is the plant's PlantCatalog harvest time.
## Optional `seed_item_id` is also added to the bag with probability `seed_chance`.
##
## Foraging levels (picked in the Levels drop-up). Level 1 is the three most
## common herbs at 58% / 28% / 8%, plus a 6% mineral. Each later level drops
## the 58% herb, shifts the other two up a slot, and adds the next herb in the
## 8% slot. The mineral also gets rarer as the level rises: level 1 is salt
## and the last level is the rarest stone. Renown N unlocks levels 1..N.
## Herbs are listed common to rare. Placeholder plant art is a recolor of an
## existing plant; minerals are colored ovals until they have their own drawings.
## Sale prices follow this order (written into data/items): a plant is
## 80 + index * 16, its seed is 40 + index * 6, and a mineral is 50 + index * 20.

## `tex` (the plant or mineral art) is drawn at ITEM_ART_SCALE.
const ITEM_ART_SCALE := 2
## Common first, rare last.
const HERBS: Array[String] = [
	"dandelion", "lavender", "thyme", "basil", "peppermint", "lemon_balm",
	"catnip", "garlic", "aloe", "ginger", "chamomile", "bay_leaf", "poppy",
	"sage", "rosemary", "marigold", "lantana", "nettle", "jasmine", "rose",
	"poinsettia", "hibiscus", "yarrow", "echinacea", "elderflower",
	"lily_of_the_valley", "juniper", "clove", "cinnamon", "star_anise",
	"patchouli", "mugwort", "vervain", "willow", "fly_agaric", "foxglove",
	"nightshade", "hemlock", "belladonna", "frankincense", "myrrh",
	"wolfsbane", "oleander", "lotus", "mandrake",
]
## Salt first, opal last.
const MINERALS: Array[String] = [
	"salt", "quartz", "jasper", "howlite", "obsidian", "tigers_eye",
	"citrine", "rose_quartz", "aventurine", "malachite", "sodalite",
	"amethyst", "garnet", "selenite", "peridot", "labradorite",
	"lapis_lazuli", "moonstone", "black_tourmaline", "opal",
]
## Each plant slot is 2% under the old 60/30/10, leaving 6% for one mineral.
const PLANT_CHANCES: Array[float] = [58.0, 28.0, 8.0]
const MINERAL_CHANCE := 6.0

const DEFAULT_LEVEL := "level_1"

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


## Spreads the mineral list across every level. Level 1 is the first mineral
## and the last level is the last mineral.
static func mineral_for_level(number: int) -> String:
	var last := MINERALS.size() - 1
	var levels := level_count()
	if last <= 0 or levels <= 1:
		return MINERALS[0]
	var index := roundi(float(number - 1) * float(last) / float(levels - 1))
	return MINERALS[clampi(index, 0, last)]


static func is_mineral(item_id: String) -> bool:
	return item_id in MINERALS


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
