class_name BrambleArt
extends RefCounted

const VARIANT_A := 1
const VARIANT_B := 2

const FRAME_PATHS := {
	VARIANT_A: [
		"res://assets/match3/brambles/bramble_a_0.png",
		"res://assets/match3/brambles/bramble_a_1.png",
	],
	VARIANT_B: [
		"res://assets/match3/brambles/bramble_b_0.png",
		"res://assets/match3/brambles/bramble_b_1.png",
	],
}

static var _sprite_frames: SpriteFrames


static func sprite_frames() -> SpriteFrames:
	if _sprite_frames != null:
		return _sprite_frames
	var frames := SpriteFrames.new()
	for variant in [VARIANT_A, VARIANT_B]:
		var anim_name := animation_name(variant)
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, 2.5)
		frames.set_animation_loop(anim_name, true)
		for path in FRAME_PATHS[variant]:
			var texture := load(path) as Texture2D
			if texture != null:
				frames.add_frame(anim_name, texture)
	_sprite_frames = frames
	return _sprite_frames


static func animation_name(variant: int) -> String:
	return "bramble_a" if variant == VARIANT_A else "bramble_b"
