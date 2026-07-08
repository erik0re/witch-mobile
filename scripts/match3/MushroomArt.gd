class_name MushroomArt
extends RefCounted

const VARIANT_1 := 1
const VARIANT_2 := 2
const VARIANT_3 := 3

const TEXTURE_PATHS := {
	VARIANT_1: "res://assets/match3/mushrooms/mushroom_1.png",
	VARIANT_2: "res://assets/match3/mushrooms/mushroom_2.png",
	VARIANT_3: "res://assets/match3/mushrooms/mushroom_3.png",
}

static func texture(variant: int) -> Texture2D:
	var path: String = TEXTURE_PATHS.get(variant, "")
	if path.is_empty():
		return null
	return load(path) as Texture2D


static func all_variants() -> Array[int]:
	return [VARIANT_1, VARIANT_2, VARIANT_3]
