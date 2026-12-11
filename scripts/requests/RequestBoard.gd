class_name RequestBoard
extends RefCounted
## The three requests on the board: one easy, one medium, one hard. Each asks
## for plants and seeds the player's renown has already unlocked in foraging.
## Reward XP is the sum of the items asked for. A plant is worth 2 XP, plus
## more for every 5 foraging levels up to the level where it is most common.
## Its seed is worth half of that (at least 1).

const EASY := "easy"
const MEDIUM := "medium"
const HARD := "hard"
const DIFFICULTIES: Array[String] = [EASY, MEDIUM, HARD]


static func xp_for_item(item_id: String) -> int:
	var peak := ForageCatalog.peak_level_for(ForageCatalog.plant_id_for_item(item_id))
	if peak <= 0:
		return 0
	## At least 2. A plant whose best level is 50 is worth 10.
	var plant_xp := maxi(2, int(peak / 5))
	if ForageCatalog.is_seed_item(item_id):
		return maxi(1, int(plant_xp / 2.0))
	return plant_xp


static func xp_for_request(request: Dictionary) -> int:
	var total := 0
	for line in request.get("lines", []):
		total += int(line.get("count", 0)) * xp_for_item(str(line.get("item_id", "")))
	return total


static func difficulty_label(difficulty: String) -> String:
	match difficulty:
		EASY:
			return "Easy"
		MEDIUM:
			return "Medium"
		HARD:
			return "Hard"
		_:
			return difficulty.capitalize()


static func signature(request: Dictionary) -> String:
	var parts: Array[String] = []
	for line in request.get("lines", []):
		parts.append("%s:%d" % [str(line.get("item_id", "")), int(line.get("count", 0))])
	parts.sort()
	return "%s|%s" % [str(request.get("difficulty", "")), "|".join(parts)]


static func is_valid(request: Dictionary, renown_level: int) -> bool:
	var difficulty := str(request.get("difficulty", ""))
	if difficulty not in DIFFICULTIES:
		return false
	var lines: Variant = request.get("lines", [])
	if not (lines is Array) or (lines as Array).is_empty():
		return false
	var unlocked := {}
	for plant in ForageCatalog.unlocked_plants(renown_level):
		unlocked[plant] = true
	for line in lines:
		if not line is Dictionary:
			return false
		var item_id := str(line.get("item_id", ""))
		var count := int(line.get("count", 0))
		if count <= 0:
			return false
		var plant := ForageCatalog.plant_id_for_item(item_id)
		if not unlocked.has(plant):
			return false
		if ForageCatalog.is_seed_item(item_id):
			continue
		if item_id != plant:
			return false
	return true


## A new request of `difficulty`. `avoid` holds signatures of requests already
## on the board so the replacement is not a copy when one is available.
static func generate(difficulty: String, renown_level: int, rng: RandomNumberGenerator, avoid: Array[String] = []) -> Dictionary:
	var request := _roll(difficulty, renown_level, rng)
	for _attempt in 5:
		if signature(request) not in avoid:
			return request
		request = _roll(difficulty, renown_level, rng)
	return request


static func _roll(difficulty: String, renown_level: int, rng: RandomNumberGenerator) -> Dictionary:
	var pool := _pool(ForageCatalog.unlocked_plants(renown_level), difficulty)
	var plant := pool[rng.randi_range(0, pool.size() - 1)]
	var lines: Array = []
	if difficulty == EASY:
		if rng.randf() < 0.5:
			lines.append({"item_id": plant, "count": rng.randi_range(2, 4)})
		else:
			lines.append({"item_id": ForageCatalog.seed_id_for(plant), "count": rng.randi_range(3, 6)})
	elif difficulty == MEDIUM:
		if rng.randf() < 0.55:
			lines.append({"item_id": plant, "count": rng.randi_range(5, 8)})
		else:
			lines.append({"item_id": plant, "count": rng.randi_range(3, 5)})
			lines.append({"item_id": ForageCatalog.seed_id_for(plant), "count": rng.randi_range(4, 7)})
	else:
		lines.append({"item_id": plant, "count": rng.randi_range(6, 10)})
		var seed_plant := pool[rng.randi_range(0, pool.size() - 1)]
		lines.append({"item_id": ForageCatalog.seed_id_for(seed_plant), "count": rng.randi_range(6, 10)})
	return {"difficulty": difficulty, "lines": lines}


## Easy draws from the earliest unlocked plants, hard from the latest.
static func _pool(plants: Array[String], difficulty: String) -> Array[String]:
	var count := plants.size()
	var take := maxi(1, int(ceil(float(count) / 3.0)))
	if difficulty == HARD:
		return plants.slice(count - take, count)
	if difficulty == EASY:
		return plants.slice(0, take)
	if count <= 2:
		return plants.duplicate()
	var start := maxi(0, count / 2 - 1)
	var end := mini(count, start + maxi(1, count / 2))
	return plants.slice(start, end)
