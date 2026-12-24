class_name IngotCatalog
extends RefCounted
## Metal ingots. The smelting table melts one metal ore into that metal's
## ingot ("ingot_copper"). Marble is a mine rock, not a metal, so it has no
## ingot. An ingot sells for twice its ore. Icons are drawn here, tinted with
## the jewelry metal colors.

const PREFIX := "ingot_"
const MARKUP := 2
const SETUP_SECONDS := 3.0
const SMELT_SECONDS := 30.0
const PATTERN: Array[String] = [
	"................",
	"................",
	"................",
	"................",
	"....oooooooo....",
	"...ohmmmmmmho...",
	"..ohmmmmmmmmho..",
	"..ommmmmmmmmmo..",
	"..ommmmmmmmmmo..",
	"..oooooooooooo..",
	"...oooooooooo...",
	"................",
	"................",
	"................",
	"................",
	"................",
]

static var _icons: Dictionary = {}


static func id_for(metal: String) -> String:
	return PREFIX + metal


static func is_ingot(item_id: String) -> bool:
	return not metal_of(item_id).is_empty()


static func metal_of(item_id: String) -> String:
	if not item_id.begins_with(PREFIX):
		return ""
	var metal := item_id.substr(PREFIX.length())
	if metal in JewelryCatalog.metals():
		return metal
	return ""


static func ore_of(item_id: String) -> String:
	var metal := metal_of(item_id)
	if metal.is_empty():
		return ""
	return JewelryCatalog.ore_for(metal)


static func ids_for_ores(ores: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for metal in JewelryCatalog.metals():
		if JewelryCatalog.ore_for(metal) in ores:
			out.append(id_for(metal))
	return out


static func display_name(item_id: String) -> String:
	var metal := metal_of(item_id)
	if metal.is_empty():
		return item_id.capitalize()
	return "%s Ingot" % metal.capitalize()


static func sale(item_id: String) -> int:
	var ore := ore_of(item_id)
	if ore.is_empty():
		return 0
	return MineCatalog.ore_sale(ore) * MARKUP


static func make_item(item_id: String) -> ItemDefinition:
	if not is_ingot(item_id):
		return null
	var item := ItemDefinition.new()
	item.id = item_id
	item.display_name = display_name(item_id)
	item.icon = icon(item_id)
	item.tags = PackedStringArray(["ingot"])
	item.sale_cost = sale(item_id)
	return item


static func icon(item_id: String) -> Texture2D:
	if _icons.has(item_id):
		return _icons[item_id]
	var metal := metal_of(item_id)
	if metal.is_empty():
		return null
	var color: Color = JewelryCatalog.METAL_COLOR.get(metal, Color.GRAY)
	var colors := {
		"o": color.darkened(0.55),
		"m": color,
		"h": color.lightened(0.4),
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
