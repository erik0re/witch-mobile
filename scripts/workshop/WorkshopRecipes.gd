class_name WorkshopRecipes
extends RefCounted
## Ingredient squares, product matching, and the items one workshop table can make.
## A square names a specific item and its type, or the type when any item of
## that type fits. The player fills it with one bag item of that type.
## Start succeeds only when the filled items match one recipe on that table.
## A tea square stays one dried plant, and the square shows x 2 for that quantity.
const TINCTURE_DRIED := 2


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


## Squares for `product` on `kind`. Each entry is {type, label, want, count}.
## The same ingredient more than once is one square, and count is how many it needs.
static func slots_for(kind: String, product: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for group in grouped_wants(kind, product):
		var want := str(group.get("want", ""))
		var slot_type := type_of_want(want)
		out.append(_slot_entry(kind, slot_type, slot_label(want), want, int(group.get("count", 1))))
	return out


static func _slot_entry(kind: String, slot_type: String, label: String, want: String, count: int) -> Dictionary:
	if kind == "smudge" and slot_type == "dried":
		slot_type = "scent"
		if want.is_empty():
			label = type_label(slot_type)
	return {
		"type": slot_type,
		"label": label,
		"want": want,
		"count": _slot_count(kind, count),
	}


## Tea squares show and spend TINCTURE_DRIED dried plants.
static func _slot_count(kind: String, count: int) -> int:
	if kind == "tincture":
		return count * TINCTURE_DRIED
	return count


## Repeated wants of the same ingredient, in the order that ingredient first appears.
static func grouped_wants(kind: String, product: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var index := {}
	for want in ingredient_wants(kind, product):
		if index.has(want):
			var at := int(index[want])
			out[at]["count"] = int(out[at].get("count", 1)) + 1
			continue
		index[want] = out.size()
		out.append({"want": want, "count": 1})
	return out


## Slot-type signature. Recipes with the same signature are one item type.
static func type_id(kind: String, product: String) -> String:
	var parts: Array[String] = []
	for want in ingredient_wants(kind, product):
		parts.append(type_of_want(want))
	return ",".join(parts)


## Item types this table can make, in recipe order. Each entry is {id, label}.
static func item_types(kind: String, level: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen := {}
	for product in products(kind, level):
		var id := type_id(kind, product)
		if id.is_empty() or seen.has(id):
			continue
		seen[id] = true
		out.append({"id": id, "label": type_name(kind, product)})
	return out


static func type_name(kind: String, product: String) -> String:
	match kind:
		"dry":
			return "Dried plant"
		"tincture":
			return "Tea"
		"candle":
			var color := WorkshopCatalog.color_from_candle(product)
			if color.is_empty():
				color = product
			if color == WorkshopCatalog.COLOR_WHITE:
				return "Plain candle"
			return "Colored candle"
		"smudge":
			if SmudgeCatalog.plants_of(product).size() > 1:
				return "2 scent incense"
			return "1 scent incense"
		"jar":
			return "Spell jar"
		"bath":
			return "Bath bomb"
		"poultice":
			return "Tea poultice" if not PoulticeCatalog.tincture_plant(product).is_empty() else "Poultice"
		"oil":
			return "Plain oil" if product == OilCatalog.PLAIN_ID else "Infused oil"
		"oven":
			var baked := "Oven"
			if OvenCatalog.is_bread(product):
				baked = "Bread"
			elif OvenCatalog.is_pancake(product):
				baked = "Pancakes"
			elif OvenCatalog.is_cake(product):
				baked = "Cake"
			var extras := OvenCatalog.extras_of(product).size()
			if extras <= 0:
				return baked
			return "%s, %d extras" % [baked, extras]
		"rune":
			return "Rune set"
		"smelter":
			return "Ingot"
		"smelt":
			var info := JewelryCatalog.parse(product)
			var piece := str(info.get("piece", ""))
			var piece_name := str(JewelryCatalog.PIECE_NAMES.get(piece, "Jewelry"))
			if JewelryCatalog.is_set(product):
				return "%s with stone" % piece_name
			return piece_name
		_:
			return "Item"


## Squares for a chosen item type before one recipe is known.
## A square that is the same item in every recipe of that type keeps the item name.
static func slots_for_type(kind: String, chosen_type: String, level: int) -> Array[Dictionary]:
	var recipes: Array[String] = []
	for product in products(kind, level):
		if type_id(kind, product) == chosen_type:
			recipes.append(product)
	if recipes.is_empty():
		return []
	var first := grouped_wants(kind, recipes[0])
	var grouped := true
	for recipe in recipes:
		var groups := grouped_wants(kind, recipe)
		if groups.size() != first.size():
			grouped = false
			break
		for i in first.size():
			if type_of_want(str(groups[i].get("want", ""))) != type_of_want(str(first[i].get("want", ""))):
				grouped = false
				break
			if int(groups[i].get("count", 1)) != int(first[i].get("count", 1)):
				grouped = false
				break
		if not grouped:
			break
	if not grouped:
		return _expanded_slots_for_type(kind, recipes)
	var out: Array[Dictionary] = []
	for i in first.size():
		var want := str(first[i].get("want", ""))
		var same := true
		for recipe in recipes:
			var groups := grouped_wants(kind, recipe)
			if str(groups[i].get("want", "")) != want:
				same = false
				break
		var slot_type := type_of_want(want)
		var label := slot_label(want) if same else type_label(slot_type)
		out.append(_slot_entry(kind, slot_type, label, want if same else "", int(first[i].get("count", 1))))
	return out


## One square per repeated want, used only when a type's recipes do not group the same way.
static func _expanded_slots_for_type(kind: String, recipes: Array[String]) -> Array[Dictionary]:
	var first := ingredient_wants(kind, recipes[0])
	var out: Array[Dictionary] = []
	for i in first.size():
		var want := first[i]
		var same := true
		for recipe in recipes:
			var wants := ingredient_wants(kind, recipe)
			if i >= wants.size() or wants[i] != want:
				same = false
				break
		var slot_type := type_of_want(want)
		var label := slot_label(want) if same else type_label(slot_type)
		out.append(_slot_entry(kind, slot_type, label, want if same else "", 1))
	return out


## Squares a fill may go into. The chosen item type decides this, so a filled
## square still accepts the same items until that item type changes.
static func slots_shown(kind: String, board: Dictionary, level: int) -> Array[Dictionary]:
	var chosen := str(board.get("item_type", ""))
	if chosen.is_empty():
		var product := str(board.get("product", ""))
		if not product.is_empty():
			chosen = type_id(kind, product)
	if chosen.is_empty():
		var types := item_types(kind, level)
		if types.size() == 1:
			chosen = str(types[0].get("id", ""))
	if chosen.is_empty():
		return slots_for_board(kind, board, level)
	return slots_for_type(kind, chosen, level)


## True when this bag item can go in the square. A named square takes only that item.
static func item_fits_slot(item_id: String, slot: Dictionary) -> bool:
	if item_id.is_empty():
		return false
	var want := str(slot.get("want", ""))
	if not want.is_empty() and not want_accepts_type(want):
		return item_id == want
	return item_fits_type(item_id, str(slot.get("type", "")))


## Squares for the current board. A known product names its items. Otherwise the item type does.
static func slots_for_board(kind: String, board: Dictionary, level: int) -> Array[Dictionary]:
	var product := str(board.get("product", ""))
	var fills: Array = board.get("fills", [])
	## A finished set of squares that no longer makes the stored recipe uses the item type instead.
	if not product.is_empty() and (not _fills_complete(fills) or fills_match(kind, product, fills)):
		return slots_for(kind, product)
	var chosen := str(board.get("item_type", ""))
	if chosen.is_empty():
		var types := item_types(kind, level)
		if types.size() == 1:
			chosen = str(types[0].get("id", ""))
	if chosen.is_empty():
		return []
	return slots_for_type(kind, chosen, level)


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
		if not WorkshopCatalog.is_craft_candle_color(color):
			return out
		for _n in WorkshopCatalog.CANDLE_WAX:
			out.append(WorkshopCatalog.WAX_ID)
		if color != WorkshopCatalog.COLOR_WHITE:
			out.append("dye:candle")
		return out
	var station := WorkshopStations.station(kind)
	if station != null:
		for item_id in station.ingredients(product):
			out.append(str(item_id))
	return out


static func type_of_want(want: String) -> String:
	if want == "dye:candle":
		return "tea:candle"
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
	if slot_type == "tea:candle":
		return "Tea"
	if slot_type.begins_with("tea:"):
		return "%s tea" % WorkshopCatalog.color_name(slot_type.substr(4))
	match slot_type:
		"plant":
			return "Plant"
		"dried", "scent":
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
	if slot_type == "tea:candle":
		return WorkshopCatalog.is_candle_tea(item_id)
	if slot_type.begins_with("tea:"):
		return WorkshopCatalog.is_tincture(item_id) and WorkshopCatalog.tincture_color(item_id.trim_prefix("tincture_")) == slot_type.substr(4)
	match slot_type:
		"plant":
			return WorkshopCatalog.is_plant(item_id)
		"dried":
			return WorkshopCatalog.is_dried(item_id)
		"scent":
			return SmudgeCatalog.is_scent_dried(item_id)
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


## Recipe these squares make. A stored product counts only while the squares still match it.
## After a square changes or is cleared, the old product no longer holds the match.
static func match_board(kind: String, board: Dictionary) -> String:
	var fills: Array = board.get("fills", [])
	var product := str(board.get("product", ""))
	var item_type := str(board.get("item_type", ""))
	var matched := match_product(kind, fills, product, item_type)
	if matched.is_empty() and not product.is_empty():
		matched = match_product(kind, fills, "", item_type)
	return matched


## Product made by these fills on `kind`, or "" when they match no recipe.
## `product` limits the match to the chosen product when it is set.
static func match_product(kind: String, fills: Array, product: String = "", item_type: String = "") -> String:
	var level := GameState.get_renown_level()
	var choices: Array[String] = []
	if not product.is_empty():
		choices.append(product)
	else:
		for recipe in products(kind, level):
			if item_type.is_empty() or type_id(kind, recipe) == item_type:
				choices.append(recipe)
	for recipe in choices:
		if fills_match(kind, recipe, fills):
			return recipe
	return ""


static func fills_match(kind: String, product: String, fills: Array) -> bool:
	if kind == "candle":
		return _candle_fills_match(product, fills)
	if kind == "smudge" and SmudgeCatalog.plants_of(product).size() == 2:
		return _smudge_pair_matches(product, fills)
	var wants := ingredient_wants(kind, product)
	var groups := grouped_wants(kind, product)
	## Older boards stored one fill per repeated ingredient.
	if fills.size() == wants.size() and fills.size() != groups.size():
		return _expanded_fills_match(wants, fills)
	if wants.is_empty() or fills.size() != groups.size():
		return false
	for i in groups.size():
		var filled := str(fills[i])
		if filled.is_empty() or not item_fits_want(filled, str(groups[i].get("want", ""))):
			return false
	return true


## Plain candles need wax. A colored candle's tea color picks the candle.
static func _candle_fills_match(product: String, fills: Array) -> bool:
	var color := WorkshopCatalog.color_from_candle(product)
	if not WorkshopCatalog.is_craft_candle_color(color):
		return false
	if color == WorkshopCatalog.COLOR_WHITE:
		return fills.size() == 1 and str(fills[0]) == WorkshopCatalog.WAX_ID
	if fills.size() != 2 or str(fills[0]) != WorkshopCatalog.WAX_ID:
		return false
	var tea := str(fills[1])
	return WorkshopCatalog.is_candle_tea(tea) and WorkshopCatalog.tincture_color(WorkshopCatalog.plant_id_from_tincture(tea)) == color


## 2 scent incense matches either order of the two dried squares, and rejects the same plant twice.
static func _smudge_pair_matches(product: String, fills: Array) -> bool:
	var plants := SmudgeCatalog.plants_of(product)
	if plants.size() != 2 or fills.size() != 3:
		return false
	if str(fills[0]) != SmudgeCatalog.HEMP_ID:
		return false
	var first := WorkshopCatalog.plant_id_from_dried(str(fills[1]))
	var second := WorkshopCatalog.plant_id_from_dried(str(fills[2]))
	if first.is_empty() or second.is_empty() or first == second:
		return false
	if not SmudgeCatalog.is_scent_plant(first) or not SmudgeCatalog.is_scent_plant(second):
		return false
	return (first == plants[0] and second == plants[1]) or (first == plants[1] and second == plants[0])


## Puts a matched 2 scent pair into the recipe's plant order so the squares line up.
static func align_smudge_fills(board: Dictionary) -> void:
	var fills: Array = board.get("fills", [])
	if fills.size() != 3:
		return
	var matched := match_product("smudge", fills, "", str(board.get("item_type", "")))
	var plants := SmudgeCatalog.plants_of(matched)
	if plants.size() != 2:
		return
	var first := WorkshopCatalog.plant_id_from_dried(str(fills[1]))
	var second := WorkshopCatalog.plant_id_from_dried(str(fills[2]))
	if first == plants[1] and second == plants[0]:
		var swap: Variant = fills[1]
		fills[1] = fills[2]
		fills[2] = swap
		board["fills"] = fills


static func _expanded_fills_match(wants: Array[String], fills: Array) -> bool:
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


## One bag entry per item the filled squares spend, repeating a square by its count.
static func expanded_fills(kind: String, board: Dictionary, level: int) -> Array:
	var fills: Array = board.get("fills", [])
	var slots := slots_shown(kind, board, level)
	if fills.size() != slots.size():
		return fills
	var out: Array = []
	for i in fills.size():
		var filled := str(fills[i])
		var count := maxi(1, int(slots[i].get("count", 1)))
		for _n in count:
			out.append(filled)
	return out


## Turns an older board with one fill per repeated ingredient into one fill per square.
static func collapse_fills(kind: String, board: Dictionary, level: int) -> void:
	var slots := slots_shown(kind, board, level)
	if slots.is_empty():
		return
	var fills: Array = board.get("fills", [])
	if fills.size() == slots.size():
		return
	var expanded := 0
	for slot in slots:
		expanded += maxi(1, int(slot.get("count", 1)))
	if fills.size() != expanded:
		return
	var collapsed: Array = []
	var at := 0
	for slot in slots:
		var count := maxi(1, int(slot.get("count", 1)))
		var chosen := ""
		for _n in count:
			var filled := str(fills[at])
			at += 1
			if chosen.is_empty() and not filled.is_empty():
				chosen = filled
		collapsed.append(chosen)
	board["fills"] = collapsed


static func bag_has_fills(fills: Array) -> bool:
	return missing_fills_text(fills).is_empty() and _fills_complete(fills)


static func _fills_complete(fills: Array) -> bool:
	if fills.is_empty():
		return false
	for item_id in fills:
		if str(item_id).is_empty():
			return false
	return true


## Empty when every filled square is still in the bag. Otherwise the short items,
## with the quantity the bag has now.
static func missing_fills_text(fills: Array) -> String:
	var need := {}
	for item_id in fills:
		var id := str(item_id)
		if id.is_empty():
			return ""
		need[id] = int(need.get(id, 0)) + 1
	var parts: PackedStringArray = []
	for id in need:
		var have := GameState.count_item(str(id))
		if have < int(need[id]):
			parts.append("%s quantity is %d" % [ItemCatalog.get_display_name(str(id)), have])
	if parts.is_empty():
		return ""
	return "missing ingredients: " + ", ".join(parts)
