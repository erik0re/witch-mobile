class_name RequestBoard
extends RefCounted
## The three requests on the board: one easy, one medium, one hard.
## Easy asks for a mix of seeds and fresh plants, and sometimes a dried
## plant, wax, or honey. Medium asks for dried plants, stones, tinctures,
## or candles. Hard asks for stones, tinctures, candles, and spell jars,
## or a large stack of a common plant or dried plant.
## Each item is worth the renown a shop sale of it would grant. The request
## pays REQUEST_BONUS times that sum, which is the gain over selling the
## goods outright. It also pays the gold those items would sell for in the
## shop (base price times the renown sale multiplier) plus a per-item bonus
## that starts at 1 gold and rises by 1 every other renown level.
## Every line is an item RenownUnlocks says this renown can already forage,
## farm, or craft.

const EASY := "easy"
const MEDIUM := "medium"
const HARD := "hard"
const DIFFICULTIES: Array[String] = [EASY, MEDIUM, HARD]
## Filling a request pays this many times the renown those items would earn
## if they were sold in the shop.
const REQUEST_BONUS := 2
const BULK_FRESH_MIN := 12
const BULK_DRIED_MIN := 8
## After a request is turned in its slot sits empty this long (real time, so
## it also counts down while the game is closed) before a new one is posted.
const REFILL_SECONDS := 600.0


static func xp_for_item(item_id: String) -> int:
	return RenownLevels.xp_for_item(item_id)


static func xp_for_request(request: Dictionary) -> int:
	var total := 0
	for line in request.get("lines", []):
		total += int(line.get("count", 0)) * xp_for_item(str(line.get("item_id", "")))
	return total * REQUEST_BONUS


## Extra gold per item on a request. Level 1 and 2 pay 1, levels 3 and 4
## pay 2, and so on.
static func gold_bonus_per_item(renown_level: int) -> int:
	var level := clampi(renown_level, 1, RenownLevels.MAX_LEVEL)
	return 1 + int(float(level - 1) / 2.0)


## Shop sale gold for every item on the request, plus the per-item bonus.
## Sale prices already include the current renown multiplier.
static func gold_for_request(request: Dictionary) -> int:
	var bonus := gold_bonus_per_item(GameState.get_renown_level())
	var total := 0
	for line in request.get("lines", []):
		var count := int(line.get("count", 0))
		if count <= 0:
			continue
		var price := ItemShopCatalog.price_for(str(line.get("item_id", "")))
		total += count * (price + bonus)
	return total


## The empty slot left by a turned-in request, refilled at `ready_at` (unix time).
static func waiting(difficulty: String, ready_at: float) -> Dictionary:
	return {"difficulty": difficulty, "ready_at": ready_at}


static func is_waiting(request: Dictionary) -> bool:
	return request.has("ready_at")


## Seconds until a waiting slot refills. Capped at REFILL_SECONDS so a clock
## set backwards can't make the wait longer.
static func seconds_left(request: Dictionary, now: float) -> float:
	return clampf(float(request.get("ready_at", 0.0)) - now, 0.0, REFILL_SECONDS)


## "9:05" style countdown.
static func countdown_text(seconds: float) -> String:
	var total := int(ceilf(seconds))
	return "%d:%02d" % [floori(float(total) / 60.0), total % 60]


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
	var seen := {}
	var fresh_or_seed := false
	for line in lines:
		if not line is Dictionary:
			return false
		var item_id := str(line.get("item_id", ""))
		var count := int(line.get("count", 0))
		if count <= 0 or seen.has(item_id) or not _is_obtainable(item_id, renown_level):
			return false
		seen[item_id] = true
		if ForageCatalog.is_seed_item(item_id) or WorkshopCatalog.is_plant(item_id):
			fresh_or_seed = true
	match difficulty:
		EASY:
			if (lines as Array).size() < 2 or not fresh_or_seed:
				return false
			for line in lines:
				if not _is_easy_item(str(line.get("item_id", ""))):
					return false
		MEDIUM:
			for line in lines:
				if not _is_medium_item(str(line.get("item_id", ""))):
					return false
		HARD:
			if _is_bulk(lines):
				return true
			for line in lines:
				if not _is_hard_item(str(line.get("item_id", ""))):
					return false
		_:
			return false
	return true


## A new request of `difficulty`. `avoid` holds signatures of requests already
## on the board so the replacement is not a copy when one is available.
static func generate(difficulty: String, renown_level: int, rng: RandomNumberGenerator, avoid: Array[String] = []) -> Dictionary:
	var request := _roll(difficulty, renown_level, rng)
	for _attempt in 8:
		if signature(request) not in avoid and is_valid(request, renown_level):
			return request
		request = _roll(difficulty, renown_level, rng)
	if is_valid(request, renown_level):
		return request
	return _guaranteed(difficulty, renown_level)


static func _roll(difficulty: String, renown_level: int, rng: RandomNumberGenerator) -> Dictionary:
	if difficulty == EASY:
		return {"difficulty": difficulty, "lines": _roll_easy(renown_level, rng)}
	if difficulty == MEDIUM:
		return {"difficulty": difficulty, "lines": _roll_medium(renown_level, rng)}
	return {"difficulty": difficulty, "lines": _roll_hard(renown_level, rng)}


static func _roll_easy(renown_level: int, rng: RandomNumberGenerator) -> Array:
	var plants := _plant_band(renown_level, EASY)
	var lines: Array = []
	var used := {}
	for _slot in 2:
		_add_forage_line(lines, plants, rng, used)
	if rng.randf() < 0.4:
		var extras: Array[String] = []
		if RenownUnlocks.drying_unlocked(renown_level):
			extras.append("dried")
		if RenownUnlocks.apiary_unlocked(renown_level):
			extras.append("wax")
			extras.append("honey")
			if RenownUnlocks.chicken_unlocked(renown_level):
				extras.append("egg")
			if RenownUnlocks.cow_unlocked(renown_level):
				extras.append("milk")
		if not extras.is_empty():
			var extra := extras[rng.randi_range(0, extras.size() - 1)]
			if extra == "dried":
				_add_line(lines, WorkshopCatalog.dried_id(_pick(plants, rng)), rng.randi_range(1, 2), used)
			elif extra == "wax":
				_add_line(lines, WorkshopCatalog.WAX_ID, rng.randi_range(1, 2), used)
			elif extra == "egg":
				_add_line(lines, RanchCatalog.EGG_ID, 1, used)
			elif extra == "milk":
				_add_line(lines, RanchCatalog.MILK_ID, 1, used)
			else:
				_add_line(lines, RanchCatalog.HONEY_ID, 1, used)
	if lines.size() < 2 and not plants.is_empty():
		_add_line(lines, plants[0], 2, used)
		_add_line(lines, ForageCatalog.seed_id_for(plants[0]), 3, used)
	return lines


static func _roll_medium(renown_level: int, rng: RandomNumberGenerator) -> Array:
	var lines: Array = []
	var used := {}
	var kinds := _medium_kinds(renown_level)
	for _slot in 2:
		if kinds.is_empty():
			break
		_add_kind_line(lines, kinds[rng.randi_range(0, kinds.size() - 1)], renown_level, MEDIUM, rng, used)
	return lines


static func _roll_hard(renown_level: int, rng: RandomNumberGenerator) -> Array:
	if rng.randf() < 0.35:
		return _roll_bulk(renown_level, rng)
	var lines: Array = []
	var used := {}
	var jars := _jars(renown_level)
	if not jars.is_empty() and rng.randf() < 0.55:
		_add_line(lines, _pick(jars, rng), 1, used)
	var bath_list := RenownUnlocks.baths(renown_level)
	if not bath_list.is_empty() and rng.randf() < 0.35:
		_add_line(lines, _pick(bath_list, rng), 1, used)
	var smudge_list := RenownUnlocks.smudges(renown_level)
	if not smudge_list.is_empty() and rng.randf() < 0.35:
		_add_line(lines, _pick(smudge_list, rng), 1, used)
	var oil_list := RenownUnlocks.oils(renown_level)
	if not oil_list.is_empty() and rng.randf() < 0.3:
		_add_line(lines, _pick(oil_list, rng), 1, used)
	var poultice_list := RenownUnlocks.poultices(renown_level)
	if not poultice_list.is_empty() and rng.randf() < 0.3:
		_add_line(lines, _pick(poultice_list, rng), 1, used)
	var rune_list := RenownUnlocks.runes(renown_level)
	if not rune_list.is_empty() and rng.randf() < 0.3:
		_add_line(lines, _pick(rune_list, rng), 1, used)
	var pancake_list := RenownUnlocks.pancakes(renown_level)
	if not pancake_list.is_empty() and rng.randf() < 0.3:
		_add_line(lines, _pick(pancake_list, rng), 1, used)
	var bread_list := RenownUnlocks.breads(renown_level)
	if not bread_list.is_empty() and rng.randf() < 0.3:
		_add_line(lines, _pick(bread_list, rng), 1, used)
	var cake_list := RenownUnlocks.cakes(renown_level)
	if not cake_list.is_empty() and rng.randf() < 0.3:
		_add_line(lines, _pick(cake_list, rng), 1, used)
	var kinds := _hard_kinds(renown_level)
	var companions := 2 if lines.is_empty() else 1
	for _slot in companions:
		if kinds.is_empty():
			break
		if not lines.is_empty() and rng.randf() < 0.25:
			break
		_add_kind_line(lines, kinds[rng.randi_range(0, kinds.size() - 1)], renown_level, HARD, rng, used)
	if lines.is_empty():
		return _roll_bulk(renown_level, rng)
	return lines


static func _roll_bulk(renown_level: int, rng: RandomNumberGenerator) -> Array:
	var plants := _bulk_plants(renown_level)
	var plant := _pick(plants, rng)
	var lines: Array = []
	var used := {}
	if rng.randf() < 0.5:
		_add_line(lines, plant, rng.randi_range(BULK_FRESH_MIN, 18), used)
	else:
		_add_line(lines, WorkshopCatalog.dried_id(plant), rng.randi_range(BULK_DRIED_MIN, 12), used)
	return lines


static func _add_forage_line(lines: Array, plants: Array[String], rng: RandomNumberGenerator, used: Dictionary) -> void:
	for _try in 6:
		var plant := _pick(plants, rng)
		var fresh := rng.randf() < 0.5
		var item_id := plant if fresh else ForageCatalog.seed_id_for(plant)
		if used.has(item_id):
			continue
		var count := rng.randi_range(2, 4) if fresh else rng.randi_range(3, 6)
		_add_line(lines, item_id, count, used)
		return


static func _add_kind_line(lines: Array, kind: String, renown_level: int, difficulty: String, rng: RandomNumberGenerator, used: Dictionary) -> void:
	var item_id := ""
	var count := 1
	if kind == "dried":
		item_id = WorkshopCatalog.dried_id(_pick(_plant_band(renown_level, difficulty), rng))
		count = rng.randi_range(2, 4) if difficulty == MEDIUM else 1
	elif kind == "stone":
		var stones := _plant_band_minerals(renown_level, difficulty)
		item_id = _pick(stones, rng)
		count = rng.randi_range(1, 2) if difficulty == MEDIUM else 1
	elif kind == "tincture":
		var dyes := RenownUnlocks.tinctures(renown_level)
		item_id = _pick(dyes, rng)
		count = rng.randi_range(1, 2) if difficulty == MEDIUM else 1
	elif kind == "candle":
		item_id = _pick(_candles_for(renown_level, difficulty), rng)
		count = 1
	if used.has(item_id):
		return
	_add_line(lines, item_id, count, used)


static func _add_line(lines: Array, item_id: String, count: int, used: Dictionary) -> void:
	if item_id.is_empty() or count <= 0 or used.has(item_id):
		return
	lines.append({"item_id": item_id, "count": count})
	used[item_id] = true


static func _medium_kinds(renown_level: int) -> Array[String]:
	var kinds: Array[String] = []
	if RenownUnlocks.drying_unlocked(renown_level) and not _plant_band(renown_level, MEDIUM).is_empty():
		kinds.append("dried")
	if RenownUnlocks.tincture_unlocked(renown_level) and not _plant_band(renown_level, MEDIUM).is_empty():
		kinds.append("tincture")
	if not _minerals(renown_level).is_empty():
		kinds.append("stone")
	if not _candles(renown_level).is_empty():
		kinds.append("candle")
	return kinds


static func _hard_kinds(renown_level: int) -> Array[String]:
	var kinds: Array[String] = []
	if RenownUnlocks.tincture_unlocked(renown_level) and not _plant_band(renown_level, HARD).is_empty():
		kinds.append("tincture")
	if not _minerals(renown_level).is_empty():
		kinds.append("stone")
	if not _candles_for(renown_level, HARD).is_empty():
		kinds.append("candle")
	return kinds


static func _is_easy_item(item_id: String) -> bool:
	return (
		ForageCatalog.is_seed_item(item_id)
		or WorkshopCatalog.is_plant(item_id)
		or WorkshopCatalog.is_dried(item_id)
		or item_id == WorkshopCatalog.WAX_ID
		or item_id == RanchCatalog.HONEY_ID
		or item_id == RanchCatalog.EGG_ID
		or item_id == RanchCatalog.MILK_ID
	)


static func _is_medium_item(item_id: String) -> bool:
	return (
		WorkshopCatalog.is_dried(item_id)
		or ForageCatalog.is_mineral(item_id)
		or WorkshopCatalog.is_tincture(item_id)
		or DyeCatalog.is_dye(item_id)
		or not WorkshopCatalog.color_from_candle(item_id).is_empty()
	)


static func _is_hard_item(item_id: String) -> bool:
	return (
		ForageCatalog.is_mineral(item_id)
		or WorkshopCatalog.is_tincture(item_id)
		or DyeCatalog.is_dye(item_id)
		or not WorkshopCatalog.color_from_candle(item_id).is_empty()
		or WorkshopCatalog.is_jar(item_id)
		or BathCatalog.is_bath(item_id)
		or SmudgeCatalog.is_smudge(item_id)
		or OilCatalog.is_oil(item_id)
		or PoulticeCatalog.is_poultice(item_id)
		or RuneCatalog.is_rune(item_id)
		or OvenCatalog.is_baked(item_id)
	)


static func _is_bulk(lines: Variant) -> bool:
	if not (lines is Array) or (lines as Array).size() != 1:
		return false
	var line: Dictionary = (lines as Array)[0]
	var item_id := str(line.get("item_id", ""))
	var count := int(line.get("count", 0))
	if WorkshopCatalog.is_plant(item_id):
		return count >= BULK_FRESH_MIN
	if WorkshopCatalog.is_dried(item_id):
		return count >= BULK_DRIED_MIN
	return false


static func _is_obtainable(item_id: String, renown_level: int) -> bool:
	return RenownUnlocks.has_item(renown_level, item_id)


## A request made only from items this renown can already get, used when a
## random roll never lands on a valid one.
static func _guaranteed(difficulty: String, renown_level: int) -> Dictionary:
	var plants := RenownUnlocks.plants(renown_level)
	var plant := "wheat" if plants.is_empty() else plants[0]
	var lines: Array = []
	if difficulty == EASY:
		lines.append({"item_id": plant, "count": 2})
		lines.append({"item_id": ForageCatalog.seed_id_for(plant), "count": 3})
	elif difficulty == MEDIUM:
		if RenownUnlocks.drying_unlocked(renown_level):
			lines.append({"item_id": WorkshopCatalog.dried_id(plant), "count": 2})
		else:
			var stones := RenownUnlocks.minerals(renown_level)
			var stone := "salt" if stones.is_empty() else stones[0]
			lines.append({"item_id": stone, "count": 1})
	else:
		lines.append({"item_id": plant, "count": BULK_FRESH_MIN})
	return {"difficulty": difficulty, "lines": lines}


static func _plant_band(renown_level: int, difficulty: String) -> Array[String]:
	var plants := RenownUnlocks.plants(renown_level)
	if plants.is_empty():
		plants = ["wheat"]
	return _band(plants, difficulty)


## The least rare plants this renown can forage. Bulk hard requests use these.
static func _bulk_plants(renown_level: int) -> Array[String]:
	var plants := RenownUnlocks.plants(renown_level)
	if plants.is_empty():
		return ["wheat"]
	return plants.slice(0, mini(plants.size(), 8))


static func _minerals(renown_level: int) -> Array[String]:
	return RenownUnlocks.minerals(renown_level)


static func _plant_band_minerals(renown_level: int, difficulty: String) -> Array[String]:
	var minerals := _minerals(renown_level)
	if minerals.is_empty():
		return minerals
	return _band(minerals, difficulty)


## Hard candles are the priciest colors this renown can pour. Medium keeps
## the cheaper ones, and a short list is shared.
static func _candles_for(renown_level: int, difficulty: String) -> Array[String]:
	var candles := _candles(renown_level)
	if candles.size() <= 2:
		return candles
	candles.sort_custom(func(a: String, b: String) -> bool:
		return ItemShopCatalog.base_price(a) < ItemShopCatalog.base_price(b)
	)
	if difficulty == HARD:
		return _band(candles, HARD)
	var pricey := _band(candles, HARD)
	var out: Array[String] = []
	for candle in candles:
		if candle not in pricey:
			out.append(candle)
	return out if not out.is_empty() else candles


static func _candles(renown_level: int) -> Array[String]:
	return RenownUnlocks.candles(renown_level)


static func _jars(renown_level: int) -> Array[String]:
	return RenownUnlocks.jars(renown_level)


## Easy draws from the earliest unlocked entries, hard from the latest.
static func _band(items: Array[String], difficulty: String) -> Array[String]:
	var count := items.size()
	var take := maxi(1, int(ceil(float(count) / 3.0)))
	if difficulty == HARD:
		return items.slice(count - take, count)
	if difficulty == EASY:
		return items.slice(0, take)
	if count <= 2:
		return items.duplicate()
	var start := maxi(0, int(count / 2.0) - 1)
	var end := mini(count, start + maxi(1, int(count / 2.0)))
	return items.slice(start, end)


static func _pick(options: Array, rng: RandomNumberGenerator) -> String:
	if options.is_empty():
		return ""
	return str(options[rng.randi_range(0, options.size() - 1)])
