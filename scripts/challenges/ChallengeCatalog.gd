class_name ChallengeCatalog
extends RefCounted
## 500 challenges in a fixed order. Counting goals track progress made while
## that challenge is active. Ownership goals complete if already met.
## Each finished challenge awards 1 point.

const COUNT := 500
const BENEFIT_STEP := 1
const BENEFIT_CAP := 500

const BENEFITS: Array[Dictionary] = [
	{"id": "sale", "name": "Sale price"},
	{"id": "renown", "name": "Renown earned"},
	{"id": "craft", "name": "Workshop speed"},
	{"id": "forage", "name": "Foraging speed"},
	{"id": "mine", "name": "Mining speed"},
	{"id": "farm", "name": "Farm growth"},
	{"id": "ranch", "name": "Ranch speed"},
	{"id": "pet", "name": "Pet experience"},
	{"id": "boon", "name": "Boon offering XP"},
]

static var _challenges: Array[Dictionary] = []


static func challenges() -> Array[Dictionary]:
	_ensure()
	return _challenges


static func challenge_at(index: int) -> Dictionary:
	_ensure()
	if index < 0 or index >= _challenges.size():
		return {}
	return _challenges[index]


static func benefit_percent(level: int) -> int:
	return 100 + clampi(level, 0, BENEFIT_CAP) * BENEFIT_STEP


static func benefit_mult(level: int) -> float:
	return float(benefit_percent(level)) / 100.0


static func _ensure() -> void:
	if not _challenges.is_empty():
		return
	var built: Array[Dictionary] = []
	_add_band(built, 1, ["wheat", "dandelion", "lavender"], [20, 80, 250, 1000])
	_add(built, "sell", "", 10, 1, "Sell 10 items")
	_add(built, "pets", "", 2, 1, "Have 2 pets")
	_add(built, "shop_upgrade", "", 1, 1, "Upgrade a shop table 1 time")
	_add(built, "sell", "", 40, 1, "Sell 40 items")
	_add_band(built, 2, ["wheat"], [40, 150])
	_add(built, "collect", "wheat", 60, 2, "Collect 60 Hemp")
	_add_band(built, 3, ["dried_wheat", "dried_dandelion", "dried_lavender"], [10, 40, 120])
	_add_band(built, 5, ["dye_yellow", "dye_purple", "dye_green"], [5, 20, 60])
	_add(built, "shop_tables", "", 6, 1, "Have 6 shop tables")
	_add_band(built, 6, ["wax", "honey"], [5, 20, 80])
	_add_band(built, 7, ["candle_white", "candle_yellow"], [3, 12, 40])
	_add(built, "pets", "", 4, 1, "Have 4 pets")
	_add_band(built, 8, ["egg", "bread"], [5, 20, 60])
	_add_band(built, 9, ["smudge_lavender", "smudge_sage"], [3, 12, 40])
	_add(built, "shop_upgrade", "", 5, 1, "Upgrade a shop table 5 times")
	_add_band(built, 11, ["bath_lavender"], [3, 12, 40])
	_add_band(built, 13, ["oil_plain", "oil_lavender"], [2, 8, 30])
	_add(built, "pets", "", 6, 10, "Have 6 pets")
	_add_band(built, 15, ["milk", "poultice_peppermint"], [3, 12, 40])
	_add_band(built, 17, ["jar_prosperity", "jar_love"], [1, 5, 20])
	_add_band(built, 19, ["rune_salt"], [1, 5, 15])
	_add_band(built, 25, ["quartz", "ore_copper", "ingot_copper"], [20, 80, 300, 1000])
	_add(built, "sell", "", 200, 1, "Sell 200 items")
	_add(built, "shop_upgrade", "", 10, 1, "Upgrade a shop table 10 times")
	_add(built, "shop_tables", "", 8, 1, "Have 8 shop tables")
	_add(built, "pets", "", 8, 20, "Have 8 pets")
	## Later goals revisit unlocked goods with larger counts.
	var late_items: Array[String] = [
		"wheat", "quartz", "dried_wheat", "dye_yellow", "candle_white", "honey",
		"smudge_lavender", "oil_lavender", "jar_love", "ingot_copper", "lavender",
		"dried_lavender", "candle_purple", "egg", "milk",
	]
	var late_counts: Array[int] = [200, 500, 1000, 2000]
	var cursor := 0
	while built.size() < COUNT:
		var item_id := late_items[cursor % late_items.size()]
		var count := late_counts[int(cursor / late_items.size()) % late_counts.size()]
		var unlock := _unlock_for(item_id)
		_add(built, "collect", item_id, count, unlock, "Collect %d %s" % [count, ItemCatalog.get_display_name(item_id)])
		cursor += 1
		if built.size() < COUNT and cursor % 7 == 0:
			var sells := 100 + cursor * 5
			_add(built, "sell", "", sells, 1, "Sell %d items" % sells)
	if built.size() > COUNT:
		built.resize(COUNT)
	_challenges = built


static func _add_band(into: Array[Dictionary], unlock: int, items: Array, counts: Array) -> void:
	for item_id in items:
		for count in counts:
			var amount := int(count)
			_add(into, "collect", str(item_id), amount, unlock, "Collect %d %s" % [amount, ItemCatalog.get_display_name(str(item_id))])


static func _add(into: Array[Dictionary], kind: String, item_id: String, count: int, unlock: int, text: String) -> void:
	if into.size() >= COUNT:
		return
	into.append({
		"kind": kind,
		"item": item_id,
		"count": count,
		"unlock": unlock,
		"text": text,
	})


static func _unlock_for(item_id: String) -> int:
	if item_id.begins_with("dried_"):
		return RenownUnlocks.DRYING_LEVEL
	if item_id.begins_with("dye_"):
		return RenownUnlocks.TINCTURE_LEVEL
	if item_id in ["wax", "honey"]:
		return RenownUnlocks.APIARY_LEVEL
	if item_id.begins_with("candle_"):
		return RenownUnlocks.CANDLE_LEVEL
	if item_id == "egg" or item_id == "bread":
		return RenownUnlocks.CHICKEN_LEVEL
	if item_id.begins_with("smudge_"):
		return RenownUnlocks.SMUDGE_LEVEL
	if item_id.begins_with("oil_"):
		return RenownUnlocks.OIL_LEVEL
	if item_id == "milk" or item_id.begins_with("poultice_"):
		return RenownUnlocks.COW_LEVEL if item_id == "milk" else RenownUnlocks.POULTICE_LEVEL
	if item_id.begins_with("jar_"):
		return RenownUnlocks.JAR_LEVEL
	if item_id.begins_with("rune_"):
		return RenownUnlocks.RUNE_LEVEL
	if item_id == "quartz" or item_id.begins_with("ore_") or item_id.begins_with("ingot_"):
		return RenownUnlocks.MINING_LEVEL
	return 1
