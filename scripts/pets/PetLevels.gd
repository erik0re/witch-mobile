class_name PetLevels
extends RefCounted
## Pet skill levels: mining speed, harvesting speed, move speed, ranching speed,
## and workshop speed. A pet earns XP_PER_MINUTE of a skill for every minute
## spent doing that skill's work. Pets start at level 1; level L takes
## xp_to_next(L) XP to finish, up to MAX_LEVEL.
## A pet's XP is stored as running totals per skill (see GameState.owned_pets).
##
## Level 1 is an untrained pet: slow harvest, mining, ranching, workshop tending,
## and walking. That's the +0% the stats panel starts from; each level past
## 1 adds 4% of it (level 60: +236%). Gather and mining radius stay one standard
## size and do not change with level.
##
## Level L keeps the old 5% compound cost, then eases it from the full cost at
## level 1 down to half that cost at level 59. A skill still pays 1 XP a minute,
## so the first level stays 10 hours and the last level stays a long stretch of work.

const MAX_LEVEL := 60
const XP_PER_MINUTE := 1.0
const XP_ROUND := 10.0
const LEGACY_XP_BASE := 600.0
const LEGACY_XP_RATIO := 1.05
const SOFT_LINEAR := 28.0
const SOFT_CURVE := 1.4
const SOFT_POWER := 1.45

## Gather and mining radius, as a multiple of the tile-and-a-half base.
const GATHER_RADIUS := 1.0
## Level 1 takes 45% longer to harvest, mine, tend, and work a workshop table.
## Each level adds 4% to that speed (level 60: +236%, x0.432 of the base time).
const WORK_TIME_BASE := 1.45
const WORK_SPEED_BONUS_PER_LEVEL := 0.04
## Level 1 walks at 75% speed. Each level adds 4% of that (level 60: +236%, x2.52).
const WALK_SPEED_BASE := 0.75
const WALK_SPEED_BONUS_PER_LEVEL := 0.04

const SKILL_MINING := "mining_speed"
const SKILL_HARVEST := "harvest_speed"
const SKILL_MOVE := "move_speed"
const SKILL_RANCH := "ranch_speed"
const SKILL_WORKSHOP := "workshop_speed"

const JOBS: Array[String] = [
	SKILL_MINING, SKILL_HARVEST, SKILL_MOVE, SKILL_RANCH, SKILL_WORKSHOP,
]
const JOB_NAMES := {
	SKILL_MINING: "Mining speed",
	SKILL_HARVEST: "Harvesting speed",
	SKILL_MOVE: "Move speed",
	SKILL_RANCH: "Ranching speed",
	SKILL_WORKSHOP: "Workshop speed",
}

## Built once. xp_to_next used to recurse on every call.
static var _xp_next: PackedInt32Array = PackedInt32Array()
static var _xp_total: PackedInt32Array = PackedInt32Array()

## Old job XP keys, folded into the skill that replaced them.
const LEGACY_XP := {
	IdleSim.JOB_MINING: SKILL_MINING,
	IdleSim.JOB_FARM: SKILL_HARVEST,
	IdleSim.JOB_FORAGING: SKILL_HARVEST,
	IdleSim.JOB_SHOP: SKILL_MOVE,
	IdleSim.JOB_BEEKEEPING: SKILL_RANCH,
	IdleSim.JOB_CRAFTING: SKILL_WORKSHOP,
}


## Fill the pet XP curve once. Later reads use the same numbers.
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


static func legacy_xp_to_next(level: int) -> int:
	if level < 1 or level >= MAX_LEVEL:
		return 0
	return int(maxf(XP_ROUND, roundf(LEGACY_XP_BASE * pow(LEGACY_XP_RATIO, float(level - 1)) / XP_ROUND) * XP_ROUND))


static func legacy_total_xp_for(level: int) -> int:
	var total := 0
	for l in range(1, mini(level, MAX_LEVEL)):
		total += legacy_xp_to_next(l)
	return total


static func legacy_level_for(xp: float) -> int:
	var level := 1
	var left := xp
	while level < MAX_LEVEL and left >= float(legacy_xp_to_next(level)):
		left -= float(legacy_xp_to_next(level))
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


static func _saved_level_for(xp: float, version: int) -> int:
	var level := 1
	var left := xp
	while level < MAX_LEVEL and left >= float(_saved_xp_to_next(level, version)):
		left -= float(_saved_xp_to_next(level, version))
		level += 1
	return level


## Keeps the skill level and the fraction through that level from an older save.
static func remap_saved_xp(xp: float, version: int) -> float:
	if version >= RenownLevels.CURVE_VERSION:
		return xp
	var level := _saved_level_for(xp, version)
	if level >= MAX_LEVEL:
		return float(max_xp())
	var old_need := _saved_xp_to_next(level, version)
	var into := xp - float(_saved_total_xp_for(level, version))
	var frac := 0.0 if old_need <= 0 else clampf(into / float(old_need), 0.0, 0.999)
	return float(total_xp_for(level)) + frac * float(xp_to_next(level))


## Total XP a pet needs to reach `level`.
static func total_xp_for(level: int) -> int:
	ensure_curve()
	return _xp_total[clampi(level, 1, MAX_LEVEL)]


static func max_xp() -> int:
	ensure_curve()
	return _xp_total[MAX_LEVEL]


static func level_for(xp: float) -> int:
	ensure_curve()
	var level := 1
	var left := xp
	while level < MAX_LEVEL and left >= float(_xp_next[level]):
		left -= float(_xp_next[level])
		level += 1
	return level


## XP earned inside the current level (0 at MAX_LEVEL).
static func xp_into_level(xp: float) -> int:
	var level := level_for(xp)
	if level >= MAX_LEVEL:
		return 0
	return int(xp) - total_xp_for(level)


## Gather radius multiplier. The same for every pet.
static func gather_radius_at(_at_level: int = 1) -> float:
	return GATHER_RADIUS


## Harvest, mining, ranching, or workshop tend time multiplier at `level`.
static func work_time_at(level: int) -> float:
	return WORK_TIME_BASE / (1.0 + WORK_SPEED_BONUS_PER_LEVEL * _steps(level))


## Walk speed multiplier at a move-speed `level`.
static func walk_speed_at(level: int) -> float:
	return WALK_SPEED_BASE * (1.0 + WALK_SPEED_BONUS_PER_LEVEL * _steps(level))


## Whole percent `job`'s bonus has grown since level 1 (0 at level 1).
static func bonus_percent_at(job: String, level: int) -> int:
	var per_level := WALK_SPEED_BONUS_PER_LEVEL if job == SKILL_MOVE else WORK_SPEED_BONUS_PER_LEVEL
	return roundi(per_level * 100.0 * _steps(level))


## Gather radius multiplier. Radius does not change with level.
static func gather_radius_mult(_uid: String = "") -> float:
	return GATHER_RADIUS


## Mining radius multiplier. Same standard radius as foraging.
static func mining_gather_radius_mult(_uid: String = "") -> float:
	return GATHER_RADIUS


## Harvest time multiplier from the pet's harvesting speed.
static func harvest_time_mult(uid: String) -> float:
	return 1.0 if uid.is_empty() else work_time_at(_level(uid, SKILL_HARVEST))


## Mining time multiplier from the pet's mining speed.
static func mining_time_mult(uid: String) -> float:
	return 1.0 if uid.is_empty() else work_time_at(_level(uid, SKILL_MINING))


## Walk speed multiplier from the pet's move speed.
static func walk_speed_mult(uid: String) -> float:
	return 1.0 if uid.is_empty() else walk_speed_at(_level(uid, SKILL_MOVE))


## Workshop tend time multiplier from the pet's workshop speed.
static func drying_time_mult(uid: String) -> float:
	return workshop_time_mult(uid)


static func workshop_time_mult(uid: String) -> float:
	return 1.0 if uid.is_empty() else work_time_at(_level(uid, SKILL_WORKSHOP))


## Tend, wait, and harvest time multiplier from the pet's ranching speed.
static func beekeeping_time_mult(uid: String) -> float:
	return ranch_time_mult(uid)


static func ranch_time_mult(uid: String) -> float:
	return 1.0 if uid.is_empty() else work_time_at(_level(uid, SKILL_RANCH))


## Skill used when gathering `item_id` on the foraging or mining field.
static func gather_skill_for(item_id: String) -> String:
	if ForageCatalog.is_mineral(item_id) or MineCatalog.rocks().has(item_id):
		return SKILL_MINING
	return SKILL_HARVEST


static func gather_time_mult(uid: String, item_id: String) -> float:
	if gather_skill_for(item_id) == SKILL_MINING:
		return mining_time_mult(uid)
	return harvest_time_mult(uid)


## Reads saved XP, including the old per-job keys.
static func migrated_xp(raw_xp: Dictionary, curve_version: int = 3) -> Dictionary:
	var xp := {}
	for skill in JOBS:
		var amount := float(raw_xp.get(skill, 0.0))
		if amount > 0.0:
			xp[skill] = amount
	for old_job in LEGACY_XP:
		var skill := str(LEGACY_XP[old_job])
		var amount := float(raw_xp.get(old_job, 0.0))
		if amount <= 0.0:
			continue
		xp[skill] = float(xp.get(skill, 0.0)) + amount
	for skill in xp.keys():
		var amount := float(xp[skill])
		if curve_version < RenownLevels.CURVE_VERSION:
			amount = remap_saved_xp(amount, curve_version)
		xp[skill] = clampf(amount, 0.0, float(max_xp()))
		if float(xp[skill]) <= 0.0:
			xp.erase(skill)
	return xp


static func _level(uid: String, skill: String) -> int:
	return GameState.get_pet_job_level(uid, skill)


static func _steps(level: int) -> float:
	return float(clampi(level, 1, MAX_LEVEL) - 1)


static func job_name(job: String) -> String:
	return str(JOB_NAMES.get(job, job))


## The job a pet stationed at `location` (GameState.PET_LOCATION_*) is doing, or "".
static func job_at(location: String) -> String:
	if location == GameState.PET_LOCATION_FORAGING:
		return IdleSim.JOB_FORAGING
	if location == GameState.PET_LOCATION_FARMING:
		return IdleSim.JOB_FARM
	if location == GameState.PET_LOCATION_SHOP:
		return IdleSim.JOB_SHOP
	if location == GameState.PET_LOCATION_WORKSHOP:
		return IdleSim.JOB_CRAFTING
	if location == GameState.PET_LOCATION_APIARY:
		return IdleSim.JOB_BEEKEEPING
	if location == GameState.PET_LOCATION_MINING:
		return IdleSim.JOB_MINING
	return ""
