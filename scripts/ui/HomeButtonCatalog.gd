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
const ADVENTURE := &"adventure"
const CHALLENGES := &"challenges"
const FASHION := &"fashion"
const MINING := &"mining"
const GUIDE := &"guide"
const BOONS := &"boons"
const SPELLS := &"spells"

## Grid order, left to right, four buttons a row.
const BUTTONS: Array[Dictionary] = [
	## Travels back to Forest One.
	{"id": GO_HOME, "label": "Home"},
	{"id": INVENTORY, "label": "Inventory"},
	{"id": MY_PETS, "label": "My Pets"},
	{"id": GUIDE, "label": "Guide"},
	{"id": CHALLENGES, "label": "Challenges"},
	## Opens the mini game list.
	{"id": ADVENTURE, "label": "Adventure"},
	{"id": PET_ADOPTION, "label": "Adopt"},
	{"id": FORAGING, "label": "Foraging"},
	{"id": FARM, "label": "Farm"},
	{"id": WORKSHOP, "label": "Workshop"},
	## The ranch (id kept as "apiary" for saved hotbars).
	{"id": APIARY, "label": "Ranch"},
	{"id": FASHION, "label": "Fashion"},
	{"id": MINING, "label": "Mining"},
	{"id": SHOP, "label": "Shop"},
	{"id": SPELLS, "label": "Spells"},
	{"id": BOONS, "label": "Boons"},
	## Opens the witch's name/appearance.
	{"id": CHARACTER, "label": "Character"},
	{"id": SETTINGS, "label": "Settings"},
	## Bottom row of the 4-column home menu.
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
		SPELLS:
			return SceneManager.SPELLS_HUB
		GO_HOME:
			return SceneManager.COTTAGE_HUB
	return ""


## Edit Hotbar is the control that starts choosing, so it can't be chosen itself.
static func is_hotbar_choosable(id: StringName) -> bool:
	return id != EDIT_HOTBAR and not label_for(id).is_empty()
