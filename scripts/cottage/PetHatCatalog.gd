class_name PetHatCatalog
extends RefCounted
## Tiny sit-on-head cosmetics sold by Ash. Art is 40×40 with a shared origin.

const TAG_HAT := "pet_hat"
const SHOP_PRICE := 12
const CANVAS := 40
## Texture Y of the sit point (bottom of the authored gem / leaf).
const SIT_TEX_Y := 33.5

const HATS: Array[Dictionary] = [
	{"id": "hat_leaf", "name": "Leaf Hat", "file": "leaf.png"},
	{"id": "hat_banana", "name": "Banana Hat", "file": "banana.png"},
	{"id": "hat_candelabra", "name": "Candelabra Hat", "file": "candelabra.png"},
	{"id": "hat_gold", "name": "Gold Hat", "file": "gold.png"},
	{"id": "hat_white_gold", "name": "White Gold Hat", "file": "white_gold.png"},
	{"id": "hat_silver", "name": "Silver Hat", "file": "silver.png"},
	{"id": "hat_tin", "name": "Tin Hat", "file": "tin.png"},
	{"id": "hat_iron", "name": "Iron Hat", "file": "iron.png"},
	{"id": "hat_zinc", "name": "Zinc Hat", "file": "zinc.png"},
	{"id": "hat_copper", "name": "Copper Hat", "file": "copper.png"},
	{"id": "hat_brass", "name": "Brass Hat", "file": "brass.png"},
	{"id": "hat_bronze", "name": "Bronze Hat", "file": "bronze.png"},
	{"id": "hat_pearl", "name": "Pearl Hat", "file": "pearl.png"},
	{"id": "hat_tigers_eye", "name": "Tiger's Eye Hat", "file": "tigers_eye.png"},
	{"id": "hat_malachite", "name": "Malachite Hat", "file": "malachite.png"},
	{"id": "hat_opal", "name": "Opal Hat", "file": "opal.png"},
	{"id": "hat_jade", "name": "Jade Hat", "file": "jade.png"},
	{"id": "hat_turquoise", "name": "Turquoise Hat", "file": "turquoise.png"},
	{"id": "hat_quartz", "name": "Quartz Hat", "file": "quartz.png"},
	{"id": "hat_rose_quartz", "name": "Rose Quartz Hat", "file": "rose_quartz.png"},
]

const ROOT := "res://assets/cottage/pets/hats"
## Any other item can be worn too (Dress up); its icon is shrunk so its larger
## side is at most this many art px.
const WORN_ITEM_MAX_PX := 14.0

static var _used_by_rid: Dictionary = {} ## RID -> Rect2 of opaque pixels


static func texture_used_rect(tex: Texture2D) -> Rect2:
	if tex == null:
		return Rect2()
	var key := tex.get_rid()
	if _used_by_rid.has(key):
		return _used_by_rid[key] as Rect2
	var img := tex.get_image()
	var used := Rect2(0, 0, tex.get_width(), tex.get_height())
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		var raw := img.get_used_rect()
		if raw.size.x > 0 and raw.size.y > 0:
			used = Rect2(raw.position, raw.size)
	_used_by_rid[key] = used
	return used


## Hat sit point at native 1.0 art scale (feet at 0,0, up is negative Y).
## CottagePet multiplies by PET_ART_SCALE when placing.
static func hat_anchor(pet_id: String) -> Vector2:
	match pet_id:
		PetCatalog.PET_CAT:
			return Vector2(0.0, -26.0)
		PetCatalog.PET_TOAD:
			return Vector2(0.0, -15.0)
		PetCatalog.PET_CROW:
			return Vector2(0.0, -17.0)
		PetCatalog.PET_DARKING_1:
			return Vector2(0.0, -16.0)
		PetCatalog.PET_DARKING_2:
			return Vector2(0.0, -13.0)
		PetCatalog.PET_DARKING_3:
			return Vector2(0.0, -11.0)
		PetCatalog.PET_DARKING_4:
			return Vector2(0.0, -13.0)
		PetCatalog.PET_DARKING_5:
			return Vector2(0.0, -15.0)
		_:
			return Vector2(0.0, -14.0)


## Offset from the pet crown so the hat's opaque bottom-center sits on that point.
static func sit_offset(item_id: String) -> Vector2:
	var tex := load_texture(item_id)
	var used := texture_used_rect(tex)
	if used.size.x <= 0.0 or used.size.y <= 0.0:
		return Vector2(-float(CANVAS) * 0.5, -SIT_TEX_Y)
	return Vector2(
		-(used.position.x + used.size.x * 0.5),
		-(used.position.y + used.size.y)
	)


static func shop_item_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for entry in HATS:
		ids.append(str(entry.get("id", "")))
	return ids


static func is_hat(item_id: String) -> bool:
	if item_id.is_empty():
		return false
	for entry in HATS:
		if str(entry.get("id", "")) == item_id:
			return true
	return ItemCatalog.has_tag(item_id, TAG_HAT)


## True for hats and for any other known item (its icon becomes the hat).
static func can_wear(item_id: String) -> bool:
	return is_hat(item_id) or ItemCatalog.get_item(item_id) != null


## Scale for the worn art: hats are authored at size; other icons shrink to fit.
static func wear_scale(item_id: String) -> float:
	if texture_path(item_id) != "":
		return 1.0
	var used := texture_used_rect(load_texture(item_id))
	var longest := maxf(used.size.x, used.size.y)
	if longest <= WORN_ITEM_MAX_PX:
		return 1.0
	return WORN_ITEM_MAX_PX / longest


static func display_name(item_id: String) -> String:
	for entry in HATS:
		if str(entry.get("id", "")) == item_id:
			return str(entry.get("name", item_id))
	return ItemCatalog.get_display_name(item_id)


static func texture_path(item_id: String) -> String:
	for entry in HATS:
		if str(entry.get("id", "")) == item_id:
			return "%s/%s" % [ROOT, str(entry.get("file", ""))]
	return ""


static func load_texture(item_id: String) -> Texture2D:
	var path := texture_path(item_id)
	if path.is_empty():
		return ItemCatalog.get_icon(item_id)
	return PetCatalog.load_texture(path)


static func random_id(rng: RandomNumberGenerator) -> String:
	if HATS.is_empty():
		return ""
	var entry: Dictionary = HATS[rng.randi_range(0, HATS.size() - 1)]
	return str(entry.get("id", ""))
