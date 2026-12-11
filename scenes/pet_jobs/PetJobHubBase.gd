class_name PetJobHubBase
extends CottagePlayHubBase
## Shared screen for jobs a pet is assigned to (foraging, farming): the shared
## HUD + hotbar and — while no pet has the job — a centered "Choose a pet"
## button. (Getting back home is the home menu's Go home button.) Choosing opens the My Pets list; tapping a
## pet there assigns it. Tapping the working pet opens its card, whose Swap
## button opens the same list. Subclasses build the job's play area.

const CHOOSE_BUTTON_SIZE := Vector2(240.0, 64.0)

var _choose_button: Button
var _picking := false
var _backdrop: ForestBackdrop


## --- Virtual hooks ------------------------------------------------------------


## True when a pet already has this job (the choose button stays hidden).
func _job_active() -> bool:
	return false


## Assign `uid` to the job in GameState. Returns false if it couldn't.
func _assign_job_pet(_uid: String) -> bool:
	return false


## Called after a pet is assigned. `previous_uid` is "" if none had the job.
func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	pass


func _job_pet_uid() -> String:
	return ""


## The pet node doing the job, or null.
func _job_pet_node() -> CottagePet:
	return null


## Build the play area (before the buttons, so they draw on top).
func _build_job_ui() -> void:
	pass


## Home forest tile to show behind the play area, or (-1, -1) for none. Keep it
## away from the stump house and pet yard (top-left of the map).
func _backdrop_focus_tile() -> Vector2:
	return Vector2(-1.0, -1.0)


func _on_picker_opened() -> void:
	pass


func _on_picker_closed() -> void:
	pass


## --- Shared ---------------------------------------------------------------------


func await_initial_load() -> void:
	if _backdrop != null:
		await _backdrop.await_initial_load()


## No walkable map here; also keeps the joystick pad from eating taps.
func _is_input_blocked() -> bool:
	return true


func _owned_pet_nodes() -> Array[CottagePet]:
	var out: Array[CottagePet] = []
	var pet := _job_pet_node()
	if _is_owned_pet(pet):
		out.append(pet)
	return out


func _pet_card_allows_swap() -> bool:
	return true


func _on_pet_swap_requested(_pet: CottagePet) -> void:
	_pet_card.close()
	open_pet_picker()


func _hub_ready() -> void:
	var focus := _backdrop_focus_tile()
	if focus.x >= 0.0:
		_backdrop = ForestBackdrop.new()
		_backdrop.name = "ForestBackdrop"
		_backdrop.focus_tile = focus
		add_child(_backdrop)
		move_child(_backdrop, 0)
	_build_job_ui()

	_choose_button = make_wood_button("Choose a pet", 22)
	_choose_button.name = "ChooseButton"
	_choose_button.set_anchors_preset(Control.PRESET_CENTER)
	_choose_button.offset_left = -CHOOSE_BUTTON_SIZE.x * 0.5
	_choose_button.offset_right = CHOOSE_BUTTON_SIZE.x * 0.5
	_choose_button.offset_top = -CHOOSE_BUTTON_SIZE.y * 0.5
	_choose_button.offset_bottom = CHOOSE_BUTTON_SIZE.y * 0.5
	_choose_button.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_choose_button.grow_vertical = Control.GROW_DIRECTION_BOTH
	_choose_button.pressed.connect(open_pet_picker)
	_choose_button.visible = not _job_active()
	add_child(_choose_button)

	if _home_menu != null:
		_home_menu.list_cell_tapped.connect(_on_list_cell_tapped)
		_home_menu.closed.connect(_on_home_menu_closed)
		_home_menu.returned_to_menu.connect(_on_home_menu_closed)


static func make_wood_button(text: String, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	MiniGameTheme.style_wood_button(button, ProfileMenuTheme.palette())
	button.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	button.add_theme_font_size_override("font_size", font_size)
	return button


func open_pet_picker() -> void:
	if _home_menu == null:
		return
	_picking = true
	_on_picker_opened()
	_home_menu.open_list(HomeButtonCatalog.MY_PETS)


func _on_list_cell_tapped(list_id: StringName, uid: String) -> void:
	if not _picking or list_id != HomeButtonCatalog.MY_PETS:
		return
	var previous := _job_pet_uid()
	if not _assign_job_pet(uid):
		return
	_choose_button.visible = false
	_on_job_pet_assigned(uid, previous)
	_home_menu.close()


func _on_home_menu_closed() -> void:
	if not _picking:
		return
	_picking = false
	_on_picker_closed()
