class_name CharacterPartCatalog
extends RefCounted

const ROOT_LEGACY := "res://assets/characters/customization/"
const ROOT_V2 := "res://assets/characters/customization_v2/"
const ROOT_HUMAN := "res://assets/characters/customization_v3/"
const ROOT_HUMAN_TALL := "res://assets/characters/customization_v3_tall/"
const PREVIEW_FRAME := 2
const HUMAN_PREVIEW_FRAME := 1
const HUMAN_IDLE_FRAME_COUNT := 2
const HUMAN_WALK_FRAME_COUNT := 7
## Typical opaque body height inside the 64px human canvas (used for stable world scale).
const HUMAN_CONTENT_HEIGHT_PX := 38.0
const HUMAN_TALL_CONTENT_HEIGHT_PX := 42.0
## Idle SE frame 1 skin top — hair bob is relative to this.
const HUMAN_HAIR_BOB_BASELINE_TOP := 10
const HUMAN_HAIR_STYLE_COUNT := 4
const HUMAN_HAIR_LABELS := ["Style 1", "Curly", "Hair Buns", "Short Swoop"]
const HUMAN_BODY_TYPE_LABELS := ["Short", "Tall"]
## Styles that ship as one top piece (no separate bottom hair).
const HUMAN_SINGLE_PIECE_HAIR_STYLES := {
	2: true,
	3: true,
	4: true,
}
const FACING_FRONT := "front"
const FACING_BACK := "back"
const FACING_LEFT := "left"
const FACING_RIGHT := "right"
const FACING_SW := "sw"
const FACING_SE := "se"
const FACING_NW := "nw"
const FACING_NE := "ne"
## Cardinal human idle / walk (forwardidle + forward walk sheets).
const FACING_HUMAN_FRONT := "front"
const FACING_HUMAN_BACK := "back"
## Down/forward walk aliases (east/west) — legacy; prefer front + flip.
const FACING_FWD_E := "fwd_e"
const FACING_FWD_W := "fwd_w"
const ANIM_IDLE := "idle"
const ANIM_WALK := "walk"

const OPTION_LABELS := {
	"art_style": ["Human body", "Pixel dress"],
	"bangs": ["Hair top 1", "Hair top 2", "Hair top 3"],
	"hair": ["Hair bottom 1", "Hair bottom 2", "Hair bottom 3", "Hair bottom 4"],
	"top": ["Long tunic", "Crop top", "T-shirt", "Long sleeve"],
	"bottoms": ["Long pants", "Short pants"],
}
const V2_HAIR_LABELS := ["Hair 1", "Hair 2"]
const V2_HAIR_STYLE_COUNT := 2

# User top slots: 0=tunic, 1=crop, 2=t-shirt, 3=long sleeve.
# Side pack folders already match that order (1–4).
# Front/back pack folders are ordered: 1=tunic, 2=long sleeve, 3=t-shirt, 4=crop.
const TOP_SIDE_ASSET_STYLES := [1, 2, 3, 4]
const TOP_FRONT_BACK_ASSET_STYLES := [1, 4, 3, 2]
const SIDE_CLOTHING_ALIGN_PX := 20.5
## New pixel pack: authored right-facing hair/dress sit 2px left of the flipped body.
const V2_RIGHT_OVERLAY_NUDGE_PX := 2.0
## Flipped front/back frame 3 body lands 2px too far right vs hair/eyes/dress.
const V2_FRONT_FRAME3_BODY_NUDGE_PX := -2.0

const COLOR_OPTION_KEYS := {
	"hair_color": true,
	"hair_highlight_color": true,
	"skin_color": true,
	"eye_color": true,
	"shoes_color": true,
	"top_color": true,
	"bottoms_color": true,
}

const V2_COLOR_OPTION_KEYS := {
	"skin_color": true,
	"eye_color": true,
}

const FRONT_LAYER_SPECS := [
	{"id": "skin_fill", "tint": "skin", "kind": "base_frame", "file": "skin_fill.png"},
	{"id": "body_outline", "tint": "", "kind": "base_frame", "file": "body_outline.png"},
	{"id": "shoes_fill", "tint": "shoes", "kind": "base_frame", "file": "shoes_fill.png"},
	{"id": "base_hair_fill", "tint": "hair", "kind": "hair_fixed", "file": "base_hair_fill.png"},
	{"id": "hair_bottom_fill", "tint": "hair", "kind": "hair_bottom_fill"},
	{"id": "bottoms_fill", "tint": "bottoms", "kind": "bottoms_fill"},
	{"id": "bottoms_outline", "tint": "", "kind": "bottoms_outline"},
	{"id": "top_fill", "tint": "top", "kind": "top_fill"},
	{"id": "top_outline", "tint": "", "kind": "top_outline"},
	{"id": "hair_top_fill", "tint": "hair", "kind": "hair_top_fill"},
	{"id": "eyes_fill", "tint": "eye", "kind": "shared", "path": "base/shared/eyes_color_fill.png"},
	{"id": "hair_bottom_outline", "tint": "", "kind": "hair_bottom_outline"},
	{"id": "hair_top_outline", "tint": "", "kind": "hair_top_outline"},
]

const BACK_LAYER_SPECS := [
	{"id": "skin_fill", "tint": "skin", "kind": "base_frame", "file": "skin_fill.png"},
	{"id": "base_hair_fill", "tint": "hair", "kind": "hair_fixed", "file": "base_hair_fill.png"},
	{"id": "body_outline", "tint": "", "kind": "base_frame", "file": "body_outline.png"},
	{"id": "shoes_fill", "tint": "shoes", "kind": "base_frame", "file": "shoes_fill.png"},
	{"id": "bottoms_fill", "tint": "bottoms", "kind": "bottoms_fill"},
	{"id": "bottoms_outline", "tint": "", "kind": "bottoms_outline"},
	{"id": "top_fill", "tint": "top", "kind": "top_fill"},
	{"id": "top_outline", "tint": "", "kind": "top_outline"},
	{"id": "hair_bottom_fill", "tint": "hair", "kind": "hair_bottom_fill"},
	{"id": "hair_bottom_outline", "tint": "", "kind": "hair_bottom_outline"},
	{"id": "hair_top_fill", "tint": "hair", "kind": "hair_top_fill"},
	{"id": "hair_top_outline", "tint": "", "kind": "hair_top_outline"},
]

const SIDE_LAYER_SPECS := [
	{"id": "skin_fill", "tint": "skin", "kind": "base_frame", "file": "skin_fill.png"},
	{"id": "body_outline", "tint": "", "kind": "base_frame", "file": "body_outline.png"},
	{"id": "shoes_fill", "tint": "shoes", "kind": "base_frame", "file": "shoes_fill.png"},
	{"id": "base_hair_fill", "tint": "hair", "kind": "base_frame", "file": "base_hair_fill.png"},
	{"id": "hair_bottom_fill", "tint": "hair", "kind": "hair_bottom_fill"},
	{"id": "bottoms_fill", "tint": "bottoms", "kind": "bottoms_fill"},
	{"id": "bottoms_outline", "tint": "", "kind": "bottoms_outline"},
	{"id": "top_fill", "tint": "top", "kind": "top_fill"},
	{"id": "top_outline", "tint": "", "kind": "top_outline"},
	{"id": "hair_top_fill", "tint": "hair", "kind": "hair_top_fill"},
	{"id": "eyes_fill", "tint": "eye", "kind": "base_frame", "file": "eyes_fill.png"},
	{"id": "hair_bottom_outline", "tint": "", "kind": "hair_bottom_outline"},
	{"id": "hair_top_outline", "tint": "", "kind": "hair_top_outline"},
]

const V2_FRONT_LAYER_SPECS := [
	{"id": "skin_fill", "tint": "skin", "kind": "base_frame", "file": "skin_fill.png"},
	{"id": "body_outline", "tint": "", "kind": "base_frame", "file": "body_outline.png"},
	## Dress must paint over every body/skin layer.
	{"id": "dress", "tint": "", "kind": "dress_frame"},
	{"id": "eyes_outline", "tint": "", "kind": "base_frame", "file": "eyes_outline.png"},
	{"id": "eyes_fill", "tint": "eye", "kind": "base_frame", "file": "eyes_fill.png"},
	{"id": "style_hair", "tint": "", "kind": "hair_facing"},
]

const V2_BACK_LAYER_SPECS := [
	{"id": "skin_fill", "tint": "skin", "kind": "base_frame", "file": "skin_fill.png"},
	{"id": "body_outline", "tint": "", "kind": "base_frame", "file": "body_outline.png"},
	{"id": "dress", "tint": "", "kind": "dress_frame"},
	{"id": "style_hair", "tint": "", "kind": "hair_facing"},
]

const V2_SIDE_LAYER_SPECS := [
	{"id": "skin_fill", "tint": "skin", "kind": "base_frame", "file": "skin_fill.png"},
	{"id": "body_outline", "tint": "", "kind": "base_frame", "file": "body_outline.png"},
	{"id": "dress", "tint": "", "kind": "dress_frame"},
	{"id": "eyes_outline", "tint": "", "kind": "base_frame", "file": "eyes_outline.png"},
	{"id": "eyes_fill", "tint": "eye", "kind": "base_frame", "file": "eyes_fill.png"},
	{"id": "style_hair", "tint": "", "kind": "hair_facing"},
]

## Human body pack: bottom hair behind body, top hair over eyes (south / forward).
const HUMAN_LAYER_SPECS := [
	{"id": "hair_bottom_dark", "tint": "hair_dark", "kind": "human_hair", "half": "bottom", "tone": "dark"},
	{"id": "hair_bottom_medium", "tint": "hair", "kind": "human_hair", "half": "bottom", "tone": "medium"},
	{"id": "hair_bottom_light", "tint": "hair_light", "kind": "human_hair", "half": "bottom", "tone": "light"},
	{"id": "skin_dark", "tint": "skin_dark", "kind": "human_frame", "file": "skin_dark.png"},
	{"id": "skin_medium", "tint": "skin", "kind": "human_frame", "file": "skin_medium.png"},
	{"id": "skin_light", "tint": "skin_light", "kind": "human_frame", "file": "skin_light.png"},
	{"id": "eyes_rest", "tint": "", "kind": "human_frame", "file": "eyes_rest.png"},
	{"id": "iris", "tint": "eye", "kind": "human_frame", "file": "iris.png"},
	{"id": "hair_top_dark", "tint": "hair_dark", "kind": "human_hair", "half": "top", "tone": "dark"},
	{"id": "hair_top_medium", "tint": "hair", "kind": "human_hair", "half": "top", "tone": "medium"},
	{"id": "hair_top_light", "tint": "hair_light", "kind": "human_hair", "half": "top", "tone": "light"},
]

## North idle (NW/NE): bottom hair sits on top of the body so it isn't buried.
const HUMAN_NORTH_LAYER_SPECS := [
	{"id": "skin_dark", "tint": "skin_dark", "kind": "human_frame", "file": "skin_dark.png"},
	{"id": "skin_medium", "tint": "skin", "kind": "human_frame", "file": "skin_medium.png"},
	{"id": "skin_light", "tint": "skin_light", "kind": "human_frame", "file": "skin_light.png"},
	{"id": "eyes_rest", "tint": "", "kind": "human_frame", "file": "eyes_rest.png"},
	{"id": "iris", "tint": "eye", "kind": "human_frame", "file": "iris.png"},
	{"id": "hair_bottom_dark", "tint": "hair_dark", "kind": "human_hair", "half": "bottom", "tone": "dark"},
	{"id": "hair_bottom_medium", "tint": "hair", "kind": "human_hair", "half": "bottom", "tone": "medium"},
	{"id": "hair_bottom_light", "tint": "hair_light", "kind": "human_hair", "half": "bottom", "tone": "light"},
	{"id": "hair_top_dark", "tint": "hair_dark", "kind": "human_hair", "half": "top", "tone": "dark"},
	{"id": "hair_top_medium", "tint": "hair", "kind": "human_hair", "half": "top", "tone": "medium"},
	{"id": "hair_top_light", "tint": "hair_light", "kind": "human_hair", "half": "top", "tone": "light"},
]

## North/back walk: body then hair on top (no face).
const HUMAN_BODY_LAYER_SPECS := [
	{"id": "skin_dark", "tint": "skin_dark", "kind": "human_frame", "file": "skin_dark.png"},
	{"id": "skin_medium", "tint": "skin", "kind": "human_frame", "file": "skin_medium.png"},
	{"id": "skin_light", "tint": "skin_light", "kind": "human_frame", "file": "skin_light.png"},
	{"id": "hair_bottom_dark", "tint": "hair_dark", "kind": "human_hair", "half": "bottom", "tone": "dark"},
	{"id": "hair_bottom_medium", "tint": "hair", "kind": "human_hair", "half": "bottom", "tone": "medium"},
	{"id": "hair_bottom_light", "tint": "hair_light", "kind": "human_hair", "half": "bottom", "tone": "light"},
	{"id": "hair_top_dark", "tint": "hair_dark", "kind": "human_hair", "half": "top", "tone": "dark"},
	{"id": "hair_top_medium", "tint": "hair", "kind": "human_hair", "half": "top", "tone": "medium"},
	{"id": "hair_top_light", "tint": "hair_light", "kind": "human_hair", "half": "top", "tone": "light"},
]

## Union of every layer id either style may use (sprites are built once).
const ALL_LAYER_SPECS := [
	{"id": "hair_bottom_dark", "tint": "hair_dark", "kind": "human_hair", "half": "bottom", "tone": "dark"},
	{"id": "hair_bottom_medium", "tint": "hair", "kind": "human_hair", "half": "bottom", "tone": "medium"},
	{"id": "hair_bottom_light", "tint": "hair_light", "kind": "human_hair", "half": "bottom", "tone": "light"},
	{"id": "skin_dark", "tint": "skin_dark", "kind": "human_frame", "file": "skin_dark.png"},
	{"id": "skin_medium", "tint": "skin", "kind": "human_frame", "file": "skin_medium.png"},
	{"id": "skin_light", "tint": "skin_light", "kind": "human_frame", "file": "skin_light.png"},
	{"id": "skin_fill", "tint": "skin", "kind": "base_frame", "file": "skin_fill.png"},
	{"id": "body_outline", "tint": "", "kind": "base_frame", "file": "body_outline.png"},
	{"id": "shoes_fill", "tint": "shoes", "kind": "base_frame", "file": "shoes_fill.png"},
	{"id": "base_hair_fill", "tint": "hair", "kind": "hair_fixed", "file": "base_hair_fill.png"},
	{"id": "hair_bottom_fill", "tint": "hair", "kind": "hair_bottom_fill"},
	{"id": "bottoms_fill", "tint": "bottoms", "kind": "bottoms_fill"},
	{"id": "bottoms_outline", "tint": "", "kind": "bottoms_outline"},
	{"id": "top_fill", "tint": "top", "kind": "top_fill"},
	{"id": "top_outline", "tint": "", "kind": "top_outline"},
	{"id": "dress", "tint": "", "kind": "dress_frame"},
	{"id": "hair_top_fill", "tint": "hair", "kind": "hair_top_fill"},
	{"id": "eyes_outline", "tint": "", "kind": "base_frame", "file": "eyes_outline.png"},
	{"id": "eyes_fill", "tint": "eye", "kind": "shared", "path": "base/shared/eyes_color_fill.png"},
	{"id": "eyes_rest", "tint": "", "kind": "human_frame", "file": "eyes_rest.png"},
	{"id": "iris", "tint": "eye", "kind": "human_frame", "file": "iris.png"},
	{"id": "hair_top_dark", "tint": "hair_dark", "kind": "human_hair", "half": "top", "tone": "dark"},
	{"id": "hair_top_medium", "tint": "hair", "kind": "human_hair", "half": "top", "tone": "medium"},
	{"id": "hair_top_light", "tint": "hair_light", "kind": "human_hair", "half": "top", "tone": "light"},
	{"id": "style_hair", "tint": "", "kind": "hair_facing"},
	{"id": "hair_bottom_outline", "tint": "", "kind": "hair_bottom_outline"},
	{"id": "hair_top_outline", "tint": "", "kind": "hair_top_outline"},
]

static var _texture_cache: Dictionary = {}
static var _content_bounds_cache: Dictionary = {}

## Face-anchor placement (slice 1: front idle/walk eyes).
## When a baked anchor exists for a state, head layers are placed from anchor
## data (tools/bake_character_anchors_cli.gd) instead of the nudge functions.
const _ANCHOR_STORE_SCRIPT := preload("res://scripts/character/CharacterAnchorStore.gd")
static var use_face_anchors := true
static var _anchor_store: Resource = null
static var _anchor_store_loaded := false


static func clear_texture_cache() -> void:
	_texture_cache.clear()
	_content_bounds_cache.clear()


static func is_human_appearance(appearance: CharacterAppearance) -> bool:
	return appearance != null and appearance.is_human()


static func is_v2_appearance(appearance: CharacterAppearance) -> bool:
	if appearance == null:
		return true
	return appearance.is_v2()


static func is_legacy_appearance(appearance: CharacterAppearance) -> bool:
	return appearance != null and appearance.is_legacy()


static func asset_root(appearance: CharacterAppearance) -> String:
	if is_human_appearance(appearance):
		if appearance != null and appearance.is_tall_body():
			return ROOT_HUMAN_TALL
		return ROOT_HUMAN
	if is_v2_appearance(appearance):
		return ROOT_V2
	return ROOT_LEGACY


static func human_content_height_px(appearance: CharacterAppearance = null) -> float:
	if appearance != null and appearance.is_tall_body():
		return HUMAN_TALL_CONTENT_HEIGHT_PX
	return HUMAN_CONTENT_HEIGHT_PX


static func _cache_key(root: String, relative_path: String) -> String:
	return "%s|%s" % [root, relative_path]


static func _texture_exists(root: String, relative_path: String) -> bool:
	if relative_path.is_empty():
		return false
	var key := _cache_key(root, relative_path)
	if _texture_cache.has(key):
		return _texture_cache[key] != null
	return ResourceLoader.exists(root + relative_path)


static func _load_texture(root: String, relative_path: String) -> Texture2D:
	if relative_path.is_empty():
		return null
	var key := _cache_key(root, relative_path)
	if _texture_cache.has(key):
		return _texture_cache[key] as Texture2D
	var path := root + relative_path
	if not ResourceLoader.exists(path):
		_texture_cache[key] = null
		return null
	var texture := ResourceLoader.load(path) as Texture2D
	_texture_cache[key] = texture
	return texture


static func option_count(key: String, appearance: CharacterAppearance = null) -> int:
	if key == "art_style":
		return 2
	if key == "body_type":
		return 2 if is_human_appearance(appearance) else 0
	if key == "hair_highlights":
		return 2
	if is_human_appearance(appearance):
		if key == "bangs" or key == "hair":
			return HUMAN_HAIR_STYLE_COUNT
	if key == "hair" and is_v2_appearance(appearance):
		return V2_HAIR_STYLE_COUNT
	if COLOR_OPTION_KEYS.has(key):
		return CharacterColorPalettes.COLOR_COUNT
	return OPTION_LABELS.get(key, ["Default"]).size()


static func option_label(key: String, index: int, appearance: CharacterAppearance = null) -> String:
	if key == "hair_highlights":
		return "Custom" if posmod(index, 2) == 1 else "Auto"
	if key == "body_type":
		return str(HUMAN_BODY_TYPE_LABELS[posmod(index, HUMAN_BODY_TYPE_LABELS.size())])
	if COLOR_OPTION_KEYS.has(key):
		return "Color %d" % (posmod(index, CharacterColorPalettes.COLOR_COUNT) + 1)
	if is_human_appearance(appearance):
		if key == "bangs" or key == "hair":
			return str(HUMAN_HAIR_LABELS[posmod(index, HUMAN_HAIR_LABELS.size())])
	if key == "hair" and is_v2_appearance(appearance):
		return str(V2_HAIR_LABELS[posmod(index, V2_HAIR_LABELS.size())])
	var options: Array = OPTION_LABELS.get(key, ["Default"])
	if options.is_empty():
		return "Default"
	return str(options[posmod(index, options.size())])


static func is_frame_dependent_kind(kind: String) -> bool:
	match kind:
		"base_frame", "hair_fixed", "bottoms_fill", "bottoms_outline", "top_fill", "top_outline", "dress_frame", "human_frame":
			return true
		_:
			return false


static func is_side_facing(facing: String) -> bool:
	return facing == FACING_LEFT or facing == FACING_RIGHT


static func is_diagonal_facing(facing: String) -> bool:
	return (
		facing == FACING_SW
		or facing == FACING_SE
		or facing == FACING_NW
		or facing == FACING_NE
		or facing == FACING_FWD_E
		or facing == FACING_FWD_W
		or facing == FACING_HUMAN_FRONT
		or facing == FACING_HUMAN_BACK
	)


static func human_has_walk_art(facing: String) -> bool:
	return is_diagonal_facing(facing)


static func human_is_north_facing(facing: String) -> bool:
	return (
		facing == FACING_NW
		or facing == FACING_NE
		or facing == FACING_HUMAN_BACK
	)


static func human_is_back_view(pose: String) -> bool:
	return human_is_north_facing(pose)


## Body sheet folder for a pose/stride (files on disk).
static func human_body_sheet_side(pose: String, stride: String) -> String:
	match stride:
		"idle":
			return pose
		"front":
			# Forward walk PNGs live under se/walk.
			return FACING_SE
		"back":
			# Back walk PNGs live under ne/walk.
			return FACING_NE
		"side_r", "up_r", "side_l", "up_l":
			# Side/diagonal walk PNGs live under sw/walk.
			return FACING_SW
		_:
			return pose


static func human_body_anim(stride: String) -> String:
	return ANIM_IDLE if stride == "idle" else ANIM_WALK


static func human_head_sheet_side(pose: String, stride: String) -> String:
	match stride:
		"up_l":
			return FACING_NW
		"up_r":
			return FACING_NE
		"front":
			return FACING_SE  # eyes on forward walk sheets
		"back":
			return FACING_NE  # no eyes on back walk
		"side_l", "side_r":
			# Same east-authored side walk as the body (flip handles left).
			return FACING_SW
		_:
			return pose  # idle: head matches pose folder


static func human_head_anim(stride: String) -> String:
	# Up-diagonals keep NW/NE idle head while the body side-walks.
	match stride:
		"up_l", "up_r", "idle":
			return ANIM_IDLE
		_:
			return ANIM_WALK


static func human_is_composite_stride(stride: String) -> bool:
	return stride == "up_l" or stride == "up_r"


static func human_is_head_layer(layer_id: String) -> bool:
	return layer_id == "eyes_rest" or layer_id == "iris"


static func human_needs_flip(_pose: String, stride: String) -> bool:
	# Side walk art faces east; flip for left. Idle folders are all authored.
	return stride == "side_l" or stride == "up_l"


static func human_walk_needs_flip(facing: String) -> bool:
	return facing == FACING_SW or facing == FACING_NW or facing == FACING_FWD_W


static func human_needs_flip_facing(facing: String) -> bool:
	return human_walk_needs_flip(facing)


static func human_hair_folder(pose: String, stride: String) -> String:
	match stride:
		"front":
			return "front"
		"back":
			return "back"
		"up_l", "up_r":
			return "nw"
		"side_l", "side_r":
			return "se"
		"idle":
			match pose:
				FACING_HUMAN_FRONT:
					return "front"
				FACING_HUMAN_BACK:
					return "back"
				FACING_NW, FACING_NE:
					return "nw"
				_:
					return "se"
		_:
			return "se"


static func human_hair_wants_mirror(pose: String, stride: String = "idle") -> bool:
	match stride:
		"side_l":
			return true
		"up_l":
			# Parent flip already faces left; keep authored NW hair.
			return false
		"up_r":
			return true  # NE from NW sheets
		"idle":
			return pose == FACING_SW or pose == FACING_NE
		_:
			return false


## Map legacy facing+anim call sites onto pose/stride.
## NW/NE reuse left/right (SW/SE) idle and side-walk sheets.
static func human_pose_stride_from_facing_anim(facing: String, anim: String) -> Dictionary:
	var pose := FACING_SE
	match facing:
		FACING_SW, FACING_LEFT, FACING_NW:
			pose = FACING_SW
		FACING_SE, FACING_RIGHT, FACING_NE:
			pose = FACING_SE
		FACING_HUMAN_FRONT, FACING_FRONT, FACING_FWD_E, "down":
			pose = FACING_HUMAN_FRONT
		FACING_HUMAN_BACK, FACING_BACK, "up":
			pose = FACING_HUMAN_BACK
		FACING_FWD_W:
			pose = FACING_HUMAN_FRONT
		_:
			pose = FACING_SE
	if anim != ANIM_WALK:
		return {"pose": pose, "stride": "idle"}
	match pose:
		FACING_HUMAN_FRONT:
			return {"pose": FACING_HUMAN_FRONT, "stride": "front"}
		FACING_HUMAN_BACK:
			return {"pose": FACING_HUMAN_BACK, "stride": "back"}
		FACING_SW:
			return {"pose": FACING_SW, "stride": "side_l"}
		_:
			return {"pose": FACING_SE, "stride": "side_r"}


## Collapse leftover NW/NE / up_* calls onto left/right sheets.
static func human_canonicalize_pose_stride(pose: String, stride: String) -> Dictionary:
	var next_pose := pose
	var next_stride := stride
	match pose:
		FACING_NW:
			next_pose = FACING_SW
			if stride == "up_l":
				next_stride = "side_l"
		FACING_NE:
			next_pose = FACING_SE
			if stride == "up_r":
				next_stride = "side_r"
		_:
			pass
	if next_stride == "up_l":
		next_pose = FACING_SW
		next_stride = "side_l"
	elif next_stride == "up_r":
		next_pose = FACING_SE
		next_stride = "side_r"
	return {"pose": next_pose, "stride": next_stride}


static func human_body_source_facing(facing: String, anim: String) -> String:
	# Legacy helper for older call sites.
	var mapped := human_pose_stride_from_facing_anim(facing, anim)
	return human_body_sheet_side(str(mapped.pose), str(mapped.stride))


static func human_walk_source_facing(facing: String) -> String:
	return human_body_source_facing(facing, ANIM_WALK)


static func human_is_hair_layer(layer_id: String) -> bool:
	return layer_id.begins_with("hair_bottom_") or layer_id.begins_with("hair_top_")


static func human_hair_bob_y(
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
	frame: int,
) -> float:
	var reference := reference_texture_human(pose, stride, frame, appearance)
	if reference == null:
		return 0.0
	var bounds := texture_content_bounds(reference)
	if bounds.z < bounds.x:
		return 0.0
	# Body taller (smaller min_y) → negative → hair moves up with the head.
	return float(bounds.y - HUMAN_HAIR_BOB_BASELINE_TOP)


## Curly hair is authored 1px off on several mirrored / north facings.
static func human_curly_hair_nudge_x(
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
) -> float:
	if appearance == null or not is_human_appearance(appearance):
		return 0.0
	var style := clampi(appearance.bangs_index, 0, HUMAN_HAIR_STYLE_COUNT - 1) + 1
	## Style 2 only — other single-piece styles must not inherit curly fixes.
	if style != 2:
		return 0.0
	var parent_flip := human_needs_flip(pose, stride)
	# SE curly idle facing left needs -1. Walking left is already correct — do not nudge.
	if stride == "idle" and pose == FACING_SW:
		return -1.0
	if stride == "side_l":
		return 0.0
	# NW sheet (idle NW/NE, up-diagonals).
	var uses_nw_sheet := (
		stride == "up_l"
		or stride == "up_r"
		or (stride == "idle" and (pose == FACING_NW or pose == FACING_NE))
	)
	if not uses_nw_sheet:
		return 0.0
	if human_hair_wants_mirror(pose, stride):
		# NE (mirrored NW): 1px too far right.
		return 1.0 if parent_flip else -1.0
	# NW: 1px too far left.
	return -1.0 if parent_flip else 1.0


## Curly SE hair sits 1px high on left/right idle + side walk.
static func human_curly_side_nudge_y(
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
) -> float:
	if appearance == null or not is_human_appearance(appearance):
		return 0.0
	var style := clampi(appearance.bangs_index, 0, HUMAN_HAIR_STYLE_COUNT - 1) + 1
	## Style 2 only — other single-piece styles must not inherit curly fixes.
	if style != 2:
		return 0.0
	if stride == "side_l" or stride == "side_r":
		return 1.0
	if stride == "idle" and (pose == FACING_SW or pose == FACING_SE):
		return 1.0
	return 0.0


## NW/NE idle eyes sit off the flipped/side-walk body during up-diagonal composite.
static func human_composite_head_nudge_x(stride: String) -> float:
	# up_l: parent flipped, eyes too far left of flipped SW head → local -1 (screen right).
	# up_r: eyes too far right of SW head → local -1 (screen left).
	if stride == "up_l" or stride == "up_r":
		return -1.0
	return 0.0


## Front idle + front walk: eyes_rest / iris sit 1px too high on every frame.
static func human_front_eye_nudge_y(pose: String, stride: String) -> float:
	if pose == FACING_HUMAN_FRONT or stride == "front":
		return 1.0
	return 0.0


## Tall side idle/walk: shared short hair sits 1px too low on the taller head.
static func human_tall_side_hair_nudge_y(
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
) -> float:
	if appearance == null or not appearance.is_tall_body():
		return 0.0
	if stride == "side_l" or stride == "side_r":
		return -1.0
	if stride == "idle" and (pose == FACING_SW or pose == FACING_SE):
		return -1.0
	return 0.0


## Tall curly hair sits 1px high on left/right idle + side walk.
static func human_tall_curly_side_nudge_y(
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
) -> float:
	if appearance == null or not appearance.is_tall_body():
		return 0.0
	var style := clampi(appearance.bangs_index, 0, HUMAN_HAIR_STYLE_COUNT - 1) + 1
	if style != 2:
		return 0.0
	if stride == "side_l" or stride == "side_r":
		return 1.0
	if stride == "idle" and (pose == FACING_SW or pose == FACING_SE):
		return 1.0
	return 0.0


## Tall facing-left eyes: nudge 1px screen-right (local sign depends on parent flip).
static func human_tall_left_eye_nudge_x(
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
) -> float:
	if appearance == null or not appearance.is_tall_body():
		return 0.0
	# side_l / up_l: parent flip turns local -x into screen right.
	if stride == "side_l":
		return -1.0
	# SW idle: authored left-facing sheet, no parent flip.
	if stride == "idle" and pose == FACING_SW:
		return 1.0
	return 0.0


## Tall SE idle / side-walk eye bob (y: +1 = down, -1 = up).
## Side walk: down down up up down down up across frames 1–7.
static func human_tall_side_eye_nudge_y(
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
	frame: int,
) -> float:
	if appearance == null or not appearance.is_tall_body():
		return 0.0
	if stride == "side_l" or stride == "side_r":
		match clampi(frame, 1, HUMAN_WALK_FRAME_COUNT):
			1:
				return 0.0
			2:
				return -1.0
			3:
				return -2.0
			4:
				return -1.0
			5:
				return 0.0	
			6:
				return -1.0
			7:
				return -2.0
			_:
				return 0.0
	if stride == "idle" and pose == FACING_SE:
		# Idle still uses the swapped 2-frame fix.
		if frame == 1:
			return 0.0
		if frame == 2:
			return -2.0
	return 0.0


static func human_frame_count(anim: String) -> int:
	return HUMAN_WALK_FRAME_COUNT if anim == ANIM_WALK else HUMAN_IDLE_FRAME_COUNT


## Opaque content bounds in texture pixels: [min_x, min_y, max_x, max_y].
## Empty (max < min) if the texture has no visible pixels.
static func texture_content_bounds(texture: Texture2D) -> Vector4i:
	if texture == null:
		return Vector4i(0, 0, -1, -1)
	var cache_key := texture.resource_path
	if cache_key.is_empty():
		cache_key = str(texture.get_instance_id())
	if _content_bounds_cache.has(cache_key):
		return _content_bounds_cache[cache_key] as Vector4i
	var image := texture.get_image()
	if image == null:
		var empty := Vector4i(0, 0, -1, -1)
		_content_bounds_cache[cache_key] = empty
		return empty
	if image.is_compressed():
		image = image.duplicate()
		image.decompress()
	var w := image.get_width()
	var h := image.get_height()
	var min_x := w
	var min_y := h
	var max_x := -1
	var max_y := -1
	for y in h:
		for x in w:
			if image.get_pixel(x, y).a > 0.04:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	var bounds := Vector4i(0, 0, -1, -1) if max_x < 0 else Vector4i(min_x, min_y, max_x, max_y)
	_content_bounds_cache[cache_key] = bounds
	return bounds


static func texture_content_height(texture: Texture2D) -> float:
	var bounds := texture_content_bounds(texture)
	if bounds.z < bounds.x:
		return float(texture.get_height()) if texture != null else 1.0
	return float(bounds.w - bounds.y + 1)


static func texture_bottom_pad(texture: Texture2D) -> float:
	if texture == null:
		return 0.0
	var bounds := texture_content_bounds(texture)
	if bounds.z < bounds.x:
		return 0.0
	return float(texture.get_height() - 1 - bounds.w)


static func _get_anchor_store() -> Resource:
	if not _anchor_store_loaded:
		_anchor_store_loaded = true
		if ResourceLoader.exists(_ANCHOR_STORE_SCRIPT.STORE_PATH):
			_anchor_store = load(_ANCHOR_STORE_SCRIPT.STORE_PATH)
	return _anchor_store


static func reload_anchor_store() -> void:
	_anchor_store = null
	_anchor_store_loaded = false


## Baked face point on the body frame, in texture pixels. Vector2.INF when the
## state has no baked anchor (callers fall back to the legacy nudge path).
static func human_face_anchor(
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
	frame: int,
) -> Vector2:
	if not use_face_anchors:
		return Vector2.INF
	var store := _get_anchor_store()
	if store == null:
		return Vector2.INF
	var body := (
		CharacterAppearance.BODY_TYPE_TALL
		if appearance != null and appearance.is_tall_body()
		else CharacterAppearance.BODY_TYPE_SHORT
	)
	return store.call("face_anchor", body, pose, stride, frame) as Vector2


## Opaque-pixel center of the eye art for a head state (its own registration
## point). Anchor placement = face_anchor - this. Vector2.INF if unmeasurable.
static func human_eye_content_center(
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
	frame: int,
) -> Vector2:
	var head_side := human_head_sheet_side(pose, stride)
	var head_anim := human_head_anim(stride)
	var hf := clampi(frame, 1, human_frame_count(head_anim))
	var path := "%s/%s/frame_%d/eyes_rest.png" % [head_side, head_anim, hf]
	var texture := _load_texture(asset_root(appearance), path)
	if texture == null:
		return Vector2.INF
	var bounds := texture_content_bounds(texture)
	if bounds.z < bounds.x:
		return Vector2.INF
	return Vector2(
		float(bounds.x + bounds.z + 1) * 0.5,
		float(bounds.y + bounds.w + 1) * 0.5,
	)


## 1-based hair style id used for scalp anchors (from bangs / top piece).
static func human_hair_style_id(appearance: CharacterAppearance) -> int:
	if appearance == null:
		return 1
	return clampi(appearance.bangs_index, 0, HUMAN_HAIR_STYLE_COUNT - 1) + 1


## Baked scalp / hair attach point. Vector2.INF when missing.
static func human_scalp_anchor(
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
	frame: int,
) -> Vector2:
	if not use_face_anchors:
		return Vector2.INF
	var store := _get_anchor_store()
	if store == null:
		return Vector2.INF
	var body := (
		CharacterAppearance.BODY_TYPE_TALL
		if appearance != null and appearance.is_tall_body()
		else CharacterAppearance.BODY_TYPE_SHORT
	)
	var style := human_hair_style_id(appearance)
	return store.call("scalp_anchor", body, pose, stride, frame, style) as Vector2


## Opaque-pixel center of the top hair piece for this style/facing.
## Anchor placement = scalp_anchor - this. Vector2.INF if unmeasurable.
static func human_hair_content_center(
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
) -> Vector2:
	var style := human_hair_style_id(appearance)
	var folder := human_hair_folder(pose, stride)
	var path := "hair/%d/%s/top_medium.png" % [style, folder]
	## Hair art always lives under customization_v3/ (tall reuses it).
	var texture := _load_texture(ROOT_HUMAN, path)
	if texture == null:
		return Vector2.INF
	var bounds := texture_content_bounds(texture)
	if bounds.z < bounds.x:
		return Vector2.INF
	return Vector2(
		float(bounds.x + bounds.z + 1) * 0.5,
		float(bounds.y + bounds.w + 1) * 0.5,
	)


static func side_clothing_layer_offset(
	appearance: CharacterAppearance,
	facing: String,
	frame: int,
	layer_id: String,
	anim: String = ANIM_IDLE,
	stride: String = "",
) -> Vector2:
	if is_human_appearance(appearance):
		var mapped := human_pose_stride_from_facing_anim(facing, anim)
		var pose := str(mapped.pose)
		var use_stride := stride if not stride.is_empty() else str(mapped.stride)
		var offset := Vector2.ZERO
		if human_is_hair_layer(layer_id):
			# Anchor path: hair lands on the baked scalp point for this body frame.
			var scalp := human_scalp_anchor(appearance, pose, use_stride, frame)
			if scalp.is_finite():
				var hair_center := human_hair_content_center(appearance, pose, use_stride)
				if hair_center.is_finite():
					return scalp - hair_center
			# Legacy nudge path for states without baked scalp anchors.
			offset.y = human_hair_bob_y(appearance, pose, use_stride, frame)
			offset.y += human_curly_side_nudge_y(appearance, pose, use_stride)
			offset.y += human_tall_side_hair_nudge_y(appearance, pose, use_stride)
			offset.y += human_tall_curly_side_nudge_y(appearance, pose, use_stride)
			offset.x += human_curly_hair_nudge_x(appearance, pose, use_stride)
		elif human_is_head_layer(layer_id):
			# Anchor path: eyes land on the baked face point for this body frame.
			var anchor := human_face_anchor(appearance, pose, use_stride, frame)
			if anchor.is_finite():
				var eye_center := human_eye_content_center(appearance, pose, use_stride, frame)
				if eye_center.is_finite():
					return anchor - eye_center
			# Legacy nudge path for states without baked anchors.
			# Side/diagonal eye frames already bob in-art; only front needs a code bob.
			if pose == FACING_HUMAN_FRONT or use_stride == "front":
				offset.y = human_hair_bob_y(appearance, pose, use_stride, frame)
			offset.y += human_front_eye_nudge_y(pose, use_stride)
			offset.y += human_tall_side_eye_nudge_y(appearance, pose, use_stride, frame)
			offset.x += human_composite_head_nudge_x(use_stride)
			offset.x += human_tall_left_eye_nudge_x(appearance, pose, use_stride)
		return offset
	if is_v2_appearance(appearance):
		return _v2_layer_offset(facing, frame, layer_id)
	if not is_side_facing(facing):
		return Vector2.ZERO
	match layer_id:
		"top_fill", "top_outline", "bottoms_fill", "bottoms_outline":
			pass
		_:
			return Vector2.ZERO
	# Frame 3 bottoms already follow the stepped body pose; only tops keep the extra bias.
	if frame == 3 and (layer_id == "bottoms_fill" or layer_id == "bottoms_outline"):
		return Vector2.ZERO
	var x := SIDE_CLOTHING_ALIGN_PX if facing == FACING_LEFT else -SIDE_CLOTHING_ALIGN_PX
	return Vector2(x, 0.0)


static func _v2_layer_offset(facing: String, frame: int, layer_id: String) -> Vector2:
	var side := normalize_facing(facing)
	if side == FACING_RIGHT:
		match layer_id:
			"dress", "style_hair":
				return Vector2(V2_RIGHT_OVERLAY_NUDGE_PX, 0.0)
			_:
				pass
	if frame == 3 and (side == FACING_FRONT or side == FACING_BACK):
		match layer_id:
			"skin_fill", "body_outline":
				return Vector2(V2_FRONT_FRAME3_BODY_NUDGE_PX, 0.0)
			_:
				pass
	return Vector2.ZERO


static func normalize_facing(facing: String, appearance: CharacterAppearance = null) -> String:
	if is_human_appearance(appearance):
		match facing:
			FACING_SW, FACING_LEFT, FACING_NW:
				return FACING_SW
			FACING_SE, FACING_RIGHT, FACING_NE:
				return FACING_SE
			FACING_HUMAN_FRONT, FACING_FRONT, FACING_FWD_E, "down":
				return FACING_HUMAN_FRONT
			FACING_HUMAN_BACK, FACING_BACK, "up":
				return FACING_HUMAN_BACK
			FACING_FWD_W:
				return FACING_FWD_W
			_:
				return FACING_SE
	match facing:
		FACING_BACK:
			return FACING_BACK
		FACING_LEFT:
			return FACING_LEFT
		FACING_RIGHT:
			return FACING_RIGHT
		_:
			return FACING_FRONT


static func layer_specs_for_facing(
	facing: String,
	appearance: CharacterAppearance = null,
	anim: String = ANIM_IDLE,
) -> Array:
	var side := normalize_facing(facing, appearance)
	if is_human_appearance(appearance):
		if human_is_back_view(side):
			# Back / NW / NE: no face on pure back walk; NW/NE idle keep eyes.
			if anim == ANIM_WALK and side == FACING_HUMAN_BACK:
				return HUMAN_BODY_LAYER_SPECS
			if anim == ANIM_WALK and human_is_north_facing(side) and side != FACING_HUMAN_BACK:
				# Shouldn't hit often; composite uses idle head.
				return HUMAN_NORTH_LAYER_SPECS
			return HUMAN_NORTH_LAYER_SPECS
		return HUMAN_LAYER_SPECS
	if is_v2_appearance(appearance):
		match side:
			FACING_BACK:
				return V2_BACK_LAYER_SPECS
			FACING_LEFT, FACING_RIGHT:
				return V2_SIDE_LAYER_SPECS
			_:
				return V2_FRONT_LAYER_SPECS
	match side:
		FACING_BACK:
			return BACK_LAYER_SPECS
		FACING_LEFT, FACING_RIGHT:
			return SIDE_LAYER_SPECS
		_:
			return FRONT_LAYER_SPECS


static func layer_specs_for_human_stride(pose: String, stride: String) -> Array:
	# Pure back: no face.
	if stride == "back" or (stride == "idle" and pose == FACING_HUMAN_BACK):
		return HUMAN_BODY_LAYER_SPECS
	return HUMAN_LAYER_SPECS


static func load_texture(relative_path: String, appearance: CharacterAppearance = null) -> Texture2D:
	return _load_texture(asset_root(appearance), relative_path)


static func preload_appearance(appearance: CharacterAppearance) -> void:
	var resolved := appearance if appearance != null else CharacterAppearance.defaults()
	if is_human_appearance(resolved):
		for pose: String in [
			FACING_HUMAN_FRONT,
			FACING_HUMAN_BACK,
			FACING_SE,
			FACING_SW,
		]:
			for frame: int in range(1, HUMAN_IDLE_FRAME_COUNT + 1):
				resolve_human_state_layers(resolved, pose, "idle", frame, frame)
		for entry: Dictionary in [
			{"pose": FACING_HUMAN_FRONT, "stride": "front"},
			{"pose": FACING_HUMAN_BACK, "stride": "back"},
			{"pose": FACING_SE, "stride": "side_r"},
			{"pose": FACING_SW, "stride": "side_l"},
		]:
			for frame: int in range(1, HUMAN_WALK_FRAME_COUNT + 1):
				resolve_human_state_layers(
					resolved, str(entry.pose), str(entry.stride), frame, 1
				)
		return
	var facings: Array[String] = [FACING_FRONT, FACING_BACK, FACING_LEFT, FACING_RIGHT]
	for facing: String in facings:
		for frame: int in [1, 2, 3]:
			resolve_layers(resolved, facing, frame)


static func resolve_layer_path(
	appearance: CharacterAppearance,
	facing: String,
	frame: int,
	spec: Dictionary,
	anim: String = ANIM_IDLE,
) -> String:
	var side := normalize_facing(facing, appearance)
	if is_human_appearance(appearance):
		var mapped := human_pose_stride_from_facing_anim(side, anim)
		var pose := str(mapped.pose)
		var stride := str(mapped.stride)
		var body_side := human_body_sheet_side(pose, stride)
		var body_anim := human_body_anim(stride)
		var head_side := human_head_sheet_side(pose, stride)
		var head_anim := human_head_anim(stride)
		if str(spec.get("kind", "")) == "human_hair":
			return _resolve_human_hair_path(spec, appearance, pose, stride)
		if human_is_head_layer(str(spec.get("id", ""))):
			var hf := clampi(frame, 1, human_frame_count(head_anim))
			return _resolve_human_layer_path(spec, head_side, hf, head_anim)
		var bf := clampi(frame, 1, human_frame_count(body_anim))
		return _resolve_human_layer_path(spec, body_side, bf, body_anim)
	return _resolve_layer_path(spec, appearance, side, clampi(frame, 1, 3))


static func resolve_preview_layers(
	appearance: CharacterAppearance,
	frame: int = -1,
) -> Array:
	var resolved := appearance if appearance != null else CharacterAppearance.defaults()
	if is_human_appearance(resolved):
		var human_frame := HUMAN_PREVIEW_FRAME if frame < 0 else frame
		return resolve_human_state_layers(resolved, FACING_SE, "idle", human_frame, human_frame)
	var preview_frame := PREVIEW_FRAME if frame < 0 else frame
	return resolve_layers(resolved, FACING_FRONT, preview_frame)


static func resolve_human_state_layers(
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
	body_frame: int,
	head_frame: int = -1,
) -> Array:
	var resolved := appearance if appearance != null else CharacterAppearance.defaults()
	var canonical := human_canonicalize_pose_stride(pose, stride)
	pose = str(canonical.pose)
	stride = str(canonical.stride)
	var root := asset_root(resolved)
	var specs: Array = layer_specs_for_human_stride(pose, stride)
	var body_side := human_body_sheet_side(pose, stride)
	var body_anim := human_body_anim(stride)
	var head_side := human_head_sheet_side(pose, stride)
	var head_anim := human_head_anim(stride)
	var bf := clampi(body_frame, 1, human_frame_count(body_anim))
	var hf := clampi(head_frame if head_frame > 0 else body_frame, 1, human_frame_count(head_anim))
	var layers: Array = []
	for spec in specs:
		var path := ""
		var is_hair := str(spec.get("kind", "")) == "human_hair"
		if is_hair:
			path = _resolve_human_hair_path(spec, resolved, pose, stride)
		elif human_is_head_layer(str(spec.id)):
			path = _resolve_human_layer_path(spec, head_side, hf, head_anim)
		else:
			path = _resolve_human_layer_path(spec, body_side, bf, body_anim)
		var tint_key: String = spec.get("tint", "")
		var tint_mode: String = spec.get("tint_mode", "shader")
		# Hair lives under customization_v3/; tall body only swaps skin/eyes sheets.
		var texture_root := ROOT_HUMAN if is_hair else root
		var texture := _load_texture(texture_root, path)
		if texture == null:
			continue
		layers.append({
			"id": spec.id,
			"texture": texture,
			"tint": _resolve_tint(tint_key, resolved),
			"tint_mode": tint_mode,
			"hair_mirror": human_is_hair_layer(str(spec.id)) and human_hair_wants_mirror(pose, stride),
		})
	return layers


static func resolve_layers(
	appearance: CharacterAppearance,
	facing: String,
	frame: int,
	anim: String = ANIM_IDLE,
) -> Array:
	var resolved := appearance if appearance != null else CharacterAppearance.defaults()
	if is_human_appearance(resolved):
		var mapped := human_pose_stride_from_facing_anim(facing, anim)
		return resolve_human_state_layers(
			resolved, str(mapped.pose), str(mapped.stride), frame, frame
		)
	var side := normalize_facing(facing, resolved)
	var root := asset_root(resolved)
	var specs: Array = layer_specs_for_facing(side, resolved, anim)
	var clamped_frame := clampi(frame, 1, 3)
	var layers: Array = []
	for spec in specs:
		var path := _resolve_layer_path(spec, resolved, side, clamped_frame)
		var tint_key: String = spec.get("tint", "")
		var tint_mode: String = spec.get("tint_mode", "shader")
		var texture := _load_texture(root, path)
		layers.append({
			"id": spec.id,
			"texture": texture,
			"tint": _resolve_tint(tint_key, resolved),
			"tint_mode": tint_mode,
			"hair_mirror": false,
		})
	return layers


static func reference_texture_human(
	pose: String,
	stride: String,
	frame: int = 1,
	appearance: CharacterAppearance = null,
) -> Texture2D:
	var body_side := human_body_sheet_side(pose, stride)
	var body_anim := human_body_anim(stride)
	var clamped := clampi(frame, 1, human_frame_count(body_anim))
	return _load_texture(
		asset_root(appearance),
		"%s/%s/frame_%d/skin_medium.png" % [body_side, body_anim, clamped],
	)


static func reference_texture(facing: String, frame: int = PREVIEW_FRAME, appearance: CharacterAppearance = null, anim: String = ANIM_IDLE) -> Texture2D:
	var resolved := appearance if appearance != null else CharacterAppearance.defaults()
	var side := normalize_facing(facing, resolved)
	if is_human_appearance(resolved):
		var mapped := human_pose_stride_from_facing_anim(facing, anim)
		return reference_texture_human(str(mapped.pose), str(mapped.stride), frame, resolved)
	var clamped_frame := clampi(frame, 1, 3)
	if is_side_facing(side) and not is_v2_appearance(appearance):
		# Side hair overlays are authored for the neutral pose; keep feet anchored there
		# while leg/body textures animate so outlines do not stack on the back.
		clamped_frame = PREVIEW_FRAME
	return _load_texture(
		asset_root(appearance),
		"base/%s/frame_%d/body_outline.png" % [side, clamped_frame],
	)


static func _resolve_layer_path(
	spec: Dictionary,
	appearance: CharacterAppearance,
	side: String,
	frame: int,
) -> String:
	if is_v2_appearance(appearance):
		return _resolve_v2_layer_path(spec, appearance, side, frame)
	return _resolve_legacy_layer_path(spec, appearance, side, frame)


static func _resolve_human_layer_path(
	spec: Dictionary,
	side: String,
	frame: int,
	anim: String,
) -> String:
	if spec.kind == "human_hair":
		return ""
	if spec.kind != "human_frame":
		return ""
	return "%s/%s/frame_%d/%s" % [side, anim, frame, spec.file]


static func _resolve_human_hair_path(
	spec: Dictionary,
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
) -> String:
	if spec.kind != "human_hair":
		return ""
	var half := str(spec.get("half", "top"))
	var tone := str(spec.get("tone", "medium"))
	var style := 1
	if half == "bottom":
		style = clampi(appearance.hair_index, 0, HUMAN_HAIR_STYLE_COUNT - 1) + 1
		# Curly (and similar) ships as a single top piece.
		if HUMAN_SINGLE_PIECE_HAIR_STYLES.has(style):
			return ""
	else:
		style = clampi(appearance.bangs_index, 0, HUMAN_HAIR_STYLE_COUNT - 1) + 1
	var folder := human_hair_folder(pose, stride)
	return "hair/%d/%s/%s_%s.png" % [style, folder, half, tone]


static func _resolve_v2_layer_path(
	spec: Dictionary,
	appearance: CharacterAppearance,
	side: String,
	frame: int,
) -> String:
	match spec.kind:
		"base_frame":
			return "base/%s/frame_%d/%s" % [side, frame, spec.file]
		"dress_frame":
			return "dress/%s/frame_%d.png" % [side, frame]
		"hair_facing":
			var style := clampi(appearance.hair_index, 0, V2_HAIR_STYLE_COUNT - 1) + 1
			return "hair/%d/%s.png" % [style, side]
		_:
			return ""


static func _resolve_legacy_layer_path(
	spec: Dictionary,
	appearance: CharacterAppearance,
	side: String,
	frame: int,
) -> String:
	match spec.kind:
		"base_frame":
			var path := "base/%s/frame_%d/%s" % [side, frame, spec.file]
			if _texture_exists(ROOT_LEGACY, path):
				return path
			if spec.file == "shoes_fill.png" and frame != PREVIEW_FRAME:
				return "base/%s/frame_%d/shoes_fill.png" % [side, PREVIEW_FRAME]
			return path
		"shared":
			return spec.path
		"hair_fixed":
			if is_side_facing(side):
				return "base/%s/frame_%d/%s" % [side, frame, spec.file]
			return "hair/%s/%s" % [side, spec.file]
		"hair_bottom_fill":
			return "hair/%s/bottom_%d_fill.png" % [side, appearance.hair_index + 1]
		"hair_bottom_outline":
			return "hair/%s/bottom_%d_outline.png" % [side, appearance.hair_index + 1]
		"hair_top_fill":
			return "hair/%s/top_%d_fill.png" % [side, appearance.bangs_index + 1]
		"hair_top_outline":
			return "hair/%s/top_%d_outline.png" % [side, appearance.bangs_index + 1]
		"bottoms_fill":
			return _bottoms_fill_path(appearance.bottoms_index, frame, side)
		"bottoms_outline":
			return _bottoms_outline_path(appearance.bottoms_index, frame, side)
		"top_fill":
			return _top_fill_path(appearance.top_index, frame, side)
		"top_outline":
			return _top_outline_path(appearance.top_index, frame, side)
		_:
			return ""


static func _top_asset_style(top_index: int, side: String) -> int:
	var slot := clampi(top_index, 0, TOP_SIDE_ASSET_STYLES.size() - 1)
	if is_side_facing(side):
		return TOP_SIDE_ASSET_STYLES[slot]
	return TOP_FRONT_BACK_ASSET_STYLES[slot]


static func _top_fill_path(top_index: int, frame: int, side: String) -> String:
	var style_num := _top_asset_style(top_index, side)
	if side == FACING_BACK:
		return "tops/style_%d/back_%d.png" % [style_num, frame]
	if is_side_facing(side):
		return "tops/style_%d/%s/frame_%d_fill.png" % [style_num, side, frame]
	return "tops/style_%d/frame_%d_fill.png" % [style_num, frame]


static func _top_outline_path(top_index: int, frame: int, side: String) -> String:
	var style_num := _top_asset_style(top_index, side)
	if side == FACING_BACK:
		return ""
	if is_side_facing(side):
		return "tops/style_%d/%s/frame_%d_outline.png" % [style_num, side, frame]
	return "tops/style_%d/frame_%d_outline.png" % [style_num, frame]


static func _bottoms_fill_path(bottoms_index: int, frame: int, side: String) -> String:
	var style_num := 1 if posmod(bottoms_index, 2) == 0 else 2
	if side == FACING_BACK:
		if style_num == 1:
			return "bottoms/style_1/back_%d.png" % frame
		return "bottoms/style_2/fill.png"
	if is_side_facing(side):
		return "bottoms/style_%d/%s/frame_%d_fill.png" % [style_num, side, frame]
	if style_num == 1:
		return "bottoms/style_1/frame_%d_fill.png" % frame
	return "bottoms/style_2/fill.png"


static func _bottoms_outline_path(bottoms_index: int, frame: int, side: String) -> String:
	var style_num := 1 if posmod(bottoms_index, 2) == 0 else 2
	if side == FACING_BACK:
		if style_num == 1:
			return ""
		return "bottoms/style_2/outline.png"
	if is_side_facing(side):
		return "bottoms/style_%d/%s/frame_%d_outline.png" % [style_num, side, frame]
	if style_num == 1:
		return "bottoms/style_1/frame_%d_outline.png" % frame
	return "bottoms/style_2/outline.png"


static func resolve_tint(tint_key: String, appearance: CharacterAppearance) -> Color:
	return _resolve_tint(tint_key, appearance)


static func _resolve_tint(tint_key: String, appearance: CharacterAppearance) -> Color:
	match tint_key:
		"skin":
			return CharacterColorPalettes.skin_color(appearance.skin_color_index)
		"skin_light":
			return CharacterColorPalettes.skin_light_color(appearance.skin_color_index)
		"skin_dark":
			return CharacterColorPalettes.skin_dark_color(appearance.skin_color_index)
		"hair":
			return CharacterColorPalettes.hair_color(appearance.hair_color_index)
		"hair_light":
			if appearance.hair_highlights_enabled:
				return CharacterColorPalettes.hair_highlight_color(appearance.hair_highlight_color_index)
			return CharacterColorPalettes.hair_light_color(appearance.hair_color_index)
		"hair_dark":
			return CharacterColorPalettes.hair_dark_color(appearance.hair_color_index)
		"eye":
			return CharacterColorPalettes.eye_color(appearance.eye_color_index)
		"shoes":
			return CharacterColorPalettes.shoe_color(appearance.shoes_color_index)
		"top":
			return CharacterColorPalettes.top_color(appearance.top_color_index)
		"bottoms":
			return CharacterColorPalettes.bottoms_color(appearance.bottoms_color_index)
		_:
			return Color.WHITE
