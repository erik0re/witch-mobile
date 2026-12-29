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

## XP to leave level 0. Later levels keep the old 8% compound cost, eased
## from the full cost at level 0 down to half of it at level 99. A late
## favorite still pays far more offering XP than an early one, so the top
## levels remain a stack of offerings.
const XP_BASE := 40.0
const LEGACY_LEVEL_RATIO := 1.08
const SOFT_LINEAR := 2.5
const SOFT_CURVE := 0.42
const SOFT_POWER := 1.9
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


## One line for the boon page, above the current and next level chances.
static func god_blurb(god: int) -> String:
	match god:
		GOD_PLANTS:
			return "Doubles farm and forage plants"
		GOD_ROCKS:
			return "Doubles rocks from foraging"
		GOD_SHOP:
			return "Doubles gold from a shop sale"
		GOD_RANCH:
			return "Doubles goods from ranch animals"
		GOD_WORKSHOP:
			return "Doubles items from workshop tables"
		GOD_APHRODITE:
			return "Workshop tables may run at 2x speed"
		_:
			return ""


## Five favorite items per god. All already exist in the game.
static func favorites(god: int) -> Array[String]:
	match god:
		GOD_PLANTS:
			return ["wheat", "lavender", "dried_lavender", "dye_pink", "mandrake"]
		GOD_ROCKS:
			return ["salt", "quartz", "ore_copper", "ingot_copper", "diamond"]
		GOD_SHOP:
			return ["dandelion", "candle_white", "honey", "bread", "candle_gold"]
		GOD_RANCH:
			return ["wax", "egg", "milk", "honey", "pancake"]
		GOD_WORKSHOP:
			return ["wheat", "dried_wheat", "dye_purple", "ingot_copper", "jar_love"]
		GOD_APHRODITE:
			return ["wheat", "rose", "dried_rose", "candle_pink", "jar_love"]
		_:
			return []


static func is_favorite(god: int, item_id: String) -> bool:
	return item_id in favorites(god)


## Built once. xp_to_next_level used to recurse on every call.
static var _xp_next: PackedInt32Array = PackedInt32Array()


## Fill the boon XP curve once. Later reads use the same numbers.
static func ensure_curve() -> void:
	if not _xp_next.is_empty():
		return
	_xp_next.resize(MAX_LEVEL + 1)
	var prev := 0
	for level in range(0, MAX_LEVEL):
		var eased := _eased_cost(level)
		if level > 0:
			eased = maxi(eased, prev)
		var need := mini(eased, legacy_xp_to_next_level(level))
		_xp_next[level] = need
		prev = need


## XP needed to go from `level` to `level + 1`. Level 0 is cheapest; level 99 is dearest.
static func xp_to_next_level(level: int) -> int:
	if level < 0 or level >= MAX_LEVEL:
		return 0
	ensure_curve()
	return _xp_next[level]


static func _eased_cost(level: int) -> int:
	var old := legacy_xp_to_next_level(level)
	var t := float(level) / float(MAX_LEVEL - 1)
	var raw := float(old) * (1.0 - 0.5 * t)
	return maxi(10, int(round(raw / 10.0)) * 10)


static func soft_xp_to_next_level(level: int) -> int:
	if level < 0 or level >= MAX_LEVEL:
		return 0
	var raw := XP_BASE + SOFT_LINEAR * float(level) + SOFT_CURVE * pow(float(level), SOFT_POWER)
	return maxi(10, int(round(raw / 10.0)) * 10)


static func legacy_xp_to_next_level(level: int) -> int:
	if level < 0 or level >= MAX_LEVEL:
		return 0
	var raw := XP_BASE * pow(LEGACY_LEVEL_RATIO, float(level))
	return maxi(10, int(round(raw / 10.0)) * 10)


static func _saved_xp_to_next_level(level: int, version: int) -> int:
	if version == 2:
		return soft_xp_to_next_level(level)
	return legacy_xp_to_next_level(level)


## Keeps leftover progress through the current boon level from an older save.
static func remap_saved_xp(level: int, xp: int, version: int) -> int:
	if version >= RenownLevels.CURVE_VERSION:
		return xp
	var clamped := clamp_level(level)
	if clamped >= MAX_LEVEL:
		return 0
	var old_need := _saved_xp_to_next_level(clamped, version)
	var new_need := xp_to_next_level(clamped)
	if old_need <= 0 or new_need <= 0:
		return 0
	var frac := clampf(float(maxi(0, xp)) / float(old_need), 0.0, 0.999)
	return mini(new_need - 1, int(floor(frac * float(new_need))))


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
