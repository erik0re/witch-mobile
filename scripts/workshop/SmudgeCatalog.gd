class_name SmudgeCatalog
extends RefCounted
## Incense tied on the incense table. A 1 scent bundle takes fresh hemp
## (item id "wheat") and three of one dried plant from PLANTS. A 2 scent
## bundle takes hemp and three each of two different plants from that list.
## Item ids stay "smudge_<plant>" for 1 scent. A 2 scent id is
## "smudge_<plant>__<plant>" with the plants in PLANTS order. Dandelion
## incense is no longer a recipe, but "smudge_dandelion" stays a valid item
## for saves and jars. Combinations and icons are generated here.

const HEMP_ID := "wheat"
const MARKUP := 2
const DRIED_COUNT := 3
const SETUP_SECONDS := 3.0
const SET_SECONDS := 20.0
const LEGACY_PLANT := "dandelion"
## The 34 incense plants, in the same order as the forage list.
const PLANTS: Array[String] = [
	"lavender", "thyme", "basil", "peppermint", "lemon_balm", "lemongrass",
	"black_pepper", "ginger", "chamomile", "marjoram", "bay_leaf", "sage",
	"rosemary", "marigold", "eucalyptus", "honeysuckle", "jasmine", "rose",
	"yarrow", "elderflower", "bergamot", "lily_of_the_valley", "juniper",
	"clove", "cinnamon", "star_anise", "patchouli", "mugwort", "sweet_grass",
	"angelica", "frankincense", "myrrh", "rue", "lotus",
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
static var _pair_ids: Array[String] = []
static var _recipe_ids: Array[String] = []


static func id_for(plant_id: String) -> String:
	return "smudge_%s" % plant_id


static func pair_id(plant_a: String, plant_b: String) -> String:
	var ordered := _ordered_pair(plant_a, plant_b)
	if ordered.is_empty():
		return ""
	return "smudge_%s__%s" % [ordered[0], ordered[1]]


static func plant_of(item_id: String) -> String:
	var plants := plants_of(item_id)
	if plants.size() != 1:
		return ""
	return plants[0]


static func plants_of(item_id: String) -> Array[String]:
	var out: Array[String] = []
	if not item_id.begins_with("smudge_"):
		return out
	var rest := item_id.substr("smudge_".length())
	if rest.contains("__"):
		var parts := rest.split("__")
		if parts.size() != 2:
			return out
		var ordered := _ordered_pair(parts[0], parts[1])
		if ordered.is_empty() or parts[0] != ordered[0] or parts[1] != ordered[1]:
			return out
		out.append(ordered[0])
		out.append(ordered[1])
		return out
	if rest in PLANTS or rest == LEGACY_PLANT:
		out.append(rest)
	return out


static func is_smudge(item_id: String) -> bool:
	return not plants_of(item_id).is_empty()


static func is_recipe(item_id: String) -> bool:
	var plants := plants_of(item_id)
	if plants.is_empty():
		return false
	for plant in plants:
		if plant not in PLANTS:
			return false
	return true


static func is_scent_plant(plant_id: String) -> bool:
	return plant_id in PLANTS


static func is_scent_dried(item_id: String) -> bool:
	return is_scent_plant(WorkshopCatalog.plant_id_from_dried(item_id))


static func recipe_ids() -> Array[String]:
	_ensure_recipes()
	return _recipe_ids.duplicate()


static func pair_ids() -> Array[String]:
	_ensure_recipes()
	return _pair_ids.duplicate()


static func ingredients(item_id: String) -> Array[String]:
	var plants := plants_of(item_id)
	if plants.is_empty():
		return []
	var out: Array[String] = [HEMP_ID]
	var each := 1 if plants.size() == 1 and plants[0] == LEGACY_PLANT else DRIED_COUNT
	for plant in plants:
		var dried := WorkshopCatalog.dried_id(plant)
		for _n in each:
			out.append(dried)
	return out


static func display_name(item_id: String) -> String:
	var plants := plants_of(item_id)
	if plants.is_empty():
		return ""
	if plants.size() == 1:
		return "%s Incense" % ItemCatalog.get_display_name(plants[0])
	return "%s and %s Incense" % [
		ItemCatalog.get_display_name(plants[0]),
		ItemCatalog.get_display_name(plants[1]),
	]


static func sale(item_id: String) -> int:
	var plants := plants_of(item_id)
	if plants.is_empty():
		return 0
	var total := ForageCatalog.plant_sale(HEMP_ID)
	var each := 1 if plants.size() == 1 and plants[0] == LEGACY_PLANT else DRIED_COUNT
	for plant in plants:
		total += WorkshopCatalog.dried_sale(plant) * each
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
	var plants := plants_of(item_id)
	if plants.is_empty():
		return null
	var body := _plant_color(plants[0])
	if plants.size() > 1:
		body = body.lerp(_plant_color(plants[1]), 0.5)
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


static func _ordered_pair(plant_a: String, plant_b: String) -> Array[String]:
	var out: Array[String] = []
	if plant_a == plant_b or plant_a not in PLANTS or plant_b not in PLANTS:
		return out
	if PLANTS.find(plant_a) < PLANTS.find(plant_b):
		out.append(plant_a)
		out.append(plant_b)
	else:
		out.append(plant_b)
		out.append(plant_a)
	return out


static func _plant_color(plant_id: String) -> Color:
	if COLOR.has(plant_id):
		return COLOR[plant_id]
	var hue := float(absi(plant_id.hash()) % 360) / 360.0
	return Color.from_hsv(hue, 0.45, 0.78)


static func _ensure_recipes() -> void:
	if not _recipe_ids.is_empty():
		return
	for plant in PLANTS:
		_recipe_ids.append(id_for(plant))
	for i in PLANTS.size():
		for j in range(i + 1, PLANTS.size()):
			var recipe := pair_id(PLANTS[i], PLANTS[j])
			_pair_ids.append(recipe)
			_recipe_ids.append(recipe)
