class_name PetLevels
extends RefCounted
## Per-job pet levels. A pet earns XP_PER_MINUTE of a job's XP for every minute
## it spends stationed on that job (live or idle-simulated). Pets start at
## level 1; level L takes xp_to_next(L) XP to finish, up to MAX_LEVEL.
## A pet's XP is stored as running totals per job (see GameState.owned_pets).
##
## Level 1 is an untrained pet: short gather reach, slow harvest and crafting,
## and a slow walk. Each level past 1 adds one step, and level 20 is about
## twice the reach, a bit over half the work time, and a clearly faster walk.
##
## Each job's level gives the pet a bonus that helps on every job:
##   foraging -> larger gather radius, farming -> shorter harvest time,
##   shop -> faster walking, crafting -> shorter drying time,
##   beekeeping -> shorter hive cycle.
##
## Level L costs XP_BASE × XP_RATIO^(L-1), rounded to XP_ROUND. Each level
## costs 13% more than the last. At 1 XP a minute, the first level takes
## 10 hours, level 10 takes about 155 hours, and level 20 takes about 708 hours.

const MAX_LEVEL := 20
const XP_PER_MINUTE := 1.0
## Level L takes XP_BASE × XP_RATIO^(L-1), rounded to XP_ROUND.
const XP_BASE := 600.0
const XP_RATIO := 1.13
const XP_ROUND := 10.0

## Level 1 reach is 85% of a tile-and-a-half, just past the plants nearest the
## path. Each level adds 6% of the base radius (level 20: x1.99).
const GATHER_RADIUS_BASE := 0.85
const GATHER_RADIUS_BONUS_PER_LEVEL := 0.06
## Level 1 takes 45% longer to harvest, dry, brew, and tend a hive.
## Each level shaves 4.7% off that time (level 20: x0.557).
const HARVEST_TIME_BASE := 1.45
const HARVEST_TIME_CUT_PER_LEVEL := 0.047
const DRYING_TIME_BASE := 1.45
const DRYING_TIME_CUT_PER_LEVEL := 0.047
const HIVE_TIME_BASE := 1.45
const HIVE_TIME_CUT_PER_LEVEL := 0.047
## Crafting and hive work never drop below a quarter of the base time.
const MIN_TIME_MULT := 0.25
## Level 1 walks at 75% speed. Each level adds 4.5% (level 20: x1.605).
const WALK_SPEED_BASE := 0.75
const WALK_SPEED_BONUS_PER_LEVEL := 0.045

const JOBS: Array[String] = [
	IdleSim.JOB_FORAGING, IdleSim.JOB_FARM, IdleSim.JOB_SHOP, IdleSim.JOB_CRAFTING, IdleSim.JOB_BEEKEEPING, IdleSim.JOB_MINING,
]
const JOB_NAMES := {
	IdleSim.JOB_FORAGING: "Foraging",
	IdleSim.JOB_FARM: "Farming",
	IdleSim.JOB_SHOP: "Shop",
	IdleSim.JOB_CRAFTING: "Crafting",
	IdleSim.JOB_BEEKEEPING: "Beekeeping",
	IdleSim.JOB_MINING: "Mining",
}


## XP needed to go from `level` to the next one (0 at MAX_LEVEL).
static func xp_to_next(level: int) -> int:
	if level < 1 or level >= MAX_LEVEL:
		return 0
	return int(maxf(XP_ROUND, roundf(XP_BASE * pow(XP_RATIO, float(level - 1)) / XP_ROUND) * XP_ROUND))


## Total XP a pet needs to reach `level`.
static func total_xp_for(level: int) -> int:
	var total := 0
	for l in range(1, mini(level, MAX_LEVEL)):
		total += xp_to_next(l)
	return total


static func max_xp() -> int:
	return total_xp_for(MAX_LEVEL)


static func level_for(xp: float) -> int:
	var level := 1
	var left := xp
	while level < MAX_LEVEL and left >= xp_to_next(level):
		left -= xp_to_next(level)
		level += 1
	return level


## XP earned inside the current level (0 at MAX_LEVEL).
static func xp_into_level(xp: float) -> int:
	var level := level_for(xp)
	if level >= MAX_LEVEL:
		return 0
	return int(xp) - total_xp_for(level)


## Gather radius multiplier from the pet's foraging level.
static func gather_radius_mult(uid: String) -> float:
	if uid.is_empty():
		return 1.0
	return GATHER_RADIUS_BASE + GATHER_RADIUS_BONUS_PER_LEVEL * _levels_past_first(uid, IdleSim.JOB_FORAGING)


## Gather radius multiplier from the pet's mining level.
static func mining_gather_radius_mult(uid: String) -> float:
	if uid.is_empty():
		return 1.0
	return GATHER_RADIUS_BASE + GATHER_RADIUS_BONUS_PER_LEVEL * _levels_past_first(uid, IdleSim.JOB_MINING)


## Harvest time multiplier from the pet's farming level.
static func harvest_time_mult(uid: String) -> float:
	if uid.is_empty():
		return 1.0
	return HARVEST_TIME_BASE - HARVEST_TIME_CUT_PER_LEVEL * _levels_past_first(uid, IdleSim.JOB_FARM)


## Walk speed multiplier from the pet's shop level.
static func walk_speed_mult(uid: String) -> float:
	if uid.is_empty():
		return 1.0
	return WALK_SPEED_BASE + WALK_SPEED_BONUS_PER_LEVEL * _levels_past_first(uid, IdleSim.JOB_SHOP)


## Drying, brewing, and candle time multiplier from the pet's crafting level.
## Never below a quarter of the base time.
static func drying_time_mult(uid: String) -> float:
	if uid.is_empty():
		return 1.0
	return maxf(MIN_TIME_MULT, DRYING_TIME_BASE - DRYING_TIME_CUT_PER_LEVEL * _levels_past_first(uid, IdleSim.JOB_CRAFTING))


## Tend, wait, and harvest time multiplier from the pet's beekeeping level.
static func beekeeping_time_mult(uid: String) -> float:
	if uid.is_empty():
		return 1.0
	return maxf(MIN_TIME_MULT, HIVE_TIME_BASE - HIVE_TIME_CUT_PER_LEVEL * _levels_past_first(uid, IdleSim.JOB_BEEKEEPING))


static func _levels_past_first(uid: String, job: String) -> int:
	if uid.is_empty():
		return 0
	return GameState.get_pet_job_level(uid, job) - 1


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
