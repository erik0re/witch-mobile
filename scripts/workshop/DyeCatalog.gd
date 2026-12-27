class_name DyeCatalog
extends RefCounted
## Color dyes brewed on the dye table. Two dried plants of a dye plant make
## that plant's candle color. Several plants can make the same dye, and the
## bottle is the color itself, such as Blue Dye. Old plant teas stay valid
## items and count as the dye of that plant's old color.

const MARKUP := 2
## Plants that can dye one of the eleven candle colors. A plant left out
## cannot be brewed. Poultice plants stay on this list.
const PLANTS := {
	"yellow": ["wheat", "dandelion", "turmeric", "chamomile", "yarrow", "st_johns_wort"],
	"green": ["thyme", "basil", "peppermint", "nettle", "eucalyptus", "sweet_grass", "willow", "marjoram", "bay_leaf"],
	"blue": ["juniper", "wolfsbane"],
	"purple": ["lavender", "vervain", "foxglove"],
	"red": ["poppy", "poinsettia", "cayenne", "fly_agaric", "hibiscus"],
	"pink": ["rose", "echinacea", "lotus", "oleander"],
	"orange": ["ginger", "marigold", "bergamot", "lantana"],
	"brown": ["cinnamon", "clove", "star_anise", "mandrake", "garlic"],
	"black": ["nightshade", "belladonna", "patchouli", "black_pepper"],
	"gold": ["frankincense", "myrrh"],
	"silver": ["sage", "mugwort", "jasmine", "elderflower", "angelica"],
}
const DYE_COLORS: Array[String] = [
	"black", "blue", "green", "pink", "red", "purple",
	"gold", "orange", "yellow", "brown", "silver",
]
const BOTTLE := {
	"black": Color(0.16, 0.14, 0.16),
	"blue": Color(0.28, 0.42, 0.82),
	"green": Color(0.32, 0.62, 0.34),
	"pink": Color(0.9, 0.48, 0.62),
	"red": Color(0.78, 0.22, 0.24),
	"purple": Color(0.55, 0.32, 0.74),
	"gold": Color(0.86, 0.68, 0.22),
	"orange": Color(0.9, 0.5, 0.18),
	"yellow": Color(0.92, 0.82, 0.28),
	"brown": Color(0.52, 0.34, 0.2),
	"silver": Color(0.72, 0.74, 0.78),
}
## 16×16 bottle. o glass, b dye.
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

static var _plant_color: Dictionary = {}
static var _icons: Dictionary = {}
static var _ids: Array[String] = []


static func _ensure() -> void:
	if not _plant_color.is_empty():
		return
	for color in DYE_COLORS:
		_ids.append(id_for(color))
		var listed: Array = PLANTS.get(color, [])
		for plant_id in listed:
			_plant_color[str(plant_id)] = color


static func ids() -> Array[String]:
	_ensure()
	return _ids.duplicate()


static func id_for(color: String) -> String:
	return "dye_%s" % color


## Dye a brew of `plant_id` puts in the bag. A plant that no longer dyes
## keeps its saved tea, so an older brew still finishes.
static func output_id(plant_id: String) -> String:
	var color := plant_color(plant_id)
	if not color.is_empty():
		return id_for(color)
	if WorkshopCatalog.is_plant(plant_id):
		return WorkshopCatalog.tincture_id(plant_id)
	return ""


static func color_of(item_id: String) -> String:
	if item_id.begins_with("dye_"):
		var color := item_id.substr(4)
		return color if color in DYE_COLORS else ""
	var plant := WorkshopCatalog.plant_id_from_tincture(item_id)
	if plant.is_empty():
		return ""
	## Saved plant teas keep their old bottle color.
	return WorkshopCatalog.tincture_color(plant)


static func is_dye(item_id: String) -> bool:
	return not color_of(item_id).is_empty()


static func is_candle_dye(item_id: String) -> bool:
	var color := color_of(item_id)
	return color in DYE_COLORS


static func plant_color(plant_id: String) -> String:
	_ensure()
	return str(_plant_color.get(plant_id, ""))


static func is_dye_plant(plant_id: String) -> bool:
	return not plant_color(plant_id).is_empty()


static func is_dye_dried(item_id: String) -> bool:
	return is_dye_plant(WorkshopCatalog.plant_id_from_dried(item_id))


static func plants_of(color: String) -> Array[String]:
	var out: Array[String] = []
	var listed: Array = PLANTS.get(color, [])
	for plant_id in listed:
		out.append(str(plant_id))
	return out


static func cheapest_plant(color: String) -> String:
	var best := ""
	var best_index := 9999
	for plant_id in plants_of(color):
		var index := ForageCatalog.HERBS.find(plant_id)
		if index < 0 or index >= best_index:
			continue
		best_index = index
		best = plant_id
	return best


static func display_name(item_id: String) -> String:
	var color := color_of(item_id)
	if color.is_empty() or not item_id.begins_with("dye_"):
		return ""
	return "%s Dye" % WorkshopCatalog.color_name(color)


static func sale(item_id: String) -> int:
	var color := color_of(item_id)
	if color.is_empty():
		return 0
	var plant := cheapest_plant(color)
	if plant.is_empty():
		return 0
	return WorkshopCatalog.dried_sale(plant) * WorkshopRecipes.TINCTURE_DRIED * MARKUP


static func make_item(item_id: String) -> ItemDefinition:
	if not item_id.begins_with("dye_") or color_of(item_id).is_empty():
		return null
	var item := ItemDefinition.new()
	item.id = item_id
	item.display_name = display_name(item_id)
	item.icon = icon(item_id)
	item.tags = PackedStringArray(["dye"])
	item.sale_cost = sale(item_id)
	return item


static func icon(item_id: String) -> Texture2D:
	if _icons.has(item_id):
		return _icons[item_id]
	var color := color_of(item_id)
	if color.is_empty() or not item_id.begins_with("dye_"):
		return null
	var body: Color = BOTTLE.get(color, Color.WHITE)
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
