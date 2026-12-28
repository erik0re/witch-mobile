class_name PoulticeCatalog
extends RefCounted
## Herb poultices pressed on the jar table. The original is three dried herbs
## and honey. The other nine are two dried herbs, one tea, and honey. Each
## sells for twice those. Icons are drawn here, so there is no item file.

const ID := "poultice"
const MARKUP := 2
const SETUP_SECONDS := 4.0
const SET_SECONDS := 30.0
## Cheap first, so the list grows as foraging does.
const IDS: Array[String] = [
	"poultice_peppermint", "poultice_ginger", "poultice_sage", "poultice",
	"poultice_eucalyptus", "poultice_rose", "poultice_juniper", "poultice_mugwort",
	"poultice_frankincense", "poultice_mandrake",
]
const DRIED := {
	"poultice": ["lavender", "chamomile", "yarrow"],
	"poultice_peppermint": ["dandelion", "lavender"],
	"poultice_ginger": ["lemon_balm", "chamomile"],
	"poultice_sage": ["thyme", "rosemary"],
	"poultice_eucalyptus": ["bay_leaf", "nettle"],
	"poultice_rose": ["jasmine", "hibiscus"],
	"poultice_juniper": ["yarrow", "bergamot"],
	"poultice_mugwort": ["patchouli", "sweet_grass"],
	"poultice_frankincense": ["angelica", "myrrh"],
	"poultice_mandrake": ["wolfsbane", "lotus"],
}
## The tea in each poultice besides the original, which has none.
const TINCTURE := {
	"poultice_peppermint": "peppermint",
	"poultice_ginger": "ginger",
	"poultice_sage": "sage",
	"poultice_eucalyptus": "eucalyptus",
	"poultice_rose": "rose",
	"poultice_juniper": "juniper",
	"poultice_mugwort": "mugwort",
	"poultice_frankincense": "frankincense",
	"poultice_mandrake": "mandrake",
}
const STAIN := {
	"poultice": Color(0.45, 0.62, 0.32),
	"poultice_peppermint": Color(0.4, 0.78, 0.55),
	"poultice_ginger": Color(0.85, 0.55, 0.22),
	"poultice_sage": Color(0.62, 0.68, 0.52),
	"poultice_eucalyptus": Color(0.4, 0.74, 0.66),
	"poultice_rose": Color(0.9, 0.45, 0.58),
	"poultice_juniper": Color(0.25, 0.45, 0.48),
	"poultice_mugwort": Color(0.7, 0.72, 0.6),
	"poultice_frankincense": Color(0.78, 0.58, 0.28),
	"poultice_mandrake": Color(0.42, 0.22, 0.38),
}
## 16×16 folded cloth. o outline, h cloth, b herb stain.
const PATTERN: Array[String] = [
	"................",
	"................",
	"...oooooooooo...",
	"...ohhhhhhhho...",
	"...ohhbbbbhho...",
	"...ohbbbbbbho...",
	"...ohbbbbbbho...",
	"...ohhbbbbhho...",
	"...ohhhhhhhho...",
	"...oooooooooo...",
	"................",
	"................",
	"................",
	"................",
	"................",
	"................",
]

static var _icons: Dictionary = {}


static func is_poultice(item_id: String) -> bool:
	return DRIED.has(item_id)


static func dried_of(item_id: String) -> Array[String]:
	var out: Array[String] = []
	if not DRIED.has(item_id):
		return out
	var listed: Array = DRIED[item_id]
	for plant_id in listed:
		out.append(str(plant_id))
	return out


static func tincture_plant(item_id: String) -> String:
	return str(TINCTURE.get(item_id, ""))


## Every plant that has to be forageable before this poultice can be pressed.
static func plants_of(item_id: String) -> Array[String]:
	var out := dried_of(item_id)
	var tea_plant := tincture_plant(item_id)
	if not tea_plant.is_empty():
		out.append(tea_plant)
	return out


static func ingredients(item_id: String) -> Array[String]:
	if not is_poultice(item_id):
		return []
	var out: Array[String] = []
	for plant_id in dried_of(item_id):
		out.append(WorkshopCatalog.dried_id(plant_id))
	var tea_plant := tincture_plant(item_id)
	if not tea_plant.is_empty():
		out.append(DyeCatalog.id_for(DyeCatalog.plant_color(tea_plant)))
	out.append(RanchCatalog.HONEY_ID)
	return out


static func display_name(item_id: String) -> String:
	if item_id == ID:
		return "Herb Poultice"
	var tea_plant := tincture_plant(item_id)
	if tea_plant.is_empty():
		return ""
	return "%s Poultice" % ItemCatalog.get_display_name(tea_plant)


static func sale(item_id: String) -> int:
	if not is_poultice(item_id):
		return 0
	var total := WorkshopCatalog.honey_sale()
	for plant_id in dried_of(item_id):
		total += WorkshopCatalog.dried_sale(plant_id)
	var tea_plant := tincture_plant(item_id)
	if not tea_plant.is_empty():
		total += int(DyeCatalog.sale(DyeCatalog.id_for(DyeCatalog.plant_color(tea_plant))) / float(MARKUP))
	return total * MARKUP


static func make_item(item_id: String) -> ItemDefinition:
	if not is_poultice(item_id):
		return null
	var item := ItemDefinition.new()
	item.id = item_id
	item.display_name = display_name(item_id)
	item.icon = icon(item_id)
	item.tags = PackedStringArray(["poultice"])
	item.sale_cost = sale(item_id)
	return item


static func icon(item_id: String) -> Texture2D:
	if _icons.has(item_id):
		return _icons[item_id]
	if not is_poultice(item_id):
		return null
	var cloth := Color(0.93, 0.88, 0.74)
	var stain: Color = STAIN.get(item_id, Color(0.45, 0.62, 0.32))
	var colors := {
		"o": cloth.darkened(0.45),
		"h": cloth,
		"b": stain,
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
