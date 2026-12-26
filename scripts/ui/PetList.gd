class_name PetList
extends CellList
## One cell per owned pet: pet icon, its name, species, and where it's stationed
## (PetInfoCard.location_text). Cell keys are pet uids.
##
## Tapping a pet unfolds a PetStatsPanel and PetDressStrip under its cell;
## tapping again folds it. (In a job's pet picker the same tap picks the pet.)

## The Dress up square of pet `uid` was tapped (HomeMenuOverlay opens the
## inventory to pick a hat). Take off is handled here.
signal dress_up_requested(uid: String)

const STATS_REFRESH_SECONDS := 0.5

## Pet uid -> true while its stats are unfolded.
var _expanded: Dictionary = {}
var _stats_refresh_left := 0.0
## When set, only pets whose location matches are listed.
var location_filter := ""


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


func _toggle_expanded(uid: String) -> void:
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
