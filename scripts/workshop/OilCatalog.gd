class_name OilCatalog
extends RefCounted
## Oils blended on the oil table. Plain oil takes ten fresh hemp plants
## (item id "wheat"). Each elemental infused oil takes one plain oil and that
## oil's three herbs. Each scented oil takes one plain oil and five of one
## dried scent plant. Both sell for twice those ingredients. Icons are drawn
## here, so there is no item file.

const HEMP_ID := "wheat"
const PLAIN_ID := "oil_plain"
const PLAIN_HEMP := 10
const SCENT_DRIED := 5
const MARKUP := 2
const SETUP_SECONDS := 4.0
const SET_SECONDS := 30.0
## Scent plants beyond the incense list. Each has a dried form.
const EXTRA_SCENTS: Array[String] = [
	"catnip", "garlic", "turmeric", "cayenne", "lantana", "hibiscus", "vervain",
]
## Plain oil, the elemental infused oils, then one scented oil per scent plant.
static var IDS: Array[String] = []
static var _scent_plants: Array[String] = []
const HERBS := {
	"oil_air": ["lavender", "peppermint", "lemongrass"],
	"oil_water": ["jasmine", "chamomile", "rose"],
	"oil_earth": ["sage", "patchouli", "rosemary"],
	"oil_fire": ["cinnamon", "clove", "cayenne"],
	"oil_spirit": ["frankincense", "myrrh", "lotus"],
}
const NAME := {
	"oil_plain": "Plain Oil",
	"oil_air": "Air Oil",
	"oil_water": "Water Oil",
	"oil_earth": "Earth Oil",
	"oil_fire": "Fire Oil",
	"oil_spirit": "Spirit Oil",
}
const COLOR := {
	"oil_plain": Color(0.86, 0.78, 0.42),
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


static func ids() -> Array[String]:
	_ensure_ids()
	return IDS.duplicate()


static func scent_plants() -> Array[String]:
	_ensure_ids()
	return _scent_plants.duplicate()


static func id_for_plant(plant_id: String) -> String:
	return "oil_%s" % plant_id


static func scent_plant_of(item_id: String) -> String:
	if not item_id.begins_with("oil_"):
		return ""
	var plant := item_id.substr(4)
	return plant if plant in scent_plants() else ""


static func is_scent_oil(item_id: String) -> bool:
	return not scent_plant_of(item_id).is_empty()


static func is_scent_dried(item_id: String) -> bool:
	return WorkshopCatalog.plant_id_from_dried(item_id) in scent_plants()


static func _ensure_ids() -> void:
	if not IDS.is_empty():
		return
	IDS = ["oil_plain", "oil_air", "oil_water", "oil_earth", "oil_fire", "oil_spirit"]
	for plant in ForageCatalog.HERBS:
		if plant in SmudgeCatalog.PLANTS or plant in EXTRA_SCENTS:
			_scent_plants.append(plant)
			IDS.append(id_for_plant(plant))


static func herbs_of(item_id: String) -> Array[String]:
	var out: Array[String] = []
	if not HERBS.has(item_id):
		return out
	var listed: Array = HERBS[item_id]
	for plant_id in listed:
		out.append(str(plant_id))
	return out


static func is_oil(item_id: String) -> bool:
	return item_id == PLAIN_ID or HERBS.has(item_id) or is_scent_oil(item_id)


static func ingredients(item_id: String) -> Array[String]:
	var out: Array[String] = []
	if item_id == PLAIN_ID:
		for _hemp in PLAIN_HEMP:
			out.append(HEMP_ID)
		return out
	var scent := scent_plant_of(item_id)
	if not scent.is_empty():
		out.append(PLAIN_ID)
		for _n in SCENT_DRIED:
			out.append(WorkshopCatalog.dried_id(scent))
		return out
	var herbs := herbs_of(item_id)
	if herbs.is_empty():
		return out
	out.append(PLAIN_ID)
	for plant_id in herbs:
		out.append(plant_id)
	return out


static func display_name(item_id: String) -> String:
	if NAME.has(item_id):
		return str(NAME[item_id])
	var plant := scent_plant_of(item_id)
	if plant.is_empty():
		return ""
	var herb_name := ItemCatalog.get_display_name(plant)
	## catnip.tres is labeled Wheat; the oil still uses the plant's name.
	if plant == "catnip":
		herb_name = "Catnip"
	return "%s Oil" % herb_name


static func sale(item_id: String) -> int:
	if item_id == PLAIN_ID:
		return ForageCatalog.plant_sale(HEMP_ID) * PLAIN_HEMP * MARKUP
	var scent := scent_plant_of(item_id)
	if not scent.is_empty():
		return (sale(PLAIN_ID) + WorkshopCatalog.dried_sale(scent) * SCENT_DRIED) * MARKUP
	var herbs := herbs_of(item_id)
	if herbs.is_empty():
		return 0
	var total := sale(PLAIN_ID)
	for plant_id in herbs:
		total += ForageCatalog.plant_sale(plant_id)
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
	var body: Color = COLOR.get(item_id, _scent_color(item_id))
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


static func _scent_color(item_id: String) -> Color:
	var plant := scent_plant_of(item_id)
	if plant.is_empty():
		return Color.WHITE
	if SmudgeCatalog.COLOR.has(plant):
		return SmudgeCatalog.COLOR[plant]
	var hue := float(ForageCatalog.HERBS.find(plant) % 12) / 12.0
	return Color.from_hsv(hue, 0.45, 0.82)
