class_name ItemShopCatalog
extends RefCounted
## Item shop tuning: table layout and the selling odds. Table contents live in
## GameState.shop_tables; sales are rolled in GameState so they keep happening
## while the player is elsewhere (and catch up after the game was closed).

## The shop floor is this grid. Tables are bought into it top to bottom, then
## left to right: index 0 is the top of the left column.
const GRID_COLUMNS := 4
const GRID_ROWS := 6
const TABLE_COUNT := GRID_COLUMNS * GRID_ROWS
## Tables present before any are bought.
const START_TABLES := 2
const TABLE_PRICE := 1000
## Every this many seconds on a table, an item gets one chance to sell.
const SALE_INTERVAL_SECONDS := 10.0
## Level 1 is 10%. Each renown level after that adds half a percent.
const SALE_CHANCE_AT_LEVEL_1 := 0.10
const SALE_CHANCE_PER_LEVEL := 0.005
## Base price for ids without an ItemDefinition.
const DEFAULT_PRICE := 100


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


## True when this renown can already produce `item_id`, so the shop may sell it.
static func is_sellable(item_id: String, renown_level: int) -> bool:
	return RenownUnlocks.has_item(renown_level, item_id)


## Every item this renown can produce, display name A to Z. Count in the bag
## does not matter; a chosen item is stocked later, once the player has one.
## Stone-set jewelry is the exception: only the settings in the bag are listed.
static func sellable_ids(renown_level: int) -> Array[String]:
	var ids: Array[String] = []
	ids.append_array(RenownUnlocks.plants(renown_level))
	ids.append_array(RenownUnlocks.seeds(renown_level))
	ids.append_array(RenownUnlocks.minerals(renown_level))
	ids.append_array(RenownUnlocks.ores(renown_level))
	ids.append_array(RenownUnlocks.fossils(renown_level))
	ids.append_array(RenownUnlocks.dried(renown_level))
	ids.append_array(RenownUnlocks.tinctures(renown_level))
	ids.append_array(RenownUnlocks.candles(renown_level))
	ids.append_array(RenownUnlocks.jars(renown_level))
	ids.append_array(RenownUnlocks.jewelry(renown_level))
	for item_id in GameState.bag_item_ids():
		if JewelryCatalog.is_set(item_id) and RenownUnlocks.has_item(renown_level, item_id):
			ids.append(item_id)
	if RenownUnlocks.has_item(renown_level, WorkshopCatalog.WAX_ID):
		ids.append(WorkshopCatalog.WAX_ID)
	if RenownUnlocks.has_item(renown_level, RanchCatalog.HONEY_ID):
		ids.append(RanchCatalog.HONEY_ID)
		ids.append(RanchCatalog.EGG_ID)
		for plant in RenownUnlocks.plants(renown_level):
			ids.append(RanchCatalog.flavored_honey_id(plant))
	ids.sort_custom(func(a: String, b: String) -> bool:
		var compared := ItemCatalog.get_display_name(a).nocasecmp_to(ItemCatalog.get_display_name(b))
		if compared == 0:
			return a < b
		return compared < 0
	)
	return ids
