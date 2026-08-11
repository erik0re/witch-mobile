class_name DecorCatalog
extends RefCounted
## Outdoor décor sold by Ash — hangout stump + stump-tagged attachments.

const TAG_STUMP := "stump"
const TAG_PLACEABLE := "placeable"
const SHOP_PRICE := 10

const ITEM_STUMP := "decor_stump"
const ITEM_BED := "decor_bed"
const ITEM_GARLAND := "decor_stump_garland"
const ITEM_MUSHROOM := "decor_stump_mushroom"
const ITEM_STEM_SPIRAL := "decor_stump_stem_spiral"
const ITEM_STEM_LEAF := "decor_stump_stem_leaf"
const ITEM_STEM_BERRY := "decor_stump_stem_berry"
const ITEM_STEM_BLOOM := "decor_stump_stem_bloom"
const ITEM_STEM_BUD := "decor_stump_stem_bud"

const TEX_STUMP := "res://assets/cottage/decor/stump/stump.png"
const TEX_GARLAND := "res://assets/cottage/decor/stump/garland.png"
const TEX_MUSHROOM := "res://assets/cottage/decor/stump/mushroom.png"
const TEX_STEM := "res://assets/cottage/decor/stump/stem.png"
const TEX_TOP_SPIRAL := "res://assets/cottage/decor/stump/stem_top_spiral.png"
const TEX_TOP_LEAF := "res://assets/cottage/decor/stump/stem_top_leaf.png"
const TEX_TOP_BERRY := "res://assets/cottage/decor/stump/stem_top_berry.png"
const TEX_TOP_BLOOM := "res://assets/cottage/decor/stump/stem_top_bloom.png"
const TEX_TOP_BUD := "res://assets/cottage/decor/stump/stem_top_bud.png"

## Shared canvas feet (bottom-center of stump silhouette) in full texture space.
const FEET_TEX_PX := Vector2(172.0, 293.0)
## Collision around the stump body (world px at 1:1 art scale).
const STUMP_COLLISION_SIZE := Vector2(32.0, 20.0)
## Pet sit point relative to stump feet — light circular cut face (tex ~171,272).
const PET_SIT_OFFSET := Vector2(0.0, -17.0)
## Fallback stand south of the stump (prefer side arc starts in CottagePet).
const PET_APPROACH_OFFSET := Vector2(0.0, 16.0)

const SLOT_GARLAND := "garland"
const SLOT_MUSHROOM := "mushroom"
const SLOT_STEM := "stem"


static func shop_item_ids() -> PackedStringArray:
	return PackedStringArray([
		ITEM_STUMP,
		ITEM_GARLAND,
		ITEM_MUSHROOM,
		ITEM_STEM_SPIRAL,
		ITEM_STEM_LEAF,
		ITEM_STEM_BERRY,
		ITEM_STEM_BLOOM,
		ITEM_STEM_BUD,
	])


static func is_placeable(item_id: String) -> bool:
	return (
		item_id == ITEM_STUMP
		or item_id == ITEM_BED
		or ItemCatalog.has_tag(item_id, TAG_PLACEABLE)
	)


static func is_interior_placeable(item_id: String) -> bool:
	return item_id == ITEM_BED


static func is_outdoor_placeable(item_id: String) -> bool:
	return item_id == ITEM_STUMP


static func is_stump_decoration(item_id: String) -> bool:
	return ItemCatalog.has_tag(item_id, TAG_STUMP)


static func decoration_slot(item_id: String) -> String:
	match item_id:
		ITEM_GARLAND:
			return SLOT_GARLAND
		ITEM_MUSHROOM:
			return SLOT_MUSHROOM
		ITEM_STEM_SPIRAL, ITEM_STEM_LEAF, ITEM_STEM_BERRY, ITEM_STEM_BLOOM, ITEM_STEM_BUD:
			return SLOT_STEM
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


static func load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	return load(path) as Texture2D
