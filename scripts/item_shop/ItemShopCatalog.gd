class_name ItemShopCatalog
extends RefCounted
## Item shop tuning: table layout and the selling odds. Table contents live in
## GameState.shop_tables; sales are rolled in GameState so they keep happening
## while the player is elsewhere (and catch up after the game was closed).

## Same floor grid as the workshop. Cells meet with no aisle: a table fills
## its cell, empty cells are the pet's paths, and the pet stocks a table from
## any of the eight cells around it.
const GRID_COLUMNS := 6
const GRID_ROWS := 8
const GRID_COUNT := GRID_COLUMNS * GRID_ROWS
const TABLE_COUNT := GRID_COUNT
## Older shops packed tables into a 4×6 grid, top to bottom then left to right.
const LEGACY_COLUMNS := 4
const LEGACY_ROWS := 6
## Tables present before any are bought. New games start with these.
const START_TABLES := 4
## Saves from before shop_table_count was stored kept this many tables.
const LEGACY_START_TABLES := 2
const TABLE_PRICE := 1000
const TABLE_SELL_PRICE := 500
## Tier 0 is the original table. Each later tier sells for 20% more, up to double.
const TIER_COUNT := 6
const TIER_NAMES: Array[String] = [
	"Shop Table", "Polished Table", "Carved Table", "Gilded Table", "Crystal Table", "Royal Table",
]
const TIER_PRICES: Array[int] = [1000, 2500, 4500, 7000, 10000, 15000]
## Renown that unlocks buying that tier. Tier 0 is always open.
const TIER_UNLOCKS: Array[int] = [1, 6, 12, 18, 26, 36]
const TIER_TINTS: Array[Color] = [
	Color(1, 1, 1),
	Color(1.08, 0.9, 0.68),
	Color(0.78, 0.55, 0.38),
	Color(1.2, 0.98, 0.42),
	Color(0.62, 0.88, 1.2),
	Color(0.92, 0.62, 1.18),
]
static var _sellable_cache: Dictionary = {}
static var _sellable_cache_key := ""
## Background rebuild of the sorted sellable list. A lookup finishes any leftover work.
static var _warm_key := ""
static var _warm_ids: Array[String] = []
static var _warm_names: Dictionary = {}
static var _warm_index := 0
## Every this many seconds on a table, an item gets one chance to sell.
const SALE_INTERVAL_SECONDS := 60.0
## Level 1 is 10%. Each renown level after that adds half a percent.
const SALE_CHANCE_AT_LEVEL_1 := 0.10
const SALE_CHANCE_PER_LEVEL := 0.005
## Base price for ids without an ItemDefinition.
const DEFAULT_PRICE := 100


static func coords(cell: int) -> Vector2i:
	return Vector2i(floori(float(cell) / float(GRID_ROWS)), cell % GRID_ROWS)


static func index_of(cell: Vector2i) -> int:
	return cell.x * GRID_ROWS + cell.y


static func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < GRID_COLUMNS and cell.y < GRID_ROWS


## Old 4×6 slot, kept in the same column and row on the new grid.
static func legacy_cell(old_index: int) -> int:
	var column := floori(float(old_index) / float(LEGACY_ROWS))
	var row := old_index % LEGACY_ROWS
	if column < 0 or column >= GRID_COLUMNS or row < 0 or row >= GRID_ROWS:
		return -1
	return column * GRID_ROWS + row


## True when an empty path reaches one of the eight cells around `table_cell`.
## `start` is the pet's cell. A pet standing on a table may step off diagonally.
static func can_work_from(occupied: Dictionary, table_cell: int, start: Vector2i) -> bool:
	if table_cell < 0 or not in_bounds(start):
		return false
	var dist := path_distances(occupied, start)
	var table := coords(table_cell)
	for dir in REACH_DIRS:
		var neighbor: Vector2i = table + dir
		if not in_bounds(neighbor):
			continue
		var index := index_of(neighbor)
		if occupied.has(index) or dist[index] < 0:
			continue
		return true
	return false


const WALK_DIRS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const REACH_DIRS: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1),
]


static func path_distances(occupied: Dictionary, start: Vector2i) -> Array[int]:
	var dist: Array[int] = []
	dist.resize(GRID_COUNT)
	dist.fill(-1)
	if not in_bounds(start):
		return dist
	var start_i := index_of(start)
	dist[start_i] = 0
	var queue: Array[int] = [start_i]
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		var pos := coords(cur)
		var dirs := REACH_DIRS if cur == start_i and occupied.has(start_i) else WALK_DIRS
		for dir in dirs:
			var nxt: Vector2i = pos + dir
			if not in_bounds(nxt):
				continue
			var ni := index_of(nxt)
			if dist[ni] >= 0 or occupied.has(ni):
				continue
			dist[ni] = dist[cur] + 1
			queue.append(ni)
	return dist


## First empty cell, used when the shop is running while the player is away.
static func first_open_cell(occupied: Dictionary) -> Vector2i:
	for i in GRID_COUNT:
		if not occupied.has(i):
			return coords(i)
	return Vector2i(-1, -1)


## Chance an item sells on one 10-second mark at this renown level.
static func sale_chance(renown_level: int) -> float:
	var steps := maxi(0, clampi(renown_level, 1, RenownLevels.MAX_LEVEL) - 1)
	return minf(0.95, SALE_CHANCE_AT_LEVEL_1 + SALE_CHANCE_PER_LEVEL * float(steps))


## The item's base sale cost (ItemDefinition.sale_cost).
static func base_price(item_id: String) -> int:
	var plant := RanchCatalog.plant_from_flavored_honey(item_id)
	if not plant.is_empty():
		return RanchCatalog.flavored_sale(plant)
	var item := ItemCatalog.get_item(item_id)
	return item.sale_cost if item != null else DEFAULT_PRICE


## Gold a sale of `item_id` brings in now: base price x the renown multiplier.
static func price_for(item_id: String) -> int:
	return roundi(base_price(item_id) * GameState.get_sale_multiplier())


static func clamp_tier(tier: int) -> int:
	return clampi(tier, 0, TIER_COUNT - 1)


static func tier_name(tier: int) -> String:
	return TIER_NAMES[clamp_tier(tier)]


## Extra sale price from this tier. Tier 1 is 0.2, tier 5 is 1.0.
static func tier_bonus(tier: int) -> float:
	return 0.2 * float(clamp_tier(tier))


static func tier_price(tier: int) -> int:
	return TIER_PRICES[clamp_tier(tier)]


static func tier_unlock(tier: int) -> int:
	return TIER_UNLOCKS[clamp_tier(tier)]


static func tier_unlocked(tier: int, renown_level: int) -> bool:
	return renown_level >= tier_unlock(tier)


static func tier_tint(tier: int) -> Color:
	return TIER_TINTS[clamp_tier(tier)]


## Half the tier's buy price, at least the old table refund.
static func tier_sell_price(tier: int) -> int:
	return maxi(TABLE_SELL_PRICE, int(tier_price(tier) / 2.0))


## Sale gold on a table of `tier`, before circle and boon doubles.
static func price_for_table(item_id: String, tier: int) -> int:
	return roundi(float(price_for(item_id)) * (1.0 + tier_bonus(tier)))


## Per-table sale and renown upgrades. Level 0 is 100%. Each purchase adds 1%, up to 1000%.
const TABLE_UPGRADE_START_PERCENT := 100
const TABLE_UPGRADE_MAX_PERCENT := 1000
const TABLE_UPGRADE_MAX_LEVEL := TABLE_UPGRADE_MAX_PERCENT - TABLE_UPGRADE_START_PERCENT
## First purchase costs 100 gold. Each later purchase costs 1 gold more.
const TABLE_UPGRADE_BASE_COST := 100


static func clamp_table_upgrade_level(level: int) -> int:
	return clampi(level, 0, TABLE_UPGRADE_MAX_LEVEL)


static func table_upgrade_percent(level: int) -> int:
	return TABLE_UPGRADE_START_PERCENT + clamp_table_upgrade_level(level)


## Gold for the next purchase when `level` upgrades are already bought. -1 at the cap.
static func table_upgrade_cost(level: int) -> int:
	var bought := clamp_table_upgrade_level(level)
	if bought >= TABLE_UPGRADE_MAX_LEVEL:
		return -1
	return TABLE_UPGRADE_BASE_COST + bought


## Sale gold after the tier bonus and this table's sale-price upgrade.
static func price_for_shop_table(item_id: String, tier: int, sale_level: int) -> int:
	var base := price_for_table(item_id, tier)
	return roundi(float(base) * float(table_upgrade_percent(sale_level)) / 100.0)


## True when this renown can already produce `item_id`, so the shop may sell it.
static func is_sellable(item_id: String, renown_level: int) -> bool:
	return RenownUnlocks.has_item(renown_level, item_id)


## Every item this renown can produce, display name A to Z. Count in the bag
## does not matter; a chosen item is stocked later, once the player has one.
## Finished jewelry is the exception: only the pieces the bag can already make are listed.
static func sellable_ids(renown_level: int) -> Array[String]:
	var cache_key := _sellable_key(renown_level)
	if cache_key == _sellable_cache_key and _sellable_cache.has(renown_level):
		return (_sellable_cache[renown_level] as Array[String]).duplicate()
	warm_sellable(renown_level, 0)
	if cache_key == _sellable_cache_key and _sellable_cache.has(renown_level):
		return (_sellable_cache[renown_level] as Array[String]).duplicate()
	var ids := _gather_sellable(renown_level)
	var names := {}
	for item_id in ids:
		names[item_id] = ItemCatalog.get_display_name(item_id)
	_store_sellable(renown_level, cache_key, ids, names)
	return (_sellable_cache[renown_level] as Array[String]).duplicate()


## Unsorted sellable ids, used to warm icons before the sorted cache is built.
static func sellable_warm_ids(renown_level: int) -> Array[String]:
	return _gather_sellable(renown_level)


## Builds display names for the sellable list until `deadline_usec`.
## 0 finishes the list. Returns true when the sorted cache is ready.
static func warm_sellable(renown_level: int, deadline_usec: int) -> bool:
	var cache_key := _sellable_key(renown_level)
	if cache_key == _sellable_cache_key and _sellable_cache.has(renown_level):
		return true
	if cache_key != _warm_key:
		_warm_key = cache_key
		_warm_ids = _gather_sellable(renown_level)
		_warm_names.clear()
		_warm_index = 0
	while _warm_index < _warm_ids.size():
		var item_id := _warm_ids[_warm_index]
		_warm_index += 1
		_warm_names[item_id] = ItemCatalog.get_display_name(item_id)
		if deadline_usec > 0 and Time.get_ticks_usec() >= deadline_usec:
			return false
	_store_sellable(renown_level, cache_key, _warm_ids, _warm_names)
	_warm_ids = []
	_warm_names.clear()
	_warm_index = 0
	return true


static func _gather_sellable(renown_level: int) -> Array[String]:
	var ids: Array[String] = []
	ids.append_array(RenownUnlocks.plants(renown_level))
	ids.append_array(RenownUnlocks.seeds(renown_level))
	ids.append_array(RenownUnlocks.minerals(renown_level))
	ids.append_array(RenownUnlocks.ores(renown_level))
	ids.append_array(RenownUnlocks.ingots(renown_level))
	ids.append_array(RenownUnlocks.fossils(renown_level))
	ids.append_array(RenownUnlocks.dried(renown_level))
	ids.append_array(RenownUnlocks.tinctures(renown_level))
	ids.append_array(RenownUnlocks.candles(renown_level))
	ids.append_array(RenownUnlocks.jars(renown_level))
	ids.append_array(RenownUnlocks.baths(renown_level))
	ids.append_array(RenownUnlocks.smudges(renown_level))
	ids.append_array(RenownUnlocks.oils(renown_level))
	ids.append_array(RenownUnlocks.poultices(renown_level))
	ids.append_array(RenownUnlocks.runes(renown_level))
	ids.append_array(RenownUnlocks.pancakes(renown_level))
	ids.append_array(RenownUnlocks.breads(renown_level))
	ids.append_array(RenownUnlocks.cakes(renown_level))
	ids.append_array(RenownUnlocks.jewelry(renown_level))
	for item_id in GameState.bag_item_ids():
		if JewelryCatalog.is_finished(item_id) and RenownUnlocks.has_item(renown_level, item_id):
			ids.append(item_id)
	if RenownUnlocks.has_item(renown_level, WorkshopCatalog.WAX_ID):
		ids.append(WorkshopCatalog.WAX_ID)
	if RenownUnlocks.has_item(renown_level, RanchCatalog.HONEY_ID):
		ids.append(RanchCatalog.HONEY_ID)
		if RenownUnlocks.has_item(renown_level, RanchCatalog.EGG_ID):
			ids.append(RanchCatalog.EGG_ID)
		if RenownUnlocks.has_item(renown_level, RanchCatalog.MILK_ID):
			ids.append(RanchCatalog.MILK_ID)
		for plant in RenownUnlocks.plants(renown_level):
			ids.append(RanchCatalog.flavored_honey_id(plant))
	return ids


static func _store_sellable(renown_level: int, cache_key: String, ids: Array[String], names: Dictionary) -> void:
	## Sort precomputed keys so a long sellable list does not hitch the frame.
	## Order stays A to Z by display name, then item id.
	var keys: Array[String] = []
	keys.resize(ids.size())
	for i in ids.size():
		var item_id := ids[i]
		keys[i] = "%s\t%s" % [str(names[item_id]).to_lower(), item_id]
	keys.sort()
	var sorted: Array[String] = []
	sorted.resize(keys.size())
	for i in keys.size():
		sorted[i] = keys[i].get_slice("\t", 1)
	_sellable_cache_key = cache_key
	_sellable_cache[renown_level] = sorted


## Finished jewelry depends on what the bag can make, so the cache follows that set.
static func _sellable_key(renown_level: int) -> String:
	var finished: Array[String] = []
	for item_id in GameState.bag_item_ids():
		if JewelryCatalog.is_finished(item_id):
			finished.append(item_id)
	finished.sort()
	return "%d|%s" % [renown_level, ",".join(finished)]
