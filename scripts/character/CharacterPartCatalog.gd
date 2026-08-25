class_name CharacterPartCatalog
extends RefCounted

const ROOT_HUMAN := "res://assets/characters/customization_v3/"
const HUMAN_PREVIEW_FRAME := 1
## Fallback idle frame count (unused when breath packs apply).
const HUMAN_IDLE_FRAME_COUNT := 2
## Front/back idle breath art (customization_v3/{front,back}/idle/frame_1..9).
const HUMAN_IDLE_BREATH_FRAME_COUNT := 9
## One breath: hold stand, inhale, hold peak, exhale, hold stand.
const HUMAN_IDLE_BREATH_PLAYBACK: Array[int] = [
	1, 1, 1, 2, 3, 4, 5, 6, 7, 8, 9, 9, 9, 8, 7, 6, 5, 4, 3, 2, 1, 1, 1,
]
## SE/SW idle breath art (customization_v3/{se,sw}/idle/frame_1..8).
const HUMAN_IDLE_BREATH_SIDE_FRAME_COUNT := 8
const HUMAN_IDLE_BREATH_SIDE_PLAYBACK: Array[int] = [
	1, 1, 1, 2, 3, 4, 5, 6, 7, 8, 8, 8, 7, 6, 5, 4, 3, 2, 1, 1, 1,
]
## SE/SW walk sheets (customization_v3/{se,sw}/walk/frame_1..19).
const HUMAN_WALK_FRAME_COUNT := 19
## Front/back walk sheets (customization_v3/{front,back}/walk). Back has no eyes.
## Back disk frames are the forward pack reversed (frame 1 = source 14).
const HUMAN_FRONT_WALK_FRAME_COUNT := 14
## Typical opaque body height inside the 64px human canvas (used for stable world scale).
const HUMAN_CONTENT_HEIGHT_PX := 38.0
const HUMAN_HAIR_STYLE_COUNT := 4
const HUMAN_HAIR_LABELS := ["Curly", "Hair Buns", "Short Swoop", "Long Hair"]
## Styles with only a top hair PNG (no layered bottom piece).
## Curly (1): bottom+top on front; top-only on se/back (missing bottoms skipped).
## Long Hair (4): bottom+top on front/se; top-only on back.
## Buns (2) / Short Swoop (3): top-only everywhere.
const HUMAN_SINGLE_PIECE_HAIR_STYLES := {
	2: true,
	3: true,
}

const FACING_FRONT := "front"
const FACING_BACK := "back"
const FACING_LEFT := "left"
const FACING_RIGHT := "right"
const FACING_SW := "sw"
const FACING_SE := "se"
## Remap aliases only — no ne/nw asset folders.
const FACING_NW := "nw"
const FACING_NE := "ne"
const FACING_HUMAN_FRONT := "front"
const FACING_HUMAN_BACK := "back"
const FACING_FWD_E := "fwd_e"
const FACING_FWD_W := "fwd_w"
const ANIM_IDLE := "idle"
const ANIM_WALK := "walk"
const ANIM_WAND_WAVE := "wand_wave"
## Unique art frames on disk for side (SE/SW) wand_wave.
## Playback ping-pongs: side 1…8…1, front/back 1…7…1.
const HUMAN_WAND_WAVE_FRAME_COUNT := 8
const HUMAN_WAND_WAVE_FRAME_COUNT_CARDINAL := 7
const HUMAN_WAND_WAVE_PLAYBACK: Array[int] = [
	1, 2, 3, 4, 5, 6, 7, 8, 8, 7, 6, 5, 4, 3, 2, 1,
]
const HUMAN_WAND_WAVE_PLAYBACK_CARDINAL: Array[int] = [
	1, 2, 3, 4, 5, 6, 7, 7, 6, 5, 4, 3, 2, 1,
]
## Shared wand prop art (short body). Grip = opaque bottom-center (see human_wand_grip_point).
const WAND_PROP_DIR := "props/wand/"
## Fallback if wand textures fail to load; real grip is measured from opaque pixels.
const WAND_GRIP_POINT := Vector2(24.0, 21.5)
static var _wand_grip_cache := Vector2.INF

const COLOR_OPTION_KEYS := {
	"hair_color": true,
	"hair_highlight_color": true,
	"skin_color": true,
	"eye_color": true,
}

## Bottom hair behind body, top hair over eyes (south / forward / sides).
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

const HUMAN_WAND_LAYER_SPECS := [
	{"id": "wand_dark", "tint": "wand_dark", "kind": "human_wand", "file": "wand_dark.png"},
	{"id": "wand_light", "tint": "wand_light", "kind": "human_wand", "file": "wand_light.png"},
]

## Back idle / back walk: body then hair on top (no face).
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

## Sprite nodes are built once from this union of human layer ids.
const ALL_LAYER_SPECS := HUMAN_LAYER_SPECS + HUMAN_WAND_LAYER_SPECS

static var _texture_cache: Dictionary = {}
static var _content_bounds_cache: Dictionary = {}

## Face/scalp anchors only — no pixel nudges (tools/bake_character_anchors_cli.gd).
const _ANCHOR_STORE_SCRIPT := preload("res://scripts/character/CharacterAnchorStore.gd")
static var use_face_anchors := true
static var _anchor_store: Resource = null
static var _anchor_store_loaded := false


static func clear_texture_cache() -> void:
	_texture_cache.clear()
	_content_bounds_cache.clear()
	_wand_grip_cache = Vector2.INF


static func is_human_appearance(appearance: CharacterAppearance) -> bool:
	return appearance != null and appearance.is_human()


static func asset_root(_appearance: CharacterAppearance = null) -> String:
	return ROOT_HUMAN


static func _cache_key(root: String, relative_path: String) -> String:
	return "%s|%s" % [root, relative_path]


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


static func option_count(key: String, _appearance: CharacterAppearance = null) -> int:
	match key:
		"art_style":
			return 1
		"hair_highlights":
			return 2
		"bangs", "hair":
			return HUMAN_HAIR_STYLE_COUNT
		_:
			if COLOR_OPTION_KEYS.has(key):
				return CharacterColorPalettes.COLOR_COUNT
			return 1


static func option_label(key: String, index: int, _appearance: CharacterAppearance = null) -> String:
	match key:
		"art_style":
			return "Human body"
		"hair_highlights":
			return "Custom" if posmod(index, 2) == 1 else "Auto"
		"bangs", "hair":
			return str(HUMAN_HAIR_LABELS[posmod(index, HUMAN_HAIR_LABELS.size())])
		_:
			if COLOR_OPTION_KEYS.has(key):
				return "Color %d" % (posmod(index, CharacterColorPalettes.COLOR_COUNT) + 1)
			return "Default"


static func is_side_facing(facing: String) -> bool:
	return (
		facing == FACING_LEFT
		or facing == FACING_RIGHT
		or facing == FACING_SW
		or facing == FACING_SE
	)


static func is_diagonal_facing(facing: String) -> bool:
	return (
		facing == FACING_SW
		or facing == FACING_SE
		or facing == FACING_FWD_E
		or facing == FACING_FWD_W
		or facing == FACING_HUMAN_FRONT
		or facing == FACING_HUMAN_BACK
		or facing == FACING_NW
		or facing == FACING_NE
	)


static func human_is_back_view(pose: String) -> bool:
	return pose == FACING_HUMAN_BACK


## Body sheet folder for a pose/stride (files on disk).
static func human_body_sheet_side(pose: String, stride: String) -> String:
	match stride:
		"idle", ANIM_WAND_WAVE:
			return pose
		"front":
			return FACING_HUMAN_FRONT
		"back":
			return FACING_HUMAN_BACK
		"side_r", "up_r":
			return FACING_SE
		"side_l", "up_l":
			return FACING_SW
		_:
			return pose


## Map a movement direction to a human walk state {"pose": String, "stride": String}.
## `horizontal` selects the side poses (caller decides the dominant axis, e.g.
## with hysteresis for joysticks); otherwise front/back comes from the Y sign.
static func human_walk_state(direction: Vector2, horizontal: bool) -> Dictionary:
	if horizontal:
		if direction.x < 0.0:
			return {"pose": FACING_SW, "stride": "side_l"}
		return {"pose": FACING_SE, "stride": "side_r"}
	if direction.y < 0.0:
		return {"pose": FACING_HUMAN_BACK, "stride": "back"}
	return {"pose": FACING_HUMAN_FRONT, "stride": "front"}


static func human_body_anim(stride: String) -> String:
	match stride:
		"idle":
			return ANIM_IDLE
		ANIM_WAND_WAVE:
			return ANIM_WAND_WAVE
		_:
			return ANIM_WALK


static func human_head_sheet_side(pose: String, stride: String) -> String:
	match stride:
		"front":
			return FACING_HUMAN_FRONT
		"back":
			return FACING_HUMAN_BACK
		"side_r", "up_r":
			return FACING_SE
		"side_l", "up_l":
			return FACING_SW
		ANIM_WAND_WAVE:
			match pose:
				FACING_HUMAN_BACK:
					return FACING_HUMAN_BACK
				FACING_SW:
					return FACING_SW
				FACING_SE:
					return FACING_SE
				_:
					return FACING_HUMAN_FRONT
		_:
			return pose


static func human_head_anim(stride: String) -> String:
	# Walk + wand_wave keep idle head sheets so eyes/hair match idle.
	match stride:
		"idle", "front", "side_l", "side_r", "up_l", "up_r", ANIM_WAND_WAVE:
			return ANIM_IDLE
		_:
			return ANIM_WALK


static func human_is_composite_stride(stride: String) -> bool:
	return (
		stride == "front"
		or stride == "side_l"
		or stride == "side_r"
		or stride == "up_l"
		or stride == "up_r"
		or stride == ANIM_WAND_WAVE
	)


## Head sheet frame for a body frame. Composite walks pin to idle frame 1.
static func human_head_frame_for_body(stride: String, body_frame: int) -> int:
	var head_anim := human_head_anim(stride)
	var count := human_frame_count(head_anim, stride)
	if count <= 0:
		return 1
	if human_is_composite_stride(stride):
		return 1
	return clampi(body_frame, 1, count)


static func human_is_head_layer(layer_id: String) -> bool:
	return layer_id == "eyes_rest" or layer_id == "iris"


static func human_needs_flip(_pose: String, _stride: String) -> bool:
	# SW/SE walk (and idle) folders are authored left/right.
	return false


static func human_hair_folder(pose: String, stride: String) -> String:
	match stride:
		"front":
			return "front"
		"back":
			return "back"
		"side_l", "side_r", "up_l", "up_r":
			return "se"
		"idle", ANIM_WAND_WAVE:
			match pose:
				FACING_HUMAN_FRONT:
					return "front"
				FACING_HUMAN_BACK:
					return "back"
				_:
					return "se"
		_:
			return "se"


static func human_hair_wants_mirror(pose: String, stride: String = "idle") -> bool:
	match stride:
		"side_l", "up_l":
			return true
		"idle", ANIM_WAND_WAVE:
			return pose == FACING_SW or pose == FACING_NW
		_:
			return false


static func human_is_wand_layer(layer_id: String) -> bool:
	return layer_id == "wand_dark" or layer_id == "wand_light"


static func human_wand_content_grip() -> Vector2:
	## Bottom-center of opaque wand pixels (ignores transparent padding).
	if _wand_grip_cache.is_finite():
		return _wand_grip_cache
	var min_x := 999
	var max_x := -1
	var max_y := -1
	for file_name in ["wand_dark.png", "wand_light.png"]:
		var tex := _load_texture(ROOT_HUMAN, WAND_PROP_DIR + file_name)
		if tex == null:
			continue
		var bounds := texture_content_bounds(tex)
		if bounds.z < bounds.x:
			continue
		min_x = mini(min_x, bounds.x)
		max_x = maxi(max_x, bounds.z)
		max_y = maxi(max_y, bounds.w)
	if max_x < min_x or max_y < 0:
		_wand_grip_cache = WAND_GRIP_POINT
	else:
		_wand_grip_cache = Vector2(float(min_x + max_x + 1) * 0.5, float(max_y) + 0.5)
	return _wand_grip_cache


static func human_wand_grip_point(pose: String, stride: String) -> Vector2:
	var grip := human_wand_content_grip()
	## Flipped left poses mirror the shared wand art around the 32px canvas.
	if stride == ANIM_WAND_WAVE and (pose == FACING_SW or pose == FACING_NW):
		return Vector2(32.0 - grip.x, grip.y)
	return grip


static func human_wand_wave_stride_for_pose(_pose: String) -> String:
	return ANIM_WAND_WAVE


## Map facing+anim call sites onto pose/stride.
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


## Collapse leftover NW/NE / up_* aliases onto left/right sheets.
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


static func human_is_hair_layer(layer_id: String) -> bool:
	return layer_id.begins_with("hair_bottom_") or layer_id.begins_with("hair_top_")


static func human_supports_idle_breath(pose: String, _appearance: CharacterAppearance = null) -> bool:
	## Front/back (9) and SE/SW (8) idle use breath packs.
	return (
		pose == FACING_HUMAN_FRONT
		or pose == FACING_HUMAN_BACK
		or pose == FACING_SE
		or pose == FACING_SW
	)


static func human_idle_uses_side_breath(pose: String) -> bool:
	return pose == FACING_SE or pose == FACING_SW


static func human_idle_breath_playback(pose: String = "") -> Array[int]:
	if human_idle_uses_side_breath(pose):
		return HUMAN_IDLE_BREATH_SIDE_PLAYBACK
	return HUMAN_IDLE_BREATH_PLAYBACK


static func human_idle_frame_count(pose: String = "", appearance: CharacterAppearance = null) -> int:
	if not human_supports_idle_breath(pose, appearance):
		return HUMAN_IDLE_FRAME_COUNT
	if human_idle_uses_side_breath(pose):
		return HUMAN_IDLE_BREATH_SIDE_FRAME_COUNT
	return HUMAN_IDLE_BREATH_FRAME_COUNT


static func human_wand_wave_frame_count(pose: String = "") -> int:
	if pose == FACING_HUMAN_FRONT or pose == FACING_HUMAN_BACK:
		return HUMAN_WAND_WAVE_FRAME_COUNT_CARDINAL
	return HUMAN_WAND_WAVE_FRAME_COUNT


static func human_wand_wave_playback(pose: String = "") -> Array[int]:
	if pose == FACING_HUMAN_FRONT or pose == FACING_HUMAN_BACK:
		return HUMAN_WAND_WAVE_PLAYBACK_CARDINAL
	return HUMAN_WAND_WAVE_PLAYBACK


static func human_frame_count(
	anim: String,
	stride: String = "",
	pose: String = "",
	appearance: CharacterAppearance = null,
) -> int:
	if anim == ANIM_WAND_WAVE or stride == ANIM_WAND_WAVE:
		return human_wand_wave_frame_count(pose)
	if anim != ANIM_WALK:
		var idle_pose := pose
		if idle_pose.is_empty():
			match stride:
				"front", FACING_HUMAN_FRONT:
					idle_pose = FACING_HUMAN_FRONT
				"back", FACING_HUMAN_BACK:
					idle_pose = FACING_HUMAN_BACK
				"side_r", FACING_SE:
					idle_pose = FACING_SE
				"side_l", FACING_SW:
					idle_pose = FACING_SW
				_:
					idle_pose = pose
		return human_idle_frame_count(idle_pose, appearance)
	if stride == "front" or stride == "back":
		return HUMAN_FRONT_WALK_FRAME_COUNT
	return HUMAN_WALK_FRAME_COUNT


## Opaque content bounds in texture pixels: [min_x, min_y, max_x, max_y].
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


static func human_face_anchor(
	_appearance: CharacterAppearance,
	pose: String,
	stride: String,
	frame: int,
) -> Vector2:
	if not use_face_anchors:
		return Vector2.INF
	var store := _get_anchor_store()
	if store == null:
		return Vector2.INF
	var body := CharacterAppearance.BODY_TYPE_SHORT
	var point := store.call("face_anchor", body, pose, stride, frame) as Vector2
	## Wand wave reuses idle face placement (composite head).
	if not point.is_finite() and stride == ANIM_WAND_WAVE:
		point = store.call("face_anchor", body, pose, "idle", 1) as Vector2
	return point


static func human_eye_content_center(
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
	frame: int,
) -> Vector2:
	var head_side := human_head_sheet_side(pose, stride)
	var head_anim := human_head_anim(stride)
	var hf := human_head_frame_for_body(stride, frame)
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


static func human_hair_style_id(appearance: CharacterAppearance) -> int:
	if appearance == null:
		return 1
	return clampi(appearance.bangs_index, 0, HUMAN_HAIR_STYLE_COUNT - 1) + 1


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
	var body := CharacterAppearance.BODY_TYPE_SHORT
	var style := human_hair_style_id(appearance)
	var point := store.call("scalp_anchor", body, pose, stride, frame, style) as Vector2
	if not point.is_finite() and stride == ANIM_WAND_WAVE:
		point = store.call("scalp_anchor", body, pose, "idle", 1, style) as Vector2
	return point


static func human_hand_anchor(
	_appearance: CharacterAppearance,
	pose: String,
	stride: String,
	frame: int,
) -> Vector2:
	var store := _get_anchor_store()
	if store == null:
		return Vector2.INF
	var body := CharacterAppearance.BODY_TYPE_SHORT
	return store.call("hand_anchor", body, pose, stride, frame) as Vector2


static func human_hair_content_center(
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
) -> Vector2:
	var style := human_hair_style_id(appearance)
	var folder := human_hair_folder(pose, stride)
	var path := "hair/%d/%s/top_medium.png" % [style, folder]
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


## SW wand_wave body is a clean mirror of SE; SW idle sits 1px left of that
## mirror. Nudge body+wand so the torso doesn't jump when casting left.
static func human_sw_wand_wave_body_nudge(pose: String, stride: String) -> Vector2:
	if stride != ANIM_WAND_WAVE:
		return Vector2.ZERO
	if pose != FACING_SW and pose != FACING_NW:
		return Vector2.ZERO
	return Vector2(-1.0, 0.0)


## Layer offset from baked anchors only. Vector2.ZERO when no anchor / unmeasurable.
static func human_layer_anchor_offset(
	appearance: CharacterAppearance,
	facing: String,
	frame: int,
	layer_id: String,
	anim: String = ANIM_IDLE,
	stride: String = "",
) -> Vector2:
	var mapped := human_pose_stride_from_facing_anim(facing, anim)
	var pose := str(mapped.pose)
	var use_stride := stride if not stride.is_empty() else str(mapped.stride)
	var body_nudge := human_sw_wand_wave_body_nudge(pose, use_stride)
	if human_is_hair_layer(layer_id):
		## Per-frame scalp anchors (incl. wand_wave) + SW body nudge.
		var scalp := human_scalp_anchor(appearance, pose, use_stride, frame)
		if scalp.is_finite():
			var hair_center := human_hair_content_center(appearance, pose, use_stride)
			if hair_center.is_finite():
				return scalp - hair_center + body_nudge
		return body_nudge
	if human_is_wand_layer(layer_id):
		var hand := human_hand_anchor(appearance, pose, use_stride, frame)
		if hand.is_finite():
			return hand - human_wand_grip_point(pose, use_stride) + body_nudge
		return body_nudge
	if human_is_head_layer(layer_id):
		## Per-frame face anchors (incl. wand_wave) + SW body nudge.
		var anchor := human_face_anchor(appearance, pose, use_stride, frame)
		if anchor.is_finite():
			var eye_center := human_eye_content_center(appearance, pose, use_stride, frame)
			if eye_center.is_finite():
				return anchor - eye_center + body_nudge
		return body_nudge
	## Skin / body sheets from the wand_wave folder.
	return body_nudge


static func normalize_facing(facing: String, _appearance: CharacterAppearance = null) -> String:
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


static func layer_specs_for_facing(
	facing: String,
	_appearance: CharacterAppearance = null,
	_anim: String = ANIM_IDLE,
) -> Array:
	if human_is_back_view(normalize_facing(facing)):
		return HUMAN_BODY_LAYER_SPECS
	return HUMAN_LAYER_SPECS


static func layer_specs_for_human_stride(pose: String, stride: String) -> Array:
	var specs: Array = HUMAN_LAYER_SPECS
	if stride == "back" or (stride == "idle" and pose == FACING_HUMAN_BACK):
		specs = HUMAN_BODY_LAYER_SPECS
	elif stride == ANIM_WAND_WAVE and pose == FACING_HUMAN_BACK:
		specs = HUMAN_BODY_LAYER_SPECS
	if stride == ANIM_WAND_WAVE:
		## Facing away: wand is held behind the torso — draw it under body/hair.
		if pose == FACING_HUMAN_BACK:
			return HUMAN_WAND_LAYER_SPECS + specs
		return specs + HUMAN_WAND_LAYER_SPECS
	return specs


static func load_texture(relative_path: String, appearance: CharacterAppearance = null) -> Texture2D:
	return _load_texture(asset_root(appearance), relative_path)


static func preload_appearance(appearance: CharacterAppearance) -> void:
	var resolved := appearance if appearance != null else CharacterAppearance.defaults()
	for pose: String in [
		FACING_HUMAN_FRONT,
		FACING_HUMAN_BACK,
		FACING_SE,
		FACING_SW,
	]:
		for frame: int in range(1, human_idle_frame_count(pose, resolved) + 1):
			resolve_human_state_layers(resolved, pose, "idle", frame, frame)
	for entry: Dictionary in [
		{"pose": FACING_HUMAN_FRONT, "stride": "front"},
		{"pose": FACING_HUMAN_BACK, "stride": "back"},
		{"pose": FACING_SE, "stride": "side_r"},
		{"pose": FACING_SW, "stride": "side_l"},
	]:
		var stride := str(entry.stride)
		var pose_name := str(entry.pose)
		for frame: int in range(1, human_frame_count(ANIM_WALK, stride, pose_name, resolved) + 1):
			resolve_human_state_layers(resolved, pose_name, stride, frame, 1)


static func resolve_preview_layers(
	appearance: CharacterAppearance,
	frame: int = -1,
) -> Array:
	var resolved := appearance if appearance != null else CharacterAppearance.defaults()
	var human_frame := HUMAN_PREVIEW_FRAME if frame < 0 else frame
	return resolve_human_state_layers(resolved, FACING_SE, "idle", human_frame, human_frame)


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
	var bf := clampi(body_frame, 1, human_frame_count(body_anim, stride, pose, resolved))
	var hf := clampi(
		head_frame if head_frame > 0 else body_frame,
		1,
		human_frame_count(head_anim, stride, pose, resolved)
	)
	var layers: Array = []
	for spec in specs:
		var path := ""
		var is_hair := str(spec.get("kind", "")) == "human_hair"
		var is_wand := str(spec.get("kind", "")) == "human_wand"
		if is_hair:
			path = _resolve_human_hair_path(spec, resolved, pose, stride)
		elif is_wand:
			path = _resolve_human_wand_path(spec)
		elif human_is_head_layer(str(spec.id)):
			path = _resolve_human_layer_path(spec, head_side, hf, head_anim)
		else:
			path = _resolve_human_layer_path(spec, body_side, bf, body_anim)
		var tint_key: String = spec.get("tint", "")
		var tint_mode: String = spec.get("tint_mode", "shader")
		# Hair + wand props live under customization_v3/.
		var texture_root := ROOT_HUMAN if (is_hair or is_wand) else root
		var texture := _load_texture(texture_root, path)
		if texture == null:
			continue
		layers.append({
			"id": spec.id,
			"texture": texture,
			"tint": _resolve_tint(tint_key, resolved),
			"tint_mode": tint_mode,
			"hair_mirror": human_is_hair_layer(str(spec.id)) and human_hair_wants_mirror(pose, stride),
			"wand_mirror": is_wand and human_hair_wants_mirror(pose, stride),
		})
	return layers


static func resolve_layers(
	appearance: CharacterAppearance,
	facing: String,
	frame: int,
	anim: String = ANIM_IDLE,
) -> Array:
	var resolved := appearance if appearance != null else CharacterAppearance.defaults()
	var mapped := human_pose_stride_from_facing_anim(facing, anim)
	return resolve_human_state_layers(
		resolved, str(mapped.pose), str(mapped.stride), frame, frame
	)


static func reference_texture_human(
	pose: String,
	stride: String,
	frame: int = 1,
	appearance: CharacterAppearance = null,
) -> Texture2D:
	var body_side := human_body_sheet_side(pose, stride)
	var body_anim := human_body_anim(stride)
	var clamped := clampi(frame, 1, human_frame_count(body_anim, stride, pose, appearance))
	return _load_texture(
		asset_root(appearance),
		"%s/%s/frame_%d/skin_medium.png" % [body_side, body_anim, clamped],
	)


static func reference_texture(
	facing: String,
	frame: int = HUMAN_PREVIEW_FRAME,
	appearance: CharacterAppearance = null,
	anim: String = ANIM_IDLE,
) -> Texture2D:
	var resolved := appearance if appearance != null else CharacterAppearance.defaults()
	var mapped := human_pose_stride_from_facing_anim(facing, anim)
	return reference_texture_human(str(mapped.pose), str(mapped.stride), frame, resolved)


static func _resolve_human_layer_path(
	spec: Dictionary,
	side: String,
	frame: int,
	anim: String,
) -> String:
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
	## Style picker is bangs_index (one Hair row); bottom layers share that style.
	var style := clampi(appearance.bangs_index, 0, HUMAN_HAIR_STYLE_COUNT - 1) + 1
	if half == "bottom" and HUMAN_SINGLE_PIECE_HAIR_STYLES.has(style):
		return ""
	var folder := human_hair_folder(pose, stride)
	return "hair/%d/%s/%s_%s.png" % [style, folder, half, tone]


static func _resolve_human_wand_path(spec: Dictionary) -> String:
	if spec.kind != "human_wand":
		return ""
	return WAND_PROP_DIR + str(spec.file)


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
		"wand_dark":
			return Color(0.42, 0.28, 0.18, 1.0)
		"wand_light":
			return Color(0.82, 0.72, 0.48, 1.0)
		_:
			return Color.WHITE
