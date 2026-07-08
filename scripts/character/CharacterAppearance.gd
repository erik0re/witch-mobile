class_name CharacterAppearance
extends RefCounted

const OPTION_KEYS := [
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
	appearance.bangs_index = _clamp_option_index("bangs", int(data.get("bangs", 0)))
	appearance.hair_index = _clamp_option_index("hair", int(data.get("hair", 0)))
	appearance.hair_color_index = _clamp_option_index("hair_color", int(data.get("hair_color", 0)))
	appearance.skin_color_index = _clamp_option_index("skin_color", int(data.get("skin_color", 0)))
	appearance.eye_color_index = _clamp_option_index("eye_color", int(data.get("eye_color", 0)))
	appearance.shoes_color_index = _clamp_option_index("shoes_color", int(data.get("shoes_color", 0)))
	appearance.top_index = _clamp_option_index("top", int(data.get("top", 0)))
	appearance.top_color_index = _clamp_option_index("top_color", int(data.get("top_color", 0)))
	appearance.bottoms_index = _clamp_option_index("bottoms", int(data.get("bottoms", 0)))
	appearance.bottoms_color_index = _clamp_option_index(
		"bottoms_color",
		int(data.get("bottoms_color", 0)),
	)
	return appearance


static func option_count(key: String) -> int:
	return CharacterPartCatalog.option_count(key)


static func option_label(key: String, index: int) -> String:
	return CharacterPartCatalog.option_label(key, index)


static func _clamp_option_index(key: String, index: int) -> int:
	var count := option_count(key)
	if count <= 0:
		return 0
	return posmod(index, count)


func duplicate_appearance() -> CharacterAppearance:
	return CharacterAppearance.from_dict(to_dict())


func to_dict() -> Dictionary:
	return {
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
	var clamped := _clamp_option_index(key, index)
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
