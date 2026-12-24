class_name RuneCatalog
extends RefCounted
## Rune sets carved on the rune table. Each one takes five of one stone and
## sells for twice those. Icons are drawn here, tinted from the stone.

const MARKUP := 2
const STONE_COUNT := 5
const SETUP_SECONDS := 3.0
const SET_SECONDS := 20.0
## 16×16. Five tiles: o outline, s stone, r carved mark.
const PATTERN: Array[String] = [
	"................",
	"................",
	".ooo..ooo..ooo..",
	".oro..oro..oro..",
	".ooo..ooo..ooo..",
	"................",
	"....ooo..ooo....",
	"....oro..oro....",
	"....ooo..ooo....",
	"................",
	"................",
	"................",
	"................",
	"................",
	"................",
	"................",
]

static var _icons: Dictionary = {}


static func id_for(stone_id: String) -> String:
	return "rune_%s" % stone_id


static func stone_of(item_id: String) -> String:
	if not item_id.begins_with("rune_"):
		return ""
	var stone := item_id.substr("rune_".length())
	return stone if ForageCatalog.is_mineral(stone) else ""


static func is_rune(item_id: String) -> bool:
	return not stone_of(item_id).is_empty()


static func ingredients(item_id: String) -> Array[String]:
	var stone := stone_of(item_id)
	if stone.is_empty():
		return []
	var out: Array[String] = []
	for _i in STONE_COUNT:
		out.append(stone)
	return out


static func display_name(item_id: String) -> String:
	var stone := stone_of(item_id)
	if stone.is_empty():
		return ""
	return "%s Rune Set" % ItemCatalog.get_display_name(stone)


static func sale(item_id: String) -> int:
	var stone := stone_of(item_id)
	if stone.is_empty():
		return 0
	return ForageCatalog.mineral_sale(stone) * STONE_COUNT * MARKUP


static func make_item(item_id: String) -> ItemDefinition:
	if not is_rune(item_id):
		return null
	var item := ItemDefinition.new()
	item.id = item_id
	item.display_name = display_name(item_id)
	item.icon = icon(item_id)
	item.tags = PackedStringArray(["rune"])
	item.sale_cost = sale(item_id)
	return item


static func icon(item_id: String) -> Texture2D:
	if _icons.has(item_id):
		return _icons[item_id]
	if not is_rune(item_id):
		return null
	var body := JewelryCatalog.stone_color(stone_of(item_id))
	var colors := {
		"o": body.darkened(0.55),
		"s": body,
		"r": body.darkened(0.35),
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
