class_name SmudgeCatalog
extends RefCounted
## Incense tied on the incense table. Each one takes fresh hemp (item id
## "wheat") and one dried herb, and sells for twice those. Item ids stay
## "smudge_<plant>". The five herbs beyond the usual list (dandelion, ginger,
## eucalyptus, juniper, frankincense) sit in the price gaps. Icons are drawn here.

const HEMP_ID := "wheat"
const MARKUP := 2
const SETUP_SECONDS := 3.0
const SET_SECONDS := 20.0
## Common herbs first, so the list grows as foraging does.
const PLANTS: Array[String] = [
	"dandelion", "lavender", "ginger", "bay_leaf", "sage",
	"rosemary", "eucalyptus", "rose", "juniper", "mugwort", "sweet_grass",
	"frankincense",
]
const COLOR := {
	"dandelion": Color(0.95, 0.82, 0.2),
	"lavender": Color(0.62, 0.45, 0.82),
	"ginger": Color(0.85, 0.55, 0.22),
	"bay_leaf": Color(0.22, 0.48, 0.28),
	"sage": Color(0.62, 0.68, 0.52),
	"rosemary": Color(0.28, 0.52, 0.32),
	"eucalyptus": Color(0.4, 0.74, 0.66),
	"rose": Color(0.9, 0.45, 0.58),
	"juniper": Color(0.25, 0.45, 0.48),
	"mugwort": Color(0.7, 0.72, 0.6),
	"sweet_grass": Color(0.82, 0.78, 0.42),
	"frankincense": Color(0.78, 0.58, 0.28),
}
## 16×16 bundle. o outline, b herbs, w twine.
const PATTERN: Array[String] = [
	"................",
	"................",
	".....o....o.....",
	"....obbbbbbo....",
	"....obbbbbbo....",
	"....owwwwwwo....",
	"....owwwwwwo....",
	"....obbbbbbo....",
	"....obbbbbbo....",
	"....obbbbbbo....",
	".....oooooo.....",
	"................",
	"................",
	"................",
	"................",
	"................",
]

static var _icons: Dictionary = {}


static func id_for(plant_id: String) -> String:
	return "smudge_%s" % plant_id


static func plant_of(item_id: String) -> String:
	if not item_id.begins_with("smudge_"):
		return ""
	var plant := item_id.substr("smudge_".length())
	return plant if plant in PLANTS else ""


static func is_smudge(item_id: String) -> bool:
	return not plant_of(item_id).is_empty()


static func ingredients(item_id: String) -> Array[String]:
	var plant := plant_of(item_id)
	if plant.is_empty():
		return []
	return [HEMP_ID, WorkshopCatalog.dried_id(plant)]


static func display_name(item_id: String) -> String:
	var plant := plant_of(item_id)
	if plant.is_empty():
		return ""
	return "%s Incense" % ItemCatalog.get_display_name(plant)


static func sale(item_id: String) -> int:
	var plant := plant_of(item_id)
	if plant.is_empty():
		return 0
	var total := ForageCatalog.plant_sale(HEMP_ID) + WorkshopCatalog.dried_sale(plant)
	return total * MARKUP


static func make_item(item_id: String) -> ItemDefinition:
	if not is_smudge(item_id):
		return null
	var item := ItemDefinition.new()
	item.id = item_id
	item.display_name = display_name(item_id)
	item.icon = icon(item_id)
	item.tags = PackedStringArray(["smudge"])
	item.sale_cost = sale(item_id)
	return item


static func icon(item_id: String) -> Texture2D:
	if _icons.has(item_id):
		return _icons[item_id]
	var plant := plant_of(item_id)
	if plant.is_empty():
		return null
	var body: Color = COLOR.get(plant, Color.WHITE)
	var colors := {
		"o": body.darkened(0.55),
		"b": body,
		"w": Color(0.72, 0.55, 0.28),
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
