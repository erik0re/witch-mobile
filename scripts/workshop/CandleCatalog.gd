class_name CandleCatalog
extends RefCounted
## Candles poured on the candle table. Plain and colored candles keep the old
## ids. A scent candle adds an infused oil: candle_white__lavender or
## candle_blue__lavender. Rainbow candles stay valid items, not recipes.

const SEP := "__"

static var _recipe_ids: Array[String] = []
static var _parsed: Dictionary = {}


static func recipe_ids() -> Array[String]:
	_ensure_recipes()
	return _recipe_ids.duplicate()


static func _ensure_recipes() -> void:
	if not _recipe_ids.is_empty():
		return
	for color in WorkshopCatalog.CRAFT_CANDLE_COLORS:
		_recipe_ids.append(WorkshopCatalog.candle_id(color))
	for plant in OilCatalog.scent_plants():
		for color in WorkshopCatalog.CRAFT_CANDLE_COLORS:
			_recipe_ids.append(scent_id(color, plant))


static func scent_id(color: String, plant_id: String) -> String:
	if not WorkshopCatalog.is_craft_candle_color(color) or plant_id.is_empty():
		return ""
	return "%s%s%s" % [WorkshopCatalog.candle_id(color), SEP, plant_id]


static func parse(item_id: String) -> Dictionary:
	if _parsed.has(item_id):
		return _parsed[item_id]
	var out := {}
	if item_id.begins_with("candle_"):
		var rest := item_id.substr("candle_".length())
		var color := rest
		var plant := ""
		var split := rest.find(SEP)
		if split >= 0:
			color = rest.substr(0, split)
			plant = rest.substr(split + SEP.length())
		if WorkshopCatalog.is_candle_color(color) and (plant.is_empty() or plant in OilCatalog.scent_plants()):
			out = {"color": color, "plant": plant}
	_parsed[item_id] = out
	return out


static func is_candle(item_id: String) -> bool:
	return not parse(item_id).is_empty()


static func is_recipe(item_id: String) -> bool:
	var info := parse(item_id)
	if info.is_empty():
		return false
	var color := str(info.get("color", ""))
	if not WorkshopCatalog.is_craft_candle_color(color):
		return false
	var plant := str(info.get("plant", ""))
	return plant.is_empty() or plant in OilCatalog.scent_plants()


static func color_of(item_id: String) -> String:
	return str(parse(item_id).get("color", ""))


static func oil_plant_of(item_id: String) -> String:
	return str(parse(item_id).get("plant", ""))


static func oil_of(item_id: String) -> String:
	var plant := oil_plant_of(item_id)
	if plant.is_empty():
		return ""
	return OilCatalog.id_for_plant(plant)


static func id_for(color: String, oil_id: String) -> String:
	if oil_id.is_empty():
		return WorkshopCatalog.candle_id(color)
	var plant := OilCatalog.scent_plant_of(oil_id)
	if plant.is_empty():
		return ""
	return scent_id(color, plant)


static func display_name(item_id: String) -> String:
	var info := parse(item_id)
	if info.is_empty():
		return ""
	var color := str(info.get("color", ""))
	var plant := str(info.get("plant", ""))
	var base := "Plain candle" if color == WorkshopCatalog.COLOR_WHITE else "%s Candle" % WorkshopCatalog.color_name(color)
	if plant.is_empty():
		return base
	var oil_name := OilCatalog.display_name(OilCatalog.id_for_plant(plant)).trim_suffix(" Oil")
	if color == WorkshopCatalog.COLOR_WHITE:
		return "%s Candle" % oil_name
	return "%s %s Candle" % [WorkshopCatalog.color_name(color), oil_name]


static func sale(item_id: String) -> int:
	var info := parse(item_id)
	if info.is_empty():
		return 0
	var color := str(info.get("color", ""))
	var total := WorkshopCatalog.candle_sale(color)
	var oil_id := oil_of(item_id)
	if oil_id.is_empty():
		return total
	## Unscented sale is already twice wax and dye. Add twice the oil.
	return total + OilCatalog.sale(oil_id) * WorkshopCatalog.CANDLE_MARKUP


static func ingredients(item_id: String) -> Array[String]:
	var out: Array[String] = []
	if not is_recipe(item_id):
		return out
	for _n in WorkshopCatalog.CANDLE_WAX:
		out.append(WorkshopCatalog.WAX_ID)
	var color := color_of(item_id)
	if color != WorkshopCatalog.COLOR_WHITE:
		out.append(DyeCatalog.id_for(color))
	var oil_id := oil_of(item_id)
	if not oil_id.is_empty():
		out.append(oil_id)
	return out


static func make_item(item_id: String) -> ItemDefinition:
	var plant := oil_plant_of(item_id)
	if plant.is_empty() or not is_candle(item_id):
		return null
	var item := ItemDefinition.new()
	item.id = item_id
	item.display_name = display_name(item_id)
	item.icon = icon(item_id)
	item.tags = PackedStringArray(["candle"])
	item.sale_cost = sale(item_id)
	return item


static func icon(item_id: String) -> Texture2D:
	var color := color_of(item_id)
	if color.is_empty():
		return null
	return ItemCatalog.get_icon(WorkshopCatalog.candle_id(color))
