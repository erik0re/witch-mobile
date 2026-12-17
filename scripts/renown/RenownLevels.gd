class_name RenownLevels
extends RefCounted
## The player's renown levels. Renown XP is stored as a running total
## (GameState.renown_xp); the player starts at level 1 and level L takes
## xp_to_next(L) XP to finish, up to MAX_LEVEL. A shop sale grants
## xp_for_item (IdleSim), which grows with the log of the item's price. A
## request pays twice the sum of those (RequestBoard).

## 56 herb foraging levels. Mining starts at renown 15 and runs 55 levels, so the
## last mine level is renown 69.
const MAX_LEVEL := 69
## Floor for xp_for_item. A common plant sells for this many renown.
const XP_PER_SALE := 1
## Level L takes XP_BASE × XP_RATIO^(L-1), rounded to XP_ROUND.
## Each level costs 9% more than the last. A shop that sells steadily
## (about 1,260 common-plant sales an hour, 1 renown each) reaches level 10
## in around 11 hours. Rarer goods are worth a little more renown per sale,
## so stocking the best goods each level unlocks keeps pace with the costs.
## The cap is the last mining level. Foraging is already finished by then.
## Shop sale prices are multiplied by 1 + SALE_BONUS_PER_LEVEL per level past 1
## (level 1: x1.0, level 2: x1.1 ... level 69: x7.8).
const SALE_BONUS_PER_LEVEL := 0.1
## The player's own harvesting (holding on a plant, rock or crop) is this much
## faster per level past 1 (level 10: +45%, level 69: +340%). Pets level their own.
const HARVEST_BONUS_PER_LEVEL := 0.05
const XP_BASE := 1100.0
const XP_RATIO := 1.09
const XP_ROUND := 10.0


## Renown a shop sale of `item_id` grants: XP_PER_SALE plus one for each
## time its base price doubles over a common plant's. Log scale, because
## prices span five orders of magnitude and each renown level unlocks pricier
## goods; a linear scale let one gem sale cover several levels.
static func xp_for_item(item_id: String) -> int:
	var unit := float(maxi(1, ForageCatalog.plant_sale_at(0)))
	var worth := float(maxi(1, ItemShopCatalog.base_price(item_id)))
	return XP_PER_SALE + maxi(0, roundi(log(worth / unit) / log(2.0)))


static func sale_multiplier(level: int) -> float:
	return 1.0 + SALE_BONUS_PER_LEVEL * float(clampi(level, 1, MAX_LEVEL) - 1)


## Harvest time removed per second while the player holds on something.
static func harvest_speed(level: int) -> float:
	return 1.0 + HARVEST_BONUS_PER_LEVEL * float(clampi(level, 1, MAX_LEVEL) - 1)


## "+45%" for a harvest_speed of 1.45.
static func harvest_speed_text(speed: float) -> String:
	return "+%d%%" % roundi((speed - 1.0) * 100.0)


## "x1.1", "x2" (whole multipliers drop the ".0").
static func multiplier_text(mult: float) -> String:
	var value := snappedf(mult, 0.1)
	if is_equal_approx(value, roundf(value)):
		return "x%d" % int(roundf(value))
	return "x%s" % String.num(value, 1)


## XP needed to go from `level` to the next one (0 at MAX_LEVEL).
static func xp_to_next(level: int) -> int:
	if level < 1 or level >= MAX_LEVEL:
		return 0
	return int(maxf(XP_ROUND, roundf(XP_BASE * pow(XP_RATIO, float(level - 1)) / XP_ROUND) * XP_ROUND))


## Total XP needed to reach `level`.
static func total_xp_for(level: int) -> int:
	var total := 0
	for l in range(1, mini(level, MAX_LEVEL)):
		total += xp_to_next(l)
	return total


static func max_xp() -> int:
	return total_xp_for(MAX_LEVEL)


static func level_for(xp: int) -> int:
	var level := 1
	var left := xp
	while level < MAX_LEVEL and left >= xp_to_next(level):
		left -= xp_to_next(level)
		level += 1
	return level


## XP earned inside the current level (0 at MAX_LEVEL).
static func xp_into_level(xp: int) -> int:
	var level := level_for(xp)
	if level >= MAX_LEVEL:
		return 0
	return xp - total_xp_for(level)


## XP still needed for the next level (0 at MAX_LEVEL).
static func xp_until_next(xp: int) -> int:
	var level := level_for(xp)
	if level >= MAX_LEVEL:
		return 0
	return xp_to_next(level) - xp_into_level(xp)


## 0..1 progress through the current level (1 at MAX_LEVEL).
static func progress(xp: int) -> float:
	var need := xp_to_next(level_for(xp))
	if need <= 0:
		return 1.0
	return clampf(float(xp_into_level(xp)) / float(need), 0.0, 1.0)
