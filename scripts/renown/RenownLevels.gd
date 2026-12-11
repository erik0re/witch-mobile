class_name RenownLevels
extends RefCounted
## The player's renown levels. Renown XP is stored as a running total
## (GameState.renown_xp); the player starts at level 1 and level L takes
## xp_to_next(L) XP to finish, up to MAX_LEVEL. For now the only source is
## shop sales: XP_PER_SALE for each item sold (IdleSim).

const MAX_LEVEL := 50
const XP_PER_SALE := 1
## Level L takes FIRST_LEVEL_XP * L^GROWTH (rounded to XP_ROUND):
## 10, 30, 50, 80, 110 ... 3430 for level 49 (68,940 XP in all to reach 50).
## Shop sale prices are multiplied by 1 + SALE_BONUS_PER_LEVEL per level past 1
## (level 1: x1.0, level 2: x1.1 ... level 50: x5.9).
const SALE_BONUS_PER_LEVEL := 0.1
const FIRST_LEVEL_XP := 10.0
const GROWTH := 1.5
const XP_ROUND := 5.0


static func sale_multiplier(level: int) -> float:
	return 1.0 + SALE_BONUS_PER_LEVEL * float(clampi(level, 1, MAX_LEVEL) - 1)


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
	return int(maxf(XP_ROUND, roundf(FIRST_LEVEL_XP * pow(level, GROWTH) / XP_ROUND) * XP_ROUND))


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
