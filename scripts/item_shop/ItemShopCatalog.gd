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
const DEFAULT_PRICE := 100


static func price_for(_item_id: String) -> int:
	return DEFAULT_PRICE
