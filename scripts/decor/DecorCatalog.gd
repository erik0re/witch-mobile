class_name DecorCatalog
extends RefCounted
## Outdoor décor sold in the fashion store: hangout stump, stump attachments,
## and the summoning circle.

const TAG_STUMP := "stump"
const TAG_PLACEABLE := "placeable"
const SHOP_PRICE := 10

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
	])


static func is_sold(item_id: String) -> bool:
	return item_id in shop_item_ids()


## What the fashion store charges. Twice the item's sale value.
static func buy_price(item_id: String) -> int:
	var item := ItemCatalog.get_item(item_id)
	var sale := item.sale_cost if item != null else 100
	return maxi(1, sale * 2)


static func is_placeable(item_id: String) -> bool:
	return (
		item_id == ITEM_STUMP
		or item_id == ITEM_BED
		or ItemCatalog.has_tag(item_id, TAG_PLACEABLE)
	)


static func is_interior_placeable(item_id: String) -> bool:
	return item_id == ITEM_BED


static func is_outdoor_placeable(item_id: String) -> bool:
	return item_id == ITEM_STUMP or item_id == ITEM_CIRCLE or is_stump_decoration(item_id)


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
