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
const PAPER := Color(0.96, 0.91, 0.78)
const INK := Color(0.22, 0.16, 0.08)
const CELL_H := 56.0
const JOB_BUTTON_W := 72.0

## Pet uid -> true while its stats are unfolded.
var _expanded: Dictionary = {}
var _stats_refresh_left := 0.0
## When set, only pets whose location matches are listed.
var location_filter := ""
## Scene Pets list: one cell per job slot at this location. 0 keeps the home list.
var job_slot_count := 0
## Same paper panel, cells, and top cell as the home Inventory list.
var paper_menu := false
var _host: Control


func _ready() -> void:
	super._ready()
	cell_tapped.connect(_toggle_expanded)
	if paper_menu:
		_pin_header()
		_mount_paper_menu()
	## Every visit starts folded.
	visibility_changed.connect(func() -> void:
		_sync_host_visible()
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
		var cell := _add_pet_cell(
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
	var cell := _add_pet_cell(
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
	var cell := _add_pet_cell("empty:%d" % index, null, "", "Empty slot")
	var plus := Label.new()
	plus.name = "Plus"
	plus.text = "+"
	plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if paper_menu:
		plus.add_theme_font_size_override("font_size", 28)
		plus.add_theme_color_override("font_color", INK)
		plus.position = Vector2(8, 8)
		plus.size = Vector2(40, 40)
	else:
		ForestTopHud.style_cream_label(plus)
		plus.add_theme_font_size_override("font_size", 28)
		_place_scaled(plus, ICON_RECT, pixel_scale)
	cell.add_child(plus)
	_fit_job_cell_text(cell)
	var detail := cell.get_node_or_null("Detail") as Label
	if detail != null and not paper_menu:
		detail.add_theme_font_size_override("font_size", 11)
	cell.add_child(_add_pet_button())


func _add_pet_cell(key: String, icon_tex: Texture2D, name_text: String, detail_text: String, third_text: Variant = null) -> Control:
	if not paper_menu:
		return _add_cell(key, icon_tex, name_text, detail_text, third_text)
	var cell := Panel.new()
	cell.name = "Cell_%s" % key
	cell.set_meta("key", key)
	cell.custom_minimum_size = Vector2(0, CELL_H)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.add_theme_stylebox_override("panel", _cell_style())
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture = icon_tex
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(8, 8)
	icon.size = Vector2(40, 40)
	cell.add_child(icon)
	var name_label := Label.new()
	name_label.name = "Name"
	name_label.text = name_text
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.position = Vector2(56, 6)
	name_label.size = Vector2(220, 24)
	name_label.anchor_right = 1.0
	name_label.offset_right = -8
	name_label.add_theme_font_size_override("font_size", 16)
	name_label.add_theme_color_override("font_color", INK)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	cell.add_child(name_label)
	var detail := Label.new()
	detail.name = "Detail"
	var detail_line := detail_text
	if third_text is String and not str(third_text).is_empty():
		detail_line = "%s · %s" % [detail_text, third_text] if not detail_text.is_empty() else str(third_text)
	detail.text = detail_line
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.position = Vector2(56, 28)
	detail.size = Vector2(220, 22)
	detail.anchor_right = 1.0
	detail.offset_right = -8
	detail.add_theme_font_size_override("font_size", 16)
	detail.add_theme_color_override("font_color", INK)
	detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.clip_text = true
	cell.add_child(detail)
	_column.add_child(cell)
	return cell


## Leave room on the right of the card for Send home or Add pet.
func _fit_job_cell_text(cell: Control) -> void:
	if paper_menu:
		for label_name in ["Name", "Detail"]:
			var paper_label := cell.get_node_or_null(label_name) as Label
			if paper_label != null:
				paper_label.offset_right = -(JOB_BUTTON_W + 16.0)
		return
	var text_w := _send_home_left() - NAME_RECT.position.x * pixel_scale - pixel_scale
	for label_name in ["Name", "Detail", "Line3"]:
		var label := cell.get_node_or_null(label_name) as Label
		if label != null:
			label.size.x = text_w


## Left edge of Send home, left of the card's arrow tab.
func _send_home_left() -> float:
	return ARROW_RECT.position.x * pixel_scale - 14 * pixel_scale - 3 * pixel_scale


func _send_home_button(uid: String) -> Button:
	var button := _job_button("SendHome", "Send home" if paper_menu else "Send\nhome")
	button.pressed.connect(func() -> void:
		if took_drag():
			return
		send_home_requested.emit(uid)
	)
	return button


func _add_pet_button() -> Button:
	var button := _job_button("AddPet", "Add pet" if paper_menu else "Add\npet")
	button.pressed.connect(func() -> void:
		if took_drag():
			return
		empty_slot_requested.emit()
	)
	return button


func _job_button(node_name: String, text: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if paper_menu:
		button.custom_minimum_size = Vector2(JOB_BUTTON_W, 32)
		button.size = button.custom_minimum_size
		button.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		button.anchor_left = 1.0
		button.anchor_right = 1.0
		button.offset_left = -(JOB_BUTTON_W + 8.0)
		button.offset_right = -8.0
		button.offset_top = -16.0
		button.offset_bottom = 16.0
		MiniGameTheme.style_wood_button(button, ProfileMenuTheme.palette())
		button.add_theme_font_size_override("font_size", 14)
		return button
	var button_size := Vector2(14 * pixel_scale, 12 * pixel_scale)
	button.custom_minimum_size = button_size
	button.size = button_size
	button.position = Vector2(
		_send_home_left(),
		(cell_size().y - button_size.y) * 0.5
	)
	button.add_theme_font_size_override("font_size", 11)
	MiniGameTheme.style_paper_button(button, ProfileMenuTheme.palette())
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
	if paper_menu:
		cell.add_theme_stylebox_override("panel", _open_cell_style())
		entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		(cell as TextureRect).texture = open_cell_art()
	entry.add_child(cell)
	var stats := PetStatsPanel.create(uid, pixel_scale)
	var dress := PetDressStrip.create(uid, pixel_scale)
	if paper_menu:
		stats.fit_paper(_paper_inner_width())
		dress.fit_paper(_paper_inner_width())
	entry.add_child(stats)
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


func _add_empty_message(text: String) -> void:
	if not paper_menu:
		super._add_empty_message(text)
		return
	var empty := Label.new()
	empty.name = "Empty"
	empty.text = text
	empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty.add_theme_font_size_override("font_size", 16)
	empty.add_theme_color_override("font_color", INK)
	_column.add_child(empty)


## Back arrow stays pinned above the scrolling pet rows.
func _pin_header() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var host := VBoxContainer.new()
	host.name = "PetsHost"
	host.mouse_filter = Control.MOUSE_FILTER_STOP
	host.anchor_left = anchor_left
	host.anchor_right = anchor_right
	host.anchor_top = anchor_top
	host.anchor_bottom = anchor_bottom
	host.offset_left = offset_left
	host.offset_right = offset_right
	host.offset_top = offset_top
	host.offset_bottom = offset_bottom
	host.add_theme_constant_override("separation", 8)
	host.visible = visible
	var index := get_index()
	var back := get_node_or_null("Content/BackButton") as TextureButton
	if back != null:
		back.get_parent().remove_child(back)
	parent.remove_child(self)
	parent.add_child(host)
	parent.move_child(host, index)
	var top_row := HBoxContainer.new()
	top_row.name = "TopRow"
	top_row.add_theme_constant_override("separation", 16)
	if back != null:
		back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		top_row.add_child(back)
	if top_row.get_child_count() > 0:
		host.add_child(top_row)
	else:
		top_row.free()
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	host.add_child(self)
	_host = host


func _sync_host_visible() -> void:
	if paper_menu:
		var host := get_parent() as Control
		if host != null and host.name == "PetsHost":
			host.visible = true
	if _host != null:
		_host.visible = visible


## Same paper panel as the home Inventory list. The back arrow stays in the top cell.
func _mount_paper_menu() -> void:
	var host := get_parent() as Control
	var hub := host.get_parent() if host != null else null
	if host == null or hub == null or host.name == "PetsMenu":
		return
	var panel := Panel.new()
	panel.name = "PetsMenu"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.clip_contents = true
	panel.add_theme_stylebox_override("panel", _menu_style())
	var index := host.get_index()
	hub.remove_child(host)
	hub.add_child(panel)
	hub.move_child(panel, index)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.offset_left = 8
	host.offset_top = 8
	host.offset_right = -8
	host.offset_bottom = -8
	panel.add_child(host)
	host.visible = true
	panel.visible = visible
	_host = panel
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var top := host.get_node_or_null("TopRow") as Control
	var top_cell := Panel.new()
	top_cell.name = "TopCell"
	top_cell.custom_minimum_size = Vector2(0, 64)
	top_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_cell.mouse_filter = Control.MOUSE_FILTER_STOP
	top_cell.add_theme_stylebox_override("panel", _cell_style())
	host.add_child(top_cell)
	host.move_child(top_cell, 0)
	var column := VBoxContainer.new()
	column.name = "TopControls"
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 8
	column.offset_top = 8
	column.offset_right = -8
	column.offset_bottom = -8
	column.add_theme_constant_override("separation", 6)
	top_cell.add_child(column)
	if top != null:
		host.remove_child(top)
		column.add_child(top)
	_column.add_theme_constant_override("separation", 6)


func _paper_inner_width() -> float:
	if _host != null and _host.size.x > 16.0:
		return _host.size.x - 16.0
	return 308.0


func _menu_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = INK
	style.set_border_width_all(4)
	style.set_corner_radius_all(6)
	return style


func _cell_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = INK
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	return style


func _open_cell_style() -> StyleBoxFlat:
	var style := _cell_style()
	style.border_color = Color(0.42, 0.28, 0.12)
	style.set_border_width_all(3)
	return style
