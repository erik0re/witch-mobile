class_name PetList
extends CellList
## One cell per owned pet: pet icon, its name, species, and where it's stationed
## (PetInfoCard.location_text). Cell keys are pet uids.
##
## Tapping a pet unfolds a PetStatsPanel and PetDressStrip under its cell;
## tapping again folds it. (In a job's pet picker the same tap picks the pet.)
## A work scene's Pets list uses one cell per unlocked job slot instead: a
## filled cell has Send home, and an empty cell shows + and Add pet so
## another pet can be chosen for that job.

## The Dress up square of pet `uid` was tapped (HomeMenuOverlay opens the
## inventory to pick a hat). Take off is handled here.
signal dress_up_requested(uid: String)
## Scene Pets list: Send home on a filled job slot.
signal send_home_requested(uid: String)
## Scene Pets list: Add pet, or the + on an empty job slot.
signal empty_slot_requested

const STATS_REFRESH_SECONDS := 0.5

## Pet uid -> true while its stats are unfolded.
var _expanded: Dictionary = {}
var _stats_refresh_left := 0.0
## When set, only pets whose location matches are listed.
var location_filter := ""
## Scene Pets list: one cell per job slot at this location. 0 keeps the home list.
var job_slot_count := 0


func _ready() -> void:
	super._ready()
	cell_tapped.connect(_toggle_expanded)
	## Every visit starts folded.
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_expanded.clear()
	)


func refresh() -> void:
	_clear()
	if job_slot_count > 0 and not location_filter.is_empty():
		_refresh_job_slots()
		return
	var pets: Array[Dictionary] = []
	for pet in GameState.get_owned_pets():
		if location_filter.is_empty() or GameState.get_pet_location(pet) == location_filter:
			pets.append(pet)
	if pets.is_empty():
		_add_empty_message("No pets are here" if not location_filter.is_empty() else "You don't have any pets yet")
	for pet in pets:
		var pet_type := str(pet.get("type", ""))
		var uid := str(pet.get("uid", pet_type))
		var cell := _add_cell(
			uid,
			PetCatalog.icon_texture(pet_type),
			str(pet.get("name", "")),
			PetCatalog.display_name(pet_type),
			PetInfoCard.location_text(GameState.get_pet_location(pet))
		)
		if _expanded.has(uid):
			_expand(cell, uid)


## Shows pet `uid` unfolded (call after `refresh`, e.g. back from picking a hat).
func expand(uid: String) -> void:
	_expanded[uid] = true
	refresh()


func _refresh_job_slots() -> void:
	var pets := GameState.get_pets_at(location_filter)
	for i in job_slot_count:
		if i < pets.size():
			_add_job_pet_cell(pets[i])
		else:
			_add_empty_slot(i)


func _add_job_pet_cell(pet: Dictionary) -> void:
	var pet_type := str(pet.get("type", ""))
	var uid := str(pet.get("uid", pet_type))
	var cell := _add_cell(
		uid,
		PetCatalog.icon_texture(pet_type),
		str(pet.get("name", "")),
		PetCatalog.display_name(pet_type),
		PetInfoCard.location_text(GameState.get_pet_location(pet))
	)
	_fit_job_cell_text(cell)
	cell.add_child(_send_home_button(uid))
	if _expanded.has(uid):
		_expand(cell, uid)


func _add_empty_slot(index: int) -> void:
	var cell := _add_cell("empty:%d" % index, null, "", "Empty slot")
	var plus := Label.new()
	plus.name = "Plus"
	plus.text = "+"
	plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ForestTopHud.style_cream_label(plus)
	plus.add_theme_font_size_override("font_size", 28)
	_place_scaled(plus, ICON_RECT, pixel_scale)
	cell.add_child(plus)
	_fit_job_cell_text(cell)
	var detail := cell.get_node_or_null("Detail") as Label
	if detail != null:
		detail.add_theme_font_size_override("font_size", 11)
	cell.add_child(_add_pet_button())


## Leave room on the right of the card for the two-line Send home button.
func _fit_job_cell_text(cell: Control) -> void:
	var text_w := _send_home_left() - NAME_RECT.position.x * pixel_scale - pixel_scale
	for label_name in ["Name", "Detail", "Line3"]:
		var label := cell.get_node_or_null(label_name) as Label
		if label != null:
			label.size.x = text_w


## Left edge of Send home, left of the card's arrow tab.
func _send_home_left() -> float:
	return ARROW_RECT.position.x * pixel_scale - 14 * pixel_scale - 3 * pixel_scale


func _send_home_button(uid: String) -> Button:
	var button := Button.new()
	button.name = "SendHome"
	button.text = "Send\nhome"
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var button_size := Vector2(14 * pixel_scale, 12 * pixel_scale)
	button.custom_minimum_size = button_size
	button.size = button_size
	button.position = Vector2(
		_send_home_left(),
		(cell_size().y - button_size.y) * 0.5
	)
	button.add_theme_font_size_override("font_size", 11)
	MiniGameTheme.style_paper_button(button, ProfileMenuTheme.palette())
	button.pressed.connect(func() -> void:
		if took_drag():
			return
		send_home_requested.emit(uid)
	)
	return button


func _add_pet_button() -> Button:
	var button := Button.new()
	button.name = "AddPet"
	button.text = "Add\npet"
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var button_size := Vector2(14 * pixel_scale, 12 * pixel_scale)
	button.custom_minimum_size = button_size
	button.size = button_size
	button.position = Vector2(
		_send_home_left(),
		(cell_size().y - button_size.y) * 0.5
	)
	button.add_theme_font_size_override("font_size", 11)
	MiniGameTheme.style_paper_button(button, ProfileMenuTheme.palette())
	button.pressed.connect(func() -> void:
		if took_drag():
			return
		empty_slot_requested.emit()
	)
	return button


func _toggle_expanded(uid: String) -> void:
	if uid.begins_with("empty:"):
		empty_slot_requested.emit()
		return
	if _expanded.has(uid):
		_expanded.erase(uid)
	else:
		_expanded[uid] = true
	var scroll := scroll_vertical
	refresh()
	_restore_scroll.call_deferred(scroll)


func _restore_scroll(value: int) -> void:
	scroll_vertical = value


## Wraps the cell in an "Entry" column with the stats panel under it; the entry
## takes the cell's key so a tap on either folds it again.
func _expand(cell: Control, uid: String) -> void:
	var index := cell.get_index()
	var entry := VBoxContainer.new()
	entry.name = "Entry_%s" % uid
	entry.set_meta("key", uid)
	entry.add_theme_constant_override("separation", 0)
	entry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	entry.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.remove_meta("key")
	_column.remove_child(cell)
	(cell as TextureRect).texture = open_cell_art()
	entry.add_child(cell)
	entry.add_child(PetStatsPanel.create(uid, pixel_scale))
	var dress := PetDressStrip.create(uid, pixel_scale)
	dress.dress_up_pressed.connect(func() -> void: dress_up_requested.emit(uid))
	dress.take_off_pressed.connect(func() -> void:
		GameState.try_unequip_pet_hat(uid)
		dress.refresh()
	)
	entry.add_child(dress)
	_column.add_child(entry)
	_column.move_child(entry, index)


func _process(delta: float) -> void:
	super._process(delta)
	if _expanded.is_empty() or not is_visible_in_tree():
		return
	_stats_refresh_left -= delta
	if _stats_refresh_left > 0.0:
		return
	_stats_refresh_left = STATS_REFRESH_SECONDS
	for entry in _column.get_children():
		var panel := entry.get_node_or_null("Stats") as PetStatsPanel
		if panel != null:
			panel.update()
