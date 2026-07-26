class_name CharacterPartCatalog
extends RefCounted

const ROOT_LEGACY := "res://assets/characters/customization/"
const ROOT_V2 := "res://assets/characters/customization_v2/"
const PREVIEW_FRAME := 2
const FACING_FRONT := "front"
const FACING_BACK := "back"
const FACING_LEFT := "left"
const FACING_RIGHT := "right"

const OPTION_LABELS := {
	"art_style": ["New pixel", "Classic"],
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

## Union of every layer id either style may use (sprites are built once).
const ALL_LAYER_SPECS := [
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
	{"id": "style_hair", "tint": "", "kind": "hair_facing"},
	{"id": "hair_bottom_outline", "tint": "", "kind": "hair_bottom_outline"},
	{"id": "hair_top_outline", "tint": "", "kind": "hair_top_outline"},
]

static var _texture_cache: Dictionary = {}


static func clear_texture_cache() -> void:
	_texture_cache.clear()


static func is_v2_appearance(appearance: CharacterAppearance) -> bool:
	return appearance == null or appearance.is_v2()


static func asset_root(appearance: CharacterAppearance) -> String:
	return ROOT_V2 if is_v2_appearance(appearance) else ROOT_LEGACY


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
	if key == "hair" and is_v2_appearance(appearance):
		return V2_HAIR_STYLE_COUNT
	if COLOR_OPTION_KEYS.has(key):
		return CharacterColorPalettes.COLOR_COUNT
	return OPTION_LABELS.get(key, ["Default"]).size()


static func option_label(key: String, index: int, appearance: CharacterAppearance = null) -> String:
	if COLOR_OPTION_KEYS.has(key):
		return "Color %d" % (posmod(index, CharacterColorPalettes.COLOR_COUNT) + 1)
	if key == "hair" and is_v2_appearance(appearance):
		return str(V2_HAIR_LABELS[posmod(index, V2_HAIR_LABELS.size())])
	var options: Array = OPTION_LABELS.get(key, ["Default"])
	if options.is_empty():
		return "Default"
	return str(options[posmod(index, options.size())])


static func is_frame_dependent_kind(kind: String) -> bool:
	match kind:
		"base_frame", "hair_fixed", "bottoms_fill", "bottoms_outline", "top_fill", "top_outline", "dress_frame":
			return true
		_:
			return false


static func is_side_facing(facing: String) -> bool:
	return facing == FACING_LEFT or facing == FACING_RIGHT


static func side_clothing_layer_offset(
	appearance: CharacterAppearance,
	facing: String,
	frame: int,
	layer_id: String,
) -> Vector2:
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


static func normalize_facing(facing: String) -> String:
	match facing:
		FACING_BACK:
			return FACING_BACK
		FACING_LEFT:
			return FACING_LEFT
		FACING_RIGHT:
			return FACING_RIGHT
		_:
			return FACING_FRONT


static func layer_specs_for_facing(facing: String, appearance: CharacterAppearance = null) -> Array:
	var side := normalize_facing(facing)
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


static func load_texture(relative_path: String, appearance: CharacterAppearance = null) -> Texture2D:
	return _load_texture(asset_root(appearance), relative_path)


static func preload_appearance(appearance: CharacterAppearance) -> void:
	var resolved := appearance if appearance != null else CharacterAppearance.defaults()
	var facings := [FACING_FRONT, FACING_BACK, FACING_LEFT, FACING_RIGHT]
	for facing in facings:
		for frame in [1, 2, 3]:
			resolve_layers(resolved, facing, frame)


static func resolve_layer_path(
	appearance: CharacterAppearance,
	facing: String,
	frame: int,
	spec: Dictionary,
) -> String:
	var side := normalize_facing(facing)
	return _resolve_layer_path(spec, appearance, side, clampi(frame, 1, 3))


static func resolve_preview_layers(
	appearance: CharacterAppearance,
	frame: int = PREVIEW_FRAME,
) -> Array:
	return resolve_layers(appearance, FACING_FRONT, frame)


static func resolve_layers(
	appearance: CharacterAppearance,
	facing: String,
	frame: int,
) -> Array:
	var clamped_frame := clampi(frame, 1, 3)
	var side := normalize_facing(facing)
	var resolved := appearance if appearance != null else CharacterAppearance.defaults()
	var root := asset_root(resolved)
	var specs: Array = layer_specs_for_facing(side, resolved)
	var layers: Array = []
	for spec in specs:
		var path := _resolve_layer_path(spec, resolved, side, clamped_frame)
		var tint_key: String = spec.get("tint", "")
		var tint_mode: String = spec.get("tint_mode", "shader")
		layers.append({
			"id": spec.id,
			"texture": _load_texture(root, path),
			"tint": _resolve_tint(tint_key, resolved),
			"tint_mode": tint_mode,
		})
	return layers


static func reference_texture(facing: String, frame: int = PREVIEW_FRAME, appearance: CharacterAppearance = null) -> Texture2D:
	var side := normalize_facing(facing)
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
		"hair":
			return CharacterColorPalettes.hair_color(appearance.hair_color_index)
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
