class_name FieldGuide
extends RefCounted
## What the encyclopedia lists, and where an ingredient comes from.
## Plants, stones, and recipes list everything this renown can obtain,
## including ones not collected or made yet.


static var _achievement_cache: Array[String] = []
static var _achievement_found := -1
static var _category_cache: Array[Dictionary] = []
static var _found_recipe_cache: Array[String] = []
static var _found_recipe_count := -1


static func kind_of(item_id: String) -> String:
	if WorkshopCatalog.is_plant(item_id):
		return "plant"
	if ForageCatalog.is_mineral(item_id):
		return "stone"
	if _is_recipe(item_id):
		return "recipe"
	return ""


static func found_plants() -> Array[String]:
	return _by_name(GameState.discovered_plants)


static func found_stones() -> Array[String]:
	return _by_name(GameState.discovered_stones)


## Every plant this renown can gather or grow, including ones not collected yet.
static func available_plants() -> Array[String]:
	return _by_name(RenownUnlocks.plants(GameState.get_renown_level()))


## Every stone this renown can gather, including ones not collected yet.
static func available_stones() -> Array[String]:
	return _by_name(RenownUnlocks.minerals(GameState.get_renown_level()))


static func found_recipes() -> Array[String]:
	var found := GameState.discovered_recipes.size()
	if found == _found_recipe_count and _found_recipe_cache.size() == found:
		return _found_recipe_cache.duplicate()
	_found_recipe_cache = _by_name(GameState.discovered_recipes)
	_found_recipe_count = found
	return _found_recipe_cache.duplicate()


## Every workshop recipe this renown can make, including ones not made yet.
static func available_recipes() -> Array[String]:
	var level := GameState.get_renown_level()
	var ids: Array[String] = []
	ids.append_array(RenownUnlocks.dried(level))
	ids.append_array(RenownUnlocks.tinctures(level))
	ids.append_array(RenownUnlocks.candles(level))
	ids.append_array(RenownUnlocks.jars(level))
	ids.append_array(RenownUnlocks.baths(level))
	ids.append_array(RenownUnlocks.smudges(level))
	ids.append_array(RenownUnlocks.oils(level))
	ids.append_array(RenownUnlocks.poultices(level))
	ids.append_array(RenownUnlocks.runes(level))
	ids.append_array(RenownUnlocks.pancakes(level))
	ids.append_array(RenownUnlocks.breads(level))
	ids.append_array(RenownUnlocks.cakes(level))
	var pieces := RenownUnlocks.jewelry(level)
	ids.append_array(pieces)
	var metals := {}
	for piece in pieces:
		metals[str(JewelryCatalog.parse(piece).get("metal", ""))] = true
	for metal in metals:
		if str(metal).is_empty():
			continue
		for stone in RenownUnlocks.minerals(level):
			ids.append(JewelryCatalog.set_id(JewelryCatalog.piece_id("ring", str(metal)), stone))
			ids.append(JewelryCatalog.set_id(JewelryCatalog.piece_id("crown", str(metal)), stone))
			ids.append(JewelryCatalog.set_id(JewelryCatalog.piece_id("necklace", str(metal)), stone))
			ids.append(JewelryCatalog.set_id(JewelryCatalog.piece_id("bracelet", str(metal)), stone))
			ids.append(JewelryCatalog.set_id(JewelryCatalog.piece_id("pendulum", str(metal)), stone))
	return _by_name(ids)


static func recipe_made(recipe_id: String) -> bool:
	return GameState.has_discovered_recipe(recipe_id)


## One achievements line per workshop station. A category with nothing made
## yet hides its name and counts behind question marks.
static func achievement_lines() -> Array[String]:
	var out: Array[String] = []
	for entry in achievement_entries():
		out.append("%s: %s recipes discovered" % [str(entry["name"]), str(entry["counts"])])
	return out


## One entry per workshop station: display name and discovered count.
## A category with nothing made yet hides both behind question marks.
static func achievement_entries() -> Array[Dictionary]:
	var found := GameState.discovered_recipes.size()
	if found == _achievement_found and not _achievement_cache.is_empty():
		var cached: Array[Dictionary] = []
		for line in _achievement_cache:
			var parts := str(line).split(": ", true, 1)
			var counts := parts[1].trim_suffix(" recipes discovered") if parts.size() > 1 else ""
			cached.append({"name": parts[0], "counts": counts})
		return cached
	var lines: Array[String] = []
	var out: Array[Dictionary] = []
	for category in recipe_categories():
		var recipes: Array = category.get("recipes", [])
		var made := 0
		for recipe_id in recipes:
			if recipe_made(str(recipe_id)):
				made += 1
		var name := str(category.get("name", ""))
		var counts := "%d/%d" % [made, recipes.size()]
		if made <= 0:
			name = _question_marks(name)
			counts = _question_marks("0/%d" % recipes.size())
		out.append({"name": name, "counts": counts})
		lines.append("%s: %s recipes discovered" % [name, counts])
	_achievement_found = found
	_achievement_cache = lines
	return out


## Station product families, in workshop order. Both incense item types are Incense.
static func recipe_categories() -> Array[Dictionary]:
	if not _category_cache.is_empty():
		return _category_cache.duplicate(true)
	var out: Array[Dictionary] = []
	out.append({"name": "Dried plants", "recipes": _dried_recipes()})
	out.append({"name": "Dye", "recipes": _tea_recipes()})
	out.append({"name": "Candles", "recipes": _candle_recipes()})
	out.append({"name": "Spell jars", "recipes": WorkshopCatalog.JAR_IDS.duplicate()})
	out.append({"name": "Bath bombs", "recipes": _bath_recipes()})
	out.append({"name": "Incense", "recipes": SmudgeCatalog.recipe_ids()})
	out.append({"name": "Oils", "recipes": OilCatalog.ids()})
	out.append({"name": "Poultices", "recipes": PoulticeCatalog.IDS.duplicate()})
	out.append({"name": "Rune sets", "recipes": _rune_recipes()})
	out.append({"name": "Oven", "recipes": _oven_recipes()})
	out.append({"name": "Ingots", "recipes": _ingot_recipes()})
	out.append({"name": "Jewelry", "recipes": _jewelry_recipes()})
	_category_cache = out
	return out.duplicate(true)


static func _question_marks(text: String) -> String:
	var out := ""
	for i in text.length():
		var ch := text.substr(i, 1)
		var code := ch.unicode_at(0)
		var letter := (code >= 65 and code <= 90) or (code >= 97 and code <= 122)
		var digit := code >= 48 and code <= 57
		out += "?" if letter or digit else ch
	return out


static func _dried_recipes() -> Array[String]:
	var out: Array[String] = []
	for plant in ForageCatalog.HERBS:
		out.append(WorkshopCatalog.dried_id(plant))
	return out


static func _tea_recipes() -> Array[String]:
	return DyeCatalog.ids()


static func _candle_recipes() -> Array[String]:
	var out: Array[String] = []
	return CandleCatalog.recipe_ids()


static func _bath_recipes() -> Array[String]:
	var out: Array[String] = []
	for plant in BathCatalog.PLANTS:
		out.append(BathCatalog.id_for(plant))
	return out


static func _rune_recipes() -> Array[String]:
	var out: Array[String] = []
	for stone in RenownUnlocks.minerals(RenownLevels.MAX_LEVEL):
		out.append(RuneCatalog.id_for(stone))
	return out


static func _oven_recipes() -> Array[String]:
	var out: Array[String] = []
	out.append_array(OvenCatalog.BREAD_IDS)
	out.append_array(OvenCatalog.PANCAKE_IDS)
	out.append_array(OvenCatalog.CAKE_IDS)
	return out


static func _ingot_recipes() -> Array[String]:
	var out: Array[String] = []
	for metal in JewelryCatalog.metals():
		out.append(IngotCatalog.id_for(metal))
	return out


static func _jewelry_recipes() -> Array[String]:
	var out: Array[String] = []
	var stones := RenownUnlocks.minerals(RenownLevels.MAX_LEVEL)
	for metal in JewelryCatalog.metals():
		for piece in JewelryCatalog.SMELT_PIECES:
			out.append(JewelryCatalog.piece_id(piece, metal))
		for piece in JewelryCatalog.SETTABLE:
			var plain := JewelryCatalog.piece_id(piece, metal)
			for stone in stones:
				out.append(JewelryCatalog.set_id(plain, stone))
		for piece in JewelryCatalog.ASSEMBLED:
			var plain := JewelryCatalog.piece_id(piece, metal)
			for stone in stones:
				out.append(JewelryCatalog.set_id(plain, stone))
	return out


## Workshop tables this renown has opened, in station order.
static func workshop_tables() -> Array[String]:
	var out: Array[String] = []
	for kind in WorkshopStations.all_kinds():
		if GameState.workshop_station_unlocked(kind):
			out.append(kind)
	return out


## Recipes that table can make at the current renown, A to Z.
static func recipes_for_table(kind: String) -> Array[String]:
	return _recipes_for_table(kind, false)


## Recipes on that table the player has already made, A to Z.
static func discovered_recipes_for_table(kind: String) -> Array[String]:
	return _recipes_for_table(kind, true)


static func _recipes_for_table(kind: String, discovered_only: bool) -> Array[String]:
	var level := GameState.get_renown_level()
	var ids: Array[String] = []
	match kind:
		"dry":
			ids.append_array(RenownUnlocks.dried(level))
		"tincture":
			ids.append_array(RenownUnlocks.tinctures(level))
		"candle":
			ids.append_array(RenownUnlocks.candles(level))
		"smelt":
			var pieces := RenownUnlocks.jewelry(level)
			ids.append_array(pieces)
			var metals := {}
			for piece in pieces:
				metals[str(JewelryCatalog.parse(piece).get("metal", ""))] = true
			for metal in metals:
				if str(metal).is_empty():
					continue
				for stone in RenownUnlocks.minerals(level):
					ids.append(JewelryCatalog.set_id(JewelryCatalog.piece_id("ring", str(metal)), stone))
					ids.append(JewelryCatalog.set_id(JewelryCatalog.piece_id("crown", str(metal)), stone))
					ids.append(JewelryCatalog.set_id(JewelryCatalog.piece_id("necklace", str(metal)), stone))
					ids.append(JewelryCatalog.set_id(JewelryCatalog.piece_id("bracelet", str(metal)), stone))
					ids.append(JewelryCatalog.set_id(JewelryCatalog.piece_id("pendulum", str(metal)), stone))
		_:
			var station := WorkshopStations.station(kind)
			if station != null:
				ids.append_array(station.menu_recipes(level))
	if discovered_only:
		var kept: Array[String] = []
		for recipe_id in ids:
			if recipe_made(recipe_id):
				kept.append(recipe_id)
		ids = kept
	return _by_name(ids)


## One entry per ingredient, with how many the recipe uses.
## A candle's dye is "dye:<color>" rather than one tea, because any tea of that color works.
static func ingredients_of(recipe_id: String) -> Array[Dictionary]:
	var counts := {}
	var order: Array[String] = []
	for item_id in _raw_ingredients(recipe_id):
		if not counts.has(item_id):
			order.append(item_id)
		counts[item_id] = int(counts.get(item_id, 0)) + 1
	var out: Array[Dictionary] = []
	for item_id in order:
		out.append({"id": item_id, "count": int(counts[item_id])})
	return out


static func ingredient_label(item_id: String, count: int) -> String:
	var name := _ingredient_name(item_id)
	if count > 1:
		return "%s × %d" % [name, count]
	return name


## Where the player can get `item_id`, for a plant row or an ingredient popup.
static func source_of(item_id: String) -> String:
	if item_id.begins_with("dye:"):
		var color := item_id.substr("dye:".length())
		return "Dye table. Brew two dried plants of a herb that makes a %s dye." % color
	if WorkshopCatalog.is_plant(item_id):
		return _plant_source(item_id)
	if ForageCatalog.is_mineral(item_id):
		return _stone_source(item_id)
	if WorkshopCatalog.is_dried(item_id):
		var plant := WorkshopCatalog.plant_id_from_dried(item_id)
		return "Drying table. Hang fresh %s. %s" % [ItemCatalog.get_display_name(plant), _plant_source(plant)]
	if DyeCatalog.is_dye(item_id) and item_id.begins_with("dye_"):
		return "Dye table. Brew two dried plants of a herb that makes %s." % ItemCatalog.get_display_name(item_id)
	if WorkshopCatalog.is_tincture(item_id):
		var plant := WorkshopCatalog.plant_id_from_tincture(item_id)
		return "Saved plant dye from dried %s. %s" % [ItemCatalog.get_display_name(plant), _plant_source(plant)]
	if not WorkshopCatalog.color_from_candle(item_id).is_empty():
		if WorkshopCatalog.color_from_candle(item_id) == WorkshopCatalog.COLOR_RAINBOW:
			return "Rainbow candles are no longer poured. Wax comes from a ranch beehive."
		if CandleCatalog.oil_plant_of(item_id).is_empty() and WorkshopCatalog.color_from_candle(item_id) == WorkshopCatalog.COLOR_WHITE:
			return "Candle table. Pour it from three wax. Wax comes from a ranch beehive."
		return "Candle table. Pour three wax, and optionally a dye and an infused oil. Wax comes from a ranch beehive."
	if item_id == WorkshopCatalog.WAX_ID:
		return "Ranch. A beehive can make wax."
	if item_id == RanchCatalog.HONEY_ID or RanchCatalog.is_flavored_honey(item_id):
		return "Ranch. A beehive can make honey."
	if item_id == RanchCatalog.EGG_ID:
		return "Ranch. A chicken can lay an egg."
	if item_id == RanchCatalog.MILK_ID:
		return "Ranch. A cow can give milk."
	if item_id in MineCatalog.ORES:
		return _mine_rock_source(item_id)
	if IngotCatalog.is_ingot(item_id):
		var ore := IngotCatalog.ore_of(item_id)
		return "Smelting table. Melt one %s. %s" % [ItemCatalog.get_display_name(ore), _mine_rock_source(ore)]
	if item_id in MineCatalog.FOSSILS:
		return _fossil_source(item_id)
	if JewelryCatalog.is_piece(item_id):
		return _smelt_source(item_id)
	if JewelryCatalog.is_finished(item_id):
		return "Jewelry table. It is made from base chains or a smelted piece, plus stones."
	if BathCatalog.is_bath(item_id):
		return "Bath table. Press one dried herb and salt."
	if SmudgeCatalog.is_smudge(item_id):
		if SmudgeCatalog.plants_of(item_id).size() > 1:
			return "Incense table. Tie fresh hemp and three each of two dried plants."
		return "Incense table. Tie fresh hemp and three of one dried plant."
	if item_id == OilCatalog.PLAIN_ID:
		return "Oil table. Press ten fresh hemp plants."
	if OilCatalog.is_scent_oil(item_id):
		return "Oil table. Blend one plain oil and five of one dried plant."
	if OilCatalog.is_oil(item_id):
		return "Oil table. Blend one plain oil and three herbs."
	if PoulticeCatalog.is_poultice(item_id):
		return "Poultice table. Mix dried herbs, sometimes a dye, and honey."
	if RuneCatalog.is_rune(item_id):
		return "Rune table. Carve it from five of one stone."
	if OvenCatalog.is_bread(item_id):
		if OvenCatalog.extras_of(item_id).is_empty():
			return "Oven. Bake it from an egg and dried wheat."
		return "Oven. Bake it from an egg, dried wheat, and dried spices."
	if OvenCatalog.is_pancake(item_id):
		if OvenCatalog.extras_of(item_id).is_empty():
			return "Oven. Bake it from dried wheat, milk, and an egg."
		return "Oven. Bake it from dried wheat, milk, an egg, and dried spices or herbs."
	if OvenCatalog.is_cake(item_id):
		if OvenCatalog.extras_of(item_id).is_empty():
			return "Oven. Bake it from dried sugar cane, milk, and eggs."
		return "Oven. Bake it from dried sugar cane, milk, eggs, and dried herbs."
	if WorkshopCatalog.is_jar(item_id):
		return "Jar table. Seal two stones, two dried plants, one candle, and one incense."
	return "Workshop."


static func _is_recipe(item_id: String) -> bool:
	return (
		WorkshopCatalog.is_dried(item_id)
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
		or JewelryCatalog.is_jewelry(item_id)
		or IngotCatalog.is_ingot(item_id)
	)


static func item_id_is_dye_recipe(recipe_id: String) -> bool:
	return recipe_id.begins_with("dye_") and DyeCatalog.is_dye(recipe_id)


static func _raw_ingredients(recipe_id: String) -> Array[String]:
	var out: Array[String] = []
	if WorkshopCatalog.is_dried(recipe_id):
		out.append(WorkshopCatalog.plant_id_from_dried(recipe_id))
		return out
	if item_id_is_dye_recipe(recipe_id):
		var color := DyeCatalog.color_of(recipe_id)
		for plant in DyeCatalog.plants_of(color):
			for _n in WorkshopRecipes.TINCTURE_DRIED:
				out.append(WorkshopCatalog.dried_id(plant))
			break
		return out
	if WorkshopCatalog.is_tincture(recipe_id):
		var dried := WorkshopCatalog.dried_id(WorkshopCatalog.plant_id_from_tincture(recipe_id))
		for _n in WorkshopRecipes.TINCTURE_DRIED:
			out.append(dried)
		return out
	if CandleCatalog.is_recipe(recipe_id):
		return CandleCatalog.ingredients(recipe_id)
	var color := WorkshopCatalog.color_from_candle(recipe_id)
	if not color.is_empty():
		for _n in WorkshopCatalog.CANDLE_WAX:
			out.append(WorkshopCatalog.WAX_ID)
		if color == WorkshopCatalog.COLOR_RAINBOW:
			for dye in WorkshopCatalog.dyes_for(color):
				out.append("dye:%s" % dye)
		elif color != WorkshopCatalog.COLOR_WHITE:
			out.append(DyeCatalog.id_for(color))
		return out
	if WorkshopCatalog.is_jar(recipe_id):
		return WorkshopCatalog.jar_ingredients(recipe_id)
	if BathCatalog.is_bath(recipe_id):
		return BathCatalog.ingredients(recipe_id)
	if SmudgeCatalog.is_smudge(recipe_id):
		return SmudgeCatalog.ingredients(recipe_id)
	if OilCatalog.is_oil(recipe_id):
		return OilCatalog.ingredients(recipe_id)
	if PoulticeCatalog.is_poultice(recipe_id):
		return PoulticeCatalog.ingredients(recipe_id)
	if RuneCatalog.is_rune(recipe_id):
		return RuneCatalog.ingredients(recipe_id)
	if OvenCatalog.is_baked(recipe_id):
		return OvenCatalog.ingredients(recipe_id)
	if JewelryCatalog.is_jewelry(recipe_id):
		return WorkshopStations.station("smelt").ingredients(recipe_id)
	if IngotCatalog.is_ingot(recipe_id):
		out.append(IngotCatalog.ore_of(recipe_id))
		return out
	return out


static func _ingredient_name(item_id: String) -> String:
	if item_id.begins_with("dye:"):
		var color := item_id.substr("dye:".length())
		return "%s Dye" % WorkshopCatalog.color_name(color)
	return ItemCatalog.get_display_name(item_id)


static func _plant_source(plant_id: String) -> String:
	var first := ForageCatalog.first_level_for(plant_id)
	var last := first
	for n in ForageCatalog.level_count():
		var level_id := ForageCatalog.level_id_for(n + 1)
		if plant_id in ForageCatalog.level_item_ids(level_id):
			last = n + 1
	var text := _range_text("Foraging", first, last)
	if not ForageCatalog.seed_id_for(plant_id).is_empty():
		text += ". It can also be grown on the farm"
	return text


static func _stone_source(stone_id: String) -> String:
	var debut := ForageCatalog.mineral_debut_level(stone_id)
	if debut >= 1:
		var last := mini(ForageCatalog.level_count(), debut + ForageCatalog.STONE_LEVELS - 1)
		return _range_text("Foraging", debut, last)
	return _mine_rock_source(stone_id)


static func _mine_rock_source(item_id: String) -> String:
	var index := MineCatalog.rocks().find(item_id)
	if index < 0:
		return "Mining."
	var first := MineCatalog.first_level_for(item_id)
	var last := mini(MineCatalog.level_count(), index + 1)
	return _range_text("Mining", first, last)


static func _fossil_source(item_id: String) -> String:
	var index := MineCatalog.FOSSILS.find(item_id)
	if index < 0:
		return "Mining."
	var first := index * MineCatalog.FOSSIL_LEVELS + 1
	var last := mini(MineCatalog.level_count(), first + MineCatalog.FOSSIL_LEVELS - 1)
	return _range_text("Mining", first, last)


static func _smelt_source(item_id: String) -> String:
	var info := JewelryCatalog.parse(item_id)
	var ingot := JewelryCatalog.ingot_for(str(info.metal))
	var count := int(JewelryCatalog.ORE_COST.get(info.piece, 1))
	var ingot_name := ItemCatalog.get_display_name(ingot)
	var amount := "one %s" % ingot_name
	if count > 1:
		amount = "%d %s" % [count, ingot_name]
	return "Jewelry table. Shape %s. %s comes from the smelting table." % [amount, ingot_name]



static func _range_text(place: String, first: int, last: int) -> String:
	if first <= 0:
		return place
	if last <= first:
		return "%s level %d" % [place, first]
	return "%s levels %d–%d" % [place, first, last]


static func _by_name(ids: Array[String]) -> Array[String]:
	var keyed: Array = []
	for item_id in ids:
		keyed.append([ItemCatalog.get_display_name(item_id), item_id])
	keyed.sort_custom(func(a: Array, b: Array) -> bool:
		var compared := str(a[0]).nocasecmp_to(str(b[0]))
		if compared == 0:
			return str(a[1]) < str(b[1])
		return compared < 0
	)
	var out: Array[String] = []
	for pair in keyed:
		out.append(str(pair[1]))
	return out
