class_name HomeButtonCatalog
extends RefCounted
## Home menu buttons (in grid order) and which of them can go on the hotbar.
## Each icon is the shared button frame with its symbol, at Hotbar.ICON_PX.
## Optional per-button "label" (caption in the menu).

const EDIT_HOTBAR := &"edit_hotbar"
const INVENTORY := &"inventory"
const MY_PETS := &"my_pets"
const FORAGING := &"foraging"
const FARM := &"farm"
const GO_HOME := &"go_home"
const PET_ADOPTION := &"pet_adoption"
const SHOP := &"shop"
const WORKSHOP := &"workshop"
const APIARY := &"apiary"
const CHARACTER := &"character"
const SETTINGS := &"settings"
const EMOTES := &"emotes"
const ADVENTURE := &"adventure"
const REQUESTS := &"requests"
const FASHION := &"fashion"
const MINING := &"mining"
const GUIDE := &"guide"

const BUTTONS: Array[Dictionary] = [
	{"id": PET_ADOPTION, "tex": preload("res://assets/ui/home_menu_icons/pet_adoption.png"), "label": "Adopt"},
	{"id": FORAGING, "tex": preload("res://assets/ui/home_menu_icons/foraging.png"), "label": "Foraging"},
	{"id": SHOP, "tex": preload("res://assets/ui/home_menu_icons/shop.png"), "label": "Shop"},
	{"id": FARM, "tex": preload("res://assets/ui/home_menu_icons/farm.png"), "label": "Farm"},
	## Crafting. Reuses the shop symbol, tinted, until the workshop has its own art.
	{"id": WORKSHOP, "tex": preload("res://assets/ui/home_menu_icons/shop.png"), "label": "Workshop", "modulate": Color(1.15, 0.72, 0.38)},
	## The ranch (id kept as "apiary" for saved hotbars). Reuses the farm symbol,
	## tinted gold, until the ranch has its own menu art.
	{"id": APIARY, "tex": preload("res://assets/ui/home_menu_icons/farm.png"), "label": "Ranch", "modulate": Color(1.25, 0.95, 0.4)},
	{"id": MY_PETS, "tex": preload("res://assets/ui/home_menu_icons/my_pets.png"), "label": "My Pets"},
	{"id": INVENTORY, "tex": preload("res://assets/ui/home_menu_icons/inventory.png"), "label": "Inventory"},
	## Travels back to Forest One.
	{"id": GO_HOME, "tex": preload("res://assets/ui/home_menu_icons/go_home.png"), "label": "Home"},
	## Opens the witch's name/appearance.
	{"id": CHARACTER, "tex": preload("res://assets/ui/home_menu_icons/character.png"), "label": "Character"},
	## Opens the mini game list.
	{"id": ADVENTURE, "tex": preload("res://assets/ui/home_menu_icons/adventure.png"), "label": "Adventure"},
	## Requests board. Reuses the inventory symbol, tinted, until it has its own art.
	{"id": REQUESTS, "tex": preload("res://assets/ui/home_menu_icons/inventory.png"), "label": "Requests", "modulate": Color(0.62, 0.48, 1.35)},
	## Second-to-bottom row. Settings, Emotes, and Edit Hotbar stay the last row.
	{"id": FASHION, "tex": preload("res://assets/ui/home_menu_icons/character.png"), "label": "Fashion", "modulate": Color(1.2, 0.55, 0.85)},
	## Sits beside Fashion. Guide fills this row so Settings, Emotes, and Edit Hotbar stay the last row.
	{"id": MINING, "tex": preload("res://assets/ui/home_menu_icons/mining.png"), "label": "Mining"},
	## Question mark. Opens the in-game guide.
	{"id": GUIDE, "tex": preload("res://assets/ui/home_menu_icons/guide.png"), "label": "Guide"},
	## Bottom row of the 3-column home menu.
	{"id": SETTINGS, "tex": preload("res://assets/ui/home_menu_icons/settings.png"), "label": "Settings"},
	{"id": EMOTES, "tex": preload("res://assets/ui/home_menu_icons/emotes.png"), "label": "Emotes"},
	{"id": EDIT_HOTBAR, "tex": preload("res://assets/ui/home_menu_icons/edit_hotbar.png"), "label": "Edit Hotbar"},
]


static func modulate_for(id: StringName) -> Color:
	var modulate: Variant = _entry(id).get("modulate", Color.WHITE)
	return modulate if modulate is Color else Color.WHITE


static func texture_for(id: StringName) -> Texture2D:
	return _entry(id).get("tex") as Texture2D


static func label_for(id: StringName) -> String:
	return str(_entry(id).get("label", ""))


static func _entry(id: StringName) -> Dictionary:
	for entry in BUTTONS:
		if entry["id"] == id:
			return entry
	return {}


## The hub scene a place button leads to ("" for buttons that aren't places).
static func scene_for(id: StringName) -> String:
	match id:
		FORAGING:
			return SceneManager.FORAGING_HUB
		FARM:
			return SceneManager.FARM_HUB
		PET_ADOPTION:
			return SceneManager.PET_SHOP_HUB
		SHOP:
			return SceneManager.ITEM_SHOP_HUB
		WORKSHOP:
			return SceneManager.WORKSHOP_HUB
		APIARY:
			return SceneManager.RANCH_HUB
		FASHION:
			return SceneManager.FASHION_HUB
		MINING:
			return SceneManager.MINING_HUB
		GO_HOME:
			return SceneManager.COTTAGE_HUB
	return ""


## Edit Hotbar is the control that starts choosing, so it can't be chosen itself.
static func is_hotbar_choosable(id: StringName) -> bool:
	return id != EDIT_HOTBAR and texture_for(id) != null
