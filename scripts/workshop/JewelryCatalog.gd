class_name JewelryCatalog
extends RefCounted
## Rings, necklaces, and crowns. The smelting table melts ORE_COST ores of one
## metal into a piece ("ring_gold"). The jar table sets one stone into a piece
## ("ring_gold__ruby"). These items are built in code (ItemCatalog asks here),
## with icons drawn from PATTERNS in the metal's and stone's colors.
##
## A piece sells for twice its ore. A set piece sells for twice the piece and stone.

const PIECES: Array[String] = ["ring", "necklace", "crown"]
const PIECE_NAMES := {"ring": "Ring", "necklace": "Necklace", "crown": "Crown"}
const ORE_COST := {"ring": 1, "necklace": 2, "crown": 3}
const SET_SEPARATOR := "__"
## Mined "ores" that aren't metal.
const NOT_METAL: Array[String] = ["ore_marble"]
const SMELT_SETUP_SECONDS := 3.0
## A ring smelts in 30 s; each extra ore adds SMELT_SECONDS_PER_ORE.
const SMELT_BASE_SECONDS := 15.0
const SMELT_SECONDS_PER_ORE := 15.0
const SET_SETUP_SECONDS := 3.0
const SET_SECONDS := 30.0
const MARKUP := 2
const METAL_COLOR := {
	"aluminum": Color(0.78, 0.8, 0.84),
	"tin": Color(0.66, 0.68, 0.7),
	"zinc": Color(0.6, 0.67, 0.73),
	"iron": Color(0.48, 0.49, 0.53),
	"copper": Color(0.84, 0.47, 0.27),
	"bronze": Color(0.74, 0.52, 0.26),
	"brass": Color(0.86, 0.72, 0.32),
	"silver": Color(0.86, 0.88, 0.93),
	"cobalt": Color(0.32, 0.45, 0.82),
	"gold": Color(0.98, 0.8, 0.26),
	"platinum": Color(0.9, 0.91, 0.87),
	"white_gold": Color(0.96, 0.93, 0.8),
	"orichalcum": Color(0.93, 0.57, 0.32),
	"mythril": Color(0.62, 0.86, 0.96),
	"adamantite": Color(0.42, 0.3, 0.55),
}
## 16×16 art. o outline, m metal, h shine, g stone, G stone shine. A plain piece
## fills g and G with darker and plain metal.
const PATTERNS := {
	"ring": [
		"................",
		"................",
		"......oooo......",
		".....oggGgo.....",
		".....oggggo.....",
		"......oooo......",
		".....ohmmho.....",
		"....ohoooomo....",
		"...oho....omo...",
		"...omo....omo...",
		"...omo....omo...",
		"...omo....omo...",
		"....omo..omo....",
		".....ommmmo.....",
		"......oooo......",
		"................",
	],
	"necklace": [
		".oo..........oo.",
		".omo........omo.",
		"..omo......omo..",
		"..omo......omo..",
		"...omo....omo...",
		"...omo....omo...",
		"....omo..omo....",
		".....omoomo.....",
		"......ommo......",
		"......oooo......",
		".....oggGgo.....",
		".....oggggo.....",
		".....oggggo.....",
		"......oggo......",
		".......oo.......",
		"................",
	],
	"crown": [
		"................",
		"................",
		"................",
		".o.....oo.....o.",
		"oho...ohho...oho",
		"omo...ommo...omo",
		"ommo.ommmmo.ommo",
		"ommmoommmmoommmo",
		"ommmmmmmmmmmmmmo",
		"omhhhhhhhhhhhhmo",
		"omggmmmggmmmggmo",
		"omgGmmmgGmmmgGmo",
		"ommmmmmmmmmmmmmo",
		"oooooooooooooooo",
		"................",
		"................",
	],
}

static var _icons: Dictionary = {}
static var _stone_colors: Dictionary = {}


## Metal names ("gold", "white_gold"), common to rare.
static func metals() -> Array[String]:
	var out: Array[String] = []
	for ore_id in MineCatalog.ORES:
		if ore_id not in NOT_METAL:
			out.append(ore_id.trim_prefix("ore_"))
	return out


static func ore_for(metal: String) -> String:
	return "ore_%s" % metal


static func piece_id(piece: String, metal: String) -> String:
	return "%s_%s" % [piece, metal]


static func set_id(piece_item: String, stone: String) -> String:
	return "%s%s%s" % [piece_item, SET_SEPARATOR, stone]


## {"piece", "metal", "stone"} ("stone" is "" for a plain piece), or {} if
## `item_id` isn't jewelry.
static func parse(item_id: String) -> Dictionary:
	var parts := item_id.split(SET_SEPARATOR)
	if parts.size() > 2:
		return {}
	var stone := parts[1] if parts.size() == 2 else ""
	if not stone.is_empty() and not ForageCatalog.is_mineral(stone):
		return {}
	var base := parts[0]
	for piece in PIECES:
		if not base.begins_with(piece + "_"):
			continue
		var metal := base.substr(piece.length() + 1)
		if metal in metals():
			return {"piece": piece, "metal": metal, "stone": stone}
	return {}


static func is_jewelry(item_id: String) -> bool:
	return not parse(item_id).is_empty()


static func is_piece(item_id: String) -> bool:
	var info := parse(item_id)
	return not info.is_empty() and str(info.stone).is_empty()


static func is_set(item_id: String) -> bool:
	var info := parse(item_id)
	return not info.is_empty() and not str(info.stone).is_empty()


static func display_name(item_id: String) -> String:
	var info := parse(item_id)
	if info.is_empty():
		return item_id.capitalize()
	var name := "%s %s" % [str(info.metal).capitalize(), PIECE_NAMES[info.piece]]
	if str(info.stone).is_empty():
		return name
	return "%s with %s" % [name, ItemCatalog.get_display_name(str(info.stone))]


static func smelt_ingredients(item_id: String) -> Array[String]:
	var out: Array[String] = []
	if not is_piece(item_id):
		return out
	var info := parse(item_id)
	for i in int(ORE_COST[info.piece]):
		out.append(ore_for(str(info.metal)))
	return out


static func smelt_seconds(item_id: String) -> float:
	var info := parse(item_id)
	if info.is_empty():
		return SMELT_BASE_SECONDS
	return SMELT_BASE_SECONDS + SMELT_SECONDS_PER_ORE * float(ORE_COST[info.piece])


## A plain piece and the stone that goes into it.
static func set_ingredients(item_id: String) -> Array[String]:
	var out: Array[String] = []
	if not is_set(item_id):
		return out
	var info := parse(item_id)
	out.append(piece_id(str(info.piece), str(info.metal)))
	out.append(str(info.stone))
	return out


static func sale(item_id: String) -> int:
	var info := parse(item_id)
	if info.is_empty():
		return 0
	var piece_sale := MineCatalog.ore_sale(ore_for(str(info.metal))) * int(ORE_COST[info.piece]) * MARKUP
	if str(info.stone).is_empty():
		return piece_sale
	return (piece_sale + ForageCatalog.mineral_sale(str(info.stone))) * MARKUP


## Every piece the smelting table can make at this renown: all three pieces
## of each metal whose ore drops by now.
static func unlocked_pieces(level: int) -> Array[String]:
	return RenownUnlocks.jewelry(level)


## All three pieces of each metal in `ores`.
static func pieces_for_ores(ores: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for metal in metals():
		if ore_for(metal) not in ores:
			continue
		for piece in PIECES:
			out.append(piece_id(piece, metal))
	return out


static func piece_unlocked(level: int, item_id: String) -> bool:
	if not is_piece(item_id) or not RenownUnlocks.smelt_unlocked(level):
		return false
	return ore_for(str(parse(item_id).metal)) in RenownUnlocks.ores(level)


static func set_unlocked(level: int, item_id: String) -> bool:
	if not is_set(item_id) or not RenownUnlocks.jar_unlocked(level):
		return false
	var parts := set_ingredients(item_id)
	return piece_unlocked(level, parts[0]) and RenownUnlocks.has_item(level, parts[1])


## Stone settings the bag holds both a piece and a stone for, by name.
static func settings_in_bag(level: int) -> Array[String]:
	var pieces: Array[String] = []
	var stones: Array[String] = []
	for item_id in GameState.bag_item_ids():
		if is_piece(item_id):
			pieces.append(item_id)
		elif ForageCatalog.is_mineral(item_id):
			stones.append(item_id)
	var out: Array[String] = []
	for piece_item in pieces:
		for stone in stones:
			var recipe := set_id(piece_item, stone)
			if set_unlocked(level, recipe):
				out.append(recipe)
	out.sort_custom(func(a: String, b: String) -> bool: return display_name(a).nocasecmp_to(display_name(b)) < 0)
	return out


static func make_item(item_id: String) -> ItemDefinition:
	if not is_jewelry(item_id):
		return null
	var item := ItemDefinition.new()
	item.id = item_id
	item.display_name = display_name(item_id)
	item.icon = icon(item_id)
	item.tags = PackedStringArray(["jewelry"])
	item.sale_cost = sale(item_id)
	return item


static func icon(item_id: String) -> Texture2D:
	if _icons.has(item_id):
		return _icons[item_id]
	var info := parse(item_id)
	if info.is_empty():
		return null
	var metal: Color = METAL_COLOR.get(info.metal, Color.GRAY)
	var stone := str(info.stone)
	var gem := stone_color(stone) if not stone.is_empty() else metal.darkened(0.25)
	var gem_shine := gem.lightened(0.45) if not stone.is_empty() else metal
	var colors := {
		"o": metal.darkened(0.6),
		"m": metal,
		"h": metal.lightened(0.45),
		"g": gem,
		"G": gem_shine,
	}
	var rows: Array = PATTERNS[info.piece]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row := str(rows[y])
		for x in row.length():
			var key := row[x]
			if colors.has(key):
				img.set_pixel(x, y, colors[key])
	var tex := ImageTexture.create_from_image(img)
	_icons[item_id] = tex
	return tex


## The stone's average color, read from its icon.
static func stone_color(stone: String) -> Color:
	if _stone_colors.has(stone):
		return _stone_colors[stone]
	var color := Color(0.8, 0.3, 0.5)
	var tex := ItemCatalog.get_icon(stone)
	var img := tex.get_image() if tex != null else null
	if img != null:
		if img.is_compressed():
			img.decompress()
		var total := Color(0, 0, 0, 0)
		var count := 0
		for y in img.get_height():
			for x in img.get_width():
				var px := img.get_pixel(x, y)
				if px.a < 0.5:
					continue
				total += px
				count += 1
		if count > 0:
			color = Color(total.r / count, total.g / count, total.b / count)
	_stone_colors[stone] = color
	return color
