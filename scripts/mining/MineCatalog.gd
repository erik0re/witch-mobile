class_name MineCatalog
extends RefCounted
## What a mining pet can find. Separate from foraging: its own screen, its own
## levels, and its own renown gate (mining level 1 opens at renown 25, and each
## renown after that opens the next mining level). A find's price matches the
## foraging drop in the same slot of the foraging level that opens with it:
## mining level 1 matches foraging level 25, and each deeper level steps up
## one herb.
##
## Metals and mine stones share one common-to-rare ladder. Each level shows
## three of them, one per rate: 58%, 28%, and 8%. One fossil is the 6% find
## for five levels, then the next fossil takes over. The window slides one
## rock later each level, so nothing shares a percentage.

const ITEM_ART_SCALE := 2
const DEFAULT_LEVEL := "mine_1"
## Common metal first, rare last.
const ORES: Array[String] = [
	"ore_aluminum", "ore_tin", "ore_zinc", "ore_iron", "ore_copper",
	"ore_bronze", "ore_brass", "ore_marble", "ore_silver", "ore_cobalt",
	"ore_gold", "ore_platinum", "ore_white_gold", "ore_orichalcum",
	"ore_mythril", "ore_adamantite",
]
## 58 + 28 + 8 + 6 = 100. One rock per rate. The fossil is the smallest share.
const TIER_CHANCES: Array[float] = [58.0, 28.0, 8.0]
const FOSSIL_CHANCE := 6.0
## How many mining levels share one fossil before the next one takes over.
const FOSSIL_LEVELS := 5
## Common fossil first, rare last. Temporary stand-ins.
const FOSSILS: Array[String] = [
	"ammonite", "trilobite", "petrified_wood", "fern_fossil", "crinoid",
	"belemnite", "shark_tooth", "fish_fossil", "coral_fossil",
	"dinosaur_bone", "mammoth_tusk",
]

static var ITEMS: Array[Dictionary] = []
static var _by_id: Dictionary = {}
static var _rocks: Array[String] = []


static func level_count() -> int:
	return rocks().size() - (TIER_CHANCES.size() - 1)


## Ores and mine stones merged by rarity, so a level's three rates mix both.
static func rocks() -> Array[String]:
	if not _rocks.is_empty():
		return _rocks
	var stones := ForageCatalog.mine_stones()
	var oi := 0
	var si := 0
	var merged: Array[String] = []
	while oi < ORES.size() or si < stones.size():
		var take_ore := si >= stones.size()
		if oi < ORES.size() and si < stones.size():
			var ore_rank := float(oi) / float(ORES.size())
			var stone_rank := float(si) / float(stones.size())
			take_ore = ore_rank <= stone_rank
		if take_ore:
			merged.append(ORES[oi])
			oi += 1
		else:
			merged.append(stones[si])
			si += 1
	_rocks = merged
	return _rocks


static func unlocked_count(renown_level: int) -> int:
	return mini(level_count(), maxi(0, renown_level - (RenownUnlocks.MINING_LEVEL - 1)))


static func level_id_for(number: int) -> String:
	return "mine_%d" % number


static func unlocked_level_ids(renown_level: int) -> Array[String]:
	var out: Array[String] = []
	for n in unlocked_count(renown_level):
		out.append(level_id_for(n + 1))
	return out


static func is_unlocked(level_id: String, renown_level: int) -> bool:
	return level_id in unlocked_level_ids(renown_level)


static func highest_unlocked_id(renown_level: int) -> String:
	var ids := unlocked_level_ids(renown_level)
	if ids.is_empty():
		return DEFAULT_LEVEL
	return ids[ids.size() - 1]


static func level_name(level_id: String) -> String:
	return str(_level(level_id).get("name", level_id))


## What `level_id` can turn up: its rocks, most common first, then its fossil.
static func level_item_ids(level_id: String) -> Array[String]:
	var out: Array[String] = []
	for item_id in _level(level_id).get("chances", {}):
		out.append(str(item_id))
	return out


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
	return _item(ORES[0])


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


static func _chances_for(number: int) -> Dictionary:
	var start := number - 1
	var list := rocks()
	var chances := {}
	for slot in TIER_CHANCES.size():
		chances[list[start + slot]] = TIER_CHANCES[slot]
	chances[fossil_for_level(number)] = FOSSIL_CHANCE
	return chances


static func unlocked_stones(renown_level: int) -> Array[String]:
	var cap := unlocked_count(renown_level)
	var out: Array[String] = []
	for stone_id in ForageCatalog.mine_stones():
		var first := first_level_for(stone_id)
		if first >= 1 and first <= cap:
			out.append(stone_id)
	return out


static func fossil_for_level(mining_number: int) -> String:
	if FOSSILS.is_empty():
		return ""
	var index := int(float(mining_number - 1) / float(FOSSIL_LEVELS))
	return FOSSILS[clampi(index, 0, FOSSILS.size() - 1)]


static func first_level_for(item_id: String) -> int:
	var index := rocks().find(item_id)
	if index < 0:
		return 0
	return maxi(1, index - (TIER_CHANCES.size() - 2))


static func first_level_for_ore(ore_id: String) -> int:
	return first_level_for(ore_id)


static func unlocked_ores(renown_level: int) -> Array[String]:
	var cap := unlocked_count(renown_level)
	var out: Array[String] = []
	for ore_id in ORES:
		var first := first_level_for_ore(ore_id)
		if first >= 1 and first <= cap:
			out.append(ore_id)
	return out


static func unlocked_fossils(renown_level: int) -> Array[String]:
	var cap := unlocked_count(renown_level)
	var out: Array[String] = []
	for i in FOSSILS.size():
		var debut := i * FOSSIL_LEVELS + 1
		if debut <= cap:
			out.append(FOSSILS[i])
	return out


## What a mined rock or fossil sells for before the renown bonus. Rocks (ores
## and mine stones) use the herb price at the same rung of the ladder, starting
## where foraging level MINING_LEVEL's common herb sits. Fossils are the 6%
## find, so they sell for the same premium as a foraging mineral.
static func find_sale(item_id: String) -> int:
	var rock_index := rocks().find(item_id)
	if rock_index >= 0:
		return ForageCatalog.plant_sale_at(RenownUnlocks.MINING_LEVEL - 1 + rock_index)
	var fossil_index := FOSSILS.find(item_id)
	if fossil_index < 0:
		return ForageCatalog.plant_sale_at(0)
	var debut := fossil_index * FOSSIL_LEVELS + 1
	var common := ForageCatalog.plant_sale_at(RenownUnlocks.MINING_LEVEL + debut - 2)
	return maxi(common + 1, roundi(float(common) * ForageCatalog.MINERAL_PREMIUM))


static func ore_sale(ore_id: String) -> int:
	return find_sale(ore_id)


static func fossil_sale(fossil_id: String) -> int:
	return find_sale(fossil_id)


static func _ensure_items() -> void:
	if not ITEMS.is_empty():
		return
	for ore_id in ORES:
		ITEMS.append({
			"item_id": ore_id,
			"tex": load("res://assets/foraging/mining/%s.png" % ore_id),
		})
	for stone_id in ForageCatalog.mine_stones():
		ITEMS.append({
			"item_id": stone_id,
			"tex": load("res://assets/minerals/%s.png" % stone_id),
		})
	for fossil_id in FOSSILS:
		ITEMS.append({
			"item_id": fossil_id,
			"tex": load("res://assets/foraging/mining/%s.png" % fossil_id),
		})


static func _item(item_id: String) -> Dictionary:
	_ensure_items()
	for item in ITEMS:
		if item["item_id"] == item_id:
			return item
	return ITEMS[0]
