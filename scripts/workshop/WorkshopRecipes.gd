class_name WorkshopRecipes
extends RefCounted
## Ingredient squares, product matching, and the items one workshop table can make.
## A square names a specific item and its type, or the type when any item of
## that type fits. The player fills it with one bag item of that type.
## Start succeeds only when the filled items match one recipe on that table.
## A tea square stays one dried plant, and the square shows x 2 for that quantity.
const TINCTURE_DRIED := 2

static var _products_cache: Dictionary = {}
static var _item_types_cache: Dictionary = {}
static var _wants_cache: Dictionary = {}
static var _groups_cache: Dictionary = {}
static var _type_id_cache: Dictionary = {}
static var _slots_type_cache: Dictionary = {}
static var _slots_kind_ready: Dictionary = {}
static var _want_type_cache: Dictionary = {}
static var _warm_level := -1
static var _warm_kind_index := 0
static var _warm_product_index := 0
static var _warm_phase := 0
static var _warm_products: Array[String] = []
static var _slot_build_key := ""
static var _slot_build_index := 0
static var _slot_first_groups := {}
static var _slot_same_want := {}
static var _slot_grouped_ok := {}
static var _product_build_key := ""
static var _product_build_ids: Array[String] = []
static var _product_metals: Array[String] = []
static var _product_stones: Array[String] = []
static var _product_metal_i := 0
static var _product_stone_i := 0
static var _product_piece_i := 0


## True when every table's recipe squares for this renown are already cached.
static func caches_ready(level: int) -> bool:
	for kind in WorkshopStations.all_kinds():
		if not bool(_slots_kind_ready.get(_recipe_cache_key(kind, level), false)):
			return false
	return true


## Fills recipe caches under `deadline_usec`. Returns true when this renown is warm.
static func continue_warm(level: int, deadline_usec: int) -> bool:
	if caches_ready(level) and level == _warm_level:
		return true
	if level != _warm_level or _warm_kind_index >= WorkshopStations.all_kinds().size():
		_warm_level = level
		_warm_kind_index = 0
		_warm_product_index = 0
		_warm_phase = 0
		_warm_products.clear()
	var kinds := WorkshopStations.all_kinds()
	while _warm_kind_index < kinds.size():
		var kind := kinds[_warm_kind_index]
		if _warm_phase == 0:
			if not continue_products(kind, level, deadline_usec):
				return false
			_warm_products = products(kind, level)
			_warm_product_index = 0
			_warm_phase = 1
			if deadline_usec > 0 and Time.get_ticks_usec() >= deadline_usec:
				return false
		if _warm_phase == 1:
			while _warm_product_index < _warm_products.size():
				type_id(kind, _warm_products[_warm_product_index])
				grouped_wants(kind, _warm_products[_warm_product_index])
				_warm_product_index += 1
				if deadline_usec > 0 and Time.get_ticks_usec() >= deadline_usec:
					return false
			item_types(kind, level)
			_warm_phase = 2
		if _warm_phase == 2:
			if not continue_slot_build(kind, level, deadline_usec):
				return false
			_warm_kind_index += 1
			_warm_phase = 0
			if deadline_usec > 0 and Time.get_ticks_usec() >= deadline_usec:
				return false
	return caches_ready(level)


static func _recipe_cache_key(kind: String, level: int) -> String:
	return "%s|%d" % [kind, level]


static func products(kind: String, level: int) -> Array[String]:
	var cache_key := _recipe_cache_key(kind, level)
	if _products_cache.has(cache_key):
		return (_products_cache[cache_key] as Array[String]).duplicate()
	var ids: Array[String] = []
	match kind:
		"dry":
			ids.append_array(RenownUnlocks.dried(level))
		"tincture":
			ids.append_array(RenownUnlocks.tinctures(level))
		"candle":
			ids.append_array(RenownUnlocks.candles(level))
		"smelt":
			continue_products(kind, level, 0)
			ids.append_array(_products_cache[cache_key])
		_:
			var station := WorkshopStations.station(kind)
			if station != null:
				ids.append_array(station.menu_recipes(level))
	if kind != "smelt":
		_products_cache[cache_key] = ids
	return (_products_cache[cache_key] as Array[String]).duplicate()


## Builds one table's recipe list. Jewelry sets are filled under `deadline_usec`.
static func continue_products(kind: String, level: int, deadline_usec: int) -> bool:
	var cache_key := _recipe_cache_key(kind, level)
	if _products_cache.has(cache_key):
		return true
	if kind != "smelt":
		products(kind, level)
		return deadline_usec <= 0 or Time.get_ticks_usec() < deadline_usec
	if _product_build_key != cache_key:
		_product_build_key = cache_key
		_product_build_ids = []
		_product_metals = []
		_product_stones = []
		_product_metal_i = 0
		_product_stone_i = 0
		_product_piece_i = 0
		var pieces := RenownUnlocks.jewelry(level)
		_product_build_ids.append_array(pieces)
		var seen := {}
		for piece in pieces:
			var metal := str(JewelryCatalog.parse(piece).get("metal", ""))
			if metal.is_empty() or seen.has(metal):
				continue
			seen[metal] = true
			_product_metals.append(metal)
		_product_stones.append_array(RenownUnlocks.minerals(level))
	while _product_metal_i < _product_metals.size():
		var metal := _product_metals[_product_metal_i]
		while _product_stone_i < _product_stones.size():
			var stone := _product_stones[_product_stone_i]
			_product_build_ids.append(JewelryCatalog.set_id(JewelryCatalog.piece_id("ring", metal), stone))
			_product_build_ids.append(JewelryCatalog.set_id(JewelryCatalog.piece_id("crown", metal), stone))
			_product_build_ids.append(JewelryCatalog.set_id(JewelryCatalog.piece_id("necklace", metal), stone))
			_product_build_ids.append(JewelryCatalog.set_id(JewelryCatalog.piece_id("bracelet", metal), stone))
			_product_build_ids.append(JewelryCatalog.set_id(JewelryCatalog.piece_id("pendulum", metal), stone))
			_product_stone_i += 1
			if deadline_usec > 0 and Time.get_ticks_usec() >= deadline_usec:
				return false
		_product_stone_i = 0
		_product_metal_i += 1
	_products_cache[cache_key] = _product_build_ids
	_product_build_key = ""
	_product_build_ids = []
	return true


static func _products_ref(kind: String, level: int) -> Array[String]:
	var cache_key := _recipe_cache_key(kind, level)
	if not _products_cache.has(cache_key):
		products(kind, level)
	return _products_cache[cache_key]


## Squares for `product` on `kind`. Each entry is {type, label, want, count}.
## The same ingredient more than once is one square, and count is how many it needs.
static func slots_for(kind: String, product: String) -> Array[Dictionary]:
	var jewelry := _jewelry_slots(kind, product)
	if not jewelry.is_empty():
		return jewelry
	var merged := _merged_slots(kind, type_id(kind, product))
	if not merged.is_empty():
		return merged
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
	elif kind == "oil" and slot_type == "dried":
		slot_type = "oil_scent"
		if want.is_empty():
			label = type_label(slot_type)
	return {
		"type": slot_type,
		"label": label,
		"want": want,
		"count": _slot_count(kind, count),
		"optional": false,
	}


## Tea squares show and spend TINCTURE_DRIED dried plants.
static func _slot_count(kind: String, count: int) -> int:
	if kind == "tincture":
		return count * TINCTURE_DRIED
	return count


## Repeated wants of the same ingredient, in the order that ingredient first appears.
static func grouped_wants(kind: String, product: String) -> Array[Dictionary]:
	var cache_key := "%s|%s" % [kind, product]
	if _groups_cache.has(cache_key):
		return (_groups_cache[cache_key] as Array[Dictionary]).duplicate(true)
	var out := _fast_grouped_wants(kind, product)
	if out.is_empty():
		var index := {}
		for want in ingredient_wants(kind, product):
			if index.has(want):
				var at := int(index[want])
				out[at]["count"] = int(out[at].get("count", 1)) + 1
				continue
			index[want] = out.size()
			out.append({"want": want, "count": 1})
	_stamp_group_types(out)
	_groups_cache[cache_key] = out
	return out.duplicate(true)


static func _stamp_group_types(groups: Array[Dictionary]) -> void:
	for group in groups:
		if not group.has("type"):
			group["type"] = type_of_want(str(group.get("want", "")))


static func _group_type(group: Dictionary) -> String:
	if group.has("type"):
		return str(group["type"])
	return type_of_want(str(group.get("want", "")))


static func _groups_ref(kind: String, product: String) -> Array[Dictionary]:
	var cache_key := "%s|%s" % [kind, product]
	if not _groups_cache.has(cache_key):
		grouped_wants(kind, product)
	return _groups_cache[cache_key]


## Grouped squares for incense and jewelry, matching the ingredient list.
static func _fast_grouped_wants(kind: String, product: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if kind == "smudge":
		var plants := SmudgeCatalog.plants_of(product)
		if plants.is_empty():
			return out
		var each := SmudgeCatalog.DRIED_COUNT
		out.append({"want": SmudgeCatalog.HEMP_ID, "count": 1})
		for plant in plants:
			out.append({"want": WorkshopCatalog.dried_id(plant), "count": each})
		_stamp_group_types(out)
		return out
	if kind != "smelt":
		return out
	var info := JewelryCatalog.parse(product)
	if info.is_empty():
		return out
	var piece := str(info.get("piece", ""))
	var metal := str(info.get("metal", ""))
	var stone := str(info.get("stone", ""))
	if stone.is_empty():
		if not JewelryCatalog.ORE_COST.has(piece):
			return out
		out.append({"want": JewelryCatalog.ingot_for(metal), "count": int(JewelryCatalog.ORE_COST[piece])})
		return out
	if piece in JewelryCatalog.SETTABLE:
		out.append({"want": JewelryCatalog.ingot_for(metal), "count": int(JewelryCatalog.ORE_COST[piece])})
		out.append({"want": stone, "count": 1})
		return out
	if piece == "necklace":
		out.append({"want": JewelryCatalog.piece_id("chain", metal), "count": JewelryCatalog.NECKLACE_CHAINS})
		out.append({"want": stone, "count": JewelryCatalog.NECKLACE_STONES})
		return out
	if piece == "bracelet":
		out.append({"want": JewelryCatalog.piece_id("chain", metal), "count": JewelryCatalog.BRACELET_CHAINS})
		out.append({"want": stone, "count": JewelryCatalog.BRACELET_STONES})
		return out
	if piece == "pendulum":
		out.append({"want": JewelryCatalog.piece_id("chain", metal), "count": JewelryCatalog.PENDULUM_CHAINS})
		out.append({"want": stone, "count": JewelryCatalog.PENDULUM_STONES})
		_stamp_group_types(out)
		return out
	return out


## Slot-type signature. Recipes with the same signature are one item type.
static func type_id(kind: String, product: String) -> String:
	var cache_key := "%s|%s" % [kind, product]
	if _type_id_cache.has(cache_key):
		return str(_type_id_cache[cache_key])
	var id := _fast_type_id(kind, product)
	if id.is_empty():
		var parts: Array[String] = []
		for want in ingredient_wants(kind, product):
			parts.append(type_of_want(want))
		id = ",".join(parts)
	_type_id_cache[cache_key] = id
	return id


## Same type signature as the ingredient list, without building that list.
static func _fast_type_id(kind: String, product: String) -> String:
	if kind == "smudge":
		if SmudgeCatalog.is_recipe(product):
			return "incense"
		return ""
	if kind == "oven":
		if OvenCatalog.is_bread(product):
			return "bread"
		if OvenCatalog.is_pancake(product):
			return "pancakes"
		if OvenCatalog.is_cake(product):
			return "cake"
	if kind == "candle" and CandleCatalog.is_recipe(product):
		return "candle"
	if kind == "tincture" and (DyeCatalog.color_of(product) in DyeCatalog.DYE_COLORS or DyeCatalog.is_dye_plant(product)):
		return "dye"
	if kind != "smelt":
		return ""
	var info := JewelryCatalog.parse(product)
	if info.is_empty():
		return ""
	var piece := str(info.get("piece", ""))
	var stone := str(info.get("stone", ""))
	var parts: Array[String] = []
	if piece in JewelryCatalog.SETTABLE:
		return piece
	if stone.is_empty():
		if not JewelryCatalog.ORE_COST.has(piece):
			return ""
		for _n in int(JewelryCatalog.ORE_COST[piece]):
			parts.append("ingot")
		return ",".join(parts)
	if piece == "necklace":
		for _n in JewelryCatalog.NECKLACE_CHAINS:
			parts.append("chain")
		for _n in JewelryCatalog.NECKLACE_STONES:
			parts.append("stone")
		return ",".join(parts)
	if piece == "bracelet":
		for _n in JewelryCatalog.BRACELET_CHAINS:
			parts.append("chain")
		for _n in JewelryCatalog.BRACELET_STONES:
			parts.append("stone")
		return ",".join(parts)
	if piece == "pendulum":
		for _n in JewelryCatalog.PENDULUM_CHAINS:
			parts.append("chain")
		for _n in JewelryCatalog.PENDULUM_STONES:
			parts.append("stone")
		return ",".join(parts)
	return ""


## Item types this table can make, in recipe order. Each entry is {id, label}.
static func item_types(kind: String, level: int) -> Array[Dictionary]:
	var cache_key := _recipe_cache_key(kind, level)
	if _item_types_cache.has(cache_key):
		return (_item_types_cache[cache_key] as Array[Dictionary]).duplicate(true)
	var out: Array[Dictionary] = []
	var seen := {}
	for product in _products_ref(kind, level):
		var id := type_id(kind, product)
		if id.is_empty() or seen.has(id):
			continue
		seen[id] = true
		out.append({"id": id, "label": type_name(kind, product)})
	_item_types_cache[cache_key] = out
	return out.duplicate(true)


static func type_name(kind: String, product: String) -> String:
	match kind:
		"dry":
			return "Dried plant"
		"tincture":
			return "Dye"
		"candle":
			return "Candle"
		"smudge":
			return "Incense"
		"jar":
			return "Spell jar"
		"bath":
			return "Bath bomb"
		"poultice":
			return "Dye poultice" if not PoulticeCatalog.tincture_plant(product).is_empty() else "Poultice"
		"oil":
			if product == OilCatalog.PLAIN_ID:
				return "Plain oil"
			return "Infused oil"
		"oven":
			var baked := "Oven"
			if OvenCatalog.is_bread(product):
				baked = "Bread"
			elif OvenCatalog.is_pancake(product):
				baked = "Pancakes"
			elif OvenCatalog.is_cake(product):
				baked = "Cake"
			return baked
		"rune":
			return "Rune set"
		"smelter":
			return "Ingot"
		"smelt":
			var info := JewelryCatalog.parse(product)
			var piece := str(info.get("piece", ""))
			return str(JewelryCatalog.PIECE_NAMES.get(piece, "Jewelry"))
		_:
			return "Item"


## Squares for a chosen item type before one recipe is known.
## A square that is the same item in every recipe of that type keeps the item name.
static func slots_for_type(kind: String, chosen_type: String, level: int) -> Array[Dictionary]:
	var merged := _merged_slots(kind, canonical_type(kind, chosen_type, ""))
	if not merged.is_empty():
		return merged
	var cache_key := "%s|%s" % [_recipe_cache_key(kind, level), chosen_type]
	if not _slots_type_cache.has(cache_key):
		continue_slot_build(kind, level, 0)
	if _slots_type_cache.has(cache_key):
		return (_slots_type_cache[cache_key] as Array[Dictionary]).duplicate(true)
	return []


## One pass over the kind's recipes fills every item type's squares.
## A positive deadline stops between recipes and resumes on the next call.
static func continue_slot_build(kind: String, level: int, deadline_usec: int) -> bool:
	var kind_key := _recipe_cache_key(kind, level)
	if bool(_slots_kind_ready.get(kind_key, false)):
		return true
	if _slot_build_key != kind_key:
		_slot_build_key = kind_key
		_slot_build_index = 0
		_slot_first_groups.clear()
		_slot_same_want.clear()
		_slot_grouped_ok.clear()
	var product_ids := _products_ref(kind, level)
	while _slot_build_index < product_ids.size():
		var product := product_ids[_slot_build_index]
		_slot_build_index += 1
		var type_key := type_id(kind, product)
		if not type_key.is_empty():
			var groups := _groups_ref(kind, product)
			if not _slot_first_groups.has(type_key):
				_slot_first_groups[type_key] = groups
				_slot_grouped_ok[type_key] = true
				var flags: Array[bool] = []
				for _i in groups.size():
					flags.append(true)
				_slot_same_want[type_key] = flags
			elif bool(_slot_grouped_ok[type_key]):
				var first: Array = _slot_first_groups[type_key]
				if groups.size() != first.size():
					_slot_grouped_ok[type_key] = false
				else:
					var flags: Array = _slot_same_want[type_key]
					for i in first.size():
						if _group_type(groups[i]) != _group_type(first[i]):
							_slot_grouped_ok[type_key] = false
							break
						if int(groups[i].get("count", 1)) != int(first[i].get("count", 1)):
							_slot_grouped_ok[type_key] = false
							break
						if str(groups[i].get("want", "")) != str(first[i].get("want", "")):
							flags[i] = false
					_slot_same_want[type_key] = flags
		if deadline_usec > 0 and Time.get_ticks_usec() >= deadline_usec:
			return false
	for type_key in _slot_first_groups:
		var cache_key := "%s|%s" % [kind_key, str(type_key)]
		if _slots_type_cache.has(cache_key):
			continue
		if not bool(_slot_grouped_ok[type_key]):
			var recipes: Array[String] = []
			for product in product_ids:
				if type_id(kind, product) == str(type_key):
					recipes.append(product)
			_slots_type_cache[cache_key] = _expanded_slots_for_type(kind, recipes)
			continue
		var first: Array = _slot_first_groups[type_key]
		var flags: Array = _slot_same_want[type_key]
		var out: Array[Dictionary] = []
		for i in first.size():
			var want := str(first[i].get("want", ""))
			var same := bool(flags[i])
			var slot_type := _group_type(first[i])
			var label := slot_label(want) if same else type_label(slot_type)
			out.append(_slot_entry(kind, slot_type, label, want if same else "", int(first[i].get("count", 1))))
		_slots_type_cache[cache_key] = out
	_slots_kind_ready[kind_key] = true
	_slot_build_key = ""
	_slot_build_index = 0
	_slot_first_groups.clear()
	_slot_same_want.clear()
	_slot_grouped_ok.clear()
	return true


static func _slots_from_recipes(kind: String, recipes: Array[String]) -> Array[Dictionary]:
	if recipes.is_empty():
		return []
	var first := _groups_ref(kind, str(recipes[0]))
	var grouped := true
	for recipe in recipes:
		var groups := _groups_ref(kind, recipe)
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
			var groups := _groups_ref(kind, recipe)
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
	var chosen := canonical_type(kind, str(board.get("item_type", "")), str(board.get("product", "")))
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
	var chosen := canonical_type(kind, str(board.get("item_type", "")), product)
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
	var cache_key := "%s|%s" % [kind, product]
	if _wants_cache.has(cache_key):
		return (_wants_cache[cache_key] as Array[String]).duplicate()
	var out: Array[String] = []
	if product.is_empty():
		return out
	if kind == "dry":
		var plant := WorkshopCatalog.plant_id_from_dried(product)
		if plant.is_empty() and WorkshopCatalog.is_plant(product):
			plant = product
		if not plant.is_empty():
			out.append(plant)
		_wants_cache[cache_key] = out
		return out.duplicate()
	if kind == "tincture":
		var plant := ""
		if DyeCatalog.is_dye_plant(product) or WorkshopCatalog.is_plant(product):
			plant = product
		else:
			plant = WorkshopCatalog.plant_id_from_tincture(product)
			if plant.is_empty():
				plant = DyeCatalog.cheapest_plant(DyeCatalog.color_of(product))
		if not plant.is_empty():
			out.append(WorkshopCatalog.dried_id(plant))
		_wants_cache[cache_key] = out
		return out.duplicate()
	if kind == "candle":
		for item_id in CandleCatalog.ingredients(product):
			out.append(item_id)
		_wants_cache[cache_key] = out
		return out.duplicate()
	var station := WorkshopStations.station(kind)
	if station != null:
		for item_id in station.ingredients(product):
			out.append(str(item_id))
	_wants_cache[cache_key] = out
	return out.duplicate()


static func type_of_want(want: String) -> String:
	if _want_type_cache.has(want):
		return str(_want_type_cache[want])
	var slot_type := "item"
	if want == "dye:candle":
		slot_type = "dye"
	elif want.begins_with("dye:") and not want.begins_with("dye_"):
		slot_type = "dye"
	elif DyeCatalog.is_dye(want):
		slot_type = "dye"
	elif WorkshopCatalog.is_plant(want):
		slot_type = "plant"
	elif WorkshopCatalog.is_dried(want):
		slot_type = "dried"
	elif not WorkshopCatalog.color_from_candle(want).is_empty():
		slot_type = "candle"
	elif want in MineCatalog.ORES:
		slot_type = "ore"
	elif IngotCatalog.is_ingot(want):
		slot_type = "ingot"
	elif ForageCatalog.is_mineral(want):
		slot_type = "stone"
	elif want == WorkshopCatalog.WAX_ID:
		slot_type = "wax"
	elif want == RanchCatalog.HONEY_ID:
		slot_type = "honey"
	elif want == RanchCatalog.EGG_ID:
		slot_type = "egg"
	elif want == RanchCatalog.MILK_ID:
		slot_type = "milk"
	elif SmudgeCatalog.is_smudge(want):
		slot_type = "incense"
	elif OilCatalog.is_oil(want):
		slot_type = "oil"
	elif JewelryCatalog.is_piece(want):
		slot_type = str(JewelryCatalog.parse(want).get("piece", "piece"))
	_want_type_cache[want] = slot_type
	return slot_type


static func type_label(slot_type: String) -> String:
	if slot_type == "tea:candle" or slot_type == "dye" or slot_type.begins_with("tea:"):
		return "Dye"
	match slot_type:
		"plant":
			return "Plant"
		"dried", "scent", "oil_scent", "dye_plant":
			return "Dried plant"
		"dye":
			return "Dye"
		"infused_oil":
			return "Infused oil"
		"tea":
			return "Dye"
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
	if slot_type == "tea:candle" or slot_type == "dye" or slot_type.begins_with("tea:"):
		return DyeCatalog.is_candle_dye(item_id)
	match slot_type:
		"plant":
			return WorkshopCatalog.is_plant(item_id)
		"dried":
			return WorkshopCatalog.is_dried(item_id)
		"scent":
			return SmudgeCatalog.is_scent_dried(item_id)
		"oil_scent":
			return OilCatalog.is_scent_dried(item_id)
		"tea", "dye":
			return DyeCatalog.is_candle_dye(item_id)
		"dye_plant":
			return DyeCatalog.is_dye_dried(item_id)
		"infused_oil":
			return OilCatalog.is_scent_oil(item_id)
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
	if want.begins_with("dye:") and not want.begins_with("dye_"):
		return DyeCatalog.is_candle_dye(item_id) and DyeCatalog.color_of(item_id) == want.substr(4)
	if want.begins_with("dye_"):
		return DyeCatalog.is_candle_dye(item_id) and DyeCatalog.color_of(item_id) == DyeCatalog.color_of(want)
	return item_id == want


## Recipe these squares make. A stored product counts only while the squares still match it.
## After a square changes or is cleared, the old product no longer holds the match.
static func match_board(kind: String, board: Dictionary) -> String:
	var fills: Array = board.get("fills", [])
	var product := str(board.get("product", ""))
	var item_type := canonical_type(kind, str(board.get("item_type", "")), product)
	var matched := match_product(kind, fills, product, item_type)
	if matched.is_empty() and not product.is_empty():
		matched = match_product(kind, fills, "", item_type)
	return matched


## Product made by these fills on `kind`, or "" when they match no recipe.
## `product` limits the match to the chosen product when it is set.
static func match_product(kind: String, fills: Array, product: String = "", item_type: String = "") -> String:
	var level := GameState.get_renown_level()
	item_type = canonical_type(kind, item_type, product)
	## Optional squares may stay empty. Other tables still need every square filled.
	if kind != "smudge" and kind != "oven" and kind != "candle" and kind != "smelt" and not _fills_complete(fills):
		return ""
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
	if kind == "smudge":
		return _smudge_fills_match(product, fills)
	if kind == "oven":
		return _oven_fills_match(product, fills)
	if kind == "tincture":
		return _dye_fills_match(product, fills)
	if kind == "smelt" and _is_settable_jewelry(product):
		return _jewelry_fills_match(product, fills)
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


## Ring and crown squares: the metal's ingots, then an optional stone.
static func _jewelry_slots(kind: String, product: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if kind != "smelt" or not _is_settable_jewelry(product):
		return out
	var info := JewelryCatalog.parse(product)
	var piece := str(info.get("piece", ""))
	var ingot := JewelryCatalog.ingot_for(str(info.get("metal", "")))
	out.append(_slot_entry(kind, "ingot", slot_label(ingot), ingot, int(JewelryCatalog.ORE_COST[piece])))
	var stone := _type_slot("stone", 1, true)
	out.append(stone)
	return out


static func _is_settable_jewelry(product: String) -> bool:
	var info := JewelryCatalog.parse(product)
	return not info.is_empty() and str(info.get("piece", "")) in JewelryCatalog.SETTABLE


## Empty stone makes the plain ring or crown. A stone makes that piece with the stone.
static func _jewelry_fills_match(product: String, fills: Array) -> bool:
	if not _is_settable_jewelry(product) or fills.is_empty():
		return false
	var info := JewelryCatalog.parse(product)
	var ingot := JewelryCatalog.ingot_for(str(info.get("metal", "")))
	if str(fills[0]) != ingot:
		return false
	var stone := str(fills[1]) if fills.size() > 1 else ""
	var want_stone := str(info.get("stone", ""))
	if want_stone.is_empty():
		return stone.is_empty()
	return stone == want_stone


## Old set boards stored the plain ring or crown plus the stone. Show the ingots instead.
static func _normalize_jewelry_fills(fills: Array) -> Array:
	if fills.size() < 2:
		return fills
	var piece_item := str(fills[0])
	var stone := str(fills[1])
	if not JewelryCatalog.is_piece(piece_item) or not ForageCatalog.is_mineral(stone):
		return fills
	var info := JewelryCatalog.parse(piece_item)
	if str(info.get("piece", "")) not in JewelryCatalog.SETTABLE:
		return fills
	return [JewelryCatalog.ingot_for(str(info.get("metal", ""))), stone]


## Wax is required. Dye and infused oil are optional and pick the candle.
static func _candle_fills_match(product: String, fills: Array) -> bool:
	if not CandleCatalog.is_recipe(product) or fills.is_empty():
		return false
	if str(fills[0]) != WorkshopCatalog.WAX_ID:
		return false
	var dye := str(fills[1]) if fills.size() > 1 else ""
	var oil := str(fills[2]) if fills.size() > 2 else ""
	var color := WorkshopCatalog.COLOR_WHITE
	if not dye.is_empty():
		if not DyeCatalog.is_candle_dye(dye):
			return false
		color = DyeCatalog.color_of(dye)
	var oil_id := ""
	if not oil.is_empty():
		if not OilCatalog.is_scent_oil(oil):
			return false
		oil_id = oil
	return CandleCatalog.id_for(color, oil_id) == product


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
	if fills.size() > slots.size():
		return fills
	var out: Array = []
	for i in slots.size():
		var filled := str(fills[i]) if i < fills.size() else ""
		if filled.is_empty() and bool(slots[i].get("optional", false)):
			continue
		var count := maxi(1, int(slots[i].get("count", 1)))
		for _n in count:
			out.append(filled)
	return out


## Old incense and oven boards used a shorter square list. Pad and collapse those
## fills onto the merged layout so a saved recipe still matches.
static func normalize_fills(kind: String, board: Dictionary, level: int) -> void:
	var fills: Array = board.get("fills", [])
	if fills.is_empty():
		return
	if kind == "smudge":
		board["fills"] = _normalize_smudge_fills(fills)
	elif kind == "oven":
		board["fills"] = _normalize_oven_fills(board, fills)
	elif kind == "candle":
		board["fills"] = _normalize_candle_fills(fills)
	elif kind == "smelt":
		board["fills"] = _normalize_jewelry_fills(fills)
	collapse_fills(kind, board, level)
	fills = board.get("fills", [])
	var slots := slots_shown(kind, board, level)
	if fills.is_empty() or slots.is_empty():
		return
	while fills.size() < slots.size():
		fills.append("")
	board["fills"] = fills


static func _normalize_candle_fills(fills: Array) -> Array:
	if fills.size() >= 3 and str(fills[0]) == WorkshopCatalog.WAX_ID and str(fills[1]) == WorkshopCatalog.WAX_ID:
		var dye := ""
		if fills.size() >= 4:
			dye = str(fills[3])
		return [WorkshopCatalog.WAX_ID, dye, ""]
	if fills.size() == 1:
		return [fills[0], "", ""]
	if fills.size() == 2:
		return [fills[0], fills[1], ""]
	return fills


static func _dye_fills_match(product: String, fills: Array) -> bool:
	if fills.is_empty():
		return false
	var plant := WorkshopCatalog.plant_id_from_dried(str(fills[0]))
	if not DyeCatalog.is_dye_plant(plant):
		return false
	var color := DyeCatalog.color_of(product)
	if color.is_empty() and WorkshopCatalog.is_plant(product):
		color = DyeCatalog.plant_color(product)
	return not color.is_empty() and DyeCatalog.plant_color(plant) == color


static func _normalize_smudge_fills(fills: Array) -> Array:
	if fills.size() == 7:
		return _collapse_counts(fills, [1, 3, 3])
	if fills.size() == 4 and str(fills[1]) == str(fills[2]) and str(fills[2]) == str(fills[3]):
		return [fills[0], fills[1], ""]
	if fills.size() == 2:
		return [fills[0], fills[1], ""]
	return fills


static func _normalize_oven_fills(board: Dictionary, fills: Array) -> Array:
	var family := canonical_type("oven", str(board.get("item_type", "")), str(board.get("product", "")))
	if family.is_empty() and not fills.is_empty():
		var first := str(fills[0])
		if first == WorkshopCatalog.dried_id(OvenCatalog.SUGAR_ID):
			family = "cake"
		elif fills.size() >= 2 and str(fills[1]) == RanchCatalog.MILK_ID:
			family = "pancakes"
		elif first == WorkshopCatalog.dried_id(OvenCatalog.WHEAT_ID):
			family = "bread"
	if family != "cake" or fills.size() < 4:
		return fills
	if str(fills[2]) != RanchCatalog.EGG_ID or str(fills[3]) != RanchCatalog.EGG_ID:
		return fills
	var collapsed: Array = [fills[0], fills[1], fills[2]]
	for i in range(4, fills.size()):
		collapsed.append(fills[i])
	return collapsed


static func _collapse_counts(fills: Array, counts: Array) -> Array:
	var collapsed: Array = []
	var at := 0
	for count in counts:
		var chosen := ""
		for _n in int(count):
			if at >= fills.size():
				break
			var filled := str(fills[at])
			at += 1
			if chosen.is_empty() and not filled.is_empty():
				chosen = filled
		collapsed.append(chosen)
	return collapsed


## Fills for a chosen recipe on the current square layout. Optional squares stay empty.
static func fills_for_recipe(kind: String, product: String) -> Array:
	var slots := slots_for(kind, product)
	var groups := grouped_wants(kind, product)
	var used: Array[bool] = []
	used.resize(groups.size())
	for i in groups.size():
		used[i] = false
	var fills: Array = []
	for slot in slots:
		var want := str(slot.get("want", ""))
		if not want.is_empty() and not want.begins_with("dye:"):
			fills.append(want)
			continue
		if want.begins_with("dye:"):
			fills.append("")
			continue
		var found := ""
		for i in groups.size():
			if used[i]:
				continue
			var group_want := str(groups[i].get("want", ""))
			if item_fits_slot(group_want, slot):
				found = group_want
				used[i] = true
				break
		fills.append(found)
	return fills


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


## Old saves stored the split type ids. Map those onto the merged type.
static func canonical_type(kind: String, item_type: String, product: String) -> String:
	if not product.is_empty():
		var from_product := type_id(kind, product)
		if not from_product.is_empty():
			return from_product
	if kind == "smudge" and (item_type == "incense" or item_type.begins_with("plant,dried")):
		return "incense"
	if kind == "candle" and (item_type == "candle" or item_type.begins_with("wax")):
		return "candle"
	if kind == "tincture" and (item_type == "dye" or item_type == "dried" or item_type.begins_with("dried")):
		return "dye"
	if kind == "oven":
		if item_type == "bread" or item_type.begins_with("dried,egg"):
			return "bread"
		if item_type == "cake" or item_type.begins_with("dried,milk,egg,egg"):
			return "cake"
		if item_type == "pancakes" or item_type.begins_with("dried,milk"):
			return "pancakes"
	if kind == "smelt":
		if item_type == "ring" or item_type == "ring,stone" or item_type == "ingot":
			return "ring"
		if item_type == "crown" or item_type == "crown,stone" or item_type == "ingot,ingot,ingot,ingot,ingot,ingot,ingot,ingot,ingot,ingot":
			return "crown"
	return item_type


## Squares for a merged type: required items, then optional extras with a dashed border.
static func _merged_slots(kind: String, type_key: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if kind == "candle" and type_key == "candle":
		out.append(_slot_entry(kind, "wax", slot_label(WorkshopCatalog.WAX_ID), WorkshopCatalog.WAX_ID, WorkshopCatalog.CANDLE_WAX))
		out.append(_type_slot("dye", 1, true))
		out.append(_type_slot("infused_oil", 1, true))
		return out
	if kind == "tincture" and type_key == "dye":
		out.append(_type_slot("dye_plant", WorkshopRecipes.TINCTURE_DRIED, false))
		return out
	if kind == "smelt" and (type_key == "ring" or type_key == "crown"):
		out.append(_type_slot("ingot", int(JewelryCatalog.ORE_COST[type_key]), false))
		out.append(_type_slot("stone", 1, true))
		return out
	if kind == "smudge" and type_key == "incense":
		out.append(_slot_entry(kind, "plant", slot_label(SmudgeCatalog.HEMP_ID), SmudgeCatalog.HEMP_ID, 1))
		out.append(_type_slot("scent", SmudgeCatalog.DRIED_COUNT, false))
		out.append(_type_slot("scent", SmudgeCatalog.DRIED_COUNT, true))
		return out
	if kind != "oven":
		return out
	var base: Array[Dictionary] = []
	var extras := 0
	if type_key == "bread":
		base = _oven_base("bread")
		extras = 3
	elif type_key == "pancakes":
		base = _oven_base("pancakes")
		extras = 2
	elif type_key == "cake":
		base = _oven_base("cake")
		extras = 3
	else:
		return out
	out.append_array(base)
	for _i in extras:
		out.append(_type_slot("dried", 1, true))
	return out


static func _oven_base(family: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if family == "bread":
		out.append(_slot_entry("oven", "dried", slot_label(WorkshopCatalog.dried_id(OvenCatalog.WHEAT_ID)), WorkshopCatalog.dried_id(OvenCatalog.WHEAT_ID), 1))
		out.append(_slot_entry("oven", "egg", slot_label(RanchCatalog.EGG_ID), RanchCatalog.EGG_ID, OvenCatalog.BREAD_EGGS))
	elif family == "pancakes":
		out.append(_slot_entry("oven", "dried", slot_label(WorkshopCatalog.dried_id(OvenCatalog.WHEAT_ID)), WorkshopCatalog.dried_id(OvenCatalog.WHEAT_ID), 1))
		out.append(_slot_entry("oven", "milk", slot_label(RanchCatalog.MILK_ID), RanchCatalog.MILK_ID, OvenCatalog.PANCAKE_MILK))
		out.append(_slot_entry("oven", "egg", slot_label(RanchCatalog.EGG_ID), RanchCatalog.EGG_ID, OvenCatalog.PANCAKE_EGGS))
	elif family == "cake":
		out.append(_slot_entry("oven", "dried", slot_label(WorkshopCatalog.dried_id(OvenCatalog.SUGAR_ID)), WorkshopCatalog.dried_id(OvenCatalog.SUGAR_ID), 1))
		out.append(_slot_entry("oven", "milk", slot_label(RanchCatalog.MILK_ID), RanchCatalog.MILK_ID, OvenCatalog.CAKE_MILK))
		out.append(_slot_entry("oven", "egg", slot_label(RanchCatalog.EGG_ID), RanchCatalog.EGG_ID, OvenCatalog.CAKE_EGGS))
	return out


static func _type_slot(slot_type: String, count: int, optional: bool) -> Dictionary:
	return {
		"type": slot_type,
		"label": type_label(slot_type),
		"want": "",
		"count": count,
		"optional": optional,
	}


## Hemp, one required scent, and an optional second scent. Empty optional is 1 scent.
static func _smudge_fills_match(product: String, fills: Array) -> bool:
	if not SmudgeCatalog.is_recipe(product) or fills.is_empty():
		return false
	if str(fills[0]) != SmudgeCatalog.HEMP_ID:
		return false
	if fills.size() < 2:
		return false
	var first := WorkshopCatalog.plant_id_from_dried(str(fills[1]))
	if not SmudgeCatalog.is_scent_plant(first):
		return false
	var second := ""
	if fills.size() >= 3 and not str(fills[2]).is_empty():
		second = WorkshopCatalog.plant_id_from_dried(str(fills[2]))
		if not SmudgeCatalog.is_scent_plant(second) or second == first:
			return false
	var plants := SmudgeCatalog.plants_of(product)
	if second.is_empty():
		return plants.size() == 1 and plants[0] == first
	if plants.size() != 2:
		return false
	return (first == plants[0] and second == plants[1]) or (first == plants[1] and second == plants[0])


## Base bake ingredients, then optional dried extras in any order.
static func _oven_fills_match(product: String, fills: Array) -> bool:
	if not OvenCatalog.is_baked(product):
		return false
	var family := type_id("oven", product)
	var base := _oven_base(family)
	if fills.size() < base.size():
		return false
	for i in base.size():
		if str(fills[i]) != str(base[i].get("want", "")):
			return false
	var chosen: Array[String] = []
	for i in range(base.size(), fills.size()):
		var filled := str(fills[i])
		if filled.is_empty():
			continue
		var plant := WorkshopCatalog.plant_id_from_dried(filled)
		if plant.is_empty() or plant in chosen:
			return false
		chosen.append(plant)
	var extras := OvenCatalog.extras_of(product)
	if chosen.size() != extras.size():
		return false
	for plant in extras:
		if plant not in chosen:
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
