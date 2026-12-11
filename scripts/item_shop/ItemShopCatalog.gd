class_name ItemShopCatalog
extends RefCounted
## Item shop tuning: table layout and the selling odds. Table contents live in
## GameState.shop_tables; sales are rolled in GameState so they keep happening
## while the player is elsewhere (and catch up after the game was closed).

## Two columns (left + right) of this many tables each.
const TABLES_PER_COLUMN := 7
const TABLE_COUNT := TABLES_PER_COLUMN * 2
## Every this many seconds on a table, an item gets one chance to sell.
const SALE_INTERVAL_SECONDS := 10.0
const SALE_CHANCE := 0.25
## Base price for ids without an ItemDefinition.
const DEFAULT_PRICE := 100


## The item's base sale cost (ItemDefinition.sale_cost).
static func base_price(item_id: String) -> int:
	var item := ItemCatalog.get_item(item_id)
	return item.sale_cost if item != null else DEFAULT_PRICE


## Gold a sale of `item_id` brings in now: base price x the renown multiplier.
static func price_for(item_id: String) -> int:
	return roundi(base_price(item_id) * GameState.get_sale_multiplier())
