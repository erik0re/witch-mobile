class_name BathCatalog
extends RefCounted
## Bath bombs pressed on the jar table. Each one takes one dried herb and one
## salt, and sells for twice those. Icons are drawn here, so there is no item file.

const SALT_ID := "salt"
const MARKUP := 2
const SETUP_SECONDS := 3.0
const SET_SECONDS := 20.0
## Common herbs first, so the list grows as foraging does.
const PLANTS: Array[String] = [
	"lavender", "peppermint", "lemon_balm", "chamomile", "rosemary",
	"eucalyptus", "jasmine", "rose", "hibiscus", "yarrow",
]
const COLOR := {
	"lavender": Color(0.62, 0.45, 0.82),
	"peppermint": Color(0.4, 0.78, 0.55),
	"lemon_balm": Color(0.95, 0.86, 0.35),
	"chamomile": Color(0.96, 0.88, 0.55),
	"rosemary": Color(0.28, 0.52, 0.32),
	"eucalyptus": Color(0.4, 0.74, 0.66),
	"jasmine": Color(0.96, 0.94, 0.82),
	"rose": Color(0.9, 0.45, 0.58),
	"hibiscus": Color(0.82, 0.22, 0.42),
	"yarrow": Color(0.92, 0.7, 0.32),
}
## 16×16. o outline, b body, h shine, f fizz.
const PATTERN: Array[String] = [
	"................",
	"......oooo......",
	"....oobbbboo....",
	"...oobbbbbbo....",
	"...obhhbbbbo....",
	"..obbhfbbbbbo...",
	"..obhhfbbbbbo...",
	"..obbbbbbbbbo...",
	"...obbbbbbbo....",
	"...obbbbbbbo....",
	"....obbbbbo.....",
	"....oobbbbo.....",
	"......oooo......",
	"................",
	"................",
	"................",
]

static var _icons: Dictionary = {}


static func id_for(plant_id: String) -> String:
	return "bath_%s" % plant_id


static func plant_of(item_id: String) -> String:
	if not item_id.begins_with("bath_"):
		return ""
	var plant := item_id.substr("bath_".length())
	return plant if plant in PLANTS else ""


static func is_bath(item_id: String) -> bool:
	return not plant_of(item_id).is_empty()


static func ingredients(item_id: String) -> Array[String]:
	var plant := plant_of(item_id)
	if plant.is_empty():
		return []
	return [WorkshopCatalog.dried_id(plant), SALT_ID]


static func display_name(item_id: String) -> String:
	var plant := plant_of(item_id)
	if plant.is_empty():
		return ""
	return "%s Bath Bomb" % ItemCatalog.get_display_name(plant)


static func sale(item_id: String) -> int:
	var plant := plant_of(item_id)
	if plant.is_empty():
		return 0
	var total := WorkshopCatalog.dried_sale(plant) + ForageCatalog.mineral_sale(SALT_ID)
	return total * MARKUP


static func make_item(item_id: String) -> ItemDefinition:
	if not is_bath(item_id):
		return null
	var item := ItemDefinition.new()
	item.id = item_id
	item.display_name = display_name(item_id)
	item.icon = icon(item_id)
	item.tags = PackedStringArray(["bath"])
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
		"h": body.lightened(0.4),
		"f": Color(0.96, 0.96, 0.9),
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
