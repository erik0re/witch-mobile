class_name PetInfoCard
extends FloatingPetCard
## Card that floats over one of the player's pets (at home or on a job). It's
## the pet's My Pets cell (name, species, where it's stationed); tapping it
## unfolds a drop-down with the pet's PetStatsPanel and PetDressStrip (Dress up
## asks the hub to open the inventory, Take off returns the hat to the bag, and
## on job screens Swap picks a different pet for the job).

signal dress_up_requested(pet: CottagePet)
signal take_off_requested(pet: CottagePet)
signal swap_requested(pet: CottagePet)

const STATS_REFRESH_SECONDS := 0.5

## Shows a Swap button (job screens: pick a different pet for the job).
var allow_swap := false
var _cell: TextureRect
var _name_label: Label
var _type_label: Label
var _location_label: Label
var _drop: Control
var _stats: PetStatsPanel
var _dress: PetDressStrip
## Uid of the pet whose drop-down is open ("" = folded). Survives a close so the
## card reopens unfolded after dressing that pet up.
var _expanded_uid := ""
var _stats_refresh_left := 0.0


func _build_card() -> void:
	_card = Control.new()
	_card.name = "Card"
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_card)

	_cell = CellList.make_cell(null, "", "", pixel_scale, "")
	_cell.name = "Cell"
	_cell.mouse_filter = Control.MOUSE_FILTER_STOP
	_cell.gui_input.connect(_on_cell_input)
	_card.add_child(_cell)
	_name_label = _cell.get_node("Name") as Label
	_type_label = _cell.get_node("Detail") as Label
	_location_label = _cell.get_node("Line3") as Label

	_drop = Control.new()
	_drop.name = "DropDown"
	_drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drop.position = Vector2(0.0, _cell.size.y)
	_card.add_child(_drop)
	_stats = PetStatsPanel.create("", pixel_scale)
	_stats.mouse_filter = Control.MOUSE_FILTER_STOP
	_drop.add_child(_stats)
	_dress = PetDressStrip.create("", pixel_scale)
	_dress.position = Vector2(0.0, _stats.size.y)
	_dress.mouse_filter = Control.MOUSE_FILTER_STOP
	_dress.dress_up_pressed.connect(func() -> void: _emit_for_pet(dress_up_requested))
	_dress.take_off_pressed.connect(func() -> void: _emit_for_pet(take_off_requested))
	_dress.swap_pressed.connect(func() -> void: _emit_for_pet(swap_requested))
	_drop.add_child(_dress)

	_drop.visible = false
	_layout_card()


func _on_pet_changing(next: CottagePet) -> void:
	if _expanded_uid != next.pet_uid:
		_expanded_uid = ""


func is_expanded() -> bool:
	return _pet != null and not _expanded_uid.is_empty() and _expanded_uid == _pet.pet_uid


func set_expanded(expanded: bool) -> void:
	if _pet == null:
		return
	_expanded_uid = _pet.pet_uid if expanded else ""
	_layout_card()
	_stats.update()
	_follow_pet()


func _process(delta: float) -> void:
	super._process(delta)
	if not is_open() or not is_expanded():
		return
	_stats_refresh_left -= delta
	if _stats_refresh_left <= 0.0:
		_stats_refresh_left = STATS_REFRESH_SECONDS
		_stats.update()


## Card size follows the drop-down; the cell's arrow points down while it's open.
func _layout_card() -> void:
	var open := is_expanded()
	_drop.visible = open
	_cell.texture = CellList.open_cell_art() if open else CellList.CELL_TEX
	var h := _cell.size.y
	if open:
		h += _stats.size.y + _dress.size.y
	_card.size = Vector2(_cell.size.x, h)


func _on_cell_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		_cell.accept_event()
		set_expanded(not is_expanded())


func _emit_for_pet(sig: Signal) -> void:
	if _pet != null and is_instance_valid(_pet):
		sig.emit(_pet)


func _refresh_copy() -> void:
	if _pet == null:
		return
	var entry := GameState.get_pet_by_uid(_pet.pet_uid)
	(_cell.get_node("Icon") as TextureRect).texture = PetCatalog.icon_texture(str(_pet.pet_id))
	_name_label.text = _pet.pet_name
	_type_label.text = PetCatalog.display_name(str(_pet.pet_id))
	_location_label.text = location_text(GameState.get_pet_location(entry))
	_stats.pet_uid = _pet.pet_uid
	_stats.update()
	_dress.pet_uid = _pet.pet_uid
	_dress.set_swap_visible(allow_swap)
	_dress.refresh()
	_layout_card()


static func location_text(location: String) -> String:
	match location:
		GameState.PET_LOCATION_FORAGING:
			return "Foraging"
		GameState.PET_LOCATION_FARMING:
			return "Farming"
		GameState.PET_LOCATION_SHOP:
			return "At the shop"
		GameState.PET_LOCATION_WORKSHOP:
			return "At the workshop"
		GameState.PET_LOCATION_APIARY:
			return "At the apiary"
		GameState.PET_LOCATION_MINING:
			return "Mining"
	return "At home"
