class_name WorkshopCatalog
extends RefCounted
## Workshop stations. Drying hangs up to SLOT_COUNT herbs (four tables, one
## station). Tinctures are a second row of tables: one dried herb becomes that
## plant's tincture. Candles are a third row: one wax, plus a tincture of the
## candle's color (white uses wax only; rainbow uses one tincture each of red,
## orange, yellow, green, blue, and purple). Spell jars are a fourth row:
## one of each listed fresh herb, mineral, and candle.
##
## Sale prices (in data/items) follow the fresh plant's exponential price.
## Drying doubles it. Brewing doubles that again (a tincture is four times
## the fresh plant). A candle sells for twice the wax and tinctures it
## consumes, so a rare dye is worth more than a rainbow of common dyes.
## A spell jar sells for twice its ingredients. Wax matches a dried common
## herb; honey is three times wax.

## One grid shared by every station, filled top to bottom then left to right.
## Three rows fit larger tables than five did. The floor holds 12.
const GRID_COLUMNS := 4
const GRID_ROWS := 3
const GRID_COUNT := GRID_COLUMNS * GRID_ROWS
const SLOTS_PER_TABLE := 2
const START_TABLES := 1
const TABLE_PRICE := 1000
const TABLE_SELL_PRICE := 500
## Older names. Stations now grow from START_TABLES up to the free grid cells.
const SLOT_COUNT := GRID_COUNT * SLOTS_PER_TABLE
const TABLE_COUNT := GRID_COUNT
const TINCTURE_TABLE_COUNT := GRID_COUNT
const CANDLE_TABLE_COUNT := GRID_COUNT
const JAR_TABLE_COUNT := GRID_COUNT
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
## Assembling a jar takes as long as pouring a rainbow candle, then it seals.
const JAR_SETUP_SECONDS := 4.0
const JAR_SET_SECONDS := 40.0
const WAX_ID := "wax"
## Each workshop step doubles the value of what it consumes.
const DRIED_MARKUP := 2
const TINCTURE_MARKUP := 2
const CANDLE_MARKUP := 2
## Wax sells as a dried common herb. Honey is the rare hive drop, so it is
## three times wax (wax is 75% of products, honey 25%).
const HONEY_MARKUP := 3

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
	"wheat": "yellow",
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
	"lemongrass": "yellow",
	"black_pepper": "black",
	"turmeric": "orange",
	"marjoram": "green",
	"cayenne": "red",
	"eucalyptus": "green",
	"honeysuckle": "yellow",
	"st_johns_wort": "yellow",
	"bergamot": "orange",
	"sweet_grass": "green",
	"angelica": "silver",
	"rue": "blue",
}

## Spell jars, in menu order. Each takes one of every listed item.
## Love's pink wax is the pink candle poured at this station.
const JAR_IDS: Array[String] = [
	"jar_prosperity", "jar_love", "jar_healing", "jar_happiness",
	"jar_insight", "jar_success", "jar_protection", "jar_banishing",
	"jar_dreams", "jar_clarity",
	"jar_strength", "jar_calm", "jar_creativity", "jar_catharsis",
	"jar_chaos", "jar_misfortune", "jar_illness", "jar_courage", "jar_fear",
	"jar_grounding", "jar_harmony", "jar_confidence", "jar_growth",
	"jar_renewal", "jar_boundaries", "jar_abundance", "jar_scarcity",
	"jar_focus", "jar_trickery",
]
const JAR_INGREDIENTS := {
	"jar_prosperity": ["clove", "cinnamon", "chamomile", "citrine", "candle_green"],
	"jar_love": ["rose", "jasmine", "lavender", "basil", "salt", "rose_quartz", "garnet", "candle_pink"],
	"jar_healing": ["lavender", "eucalyptus", "turmeric", "amethyst", "quartz", "salt", "candle_blue"],
	"jar_happiness": ["honeysuckle", "lemon_balm", "marjoram", "st_johns_wort", "carnelian", "candle_yellow"],
	"jar_insight": ["mugwort", "bay_leaf", "sweet_grass", "moonstone", "lapis_lazuli", "candle_purple"],
	"jar_success": ["lemongrass", "bergamot", "cinnamon", "ginger", "tigers_eye", "pyrite", "citrine", "candle_gold"],
	"jar_protection": ["angelica", "nettle", "lavender", "bay_leaf", "obsidian", "smoky_quartz", "salt", "candle_black"],
	"jar_banishing": ["cayenne", "black_pepper", "garlic", "rosemary", "rue", "black_tourmaline", "candle_black"],
	"jar_dreams": ["lavender", "chamomile", "poppy", "moonstone", "lotus", "candle_blue"],
	"jar_clarity": ["sage", "peppermint", "cinnamon", "selenite", "quartz", "candle_silver"],
	"jar_strength": ["cayenne", "red_jasper", "ruby", "candle_gold"],
	"jar_calm": ["aloe", "yarrow", "fluorite", "blue_lace_agate", "candle_blue"],
	"jar_creativity": ["marigold", "lantana", "sunstone", "amber", "aventurine", "candle_red"],
	"jar_catharsis": ["mugwort", "foxglove", "iolite", "candle_brown"],
	"jar_chaos": ["fly_agaric", "sugilite", "opal", "candle_rainbow"],
	"jar_misfortune": ["mandrake", "belladonna", "sapphire", "candle_brown"],
	"jar_illness": ["hemlock", "nightshade", "hematite", "onyx", "candle_black"],
	"jar_courage": ["wolfsbane", "myrrh", "kunzite", "candle_pink"],
	"jar_fear": ["oleander", "cats_eye", "labradorite", "candle_purple"],
	"jar_grounding": ["patchouli", "juniper", "orange_calcite", "bloodstone", "candle_green"],
	"jar_harmony": ["hibiscus", "echinacea", "pink_jasper", "rhodonite", "jade", "candle_red"],
	"jar_confidence": ["poinsettia", "topaz", "aquamarine", "tourmaline", "candle_orange"],
	"jar_growth": ["willow", "malachite", "amazonite", "candle_green"],
	"jar_renewal": ["elderflower", "lily_of_the_valley", "chrysocolla", "turquoise", "candle_pink"],
	"jar_boundaries": ["star_anise", "vervain", "peridot", "azurite", "candle_silver"],
	"jar_abundance": ["frankincense", "diamond", "candle_gold"],
	"jar_scarcity": ["dandelion", "thyme", "catnip", "agate", "jasper", "howlite", "candle_white"],
	"jar_focus": ["sage", "sodalite", "ametrine", "candle_yellow"],
	"jar_trickery": ["lotus", "emerald", "candle_purple"],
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


static func dried_sale(plant_id: String) -> int:
	return ForageCatalog.plant_sale(plant_id) * DRIED_MARKUP


static func tincture_sale(plant_id: String) -> int:
	return dried_sale(plant_id) * TINCTURE_MARKUP


## Wax matches a dried common herb.
static func wax_sale() -> int:
	return ForageCatalog.plant_sale_at(0) * DRIED_MARKUP


static func honey_sale() -> int:
	return wax_sale() * HONEY_MARKUP


## Gold a candle sells for before renown. Twice the wax and the cheapest
## tincture of each dye it needs.
static func candle_sale(color: String) -> int:
	var total := wax_sale()
	for dye in dyes_for(color):
		var index := cheapest_dye_index(dye)
		if index < 0:
			continue
		total += tincture_sale(ForageCatalog.HERBS[index])
	return total * CANDLE_MARKUP


static func is_jar(item_id: String) -> bool:
	return item_id in JAR_IDS


## Jars first, then the candles the station still pours.
static func craft_recipes() -> Array[String]:
	var out: Array[String] = []
	for jar_id in JAR_IDS:
		out.append(jar_id)
	for color in CANDLE_COLORS:
		out.append(candle_id(color))
	return out


static func is_craft_recipe(recipe: String) -> bool:
	return is_jar(recipe) or not color_from_candle(recipe).is_empty()


static func jar_ingredients(jar_id: String) -> Array[String]:
	var out: Array[String] = []
	var raw: Variant = JAR_INGREDIENTS.get(jar_id, [])
	if raw is Array:
		for item in raw:
			out.append(str(item))
	return out


## How long the pet stands to start `recipe` (a jar id or a candle id).
static func craft_setup_seconds(recipe: String) -> float:
	if is_jar(recipe):
		return JAR_SETUP_SECONDS
	var color := color_from_candle(recipe)
	if color.is_empty():
		color = recipe
	return pour_setup_seconds(color)


## How long `recipe` finishes after the pet starts it, before crafting level.
static func craft_set_seconds(recipe: String) -> float:
	if is_jar(recipe):
		return JAR_SET_SECONDS
	var color := color_from_candle(recipe)
	if color.is_empty():
		color = recipe
	return set_seconds(color)


static func ingredient_sale(item_id: String) -> int:
	if item_id in ForageCatalog.HERBS:
		return ForageCatalog.plant_sale(item_id)
	if ForageCatalog.is_mineral(item_id):
		return ForageCatalog.mineral_sale(item_id)
	var color := color_from_candle(item_id)
	if not color.is_empty():
		return candle_sale(color)
	return 0


## Gold a spell jar sells for before renown. Twice the ingredients it consumes.
static func jar_sale(jar_id: String) -> int:
	var total := 0
	for item_id in jar_ingredients(jar_id):
		total += ingredient_sale(item_id)
	return total * CANDLE_MARKUP
