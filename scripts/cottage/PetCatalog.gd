class_name PetCatalog
extends RefCounted

const PET_TOAD := "toad"
const PET_CROW := "crow"
const PET_CAT := "cat"

const ALL_PETS: Array[String] = [PET_TOAD, PET_CROW, PET_CAT]
const MAX_OWNED_PETS := 4
## Cost to adopt the 1st / 2nd / 3rd / 4th pet slot.
const ADOPT_PRICES: Array[int] = [200, 2000, 4000, 8000]
const TRADE_FEE := 100

const ANIM_IDLE := "idle"
const ANIM_IDLE_FIDGET := "idle_fidget"
const ANIM_WALK := "walk"
const ANIM_JUMP := "jump"

const CAT_IDLE_PATHS: Array[String] = [
	"res://assets/cottage/pets/cat/idle_1.png",
	"res://assets/cottage/pets/cat/idle_2.png",
	"res://assets/cottage/pets/cat/idle_3.png",
]
const CAT_WALK_PATHS: Array[String] = [
	"res://assets/cottage/pets/cat/walk_1.png",
	"res://assets/cottage/pets/cat/walk_2.png",
	"res://assets/cottage/pets/cat/walk_3.png",
	"res://assets/cottage/pets/cat/walk_4.png",
	"res://assets/cottage/pets/cat/walk_5.png",
	"res://assets/cottage/pets/cat/walk_6.png",
	"res://assets/cottage/pets/cat/walk_7.png",
	"res://assets/cottage/pets/cat/walk_8.png",
]
const TOAD_IDLE_PATH := "res://assets/cottage/pets/toad/idle_1.png"
const TOAD_JUMP_PATHS: Array[String] = [
	"res://assets/cottage/pets/toad/idle_1.png",
	"res://assets/cottage/pets/toad/jump_2.png",
	"res://assets/cottage/pets/toad/jump_3.png",
	"res://assets/cottage/pets/toad/jump_4.png",
]

static var _frames_by_pet: Dictionary = {} ## pet_id -> SpriteFrames
static var _icon_cache: Dictionary = {} ## "%s:%d" -> Texture2D


static func display_name(pet_id: String) -> String:
	match pet_id:
		PET_TOAD:
			return "Toad"
		PET_CROW:
			return "Crow"
		PET_CAT:
			return "Cat"
		_:
			return "Pet"


static func body_color(pet_id: String) -> Color:
	match pet_id:
		PET_TOAD:
			return Color(0.28, 0.72, 0.34)
		PET_CROW:
			return Color(0.12, 0.12, 0.14)
		PET_CAT:
			return Color(0.92, 0.55, 0.22)
		_:
			return Color(0.7, 0.7, 0.7)


static func is_valid(pet_id: String) -> bool:
	return pet_id in ALL_PETS


static func uses_sprite_art(pet_id: String) -> bool:
	return pet_id == PET_CAT or pet_id == PET_TOAD


static func adopt_price_for_slot(owned_count: int) -> int:
	if owned_count < 0 or owned_count >= ADOPT_PRICES.size():
		return -1
	return ADOPT_PRICES[owned_count]


static func icon_texture(pet_id: String, size: int = 28) -> Texture2D:
	var key := "%s:%d" % [pet_id, size]
	if _icon_cache.has(key):
		return _icon_cache[key] as Texture2D
	var tex: Texture2D = null
	match pet_id:
		PET_CAT:
			tex = _load_texture(CAT_IDLE_PATHS[0])
		PET_TOAD:
			tex = _load_texture(TOAD_IDLE_PATH)
		_:
			tex = make_ball_texture(body_color(pet_id), size)
	if tex == null:
		tex = make_ball_texture(body_color(pet_id), size)
	_icon_cache[key] = tex
	return tex


static func sprite_frames(pet_id: String) -> SpriteFrames:
	if _frames_by_pet.has(pet_id):
		return _frames_by_pet[pet_id] as SpriteFrames
	var frames: SpriteFrames = null
	match pet_id:
		PET_CAT:
			frames = _build_cat_frames()
		PET_TOAD:
			frames = _build_toad_frames()
		_:
			frames = null
	if frames != null:
		_frames_by_pet[pet_id] = frames
	return frames


static func make_ball_texture(color: Color, diameter: int = 28) -> ImageTexture:
	var img := Image.create(diameter, diameter, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var center := Vector2(diameter * 0.5, diameter * 0.5)
	var radius := diameter * 0.5 - 0.5
	for y in range(diameter):
		for x in range(diameter):
			var d := Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(center)
			if d <= radius:
				var shade := 1.0 - clampf((d / radius) * 0.22, 0.0, 0.22)
				var highlight := 1.0
				if d < radius * 0.45 and x + y < diameter:
					highlight = 1.12
				img.set_pixel(x, y, Color(color.r * shade * highlight, color.g * shade * highlight, color.b * shade * highlight, 1.0))
	return ImageTexture.create_from_image(img)


static func _build_cat_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	## Static default sit.
	_add_anim(frames, ANIM_IDLE, [CAT_IDLE_PATHS[0]], 1.0, true)
	## Occasional fidget: ping-pong 1-2-3-2-1 then settle.
	_add_anim(
		frames,
		ANIM_IDLE_FIDGET,
		[
			CAT_IDLE_PATHS[0],
			CAT_IDLE_PATHS[1],
			CAT_IDLE_PATHS[2],
			CAT_IDLE_PATHS[1],
			CAT_IDLE_PATHS[0],
		],
		5.0,
		false
	)
	_add_anim(frames, ANIM_WALK, CAT_WALK_PATHS, 10.0, true)
	return frames


static func _build_toad_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	_add_anim(frames, ANIM_IDLE, [TOAD_IDLE_PATH], 1.0, true)
	## Jump right cycle; ends on idle frame when non-looping finish is used.
	_add_anim(frames, ANIM_JUMP, TOAD_JUMP_PATHS, 8.0, true)
	return frames


static func _add_anim(
	frames: SpriteFrames,
	anim_name: String,
	paths: Array,
	fps: float,
	loop: bool
) -> void:
	if frames.has_animation(anim_name):
		frames.remove_animation(anim_name)
	frames.add_animation(anim_name)
	frames.set_animation_speed(anim_name, fps)
	frames.set_animation_loop(anim_name, loop)
	for path_v in paths:
		var tex := _load_texture(str(path_v))
		if tex != null:
			frames.add_frame(anim_name, tex)


static func _load_texture(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D
