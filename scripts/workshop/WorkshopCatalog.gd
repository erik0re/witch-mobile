class_name WorkshopCatalog
extends RefCounted
## Workshop stations. Drying hangs up to SLOT_COUNT herbs (four tables, one
## station). Tinctures are a second row of tables: one dried herb becomes that
## plant's tincture. Candles are a third row: one wax, plus a tincture of the
## candle's color (white uses wax only; rainbow uses one tincture each of red,
## orange, yellow, green, blue, and purple).
##
## Sale prices (in data/items): a dried herb is twice the fresh plant, and a
## tincture is three times it. A candle sells for the wax plus the cheapest
## tincture of each dye it needs, plus CANDLE_CRAFT_BONUS, so pouring the
## cheapest matching tincture always pays. Rainbow is the highest.

const SLOT_COUNT := 8
const TABLE_COUNT := 4
const TINCTURE_TABLE_COUNT := 4
const CANDLE_TABLE_COUNT := 4
## Most common herb. Each step up ForageCatalog.HERBS adds PER_RARITY seconds.
const BASE_DRY_SECONDS := 20.0
const PER_RARITY_SECONDS := 5.0
const BASE_BREW_SECONDS := 15.0
const PER_RARITY_BREW_SECONDS := 4.0
## How long the pet stands at the line to hang one plant, at a tincture table
## to set a bottle going, and at a candle table to pour. The brew and the
## candle then set on their own timers.
const HANG_WORK_SECONDS := 1.0
const BREW_SETUP_SECONDS := 2.0
const POUR_SETUP_SECONDS := 2.0
const RAINBOW_SETUP_SECONDS := 4.0
const WHITE_SET_SECONDS := 16.0
const COLOR_SET_SECONDS := 24.0
const RAINBOW_SET_SECONDS := 40.0
## Matches data/items/wax.tres. The craft bonus is added once per candle.
const WAX_ID := "wax"
const WAX_SALE := 60
const CANDLE_CRAFT_BONUS := 120
## Fresh-plant sale is 80 + herb index * 16; a tincture is three times that.
const PLANT_SALE_BASE := 80
const PLANT_SALE_STEP := 16
const TINCTURE_SALE_MULT := 3

const COLOR_WHITE := "white"
const COLOR_RAINBOW := "rainbow"
## Menu order. White is wax only. Rainbow is the six dyes below.
const CANDLE_COLORS: Array[String] = [
	"black", "white", "blue", "green", "pink", "red", "purple",
	"gold", "orange", "yellow", "brown", "silver", "rainbow",
]
const RAINBOW_DYES: Array[String] = ["red", "orange", "yellow", "green", "blue", "purple"]
## Dye each tincture pours. White and rainbow are candle recipes, not dyes.
const TINCTURE_COLOR := {
	"dandelion": "yellow",
	"lavender": "purple",
	"thyme": "green",
	"basil": "green",
	"peppermint": "green",
	"lemon_balm": "yellow",
	"catnip": "green",
	"garlic": "silver",
	"aloe": "green",
	"ginger": "orange",
	"chamomile": "yellow",
	"bay_leaf": "green",
	"poppy": "red",
	"sage": "silver",
	"rosemary": "blue",
	"marigold": "orange",
	"lantana": "orange",
	"nettle": "green",
	"jasmine": "silver",
	"rose": "pink",
	"poinsettia": "red",
	"hibiscus": "pink",
	"yarrow": "yellow",
	"echinacea": "pink",
	"elderflower": "silver",
	"lily_of_the_valley": "silver",
	"juniper": "blue",
	"clove": "brown",
	"cinnamon": "brown",
	"star_anise": "brown",
	"patchouli": "black",
	"mugwort": "silver",
	"vervain": "purple",
	"willow": "green",
	"fly_agaric": "red",
	"foxglove": "purple",
	"nightshade": "black",
	"hemlock": "silver",
	"belladonna": "black",
	"frankincense": "gold",
	"myrrh": "gold",
	"wolfsbane": "blue",
	"oleander": "pink",
	"lotus": "pink",
	"mandrake": "brown",
}


static func is_plant(item_id: String) -> bool:
	return item_id in ForageCatalog.HERBS


static func dried_id(plant_id: String) -> String:
	return "dried_%s" % plant_id


static func plant_id_from_dried(item_id: String) -> String:
	if not item_id.begins_with("dried_"):
		return ""
	var plant := item_id.substr("dried_".length())
	return plant if is_plant(plant) else ""


static func is_dried(item_id: String) -> bool:
	return not plant_id_from_dried(item_id).is_empty()


## How long `plant_id` hangs before it is dried, before the pet's crafting level.
static func drying_seconds(plant_id: String) -> float:
	var index := ForageCatalog.HERBS.find(plant_id)
	if index < 0:
		return BASE_DRY_SECONDS
	return BASE_DRY_SECONDS + float(index) * PER_RARITY_SECONDS


static func tincture_id(plant_id: String) -> String:
	return "tincture_%s" % plant_id


static func plant_id_from_tincture(item_id: String) -> String:
	if not item_id.begins_with("tincture_"):
		return ""
	var plant := item_id.substr("tincture_".length())
	return plant if is_plant(plant) else ""


static func is_tincture(item_id: String) -> bool:
	return not plant_id_from_tincture(item_id).is_empty()


## How long a dried `plant_id` brews, before the pet's crafting level.
static func brew_seconds(plant_id: String) -> float:
	var index := ForageCatalog.HERBS.find(plant_id)
	if index < 0:
		return BASE_BREW_SECONDS
	return BASE_BREW_SECONDS + float(index) * PER_RARITY_BREW_SECONDS


static func tincture_color(plant_id: String) -> String:
	return str(TINCTURE_COLOR.get(plant_id, ""))


static func color_name(color: String) -> String:
	if color.is_empty():
		return ""
	return color.substr(0, 1).to_upper() + color.substr(1)


static func is_candle_color(color: String) -> bool:
	return color in CANDLE_COLORS


## Dye colors a candle consumes. White is none. Rainbow is the six dyes.
static func dyes_for(color: String) -> Array[String]:
	var dyes: Array[String] = []
	if color == COLOR_RAINBOW:
		dyes.assign(RAINBOW_DYES)
	elif color != COLOR_WHITE and is_candle_color(color):
		dyes.append(color)
	return dyes


static func candle_id(color: String) -> String:
	return "candle_%s" % color


static func color_from_candle(item_id: String) -> String:
	if not item_id.begins_with("candle_"):
		return ""
	var color := item_id.substr("candle_".length())
	return color if is_candle_color(color) else ""


## How long the pet stands to pour `color` before the candle sets on its own.
static func pour_setup_seconds(color: String) -> float:
	if color == COLOR_RAINBOW:
		return RAINBOW_SETUP_SECONDS
	return POUR_SETUP_SECONDS


## How long `color` sets after it is poured, before the pet's crafting level.
static func set_seconds(color: String) -> float:
	if color == COLOR_WHITE:
		return WHITE_SET_SECONDS
	if color == COLOR_RAINBOW:
		return RAINBOW_SET_SECONDS
	return COLOR_SET_SECONDS


## Herb index of the cheapest plant that dyes `color` (common herbs sell for less).
static func cheapest_dye_index(color: String) -> int:
	var best := -1
	for i in ForageCatalog.HERBS.size():
		if tincture_color(ForageCatalog.HERBS[i]) != color:
			continue
		if best < 0 or i < best:
			best = i
	return best


## Gold a candle sells for before renown. Uses the cheapest tincture of each dye.
static func candle_sale(color: String) -> int:
	var total := WAX_SALE + CANDLE_CRAFT_BONUS
	for dye in dyes_for(color):
		var index := cheapest_dye_index(dye)
		if index < 0:
			continue
		total += (PLANT_SALE_BASE + index * PLANT_SALE_STEP) * TINCTURE_SALE_MULT
	return total
