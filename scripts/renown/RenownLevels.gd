class_name RenownLevels
extends RefCounted
## The player's renown levels. Renown XP is stored as a running total
## (GameState.renown_xp); the player starts at level 1 and level L takes
## xp_to_next(L) XP to finish, up to MAX_LEVEL. A shop sale grants
## xp_for_item (IdleSim), which grows with the log of the item's price.

## 56 herb foraging levels. Mining starts at renown 25 and runs 55 levels, so the
## last mine level is renown 79.
const MAX_LEVEL := 79
## Floor for xp_for_item. A common plant sells for this many renown.
const XP_PER_SALE := 1
## Level L keeps the old 9% compound cost, then eases it from the full cost at
## level 1 down to half that cost at level 78. A sale's renown only grows with
## the log of its price, and the sale chance rises from 10% to about 49%, so
## the remaining climb still outpaces late income. The cap is the last mining
## level. Foraging is already finished by then.
## Shop sale prices are multiplied by 1 + SALE_BONUS_PER_LEVEL per level past 1
## (level 1: x1.0, level 2: x1.1 ... level 79: x8.8).
const SALE_BONUS_PER_LEVEL := 0.1
## The player's own harvesting (holding on a plant, rock or crop) is this much
## faster per level past 1 (level 10: +45%, level 79: +390%). Pets level their own.
const HARVEST_BONUS_PER_LEVEL := 0.05
const XP_ROUND := 10.0
## The original compound curve. Level L cost XP_BASE × XP_RATIO^(L-1).
const LEGACY_XP_BASE := 1100.0
const LEGACY_XP_RATIO := 1.09
## The short-lived polynomial between the compound curve and this one.
const SOFT_LINEAR := 80.0
const SOFT_CURVE := 12.0
const SOFT_POWER := 1.55
## 1 is the compound curve, 2 is the polynomial, 3 eases the compound curve to half.
const CURVE_VERSION := 3

## Built once. xp_to_next used to recurse on every call.
static var _xp_next: PackedInt32Array = PackedInt32Array()
static var _xp_total: PackedInt32Array = PackedInt32Array()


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


## Fill the renown XP curve once. Later reads use the same numbers.
static func ensure_curve() -> void:
	if not _xp_next.is_empty():
		return
	_xp_next.resize(MAX_LEVEL + 1)
	_xp_total.resize(MAX_LEVEL + 1)
	var total := 0
	var prev := 0
	for level in range(1, MAX_LEVEL):
		var eased := _eased_cost(level)
		if level > 1:
			eased = maxi(eased, prev)
		var need := mini(eased, legacy_xp_to_next(level))
		_xp_next[level] = need
		_xp_total[level] = total
		total += need
		prev = need
	_xp_total[MAX_LEVEL] = total


## XP needed to go from `level` to the next one (0 at MAX_LEVEL).
static func xp_to_next(level: int) -> int:
	if level < 1 or level >= MAX_LEVEL:
		return 0
	ensure_curve()
	return _xp_next[level]


## Full compound cost at level 1, half of it at the last level.
static func _eased_cost(level: int) -> int:
	var old := legacy_xp_to_next(level)
	var span := float(MAX_LEVEL - 2)
	var t := float(level - 1) / span
	var raw := float(old) * (1.0 - 0.5 * t)
	return int(maxf(XP_ROUND, roundf(raw / XP_ROUND) * XP_ROUND))


static func soft_xp_to_next(level: int) -> int:
	if level < 1 or level >= MAX_LEVEL:
		return 0
	var steps := float(level - 1)
	var raw := LEGACY_XP_BASE + SOFT_LINEAR * steps + SOFT_CURVE * pow(steps, SOFT_POWER)
	return int(maxf(XP_ROUND, roundf(raw / XP_ROUND) * XP_ROUND))


## The compound cost older saves earned their levels on.
static func legacy_xp_to_next(level: int) -> int:
	if level < 1 or level >= MAX_LEVEL:
		return 0
	return int(maxf(XP_ROUND, roundf(LEGACY_XP_BASE * pow(LEGACY_XP_RATIO, float(level - 1)) / XP_ROUND) * XP_ROUND))


static func legacy_total_xp_for(level: int) -> int:
	var total := 0
	for l in range(1, mini(level, MAX_LEVEL)):
		total += legacy_xp_to_next(l)
	return total


static func legacy_level_for(xp: int) -> int:
	var level := 1
	var left := xp
	while level < MAX_LEVEL and left >= legacy_xp_to_next(level):
		left -= legacy_xp_to_next(level)
		level += 1
	return level


static func _saved_xp_to_next(level: int, version: int) -> int:
	if version == 2:
		return soft_xp_to_next(level)
	return legacy_xp_to_next(level)


static func _saved_total_xp_for(level: int, version: int) -> int:
	var total := 0
	for l in range(1, mini(level, MAX_LEVEL)):
		total += _saved_xp_to_next(l, version)
	return total


static func _saved_level_for(xp: int, version: int) -> int:
	var level := 1
	var left := xp
	while level < MAX_LEVEL and left >= _saved_xp_to_next(level, version):
		left -= _saved_xp_to_next(level, version)
		level += 1
	return level


## Keeps the level and the fraction through that level from an older save.
static func remap_saved_xp(xp: int, version: int) -> int:
	if version >= CURVE_VERSION:
		return xp
	var level := _saved_level_for(xp, version)
	if level >= MAX_LEVEL:
		return max_xp()
	var old_need := _saved_xp_to_next(level, version)
	var into := xp - _saved_total_xp_for(level, version)
	var frac := 0.0 if old_need <= 0 else clampf(float(into) / float(old_need), 0.0, 0.999)
	return total_xp_for(level) + int(floor(frac * float(xp_to_next(level))))


## Total XP needed to reach `level`.
static func total_xp_for(level: int) -> int:
	ensure_curve()
	return _xp_total[clampi(level, 1, MAX_LEVEL)]


static func max_xp() -> int:
	ensure_curve()
	return _xp_total[MAX_LEVEL]


static func level_for(xp: int) -> int:
	ensure_curve()
	var level := 1
	var left := xp
	while level < MAX_LEVEL and left >= _xp_next[level]:
		left -= _xp_next[level]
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
