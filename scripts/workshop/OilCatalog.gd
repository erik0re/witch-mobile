class_name OilCatalog
extends RefCounted
## Elemental oils blended on the jar table. Each one takes fresh hemp (item
## id "wheat") and three dried herbs, and sells for twice those. The herbs
## not named by the recipe are lemongrass, rose, sage, cayenne, and lotus.
## Icons are drawn here, so there is no item file.

const HEMP_ID := "wheat"
const MARKUP := 2
const SETUP_SECONDS := 4.0
const SET_SECONDS := 30.0
## Cheap oils first, so the list grows as foraging does.
const IDS: Array[String] = [
	"oil_air", "oil_water", "oil_earth", "oil_fire", "oil_spirit",
]
const HERBS := {
	"oil_air": ["lavender", "peppermint", "lemongrass"],
	"oil_water": ["jasmine", "chamomile", "rose"],
	"oil_earth": ["sage", "patchouli", "rosemary"],
	"oil_fire": ["cinnamon", "clove", "cayenne"],
	"oil_spirit": ["frankincense", "myrrh", "lotus"],
}
const NAME := {
	"oil_air": "Air Oil",
	"oil_water": "Water Oil",
	"oil_earth": "Earth Oil",
	"oil_fire": "Fire Oil",
	"oil_spirit": "Spirit Oil",
}
const COLOR := {
	"oil_air": Color(0.92, 0.9, 0.62),
	"oil_water": Color(0.38, 0.58, 0.86),
	"oil_earth": Color(0.42, 0.48, 0.22),
	"oil_fire": Color(0.86, 0.32, 0.16),
	"oil_spirit": Color(0.58, 0.42, 0.78),
}
## 16×16 bottle. o glass, b oil.
const PATTERN: Array[String] = [
	"................",
	"................",
	".......oo.......",
	"......oooo......",
	"......obbo......",
	".....obbbbo.....",
	".....obbbbo.....",
	".....obbbbo.....",
	".....obbbbo.....",
	".....obbbbo.....",
	"......oooo......",
	"................",
	"................",
	"................",
	"................",
	"................",
]

static var _icons: Dictionary = {}


static func herbs_of(item_id: String) -> Array[String]:
	var out: Array[String] = []
	if not HERBS.has(item_id):
		return out
	var listed: Array = HERBS[item_id]
	for plant_id in listed:
		out.append(str(plant_id))
	return out


static func is_oil(item_id: String) -> bool:
	return HERBS.has(item_id)


static func ingredients(item_id: String) -> Array[String]:
	var herbs := herbs_of(item_id)
	if herbs.is_empty():
		return []
	var out: Array[String] = [HEMP_ID]
	for plant_id in herbs:
		out.append(WorkshopCatalog.dried_id(plant_id))
	return out


static func display_name(item_id: String) -> String:
	return str(NAME.get(item_id, ""))


static func sale(item_id: String) -> int:
	var herbs := herbs_of(item_id)
	if herbs.is_empty():
		return 0
	var total := ForageCatalog.plant_sale(HEMP_ID)
	for plant_id in herbs:
		total += WorkshopCatalog.dried_sale(plant_id)
	return total * MARKUP


static func make_item(item_id: String) -> ItemDefinition:
	if not is_oil(item_id):
		return null
	var item := ItemDefinition.new()
	item.id = item_id
	item.display_name = display_name(item_id)
	item.icon = icon(item_id)
	item.tags = PackedStringArray(["oil"])
	item.sale_cost = sale(item_id)
	return item


static func icon(item_id: String) -> Texture2D:
	if _icons.has(item_id):
		return _icons[item_id]
	if not is_oil(item_id):
		return null
	var body: Color = COLOR.get(item_id, Color.WHITE)
	var colors := {
		"o": body.darkened(0.55),
		"b": body,
	}
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in PATTERN.size():
		var row := PATTERN[y]
		for x in row.length():
			var key := row[x]
			if colors.has(key):
				img.set_pixel(x, y, colors[key])
	var tex := ImageTexture.create_from_image(img)
	_icons[item_id] = tex
	return tex
