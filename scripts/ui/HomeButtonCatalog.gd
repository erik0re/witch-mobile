class_name HomeButtonCatalog
extends RefCounted
## Home menu buttons (in grid order) and which of them can go on the hotbar.
## Each button shows its label on the shared button base.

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
const BOONS := &"boons"

const BUTTONS: Array[Dictionary] = [
	{"id": PET_ADOPTION, "label": "Adopt"},
	{"id": FORAGING, "label": "Foraging"},
	{"id": SHOP, "label": "Shop"},
	{"id": FARM, "label": "Farm"},
	{"id": WORKSHOP, "label": "Workshop"},
	## The ranch (id kept as "apiary" for saved hotbars).
	{"id": APIARY, "label": "Ranch"},
	{"id": MY_PETS, "label": "My Pets"},
	{"id": INVENTORY, "label": "Inventory"},
	## Travels back to Forest One.
	{"id": GO_HOME, "label": "Home"},
	## Opens the witch's name/appearance.
	{"id": CHARACTER, "label": "Character"},
	## Opens the mini game list.
	{"id": ADVENTURE, "label": "Adventure"},
	{"id": REQUESTS, "label": "Requests"},
	## Second-to-bottom row. Settings, Emotes, and Edit Hotbar stay the last row.
	{"id": FASHION, "label": "Fashion"},
	## Sits beside Fashion. Guide fills this row so Settings, Emotes, and Edit Hotbar stay the last row.
	{"id": MINING, "label": "Mining"},
	{"id": GUIDE, "label": "Guide"},
	{"id": BOONS, "label": "Boons"},
	## Bottom row of the 3-column home menu.
	{"id": SETTINGS, "label": "Settings"},
	{"id": EMOTES, "label": "Emotes"},
	{"id": EDIT_HOTBAR, "label": "Edit Hotbar"},
]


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
	return id != EDIT_HOTBAR and not label_for(id).is_empty()
