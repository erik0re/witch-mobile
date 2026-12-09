class_name HomeButtonCatalog
extends RefCounted
## Home menu buttons (in grid order) and which of them can go on the hotbar.
## Optional per-button "tint" (self_modulate) and "label" (caption in the menu).

const EDIT_HOTBAR := &"edit_hotbar"
const INVENTORY := &"inventory"
const MY_PETS := &"my_pets"
const FORAGING := &"foraging"
const FARM := &"farm"
const GO_HOME := &"go_home"
const PET_ADOPTION := &"pet_adoption"
const SHOP := &"shop"
const CHARACTER := &"character"
const SETTINGS := &"settings"
const EMOTES := &"emotes"
const ADVENTURE := &"adventure"

const BUTTONS: Array[Dictionary] = [
	{"id": PET_ADOPTION, "tex": preload("res://assets/ui/home_menu_icons/pet_adoption.png"), "label": "Adopt"},
	{"id": FORAGING, "tex": preload("res://assets/ui/home_menu_icons/foraging.png"), "label": "Foraging"},
	{"id": SHOP, "tex": preload("res://assets/ui/home_menu_icons/shop.png"), "label": "Shop"},
	{"id": FARM, "tex": preload("res://assets/ui/home_menu_icons/farm.png"), "label": "Farm"},
	{"id": MY_PETS, "tex": preload("res://assets/ui/home_menu_icons/my_pets.png"), "label": "My Pets"},
	{"id": EDIT_HOTBAR, "tex": preload("res://assets/ui/home_menu_icons/edit_hotbar.png"), "label": "Edit Hotbar"},
	## Placeholder art: shop icon tinted blue until it gets its own icon.
	{
		"id": INVENTORY,
		"tex": preload("res://assets/ui/home_menu_icons/shop.png"),
		"tint": Color(0.7, 0.9, 1.7),
		"label": "Inventory",
	},
	## The hotbar's home icon, recolored: travels back to Forest One.
	{
		"id": GO_HOME,
		"tex": preload("res://assets/ui/home_button.png"),
		"tint": Color(1.7, 0.95, 0.6),
		"label": "Home",
	},
	## Placeholder art: farm icon tinted purple. Opens the witch's name/appearance.
	{
		"id": CHARACTER,
		"tex": preload("res://assets/ui/home_menu_icons/farm.png"),
		"tint": Color(1.5, 0.75, 1.7),
		"label": "Character",
	},
	## Placeholder art: edit-hotbar icon tinted teal.
	{
		"id": SETTINGS,
		"tex": preload("res://assets/ui/home_menu_icons/edit_hotbar.png"),
		"tint": Color(0.65, 1.55, 1.35),
		"label": "Settings",
	},
	## Placeholder art: my-pets icon tinted gold.
	{
		"id": EMOTES,
		"tex": preload("res://assets/ui/home_menu_icons/my_pets.png"),
		"tint": Color(1.6, 1.35, 0.5),
		"label": "Emotes",
	},
	## Placeholder art: foraging icon tinted coral. Goes to the world map.
	{
		"id": ADVENTURE,
		"tex": preload("res://assets/ui/home_menu_icons/foraging.png"),
		"tint": Color(1.8, 0.7, 0.6),
		"label": "Adventure",
	},
]


static func texture_for(id: StringName) -> Texture2D:
	return _entry(id).get("tex") as Texture2D


static func tint_for(id: StringName) -> Color:
	return _entry(id).get("tint", Color.WHITE)


static func label_for(id: StringName) -> String:
	return str(_entry(id).get("label", ""))


static func _entry(id: StringName) -> Dictionary:
	for entry in BUTTONS:
		if entry["id"] == id:
			return entry
	return {}


## Edit Hotbar is the control that starts choosing, so it can't be chosen itself.
static func is_hotbar_choosable(id: StringName) -> bool:
	return id != EDIT_HOTBAR and texture_for(id) != null
