class_name BoonCatalog
extends RefCounted
## Six gods the player can level with offerings. Each god has 100 levels.
## A statue can be built only after that goddess's stone can be harvested.
## Level N gives that god's chance of N percent (level 0 is 0%, level 100 is 100%).
## An offering is a bundle of OFFERING_QTY of one favorite item.

const GOD_COUNT := 6
const MAX_LEVEL := 100
const OFFERING_QTY := 100
const STATUE_STONE_NEED := 10000
## Hold-to-offer ramp: 1, then 5, then 10, then 100 per tick.
const STATUE_HOLD_STEP_5 := 0.45
const STATUE_HOLD_STEP_10 := 1.0
const STATUE_HOLD_STEP_100 := 1.8
const STATUE_HOLD_TICK := 0.16

## God indices. Level of god N raises that god's chance.
const GOD_PLANTS := 0
const GOD_ROCKS := 1
const GOD_SHOP := 2
const GOD_RANCH := 3
const GOD_WORKSHOP := 4
const GOD_APHRODITE := 5

## XP to leave level 0. Each later level multiplies by LEVEL_RATIO.
const XP_BASE := 40.0
const LEVEL_RATIO := 1.08
## Offering XP is the item's base sale price times this, at least 10.
const XP_PER_GOLD := 10


static func god_name(god: int) -> String:
	match god:
		GOD_PLANTS:
			return "Persephone"
		GOD_ROCKS:
			return "Selene"
		GOD_SHOP:
			return "Isis"
		GOD_RANCH:
			return "Diana"
		GOD_WORKSHOP:
			return "Hecate"
		GOD_APHRODITE:
			return "Aphrodite"
		_:
			return ""


static func statue_stone(god: int) -> String:
	match god:
		GOD_PLANTS:
			return "rose_quartz"
		GOD_ROCKS:
			return "moonstone"
		GOD_SHOP:
			return "lapis_lazuli"
		GOD_RANCH:
			return "jade"
		GOD_WORKSHOP:
			return "obsidian"
		GOD_APHRODITE:
			return "amethyst"
		_:
			return ""


## Renown at which this goddess's statue stone first drops.
static func statue_stone_renown(god: int) -> int:
	var stone := statue_stone(god)
	if stone.is_empty():
		return RenownLevels.MAX_LEVEL
	var forage_level := ForageCatalog.mineral_debut_level(stone)
	if forage_level >= 1:
		return forage_level
	var mine_level := MineCatalog.first_level_for(stone)
	if mine_level >= 1:
		return RenownUnlocks.MINING_LEVEL + mine_level - 1
	return RenownLevels.MAX_LEVEL


## Where that stone starts dropping, for a statue that is still locked.
static func statue_stone_drop_text(god: int) -> String:
	var stone := statue_stone(god)
	var stone_name := ItemCatalog.get_display_name(stone)
	var forage_level := ForageCatalog.mineral_debut_level(stone)
	if forage_level >= 1:
		return "%s starts dropping at renown %d, foraging level %d" % [stone_name, forage_level, forage_level]
	var mine_level := MineCatalog.first_level_for(stone)
	if mine_level >= 1:
		var renown := RenownUnlocks.MINING_LEVEL + mine_level - 1
		return "%s starts dropping at renown %d, mining level %d" % [stone_name, renown, mine_level]
	return "%s is not available yet" % stone_name


static func statue_hold_amount(held_sec: float) -> int:
	if held_sec >= STATUE_HOLD_STEP_100:
		return 100
	if held_sec >= STATUE_HOLD_STEP_10:
		return 10
	if held_sec >= STATUE_HOLD_STEP_5:
		return 5
	return 1


static func clamp_statue(offered: int) -> int:
	return clampi(offered, 0, STATUE_STONE_NEED)


static func god_blurb(god: int) -> String:
	match god:
		GOD_PLANTS:
			return "Raises the chance of a double plant harvest from farming and foraging."
		GOD_ROCKS:
			return "Raises the chance of a double rock harvest from foraging."
		GOD_SHOP:
			return "Raises the chance of a customer paying double price in the shop."
		GOD_RANCH:
			return "Raises the chance of ranch animals dropping double the goods."
		GOD_WORKSHOP:
			return "Raises the chance of workshop tables making 2x the items."
		GOD_APHRODITE:
			return "Raises the chance that workshop tables work at 2x speed."
		_:
			return ""


## Five favorite items per god. All already exist in the game.
static func favorites(god: int) -> Array[String]:
	match god:
		GOD_PLANTS:
			return ["wheat", "lavender", "dried_lavender", "tincture_rose", "mandrake"]
		GOD_ROCKS:
			return ["salt", "quartz", "ore_copper", "ingot_copper", "diamond"]
		GOD_SHOP:
			return ["dandelion", "candle_white", "honey", "bread", "candle_gold"]
		GOD_RANCH:
			return ["wax", "egg", "milk", "honey", "pancake"]
		GOD_WORKSHOP:
			return ["wheat", "dried_wheat", "tincture_lavender", "ingot_copper", "jar_love"]
		GOD_APHRODITE:
			return ["wheat", "rose", "dried_rose", "candle_pink", "jar_love"]
		_:
			return []


static func is_favorite(god: int, item_id: String) -> bool:
	return item_id in favorites(god)


## XP needed to go from `level` to `level + 1`. Level 0 is cheapest; level 99 is dearest.
static func xp_to_next_level(level: int) -> int:
	if level < 0 or level >= MAX_LEVEL:
		return 0
	var raw := XP_BASE * pow(LEVEL_RATIO, float(level))
	return maxi(10, int(round(raw / 10.0)) * 10)


static func offering_xp(item_id: String) -> int:
	var item := ItemCatalog.get_item(item_id)
	var price := item.sale_cost if item != null else 1
	return maxi(10, price * XP_PER_GOLD)


## Chance in 0..1 for this god at `level`.
static func chance_at(level: int) -> float:
	return float(clampi(level, 0, MAX_LEVEL)) / float(MAX_LEVEL)


static func clamp_level(level: int) -> int:
	return clampi(level, 0, MAX_LEVEL)


static func clamp_xp(level: int, xp: int) -> int:
	if clamp_level(level) >= MAX_LEVEL:
		return 0
	return maxi(0, xp)
