class_name WorkshopRecipes
extends RefCounted
## Ingredient squares, product matching, and the items one workshop table can make.
## A square names a specific item and its type, or the type when any item of
## that type fits. The player fills it with one bag item of that type.
## Start succeeds only when the filled items match one recipe on that table.


static func products(kind: String, level: int) -> Array[String]:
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
	return ids


## Squares for `product` on `kind`. Each entry is {type, label, want}.
static func slots_for(kind: String, product: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for want in ingredient_wants(kind, product):
		var slot_type := type_of_want(want)
		out.append({"type": slot_type, "label": slot_label(want), "want": want})
	return out


## A specific item shows its name and type, such as "Hemp (plant)".
## A square that takes any item of a type keeps the type label.
static func slot_label(want: String) -> String:
	var slot_type := type_of_want(want)
	if want_accepts_type(want):
		return type_label(slot_type)
	return "%s (%s)" % [ItemCatalog.get_display_name(want), type_label(slot_type).to_lower()]


## Candle dye squares take any tea of that color. Every other square wants one item.
static func want_accepts_type(want: String) -> bool:
	return want.begins_with("dye:")


## What the recipe asks for, one entry per square. A candle dye is "dye:<color>".
static func ingredient_wants(kind: String, product: String) -> Array[String]:
	var out: Array[String] = []
	if product.is_empty():
		return out
	if kind == "dry":
		var plant := WorkshopCatalog.plant_id_from_dried(product)
		if plant.is_empty() and WorkshopCatalog.is_plant(product):
			plant = product
		if not plant.is_empty():
			out.append(plant)
		return out
	if kind == "tincture":
		var tea_plant := WorkshopCatalog.plant_id_from_tincture(product)
		if tea_plant.is_empty() and WorkshopCatalog.is_plant(product):
			tea_plant = product
		if not tea_plant.is_empty():
			out.append(WorkshopCatalog.dried_id(tea_plant))
		return out
	if kind == "candle":
		var color := WorkshopCatalog.color_from_candle(product)
		if color.is_empty():
			color = product
		if not WorkshopCatalog.is_candle_color(color):
			return out
		out.append(WorkshopCatalog.WAX_ID)
		for dye in WorkshopCatalog.dyes_for(color):
			out.append("dye:%s" % dye)
		return out
	var station := WorkshopStations.station(kind)
	if station != null:
		for item_id in station.ingredients(product):
			out.append(str(item_id))
	return out


static func type_of_want(want: String) -> String:
	if want.begins_with("dye:"):
		return "tea:%s" % want.substr(4)
	if WorkshopCatalog.is_plant(want):
		return "plant"
	if WorkshopCatalog.is_dried(want):
		return "dried"
	if WorkshopCatalog.is_tincture(want):
		return "tea"
	if not WorkshopCatalog.color_from_candle(want).is_empty():
		return "candle"
	if want in MineCatalog.ORES:
		return "ore"
	if IngotCatalog.is_ingot(want):
		return "ingot"
	if ForageCatalog.is_mineral(want):
		return "stone"
	if want == WorkshopCatalog.WAX_ID:
		return "wax"
	if want == RanchCatalog.HONEY_ID:
		return "honey"
	if want == RanchCatalog.EGG_ID:
		return "egg"
	if want == RanchCatalog.MILK_ID:
		return "milk"
	if SmudgeCatalog.is_smudge(want):
		return "incense"
	if OilCatalog.is_oil(want):
		return "oil"
	if JewelryCatalog.is_piece(want):
		return str(JewelryCatalog.parse(want).get("piece", "piece"))
	return "item"


static func type_label(slot_type: String) -> String:
	if slot_type.begins_with("tea:"):
		return "%s tea" % WorkshopCatalog.color_name(slot_type.substr(4))
	match slot_type:
		"plant":
			return "Plant"
		"dried":
			return "Dried plant"
		"tea":
			return "Tea"
		"candle":
			return "Candle"
		"ore":
			return "Ore"
		"ingot":
			return "Ingot"
		"stone":
			return "Stone"
		"wax":
			return "Wax"
		"honey":
			return "Honey"
		"egg":
			return "Egg"
		"milk":
			return "Milk"
		"incense":
			return "Incense"
		"oil":
			return "Oil"
		"ring":
			return "Ring"
		"chain":
			return "Base chain"
		"crown":
			return "Crown"
		_:
			return "Item"


static func item_fits_type(item_id: String, slot_type: String) -> bool:
	if item_id.is_empty():
		return false
	if slot_type.begins_with("tea:"):
		return WorkshopCatalog.is_tincture(item_id) and WorkshopCatalog.tincture_color(item_id.trim_prefix("tincture_")) == slot_type.substr(4)
	match slot_type:
		"plant":
			return WorkshopCatalog.is_plant(item_id)
		"dried":
			return WorkshopCatalog.is_dried(item_id)
		"tea":
			return WorkshopCatalog.is_tincture(item_id)
		"candle":
			return not WorkshopCatalog.color_from_candle(item_id).is_empty()
		"ore":
			return item_id in MineCatalog.ORES
		"ingot":
			return IngotCatalog.is_ingot(item_id)
		"stone":
			return ForageCatalog.is_mineral(item_id)
		"wax":
			return item_id == WorkshopCatalog.WAX_ID
		"honey":
			return item_id == RanchCatalog.HONEY_ID
		"egg":
			return item_id == RanchCatalog.EGG_ID
		"milk":
			return item_id == RanchCatalog.MILK_ID
		"incense":
			return SmudgeCatalog.is_smudge(item_id)
		"oil":
			return OilCatalog.is_oil(item_id)
		"ring", "chain", "crown":
			return JewelryCatalog.is_piece(item_id) and str(JewelryCatalog.parse(item_id).get("piece", "")) == slot_type
		_:
			return true


static func item_fits_want(item_id: String, want: String) -> bool:
	if want.begins_with("dye:"):
		return item_fits_type(item_id, "tea:%s" % want.substr(4))
	return item_id == want


## Product made by these fills on `kind`, or "" when they match no recipe.
## `product` limits the match to the chosen product when it is set.
static func match_product(kind: String, fills: Array, product: String = "") -> String:
	var level := GameState.get_renown_level()
	var choices: Array[String] = []
	if not product.is_empty():
		choices.append(product)
	else:
		choices.append_array(products(kind, level))
	for recipe in choices:
		if fills_match(kind, recipe, fills):
			return recipe
	return ""


static func fills_match(kind: String, product: String, fills: Array) -> bool:
	var wants := ingredient_wants(kind, product)
	if wants.is_empty() or fills.size() != wants.size():
		return false
	var used: Array[bool] = []
	used.resize(fills.size())
	for i in fills.size():
		used[i] = false
		if str(fills[i]).is_empty():
			return false
	for want in wants:
		var found := false
		for i in fills.size():
			if used[i]:
				continue
			if item_fits_want(str(fills[i]), want):
				used[i] = true
				found = true
				break
		if not found:
			return false
	return true


static func bag_has_fills(fills: Array) -> bool:
	var need := {}
	for item_id in fills:
		var id := str(item_id)
		if id.is_empty():
			return false
		need[id] = int(need.get(id, 0)) + 1
	for id in need:
		if GameState.count_item(str(id)) < int(need[id]):
			return false
	return true
