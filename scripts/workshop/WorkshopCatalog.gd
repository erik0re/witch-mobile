class_name WorkshopCatalog
extends RefCounted
## Workshop stations. Drying hangs up to SLOT_COUNT herbs (four tables, one
## station). Tinctures are a second row of tables: two dried herbs become that
## plant's tincture. Candles are a third row: three wax for a plain candle, or
## three wax plus one tea for a colored candle. Rainbow candles stay valid
## items, but they are no longer a recipe. Spell jars take two stones, two
## dried plants, one candle, and one incense. Jars, baths, incense, oils, poultices,
## and jewelry are each their own table (WorkshopStations).
##
## Sale prices (in data/items) follow the fresh plant's exponential price.
## Drying doubles it. Brewing doubles that again (a tincture is four times
## the fresh plant). A candle sells for twice the wax and tea it
## consumes, so a rare dye is worth more than a common one.
## A spell jar sells for twice its ingredients. Wax matches a dried common
## herb; honey is three times wax.

## Six columns and eight rows tile the whole workshop floor (the screen between
## the top bar and the swap row). Cells meet with no aisle between them: a table
## fills its cell, and every empty cell is a path. The pet walks those paths and
## works a table from any of the eight cells around it. A save from an older row
## count is remapped so each table stays in the same column and row.
const GRID_COLUMNS := 6
const GRID_ROWS := 8
const GRID_COUNT := GRID_COLUMNS * GRID_ROWS
const SLOTS_PER_TABLE := 2
const START_TABLES := 1
const TABLE_PRICE := 1000
const TABLE_SELL_PRICE := 500
## Each speed purchase adds this much crafting speed to one table.
const SPEED_BONUS_PER_BUY := 0.10
## First speed purchase on a table. Each later purchase costs SPEED_COST_STEP more.
const SPEED_BASE_COST := 400
const SPEED_COST_STEP := 200


static func speed_upgrade_cost(level: int) -> int:
	return SPEED_BASE_COST + maxi(0, level) * SPEED_COST_STEP


static func speed_bonus_text(level: int) -> String:
	return "Speed +%d%%" % int(round(SPEED_BONUS_PER_BUY * 100.0 * float(maxi(0, level))))
## Older names. Stations now grow from START_TABLES up to the free grid cells.
const SLOT_COUNT := GRID_COUNT * SLOTS_PER_TABLE
const TABLE_COUNT := GRID_COUNT
const TINCTURE_TABLE_COUNT := GRID_COUNT
const CANDLE_TABLE_COUNT := GRID_COUNT
## Most common herb. Each step up ForageCatalog.HERBS adds PER_RARITY seconds.
const BASE_DRY_SECONDS := 20.0
const PER_RARITY_SECONDS := 5.0
## Old brew curve, kept only as the rarity scale for the new tea times.
const OLD_BASE_BREW_SECONDS := 15.0
const OLD_PER_RARITY_BREW_SECONDS := 4.0
## Hemp tea brews for 3 minutes. Rarer teas scale by old brew time / 15s.
const BASE_BREW_SECONDS := 180.0
## How long the pet stands at the line to hang one plant, and at a candle
## table to pour. Tea work is per plant. The brew and the candle then set
## on their own timers.
const HANG_WORK_SECONDS := 1.0
## Level 1 pet work time for hemp tea. Catalog setup divides by the level 1
## workshop multiplier so that pet actually spends this long.
const HEMP_BREW_WORK_SECONDS := 30.0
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
const CANDLE_WAX := 3
## Every candle id, including rainbow items kept for saves.
const CANDLE_COLORS: Array[String] = [
	"black", "white", "blue", "green", "pink", "red", "purple",
	"gold", "orange", "yellow", "brown", "silver", "rainbow",
]
## Candles the table can still pour. White is plain. The other eleven are colored.
const CRAFT_CANDLE_COLORS: Array[String] = [
	"black", "white", "blue", "green", "pink", "red", "purple",
	"gold", "orange", "yellow", "brown", "silver",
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

## Spell jars, in menu order. Each takes two stones, two dried plants,
## one candle, and one incense. Love's pink wax is the pink candle.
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
	"jar_prosperity": ["dried_clove", "dried_cinnamon", "citrine", "quartz", "candle_green", "smudge_sage"],
	"jar_love": ["dried_rose", "dried_jasmine", "rose_quartz", "garnet", "candle_pink", "smudge_rose"],
	"jar_healing": ["dried_lavender", "dried_eucalyptus", "amethyst", "quartz", "candle_blue", "smudge_lavender"],
	"jar_happiness": ["dried_honeysuckle", "dried_lemon_balm", "carnelian", "citrine", "candle_yellow", "smudge_sweet_grass"],
	"jar_insight": ["dried_mugwort", "dried_bay_leaf", "moonstone", "lapis_lazuli", "candle_purple", "smudge_mugwort"],
	"jar_success": ["dried_lemongrass", "dried_bergamot", "tigers_eye", "pyrite", "candle_gold", "smudge_ginger"],
	"jar_protection": ["dried_angelica", "dried_nettle", "obsidian", "smoky_quartz", "candle_black", "smudge_bay_leaf"],
	"jar_banishing": ["dried_cayenne", "dried_black_pepper", "black_tourmaline", "obsidian", "candle_black", "smudge_rosemary"],
	"jar_dreams": ["dried_lavender", "dried_chamomile", "moonstone", "amethyst", "candle_blue", "smudge_lavender"],
	"jar_clarity": ["dried_sage", "dried_peppermint", "selenite", "quartz", "candle_silver", "smudge_sage"],
	"jar_strength": ["dried_cayenne", "dried_ginger", "red_jasper", "ruby", "candle_gold", "smudge_ginger"],
	"jar_calm": ["dried_aloe", "dried_yarrow", "fluorite", "blue_lace_agate", "candle_blue", "smudge_lavender"],
	"jar_creativity": ["dried_marigold", "dried_lantana", "sunstone", "amber", "candle_red", "smudge_rose"],
	"jar_catharsis": ["dried_mugwort", "dried_foxglove", "iolite", "moonstone", "candle_brown", "smudge_mugwort"],
	"jar_chaos": ["dried_fly_agaric", "dried_nightshade", "sugilite", "opal", "candle_rainbow", "smudge_mugwort"],
	"jar_misfortune": ["dried_mandrake", "dried_belladonna", "sapphire", "onyx", "candle_brown", "smudge_mugwort"],
	"jar_illness": ["dried_hemlock", "dried_nightshade", "hematite", "onyx", "candle_black", "smudge_sage"],
	"jar_courage": ["dried_wolfsbane", "dried_myrrh", "kunzite", "ruby", "candle_pink", "smudge_frankincense"],
	"jar_fear": ["dried_oleander", "dried_mugwort", "cats_eye", "labradorite", "candle_purple", "smudge_juniper"],
	"jar_grounding": ["dried_patchouli", "dried_juniper", "orange_calcite", "bloodstone", "candle_green", "smudge_juniper"],
	"jar_harmony": ["dried_hibiscus", "dried_echinacea", "pink_jasper", "rhodonite", "candle_red", "smudge_rose"],
	"jar_confidence": ["dried_poinsettia", "dried_ginger", "topaz", "aquamarine", "candle_orange", "smudge_frankincense"],
	"jar_growth": ["dried_willow", "dried_sweet_grass", "malachite", "amazonite", "candle_green", "smudge_sweet_grass"],
	"jar_renewal": ["dried_elderflower", "dried_lily_of_the_valley", "chrysocolla", "turquoise", "candle_pink", "smudge_lavender"],
	"jar_boundaries": ["dried_star_anise", "dried_vervain", "peridot", "azurite", "candle_silver", "smudge_sage"],
	"jar_abundance": ["dried_frankincense", "dried_cinnamon", "diamond", "citrine", "candle_gold", "smudge_frankincense"],
	"jar_scarcity": ["dried_dandelion", "dried_thyme", "agate", "jasper", "candle_white", "smudge_dandelion"],
	"jar_focus": ["dried_sage", "dried_rosemary", "sodalite", "ametrine", "candle_yellow", "smudge_sage"],
	"jar_trickery": ["dried_lotus", "dried_mugwort", "emerald", "opal", "candle_purple", "smudge_mugwort"],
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


## Old brew length for `plant_id`: 15s for hemp, plus 4s per forage step.
static func _old_brew_seconds(plant_id: String) -> float:
	var index := ForageCatalog.HERBS.find(plant_id)
	if index < 0:
		return OLD_BASE_BREW_SECONDS
	return OLD_BASE_BREW_SECONDS + float(index) * OLD_PER_RARITY_BREW_SECONDS


## How much longer a tea is than hemp, using the old brew-time ratios.
static func tea_rarity_scale(plant_id: String) -> float:
	return _old_brew_seconds(plant_id) / OLD_BASE_BREW_SECONDS


## How long a dried `plant_id` brews. Hemp is 3 minutes; rarer teas scale up.
static func brew_seconds(plant_id: String) -> float:
	return BASE_BREW_SECONDS * tea_rarity_scale(plant_id)


## Catalog seconds to work `plant_id` tea, before pet skill. A level 1 pet
## spends HEMP_BREW_WORK_SECONDS on hemp, scaled the same way as the brew.
static func brew_setup_seconds(plant_id: String) -> float:
	return (HEMP_BREW_WORK_SECONDS / PetLevels.WORK_TIME_BASE) * tea_rarity_scale(plant_id)


static func tincture_color(plant_id: String) -> String:
	return str(TINCTURE_COLOR.get(plant_id, ""))


static func color_name(color: String) -> String:
	if color.is_empty():
		return ""
	return color.substr(0, 1).to_upper() + color.substr(1)


static func is_candle_color(color: String) -> bool:
	return color in CANDLE_COLORS


static func is_craft_candle_color(color: String) -> bool:
	return color in CRAFT_CANDLE_COLORS


## A dye, or a saved plant tea, can color a candle when its color is one of the eleven dyes.
static func is_candle_tea(item_id: String) -> bool:
	return DyeCatalog.is_candle_dye(item_id)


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
	return CandleCatalog.color_of(item_id)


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
	var plant := DyeCatalog.cheapest_plant(color)
	if not plant.is_empty():
		return ForageCatalog.HERBS.find(plant)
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


## Gold a candle sells for before renown. Crafted candles use three wax, plus
## the cheapest tea of that color. Rainbow keeps its old six-tea price.
static func candle_sale(color: String) -> int:
	if color == COLOR_RAINBOW:
		var rainbow := wax_sale()
		for dye in RAINBOW_DYES:
			var dye_index := cheapest_dye_index(dye)
			if dye_index < 0:
				continue
			rainbow += tincture_sale(ForageCatalog.HERBS[dye_index])
		return rainbow * CANDLE_MARKUP
	var total := wax_sale() * CANDLE_WAX
	for dye in dyes_for(color):
		var index := cheapest_dye_index(dye)
		if index < 0:
			continue
		total += int(DyeCatalog.sale(DyeCatalog.id_for(dye)) / float(CANDLE_MARKUP))
	return total * CANDLE_MARKUP


static func is_jar(item_id: String) -> bool:
	return item_id in JAR_IDS


static func jar_ingredients(jar_id: String) -> Array[String]:
	var out: Array[String] = []
	var raw: Variant = JAR_INGREDIENTS.get(jar_id, [])
	if raw is Array:
		for item in raw:
			out.append(str(item))
	return out


## How long the pet stands to pour candle `recipe` (a candle id or color).
static func craft_setup_seconds(recipe: String) -> float:
	var color := color_from_candle(recipe)
	if color.is_empty():
		color = recipe
	return pour_setup_seconds(color)


## How long candle `recipe` sets after it is poured, before crafting level.
static func craft_set_seconds(recipe: String) -> float:
	var color := color_from_candle(recipe)
	if color.is_empty():
		color = recipe
	return set_seconds(color)


static func ingredient_sale(item_id: String) -> int:
	if item_id in ForageCatalog.HERBS:
		return ForageCatalog.plant_sale(item_id)
	if is_dried(item_id):
		return dried_sale(plant_id_from_dried(item_id))
	if ForageCatalog.is_mineral(item_id):
		return ForageCatalog.mineral_sale(item_id)
	if CandleCatalog.is_candle(item_id):
		return CandleCatalog.sale(item_id)
	if SmudgeCatalog.is_smudge(item_id):
		return SmudgeCatalog.sale(item_id)
	return 0


## Gold a spell jar sells for before renown. Twice the ingredients it consumes.
static func jar_sale(jar_id: String) -> int:
	var total := 0
	for item_id in jar_ingredients(jar_id):
		total += ingredient_sale(item_id)
	return total * CANDLE_MARKUP
