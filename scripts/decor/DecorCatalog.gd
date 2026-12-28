class_name DecorCatalog
extends RefCounted
## Outdoor décor sold in the fashion store: hangout stump, stump attachments,
## the summoning circle, furniture, and trees (every canopy color in three sizes).

const TAG_STUMP := "stump"
const TAG_PLACEABLE := "placeable"
const TAG_TREE := "tree"
const TAG_FURNITURE := "furniture"
const SHOP_PRICE := 10
## The game has no separate prestige track. Decor placeholders unlock with
## renown, which runs from 1 through RenownLevels.MAX_LEVEL.
const ITEMS_PER_PRESTIGE := 10
const PLACEHOLDER_PREFIX := "decor_prestige_"
## Placeholder buy price is PRESTIGE_PRICE_STEP * prestige + slot.
const PRESTIGE_PRICE_STEP := 100

## Tree ids are "decor_tree_<color>_<size>". Colors follow ForestTreeArt's
## TOP_TEXTURES order; sizes are the scale the tree is drawn at.
const TREE_PREFIX := "decor_tree_"
const TREE_COLORS: Array[String] = ["green", "ash", "coral", "golden", "lavender", "plum"]
const TREE_SIZES: Array[String] = ["small", "medium", "large"]
const TREE_SCALES: Array[float] = [0.5, 0.75, 1.0]
## Home-forest trees placed for free the first time the home map loads.
const STARTER_TREES := 10

const ITEM_STUMP := "decor_stump"
const ITEM_BED := "decor_bed"
const ITEM_CIRCLE := "decor_summoning_circle"
const ITEM_GARLAND := "decor_stump_garland"
const ITEM_GARLAND_2 := "decor_stump_garland_2"
const ITEM_GARLAND_3 := "decor_stump_garland_3"
const ITEM_GARLAND_4 := "decor_stump_garland_4"
const ITEM_GARLAND_5 := "decor_stump_garland_5"
const ITEM_MUSHROOM := "decor_stump_mushroom"
const ITEM_MUSHROOM_2 := "decor_stump_mushroom_2"
const ITEM_MUSHROOM_3 := "decor_stump_mushroom_3"
const ITEM_MUSHROOM_4 := "decor_stump_mushroom_4"
const ITEM_MUSHROOM_5 := "decor_stump_mushroom_5"
const ITEM_MUSHROOM_6 := "decor_stump_mushroom_6"
const ITEM_STEM_SPIRAL := "decor_stump_stem_spiral"
const ITEM_STEM_LEAF := "decor_stump_stem_leaf"
const ITEM_STEM_BERRY := "decor_stump_stem_berry"
const ITEM_STEM_BLOOM := "decor_stump_stem_bloom"
const ITEM_STEM_BUD := "decor_stump_stem_bud"

const ITEM_CHAIR := "decor_chair"
const ITEM_SIDE_TABLE := "decor_side_table"
const ITEM_PICNIC_BLANKET := "decor_picnic_blanket"
const ITEM_MOON_STATUE := "decor_moon_statue"
const ITEM_FOUNTAIN := "decor_fountain"
const ITEM_TABLE := "decor_table"
const ITEM_PET_BED := "decor_pet_bed"

## Furniture art: 64 px canvases with the piece in the bottom-left corner.
## `size` is the drawn piece (px); `floor` pieces lie flat, so people walk on
## them and they can go anywhere. `seat` (px above the feet) is where a pet
## hops up to sit, like on the hangout stump; pieces without one aren't sat on.
const FURNITURE_CANVAS := 64.0
const FURNITURE := {
	ITEM_CHAIR: {"tex": "res://assets/cottage/decor/furniture/chair.png", "size": Vector2(17, 29), "seat": 9.0},
	ITEM_SIDE_TABLE: {"tex": "res://assets/cottage/decor/furniture/side_table.png", "size": Vector2(24, 17), "seat": 10.0},
	ITEM_PICNIC_BLANKET: {"tex": "res://assets/cottage/decor/furniture/picnic_blanket.png", "size": Vector2(37, 22), "floor": true, "seat": 10.0},
	ITEM_MOON_STATUE: {"tex": "res://assets/cottage/decor/furniture/moon_statue.png", "size": Vector2(34, 41)},
	ITEM_FOUNTAIN: {"tex": "res://assets/cottage/decor/furniture/fountain.png", "size": Vector2(43, 24)},
	ITEM_TABLE: {"tex": "res://assets/cottage/decor/furniture/table.png", "size": Vector2(42, 24), "seat": 13.0},
	ITEM_PET_BED: {"tex": "res://assets/cottage/decor/furniture/pet_bed.png", "size": Vector2(24, 14), "seat": 7.0},
}
## How deep (px, from the feet up) a furniture piece blocks walking.
const FURNITURE_BLOCK_DEPTH := 10.0

## World radius of the summoning circle, and the width of its outline.
const CIRCLE_RADIUS := 36.0
const CIRCLE_LINE := 5.0
const CIRCLE_COLOR := Color(0.25, 0.95, 1.0, 0.95)

const TEX_STUMP := "res://assets/cottage/decor/stump/stump.png"
const TEX_GARLAND := "res://assets/cottage/decor/stump/garland.png"
const TEX_GARLAND_2 := "res://assets/cottage/decor/stump/garland_02.png"
const TEX_GARLAND_3 := "res://assets/cottage/decor/stump/garland_03.png"
const TEX_GARLAND_4 := "res://assets/cottage/decor/stump/garland_04.png"
const TEX_GARLAND_5 := "res://assets/cottage/decor/stump/garland_05.png"
const TEX_MUSHROOM := "res://assets/cottage/decor/stump/mushroom.png"
const TEX_MUSHROOM_2 := "res://assets/cottage/decor/stump/mushroom_02.png"
const TEX_MUSHROOM_3 := "res://assets/cottage/decor/stump/mushroom_03.png"
const TEX_MUSHROOM_4 := "res://assets/cottage/decor/stump/mushroom_04.png"
const TEX_MUSHROOM_5 := "res://assets/cottage/decor/stump/mushroom_05.png"
const TEX_MUSHROOM_6 := "res://assets/cottage/decor/stump/mushroom_06.png"
const TEX_STEM := "res://assets/cottage/decor/stump/stem.png"
const TEX_TOP_SPIRAL := "res://assets/cottage/decor/stump/stem_top_spiral.png"
const TEX_TOP_LEAF := "res://assets/cottage/decor/stump/stem_top_leaf.png"
const TEX_TOP_BERRY := "res://assets/cottage/decor/stump/stem_top_berry.png"
const TEX_TOP_BLOOM := "res://assets/cottage/decor/stump/stem_top_bloom.png"
const TEX_TOP_BUD := "res://assets/cottage/decor/stump/stem_top_bud.png"

## Shared canvas feet (bottom-center of stump silhouette) in full texture space.
const FEET_TEX_PX := Vector2(31.5, 78.0)
## Collision around the stump body (world px at 1:1 art scale).
const STUMP_COLLISION_SIZE := Vector2(32.0, 20.0)
## Pet sit point relative to stump feet — light circular cut face near the top.
const PET_SIT_OFFSET := Vector2(0.0, -17.0)
## Gap between the stump collision edge and pet enter/exit stand spots.
const PET_ZONE_GAP_PX := 8.0
## Fallback stand south of the stump if the enter zone is blocked.
const PET_APPROACH_OFFSET := Vector2(0.0, 16.0)

const SLOT_GARLAND := "garland"
const SLOT_MUSHROOM := "mushroom"
const SLOT_STEM := "stem"


static func shop_item_ids() -> PackedStringArray:
	var ids := _base_shop_ids()
	ids.append_array(tree_ids())
	ids.append_array(placeholder_ids())
	return ids


## How many prestige levels the decor shop uses. This is the renown cap.
static func prestige_count() -> int:
	return RenownLevels.MAX_LEVEL


static func placeholder_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for prestige in range(1, prestige_count() + 1):
		for slot in ITEMS_PER_PRESTIGE:
			ids.append(placeholder_id(prestige, slot))
	return ids


static func placeholder_id(prestige: int, slot: int) -> String:
	return "%s%d_%d" % [PLACEHOLDER_PREFIX, prestige, slot]


static func is_placeholder(item_id: String) -> bool:
	return parse_placeholder(item_id).get("prestige", 0) > 0


static func parse_placeholder(item_id: String) -> Dictionary:
	if not item_id.begins_with(PLACEHOLDER_PREFIX):
		return {}
	var rest := item_id.trim_prefix(PLACEHOLDER_PREFIX)
	var parts := rest.split("_")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return {}
	var prestige := int(parts[0])
	var slot := int(parts[1])
	if prestige < 1 or prestige > prestige_count() or slot < 0 or slot >= ITEMS_PER_PRESTIGE:
		return {}
	return {"prestige": prestige, "slot": slot, "source": placeholder_source(prestige, slot)}


static func placeholder_source(prestige: int, slot: int) -> String:
	var sources := placeholder_sources()
	if sources.is_empty():
		return ITEM_CHAIR
	var index := ((prestige - 1) * ITEMS_PER_PRESTIGE + slot) % sources.size()
	return sources[index]


## Existing furniture and trees. Placeholders reuse this art.
static func placeholder_sources() -> PackedStringArray:
	var ids := PackedStringArray()
	for furniture_id in FURNITURE.keys():
		ids.append(str(furniture_id))
	ids.append_array(tree_ids())
	return ids


static func source_item_id(item_id: String) -> String:
	var parsed := parse_placeholder(item_id)
	if parsed.is_empty():
		return item_id
	return str(parsed.get("source", item_id))


static func prestige_required(item_id: String) -> int:
	return int(parse_placeholder(item_id).get("prestige", 0))


static func is_unlocked(item_id: String, prestige: int) -> bool:
	return prestige >= prestige_required(item_id)


static func placeholder_price(prestige: int, slot: int) -> int:
	return PRESTIGE_PRICE_STEP * prestige + slot


static func _base_shop_ids() -> PackedStringArray:
	return PackedStringArray([
		ITEM_STUMP,
		ITEM_GARLAND,
		ITEM_GARLAND_2,
		ITEM_GARLAND_3,
		ITEM_GARLAND_4,
		ITEM_GARLAND_5,
		ITEM_MUSHROOM,
		ITEM_MUSHROOM_2,
		ITEM_MUSHROOM_3,
		ITEM_MUSHROOM_4,
		ITEM_MUSHROOM_5,
		ITEM_MUSHROOM_6,
		ITEM_STEM_SPIRAL,
		ITEM_STEM_LEAF,
		ITEM_STEM_BERRY,
		ITEM_STEM_BLOOM,
		ITEM_STEM_BUD,
		ITEM_CIRCLE,
		ITEM_CHAIR,
		ITEM_SIDE_TABLE,
		ITEM_TABLE,
		ITEM_PICNIC_BLANKET,
		ITEM_PET_BED,
		ITEM_MOON_STATUE,
		ITEM_FOUNTAIN,
	])


static func is_sold(item_id: String) -> bool:
	return item_id in shop_item_ids()


## What the fashion store charges. Twice the item's sale value.
## Placeholder prices rise with the prestige that unlocks them.
static func buy_price(item_id: String) -> int:
	var parsed := parse_placeholder(item_id)
	if not parsed.is_empty():
		return placeholder_price(int(parsed["prestige"]), int(parsed["slot"]))
	var item := ItemCatalog.get_item(item_id)
	var sale := item.sale_cost if item != null else 100
	return maxi(1, sale * 2)


static func make_item(item_id: String) -> ItemDefinition:
	var parsed := parse_placeholder(item_id)
	if parsed.is_empty():
		return null
	var source := ItemCatalog.get_item(str(parsed["source"]))
	var item := ItemDefinition.new()
	item.id = item_id
	var source_name := source.display_name if source != null else "Decor"
	item.display_name = "%s P%d" % [source_name, int(parsed["prestige"])]
	item.icon = source.icon if source != null else null
	item.tags = source.tags.duplicate() if source != null else PackedStringArray([TAG_PLACEABLE])
	item.sale_cost = maxi(1, int(placeholder_price(int(parsed["prestige"]), int(parsed["slot"])) / 2.0))
	return item


static func is_placeable(item_id: String) -> bool:
	return (
		item_id == ITEM_STUMP
		or item_id == ITEM_BED
		or ItemCatalog.has_tag(item_id, TAG_PLACEABLE)
	)


static func is_outdoor_placeable(item_id: String) -> bool:
	return (
		item_id == ITEM_STUMP
		or item_id == ITEM_CIRCLE
		or is_stump_decoration(item_id)
		or is_tree(item_id)
		or is_furniture(item_id)
	)


static func is_furniture(item_id: String) -> bool:
	return FURNITURE.has(source_item_id(item_id))


static func is_floor_furniture(item_id: String) -> bool:
	return bool((FURNITURE.get(source_item_id(item_id), {}) as Dictionary).get("floor", false))


## The drawn piece's size (px), or zero for non-furniture.
static func furniture_size(item_id: String) -> Vector2:
	return (FURNITURE.get(source_item_id(item_id), {}) as Dictionary).get("size", Vector2.ZERO)


## Where a pet sits on this furniture, from its feet, or Vector2.INF if pets don't.
static func furniture_seat_offset(item_id: String) -> Vector2:
	var spec := FURNITURE.get(source_item_id(item_id), {}) as Dictionary
	if not spec.has("seat"):
		return Vector2.INF
	return Vector2(0.0, -float(spec["seat"]))


static func furniture_texture_path(item_id: String) -> String:
	return str((FURNITURE.get(source_item_id(item_id), {}) as Dictionary).get("tex", ""))


static func tree_id(color: String, size: String) -> String:
	return "%s%s_%s" % [TREE_PREFIX, color, size]


## Every tree, grouped by color, small to large.
static func tree_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for color in TREE_COLORS:
		for size in TREE_SIZES:
			ids.append(tree_id(color, size))
	return ids


static func is_tree(item_id: String) -> bool:
	var source := source_item_id(item_id)
	return source.begins_with(TREE_PREFIX) and ItemCatalog.has_tag(source, TAG_TREE)


## Index into ForestTreeArt.TOP_TEXTURES, or -1.
static func tree_color_index(item_id: String) -> int:
	var parts := source_item_id(item_id).trim_prefix(TREE_PREFIX).split("_")
	return TREE_COLORS.find(parts[0]) if parts.size() == 2 else -1


static func tree_scale(item_id: String) -> float:
	var parts := source_item_id(item_id).trim_prefix(TREE_PREFIX).split("_")
	var size_i := TREE_SIZES.find(parts[1]) if parts.size() == 2 else -1
	return TREE_SCALES[size_i] if size_i >= 0 else TREE_SCALES[0]


## Pieces that show in the inventory Decor tab.
static func is_inventory_decor(item_id: String) -> bool:
	return is_outdoor_placeable(item_id)


static func is_stump_decoration(item_id: String) -> bool:
	return ItemCatalog.has_tag(item_id, TAG_STUMP)


static func decoration_slot(item_id: String) -> String:
	if item_id.begins_with("decor_stump_garland"):
		return SLOT_GARLAND
	if item_id.begins_with("decor_stump_mushroom"):
		return SLOT_MUSHROOM
	if item_id.begins_with("decor_stump_stem_"):
		return SLOT_STEM
	return ""


static func layer_texture_path(item_id: String) -> String:
	match item_id:
		ITEM_GARLAND:
			return TEX_GARLAND
		ITEM_GARLAND_2:
			return TEX_GARLAND_2
		ITEM_GARLAND_3:
			return TEX_GARLAND_3
		ITEM_GARLAND_4:
			return TEX_GARLAND_4
		ITEM_GARLAND_5:
			return TEX_GARLAND_5
		ITEM_MUSHROOM:
			return TEX_MUSHROOM
		ITEM_MUSHROOM_2:
			return TEX_MUSHROOM_2
		ITEM_MUSHROOM_3:
			return TEX_MUSHROOM_3
		ITEM_MUSHROOM_4:
			return TEX_MUSHROOM_4
		ITEM_MUSHROOM_5:
			return TEX_MUSHROOM_5
		ITEM_MUSHROOM_6:
			return TEX_MUSHROOM_6
		_:
			return ""


static func stem_top_texture_path(item_id: String) -> String:
	match item_id:
		ITEM_STEM_SPIRAL:
			return TEX_TOP_SPIRAL
		ITEM_STEM_LEAF:
			return TEX_TOP_LEAF
		ITEM_STEM_BERRY:
			return TEX_TOP_BERRY
		ITEM_STEM_BLOOM:
			return TEX_TOP_BLOOM
		ITEM_STEM_BUD:
			return TEX_TOP_BUD
		_:
			return ""


static func prop_texture_path(item_id: String) -> String:
	if item_id.begins_with("decor_stump_stem_"):
		return stem_top_texture_path(item_id)
	return layer_texture_path(item_id)


static func load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	return load(path) as Texture2D
