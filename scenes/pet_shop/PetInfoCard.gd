class_name PetInfoCard
extends Control
## Card that floats over one of the player's pets (at home or on a job). It's
## the pet's My Pets cell (name, species, where it's stationed); tapping it
## unfolds a drop-down with the pet's PetStatsPanel and PetDressStrip (Dress up
## asks the hub to open the inventory, Take off returns the hat to the bag, and
## on job screens Swap picks a different pet for the job).

signal dress_up_requested(pet: CottagePet)
signal take_off_requested(pet: CottagePet)
signal swap_requested(pet: CottagePet)
signal dismissed

const STATS_REFRESH_SECONDS := 0.5
## Screen px between the top of the pet's art and the card's bottom edge.
const CARD_GAP := 6.0

var pixel_scale := 4
## Shows a Swap button (job screens: pick a different pet for the job).
var allow_swap := false
## (screen_pos: Vector2) -> CottagePet. Lets a tap on another pet swap cards.
var find_pet: Callable
## () -> float. Screen y the card must stay below (bottom of the top HUD).
var top_limit: Callable
var _pet: CottagePet
var _card: Control
var _cell: TextureRect
var _name_label: Label
var _type_label: Label
var _location_label: Label
var _drop: Control
var _stats: PetStatsPanel
var _dress: PetDressStrip
var _dismiss: Control
## Uid of the pet whose drop-down is open ("" = folded). Survives a close so the
## card reopens unfolded after dressing that pet up.
var _expanded_uid := ""
var _stats_refresh_left := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_dismiss = Control.new()
	_dismiss.name = "Dismiss"
	_dismiss.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dismiss.mouse_filter = Control.MOUSE_FILTER_STOP
	_dismiss.gui_input.connect(_on_dismiss_gui_input)
	add_child(_dismiss)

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


func is_open() -> bool:
	return visible and _pet != null


func shown_pet() -> CottagePet:
	return _pet


func show_for(pet: CottagePet) -> void:
	if pet == null:
		close()
		return
	_pet = pet
	if _expanded_uid != pet.pet_uid:
		_expanded_uid = ""
	_refresh_copy()
	visible = true
	_follow_pet()


func close() -> void:
	var was_open := visible
	visible = false
	_pet = null
	if was_open:
		dismissed.emit()


func refresh() -> void:
	if is_open():
		_refresh_copy()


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
	if not visible:
		return
	if _pet == null or not is_instance_valid(_pet) or not _pet.is_visible_in_tree():
		close()
		return
	_follow_pet()
	if not is_expanded():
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
	if location == GameState.PET_LOCATION_FORAGING:
		return "Foraging"
	if location == GameState.PET_LOCATION_FARMING:
		return "Farming"
	if location == GameState.PET_LOCATION_SHOP:
		return "At the shop"
	if location == GameState.PET_LOCATION_WORKSHOP:
		return "At the workshop"
	if location == GameState.PET_LOCATION_APIARY:
		return "At the apiary"
	return "At home"


func _follow_pet() -> void:
	if _pet == null or not _pet.is_inside_tree():
		return
	var head := _pet.get_global_transform_with_canvas() * Vector2(0.0, _pet.visual_top_local())
	var pos := head - Vector2(_card.size.x * 0.5, _card.size.y + CARD_GAP)
	var min_y := float(top_limit.call()) if top_limit.is_valid() else 0.0
	if pos.y < min_y:
		var feet := _pet.get_global_transform_with_canvas() * Vector2.ZERO
		pos.y = feet.y + CARD_GAP
	var view := get_viewport_rect().size
	pos.x = clampf(pos.x, 0.0, maxf(0.0, view.x - _card.size.x))
	pos.y = clampf(pos.y, min_y, maxf(min_y, view.y - _card.size.y))
	_card.position = pos.round()


func _on_dismiss_gui_input(event: InputEvent) -> void:
	var screen := Vector2.ZERO
	var pressed := false
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		pressed = touch.pressed
		screen = touch.position
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		pressed = mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
		screen = mouse.position
	if not pressed:
		return
	_dismiss.accept_event()
	if find_pet.is_valid():
		var other := find_pet.call(screen) as CottagePet
		if other != null:
			show_for(other)
			return
	close()
