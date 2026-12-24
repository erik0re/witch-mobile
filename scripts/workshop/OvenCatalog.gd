class_name OvenCatalog
extends RefCounted
## Breads, pancakes, and cakes baked on the oven table. Plain bread is an egg
## and dried wheat. Plain pancakes are dried wheat, milk, and an egg. Plain
## cake is dried sugar cane, milk, and two eggs. Each magic recipe adds two or
## three dried spices or herbs. Each sells for twice those. Wheat and sugar
## cane keep the old plant ids catnip and poinsettia. Icons are drawn here, so
## there is no item file.

const WHEAT_ID := "catnip"
const SUGAR_ID := "poinsettia"
const MARKUP := 2
const SETUP_SECONDS := 4.0
const BAKE_SECONDS := 30.0
const PANCAKE_MILK := 1
const PANCAKE_EGGS := 1
const BREAD_EGGS := 1
const CAKE_MILK := 1
const CAKE_EGGS := 2

const PANCAKE_IDS: Array[String] = [
	"pancake", "pancake_berry", "pancake_lemon", "pancake_spice", "pancake_herb",
	"pancake_blossom", "pancake_mint", "pancake_ginger", "pancake_lavender",
	"pancake_pepper", "pancake_orange",
]
const BREAD_IDS: Array[String] = [
	"bread", "bread_pepper", "bread_herb", "bread_cinnamon", "bread_ginger",
	"bread_sage", "bread_fire", "bread_anise", "bread_marjoram", "bread_golden",
	"bread_hearth",
]
const CAKE_IDS: Array[String] = [
	"cake", "cake_rose", "cake_lavender", "cake_lemon", "cake_mint",
	"cake_spice", "cake_blossom", "cake_berry", "cake_orange", "cake_moon",
	"cake_honey",
]
## Extra dried plants in each magic loaf or cake. Plain ones have none.
const EXTRAS := {
	"pancake_berry": ["hibiscus", "rose"],
	"pancake_lemon": ["lemon_balm", "lemongrass"],
	"pancake_spice": ["cinnamon", "clove"],
	"pancake_herb": ["thyme", "basil"],
	"pancake_blossom": ["honeysuckle", "chamomile"],
	"pancake_mint": ["peppermint", "lemon_balm"],
	"pancake_ginger": ["ginger", "cinnamon"],
	"pancake_lavender": ["lavender", "chamomile"],
	"pancake_pepper": ["black_pepper", "garlic"],
	"pancake_orange": ["marigold", "bergamot"],
	"bread_pepper": ["black_pepper", "garlic"],
	"bread_herb": ["thyme", "basil", "rosemary"],
	"bread_cinnamon": ["cinnamon", "clove"],
	"bread_ginger": ["ginger", "turmeric"],
	"bread_sage": ["sage", "bay_leaf"],
	"bread_fire": ["cayenne", "black_pepper", "garlic"],
	"bread_anise": ["star_anise", "cinnamon", "clove"],
	"bread_marjoram": ["marjoram", "thyme"],
	"bread_golden": ["turmeric", "ginger", "black_pepper"],
	"bread_hearth": ["rosemary", "garlic", "sage"],
	"cake_rose": ["rose", "hibiscus"],
	"cake_lavender": ["lavender", "chamomile"],
	"cake_lemon": ["lemon_balm", "lemongrass"],
	"cake_mint": ["peppermint", "lemon_balm"],
	"cake_spice": ["cinnamon", "clove", "ginger"],
	"cake_blossom": ["honeysuckle", "elderflower"],
	"cake_berry": ["hibiscus", "rose", "elderflower"],
	"cake_orange": ["marigold", "bergamot"],
	"cake_moon": ["jasmine", "chamomile"],
	"cake_honey": ["chamomile", "honeysuckle", "lemon_balm"],
}
const NAMES := {
	"pancake": "Pancakes",
	"pancake_berry": "Berry Pancakes",
	"pancake_lemon": "Lemon Pancakes",
	"pancake_spice": "Spice Pancakes",
	"pancake_herb": "Herb Pancakes",
	"pancake_blossom": "Blossom Pancakes",
	"pancake_mint": "Mint Pancakes",
	"pancake_ginger": "Ginger Pancakes",
	"pancake_lavender": "Lavender Pancakes",
	"pancake_pepper": "Pepper Pancakes",
	"pancake_orange": "Orange Pancakes",
	"bread": "Bread",
	"bread_pepper": "Pepper Bread",
	"bread_herb": "Herb Bread",
	"bread_cinnamon": "Cinnamon Bread",
	"bread_ginger": "Ginger Bread",
	"bread_sage": "Sage Bread",
	"bread_fire": "Fire Bread",
	"bread_anise": "Anise Bread",
	"bread_marjoram": "Marjoram Bread",
	"bread_golden": "Golden Bread",
	"bread_hearth": "Hearth Bread",
	"cake": "Cake",
	"cake_rose": "Rose Cake",
	"cake_lavender": "Lavender Cake",
	"cake_lemon": "Lemon Cake",
	"cake_mint": "Mint Cake",
	"cake_spice": "Spice Cake",
	"cake_blossom": "Blossom Cake",
	"cake_berry": "Berry Cake",
	"cake_orange": "Orange Cake",
	"cake_moon": "Moon Cake",
	"cake_honey": "Honey Cake",
}
const TINT := {
	"pancake": Color(0.9, 0.72, 0.36),
	"pancake_berry": Color(0.78, 0.32, 0.42),
	"pancake_lemon": Color(0.94, 0.86, 0.4),
	"pancake_spice": Color(0.78, 0.5, 0.28),
	"pancake_herb": Color(0.55, 0.68, 0.32),
	"pancake_blossom": Color(0.95, 0.78, 0.55),
	"pancake_mint": Color(0.55, 0.82, 0.62),
	"pancake_ginger": Color(0.84, 0.58, 0.24),
	"pancake_lavender": Color(0.72, 0.58, 0.86),
	"pancake_pepper": Color(0.62, 0.48, 0.28),
	"pancake_orange": Color(0.94, 0.62, 0.28),
	"bread": Color(0.86, 0.66, 0.32),
	"bread_pepper": Color(0.62, 0.48, 0.28),
	"bread_herb": Color(0.55, 0.68, 0.32),
	"bread_cinnamon": Color(0.72, 0.42, 0.22),
	"bread_ginger": Color(0.84, 0.58, 0.24),
	"bread_sage": Color(0.58, 0.64, 0.4),
	"bread_fire": Color(0.78, 0.32, 0.18),
	"bread_anise": Color(0.7, 0.52, 0.3),
	"bread_marjoram": Color(0.64, 0.7, 0.36),
	"bread_golden": Color(0.9, 0.7, 0.22),
	"bread_hearth": Color(0.68, 0.46, 0.26),
	"cake": Color(0.96, 0.9, 0.78),
	"cake_rose": Color(0.92, 0.55, 0.64),
	"cake_lavender": Color(0.72, 0.58, 0.86),
	"cake_lemon": Color(0.94, 0.86, 0.4),
	"cake_mint": Color(0.55, 0.82, 0.62),
	"cake_spice": Color(0.78, 0.5, 0.28),
	"cake_blossom": Color(0.95, 0.78, 0.55),
	"cake_berry": Color(0.78, 0.32, 0.42),
	"cake_orange": Color(0.94, 0.62, 0.28),
	"cake_moon": Color(0.86, 0.86, 0.92),
	"cake_honey": Color(0.92, 0.74, 0.32),
}

static var _icons: Dictionary = {}


static func is_pancake(item_id: String) -> bool:
	return item_id in PANCAKE_IDS


static func is_bread(item_id: String) -> bool:
	return item_id in BREAD_IDS


static func is_cake(item_id: String) -> bool:
	return item_id in CAKE_IDS


static func is_baked(item_id: String) -> bool:
	return is_pancake(item_id) or is_bread(item_id) or is_cake(item_id)


static func extras_of(item_id: String) -> Array[String]:
	var out: Array[String] = []
	if not EXTRAS.has(item_id):
		return out
	var listed: Array = EXTRAS[item_id]
	for plant_id in listed:
		out.append(str(plant_id))
	return out


## Every plant that has to be forageable before this bake can be made.
static func plants_of(item_id: String) -> Array[String]:
	var out: Array[String] = []
	if is_pancake(item_id) or is_bread(item_id):
		out.append(WHEAT_ID)
	elif is_cake(item_id):
		out.append(SUGAR_ID)
	else:
		return out
	out.append_array(extras_of(item_id))
	return out


static func ingredients(item_id: String) -> Array[String]:
	var out: Array[String] = []
	if not is_baked(item_id):
		return out
	if is_bread(item_id):
		out.append(WorkshopCatalog.dried_id(WHEAT_ID))
		for _egg in BREAD_EGGS:
			out.append(RanchCatalog.EGG_ID)
	elif is_pancake(item_id):
		out.append(WorkshopCatalog.dried_id(WHEAT_ID))
		for _milk in PANCAKE_MILK:
			out.append(RanchCatalog.MILK_ID)
		for _egg in PANCAKE_EGGS:
			out.append(RanchCatalog.EGG_ID)
	else:
		out.append(WorkshopCatalog.dried_id(SUGAR_ID))
		for _milk in CAKE_MILK:
			out.append(RanchCatalog.MILK_ID)
		for _egg in CAKE_EGGS:
			out.append(RanchCatalog.EGG_ID)
	for plant_id in extras_of(item_id):
		out.append(WorkshopCatalog.dried_id(plant_id))
	return out


static func display_name(item_id: String) -> String:
	return str(NAMES.get(item_id, ""))


static func sale(item_id: String) -> int:
	if not is_baked(item_id):
		return 0
	var total := 0
	for item in ingredients(item_id):
		var def := ItemCatalog.get_item(item)
		if def != null:
			total += def.sale_cost
	return total * MARKUP


static func make_item(item_id: String) -> ItemDefinition:
	if not is_baked(item_id):
		return null
	var item := ItemDefinition.new()
	item.id = item_id
	item.display_name = display_name(item_id)
	item.icon = icon(item_id)
	var tag := "cake"
	if is_pancake(item_id):
		tag = "pancake"
	elif is_bread(item_id):
		tag = "bread"
	item.tags = PackedStringArray([tag])
	item.sale_cost = sale(item_id)
	return item


static func icon(item_id: String) -> Texture2D:
	if _icons.has(item_id):
		return _icons[item_id]
	if not is_baked(item_id):
		return null
	var tint: Color = TINT.get(item_id, Color(0.86, 0.66, 0.32))
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	if is_pancake(item_id):
		_paint_pancake(img, tint)
	elif is_bread(item_id):
		_paint_bread(img, tint)
	else:
		_paint_cake(img, tint)
	var tex := ImageTexture.create_from_image(img)
	_icons[item_id] = tex
	return tex


static func _paint_pancake(img: Image, tint: Color) -> void:
	var edge := tint.darkened(0.3)
	var top := tint.lightened(0.16)
	for y in range(4, 13):
		for x in range(2, 14):
			var rim := y == 4 or y == 12 or x == 2 or x == 13
			img.set_pixel(x, y, edge if rim else tint)
	for x in range(4, 12):
		img.set_pixel(x, 6, top)
		img.set_pixel(x, 9, edge)


static func _paint_bread(img: Image, tint: Color) -> void:
	var crust := tint.darkened(0.35)
	var crumb := tint.lightened(0.18)
	for y in range(5, 13):
		for x in range(2, 14):
			var edge := y == 5 or y == 12 or x == 2 or x == 13
			img.set_pixel(x, y, crust if edge else tint)
	for x in range(4, 12):
		img.set_pixel(x, 4, crust)
		img.set_pixel(x, 6, crumb)
	img.set_pixel(5, 8, crust)
	img.set_pixel(8, 9, crust)
	img.set_pixel(11, 8, crust)


static func _paint_cake(img: Image, tint: Color) -> void:
	var sponge := Color(0.93, 0.78, 0.48)
	var crust := sponge.darkened(0.35)
	var frost := tint
	var frost_d := tint.darkened(0.25)
	for y in range(8, 14):
		for x in range(3, 13):
			var edge := y == 13 or x == 3 or x == 12
			img.set_pixel(x, y, crust if edge else sponge)
	for y in range(5, 9):
		for x in range(3, 13):
			var edge := y == 5 or x == 3 or x == 12
			img.set_pixel(x, y, frost_d if edge else frost)
	img.set_pixel(8, 3, frost_d)
	img.set_pixel(8, 4, frost)
