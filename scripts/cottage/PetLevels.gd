class_name PetLevels
extends RefCounted
## Per-job pet levels. A pet earns XP_PER_MINUTE of a job's XP for every minute
## it spends stationed on that job (live or idle-simulated). Pets start at
## level 1; level L takes xp_to_next(L) XP to finish, up to MAX_LEVEL.
## A pet's XP is stored as running totals per job (see GameState.owned_pets).
##
## Each job's level gives the pet a bonus that helps on every job:
##   foraging -> larger gather radius, farming -> shorter harvest time,
##   shop -> faster walking, crafting -> shorter drying time,
##   beekeeping -> shorter hive cycle.
## Each level past 1 adds one step of the bonus.

const MAX_LEVEL := 20
const XP_PER_MINUTE := 10.0
const FIRST_LEVEL_XP := 100.0
## Level L takes FIRST_LEVEL_XP * L^GROWTH (rounded to XP_ROUND).
const GROWTH := 1.5
const XP_ROUND := 10.0

## Per level past 1: +5% gather radius, -2.5% harvest time, +3% walk speed
## (level 20: radius x1.95, harvest time x0.525, speed x1.57).
const GATHER_RADIUS_BONUS_PER_LEVEL := 0.05
const HARVEST_TIME_CUT_PER_LEVEL := 0.025
const WALK_SPEED_BONUS_PER_LEVEL := 0.03
## Same step as harvest time: level 20 dries in a bit over half the time.
const DRYING_TIME_CUT_PER_LEVEL := 0.025
## Same step as crafting: level 20 works a hive in a bit over half the time.
const HIVE_TIME_CUT_PER_LEVEL := 0.025

const JOBS: Array[String] = [
	IdleSim.JOB_FORAGING, IdleSim.JOB_FARM, IdleSim.JOB_SHOP, IdleSim.JOB_CRAFTING, IdleSim.JOB_BEEKEEPING,
]
const JOB_NAMES := {
	IdleSim.JOB_FORAGING: "Foraging",
	IdleSim.JOB_FARM: "Farming",
	IdleSim.JOB_SHOP: "Shop",
	IdleSim.JOB_CRAFTING: "Crafting",
	IdleSim.JOB_BEEKEEPING: "Beekeeping",
}


## XP needed to go from `level` to the next one (0 at MAX_LEVEL).
static func xp_to_next(level: int) -> int:
	if level < 1 or level >= MAX_LEVEL:
		return 0
	return int(roundf(FIRST_LEVEL_XP * pow(level, GROWTH) / XP_ROUND) * XP_ROUND)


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
	return 1.0 + GATHER_RADIUS_BONUS_PER_LEVEL * _levels_past_first(uid, IdleSim.JOB_FORAGING)


## Harvest time multiplier from the pet's farming level.
static func harvest_time_mult(uid: String) -> float:
	return 1.0 - HARVEST_TIME_CUT_PER_LEVEL * _levels_past_first(uid, IdleSim.JOB_FARM)


## Walk speed multiplier from the pet's shop level.
static func walk_speed_mult(uid: String) -> float:
	return 1.0 + WALK_SPEED_BONUS_PER_LEVEL * _levels_past_first(uid, IdleSim.JOB_SHOP)


## Drying time multiplier from the pet's crafting level. Never below a quarter.
static func drying_time_mult(uid: String) -> float:
	return maxf(0.25, 1.0 - DRYING_TIME_CUT_PER_LEVEL * _levels_past_first(uid, IdleSim.JOB_CRAFTING))


## Tend, wait, and harvest time multiplier from the pet's beekeeping level.
static func beekeeping_time_mult(uid: String) -> float:
	return maxf(0.25, 1.0 - HIVE_TIME_CUT_PER_LEVEL * _levels_past_first(uid, IdleSim.JOB_BEEKEEPING))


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
	return ""
