class_name PetCatalog
extends RefCounted

const PET_TOAD := "toad"
const PET_CROW := "crow"
const PET_CAT := "cat"
const PET_DARKING_1 := "darking_1"
const PET_DARKING_2 := "darking_2"
const PET_DARKING_3 := "darking_3"
const PET_DARKING_4 := "darking_4"
const PET_DARKING_5 := "darking_5"

const ALL_PETS: Array[String] = [
	PET_TOAD, PET_CAT,
	PET_DARKING_1, PET_DARKING_2, PET_DARKING_3, PET_DARKING_4, PET_DARKING_5,
]
const DARKING_PETS: Array[String] = [
	PET_DARKING_1, PET_DARKING_2, PET_DARKING_3, PET_DARKING_4, PET_DARKING_5,
]
const MAX_OWNED_PETS := 20
## Cost to adopt each pet, 1st through 20th (one entry per owned count).
## The first is free. Later pets rise past the 1000 gold upgrade price,
## since each pet can work any job. From the 8th pet on, each price is
## about 1.5 times the one before.
const ADOPT_PRICES: Array[int] = [
	0, 200, 500, 1000, 2000, 3500, 5500, 8000, 12000, 18000,
	27000, 40000, 60000, 90000, 135000, 200000, 300000, 450000, 675000, 1000000,
]
const RANDOM_NAMES: Array[String] = [
	"Willow", "Nettle", "Moth", "Bramble", "Pebble", "Soot", "Fig", "Twig",
	"Cinder", "Moss", "Pip", "Rue", "Hazel", "Thistle", "Ink", "Bean",
	"Clove", "Fern", "Acorn", "Puddle", "Nimbus", "Clover", "Dusty", "Nib",
]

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
const DARKING_ROOT := "res://assets/cottage/pets/darking"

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
		PET_DARKING_1, PET_DARKING_2, PET_DARKING_3, PET_DARKING_4, PET_DARKING_5:
			return "Darking"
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
		PET_DARKING_1, PET_DARKING_2, PET_DARKING_3, PET_DARKING_4, PET_DARKING_5:
			return Color(0.08, 0.08, 0.09)
		_:
			return Color(0.7, 0.7, 0.7)


static func is_valid(pet_id: String) -> bool:
	## Crow stays valid so old saves still load, but it is no longer adoptable.
	return pet_id in ALL_PETS or pet_id == PET_CROW


static func is_darking(pet_id: String) -> bool:
	return pet_id in DARKING_PETS


static func darking_variant(pet_id: String) -> int:
	match pet_id:
		PET_DARKING_1:
			return 1
		PET_DARKING_2:
			return 2
		PET_DARKING_3:
			return 3
		PET_DARKING_4:
			return 4
		PET_DARKING_5:
			return 5
		_:
			return 1


static func darking_layer_paths(variant: int) -> Dictionary:
	var v := clampi(variant, 1, 5)
	return {
		"bl": "%s/v%d_bl.png" % [DARKING_ROOT, v],
		"tl": "%s/v%d_tl.png" % [DARKING_ROOT, v],
		"br": "%s/v%d_br.png" % [DARKING_ROOT, v],
		"tr": "%s/v%d_tr.png" % [DARKING_ROOT, v],
		"eye_r": "%s/v%d_eye_r.png" % [DARKING_ROOT, v],
		"eye_l": "%s/v%d_eye_l.png" % [DARKING_ROOT, v],
	}


static func uses_sprite_art(pet_id: String) -> bool:
	return pet_id == PET_CAT or pet_id == PET_TOAD or is_darking(pet_id)


static func adopt_price_for_slot(owned_count: int) -> int:
	if owned_count < 0 or owned_count >= ADOPT_PRICES.size():
		return -1
	return ADOPT_PRICES[owned_count]


static func random_name() -> String:
	if RANDOM_NAMES.is_empty():
		return "Pip"
	return RANDOM_NAMES[randi() % RANDOM_NAMES.size()]


static func pick_shop_types(count: int) -> Array[String]:
	var pool: Array[String] = []
	pool.assign(ALL_PETS)
	pool.shuffle()
	var picked: Array[String] = []
	for pet_id in pool:
		picked.append(pet_id)
		if picked.size() >= count:
			break
	return picked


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
		PET_DARKING_1, PET_DARKING_2, PET_DARKING_3, PET_DARKING_4, PET_DARKING_5:
			tex = compose_darking_icon(darking_variant(pet_id))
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


static func compose_darking_icon(variant: int) -> Texture2D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var layers: Dictionary = darking_layer_paths(variant)
	for key in ["bl", "br", "tl", "tr", "eye_r", "eye_l"]:
		var tex := _load_texture(str(layers.get(key, "")))
		if tex == null:
			continue
		var layer := tex.get_image()
		if layer == null or layer.is_empty():
			continue
		if layer.is_compressed():
			layer.decompress()
		img.blend_rect(layer, Rect2i(Vector2i.ZERO, layer.get_size()), Vector2i.ZERO)
	var used := img.get_used_rect()
	if used.size.x > 0 and used.size.y > 0:
		var crop := used.grow(2).intersection(Rect2i(0, 0, 32, 32))
		img = img.get_region(crop)
	return ImageTexture.create_from_image(img)


static func load_texture(path: String) -> Texture2D:
	return _load_texture(path)


static func _load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var loaded := load(path) as Texture2D
		if loaded != null:
			return loaded
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var image := Image.load_from_file(abs_path)
		if image != null and not image.is_empty():
			return ImageTexture.create_from_image(image)
	return null
