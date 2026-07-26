class_name CharacterAppearance
extends RefCounted

const ART_STYLE_V2 := "v2"
const ART_STYLE_LEGACY := "legacy"

const OPTION_KEYS := [
	"art_style",
	"bangs",
	"hair",
	"hair_color",
	"skin_color",
	"eye_color",
	"shoes_color",
	"top",
	"top_color",
	"bottoms",
	"bottoms_color",
]

var art_style: String = ART_STYLE_V2
var bangs_index := 0
var hair_index := 0
var hair_color_index := 0
var skin_color_index := 0
var eye_color_index := 0
var shoes_color_index := 0
var top_index := 0
var top_color_index := 0
var bottoms_index := 0
var bottoms_color_index := 0


static func defaults() -> CharacterAppearance:
	return CharacterAppearance.new()


static func from_dict(data: Dictionary) -> CharacterAppearance:
	var appearance := CharacterAppearance.new()
	appearance.art_style = _normalize_art_style(str(data.get("art_style", ART_STYLE_V2)))
	appearance.bangs_index = _clamp_option_index("bangs", int(data.get("bangs", 0)), appearance)
	appearance.hair_index = _clamp_option_index("hair", int(data.get("hair", 0)), appearance)
	appearance.hair_color_index = _clamp_option_index("hair_color", int(data.get("hair_color", 0)), appearance)
	appearance.skin_color_index = _clamp_option_index("skin_color", int(data.get("skin_color", 0)), appearance)
	appearance.eye_color_index = _clamp_option_index("eye_color", int(data.get("eye_color", 0)), appearance)
	appearance.shoes_color_index = _clamp_option_index("shoes_color", int(data.get("shoes_color", 0)), appearance)
	appearance.top_index = _clamp_option_index("top", int(data.get("top", 0)), appearance)
	appearance.top_color_index = _clamp_option_index("top_color", int(data.get("top_color", 0)), appearance)
	appearance.bottoms_index = _clamp_option_index("bottoms", int(data.get("bottoms", 0)), appearance)
	appearance.bottoms_color_index = _clamp_option_index(
		"bottoms_color",
		int(data.get("bottoms_color", 0)),
		appearance,
	)
	return appearance


static func option_count(key: String, appearance: CharacterAppearance = null) -> int:
	return CharacterPartCatalog.option_count(key, appearance)


static func option_label(key: String, index: int, appearance: CharacterAppearance = null) -> String:
	return CharacterPartCatalog.option_label(key, index, appearance)


static func _normalize_art_style(value: String) -> String:
	if value == ART_STYLE_LEGACY or value == "classic" or value == "old":
		return ART_STYLE_LEGACY
	return ART_STYLE_V2


static func _clamp_option_index(key: String, index: int, appearance: CharacterAppearance = null) -> int:
	var count := CharacterPartCatalog.option_count(key, appearance)
	if count <= 0:
		return 0
	return posmod(index, count)


func is_v2() -> bool:
	return art_style != ART_STYLE_LEGACY


func duplicate_appearance() -> CharacterAppearance:
	return CharacterAppearance.from_dict(to_dict())


func to_dict() -> Dictionary:
	return {
		"art_style": art_style,
		"bangs": bangs_index,
		"hair": hair_index,
		"hair_color": hair_color_index,
		"skin_color": skin_color_index,
		"eye_color": eye_color_index,
		"shoes_color": shoes_color_index,
		"top": top_index,
		"top_color": top_color_index,
		"bottoms": bottoms_index,
		"bottoms_color": bottoms_color_index,
	}


func get_index(key: String) -> int:
	match key:
		"art_style":
			return 0 if is_v2() else 1
		"bangs":
			return bangs_index
		"hair":
			return hair_index
		"hair_color":
			return hair_color_index
		"skin_color":
			return skin_color_index
		"eye_color":
			return eye_color_index
		"shoes_color":
			return shoes_color_index
		"top":
			return top_index
		"top_color":
			return top_color_index
		"bottoms":
			return bottoms_index
		"bottoms_color":
			return bottoms_color_index
		_:
			return 0


func set_index(key: String, index: int) -> void:
	if key == "art_style":
		art_style = ART_STYLE_V2 if posmod(index, 2) == 0 else ART_STYLE_LEGACY
		hair_index = _clamp_option_index("hair", hair_index, self)
		return
	var clamped := _clamp_option_index(key, index, self)
	match key:
		"bangs":
			bangs_index = clamped
		"hair":
			hair_index = clamped
		"hair_color":
			hair_color_index = clamped
		"skin_color":
			skin_color_index = clamped
		"eye_color":
			eye_color_index = clamped
		"shoes_color":
			shoes_color_index = clamped
		"top":
			top_index = clamped
		"top_color":
			top_color_index = clamped
		"bottoms":
			bottoms_index = clamped
		"bottoms_color":
			bottoms_color_index = clamped


func cycle(key: String, direction: int) -> void:
	set_index(key, get_index(key) + direction)


func matches(other: CharacterAppearance) -> bool:
	if other == null:
		return false
	return to_dict() == other.to_dict()
