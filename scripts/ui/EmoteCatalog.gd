class_name EmoteCatalog
extends RefCounted

const BUBBLE_TEX := "res://assets/cottage/interior/speech_bubble.png"
const EYES_SLEEPY := "res://assets/cottage/interior/eyes_sleepy.png"

const EMOTE_HEART := "heart"
const EMOTE_BORED := "bored"
const EMOTE_SLEEP := "sleep"
const EMOTE_SURPRISED := "surprised"
const EMOTE_SAD := "sad"
const EMOTE_HAPPY := "happy"

const EMOTE_ORDER := [
	EMOTE_HEART,
	EMOTE_BORED,
	EMOTE_SLEEP,
	EMOTE_SURPRISED,
	EMOTE_SAD,
	EMOTE_HAPPY,
]

const _DEFS := {
	EMOTE_HEART: {"name": "Heart Eyes", "path": "res://assets/cottage/interior/emote_heart.png"},
	EMOTE_BORED: {"name": "Bored", "path": "res://assets/cottage/interior/emote_bored.png"},
	EMOTE_SLEEP: {"name": "Sleeping", "path": "res://assets/cottage/interior/emote_sleep.png"},
	EMOTE_SURPRISED: {"name": "Surprised", "path": "res://assets/cottage/interior/emote_surprised.png"},
	EMOTE_SAD: {"name": "Sad", "path": "res://assets/cottage/interior/emote_sad.png"},
	EMOTE_HAPPY: {"name": "Happy", "path": "res://assets/cottage/interior/emote_happy.png"},
}

static var _icon_cache: Dictionary = {}


static func display_name(emote_id: String) -> String:
	var def: Variant = _DEFS.get(emote_id, null)
	if def == null:
		return emote_id.capitalize()
	return str((def as Dictionary).get("name", emote_id))


static func texture_path(emote_id: String) -> String:
	var def: Variant = _DEFS.get(emote_id, null)
	if def == null:
		return ""
	return str((def as Dictionary).get("path", ""))


static func icon(emote_id: String) -> Texture2D:
	if _icon_cache.has(emote_id):
		return _icon_cache[emote_id] as Texture2D
	var path := texture_path(emote_id)
	if path.is_empty():
		return null
	var tex := load(path) as Texture2D
	if tex == null:
		return null
	var region := SpriteRegionUtil.opaque_region(tex)
	var atlas := SpriteRegionUtil.make_atlas(tex, region) if region.size != Vector2i.ZERO else tex
	_icon_cache[emote_id] = atlas
	return atlas


static func bubble_texture() -> Texture2D:
	## Same opaque crop as emote icons — sheet is 320×320 with a tiny bubble.
	if _icon_cache.has("__bubble__"):
		return _icon_cache["__bubble__"] as Texture2D
	var tex := load(BUBBLE_TEX) as Texture2D
	if tex == null:
		return null
	var region := SpriteRegionUtil.opaque_region(tex, 0.01)
	var atlas := SpriteRegionUtil.make_atlas(tex, region) if region.size != Vector2i.ZERO else tex
	_icon_cache["__bubble__"] = atlas
	return atlas


static func sleepy_eyes_texture() -> Texture2D:
	var tex := load(EYES_SLEEPY) as Texture2D
	if tex == null:
		return null
	var region := SpriteRegionUtil.opaque_region(tex, 0.01)
	if region.size == Vector2i.ZERO:
		return tex
	return SpriteRegionUtil.make_atlas(tex, region)
