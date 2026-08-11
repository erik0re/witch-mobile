class_name PlayerProfileMenu
extends CanvasLayer

signal profile_updated
signal place_item_requested(item_id: String)
signal decorate_item_requested(item_id: String)
signal decorate_mode_closed
signal emote_requested(emote_id: String)

@onready var _root: Control = %Root
@onready var _name_value: Label = %NameValue
@onready var _name_edit: LineEdit = %NameEdit
@onready var _edit_button: Button = %EditButton
@onready var _save_button: Button = %SaveButton
@onready var _cancel_button: Button = %CancelButton
@onready var _gold_value: Label = %GoldValue
@onready var _panel: PanelContainer = %Panel
@onready var _header_bar: PanelContainer = %HeaderBar
@onready var _tab_container: TabContainer = %TabContainer
@onready var _bag_grid: PlayerBagGrid = %BagGrid
@onready var _bag_capacity_label: Label = %BagCapacityLabel
@onready var _item_tooltip: PanelContainer = %ItemTooltip
@onready var _tooltip_label: Label = %TooltipLabel
@onready var _character_editor: PlayerCharacterEditor = %CharacterEditor
@onready var _pets_hint: Label = %PetsHint
@onready var _pets_list: VBoxContainer = %PetsList
@onready var _emotes_grid: GridContainer = %EmotesGrid
@onready var _emotes_hint: Label = %EmotesHint
@onready var _dimmer: ColorRect = $Root/Dimmer
@onready var _close_button: Button = %CloseButton
@onready var _title_label: Label = %TitleLabel
@onready var _subtitle_label: Label = %SubtitleLabel
@onready var _stat_card: PanelContainer = %StatCard
@onready var _name_label: Label = %NameLabel
@onready var _gold_label: Label = %GoldLabel

var _editing_name := false
var _name_before_edit := ""
var _renaming_uid := ""
var _pet_row_edits: Dictionary = {}
var _item_action_panel: PanelContainer
var _item_action_buttons: VBoxContainer
var _pending_item_id := ""
var _decorate_mode := false
var _default_subtitle := ""


func _ready() -> void:
	_root.visible = false
	_item_tooltip.visible = false
	_apply_theme()
	_edit_button.pressed.connect(_start_name_edit)
	_save_button.pressed.connect(_save_name_edit)
	_cancel_button.pressed.connect(_cancel_name_edit)
	_close_button.pressed.connect(close_menu)
	_name_edit.text_submitted.connect(func(_text: String) -> void: _save_name_edit())
	_tab_container.tab_changed.connect(_on_tab_changed)
	_bag_grid.slot_pressed.connect(_on_bag_slot_pressed)
	_dimmer.gui_input.connect(_on_dimmer_input)
	_character_editor.appearance_saved.connect(_on_appearance_saved)
	_default_subtitle = _subtitle_label.text if _subtitle_label != null else ""
	_build_item_action_panel()
	_build_emotes_tab()


func apply_theme_palette(_p: MiniGameTheme.Palette) -> void:
	ProfileMenuTheme.apply_to_menu_nodes(
		_panel,
		_header_bar,
		_dimmer,
		_tab_container,
		_title_label,
		_subtitle_label,
		_bag_capacity_label,
		_name_label,
		_gold_label,
		_gold_value,
		_name_value,
		_name_edit,
		_edit_button,
		_save_button,
		_cancel_button,
		_close_button,
		_stat_card,
		_item_tooltip,
		_tooltip_label,
		_bag_grid,
		_character_editor,
	)


func is_open() -> bool:
	return _root.visible


func toggle() -> void:
	if _root.visible:
		close_menu()
	else:
		open_menu()


func open_menu(filter_tag: String = "") -> void:
	_cancel_name_edit()
	_hide_item_tooltip()
	_hide_item_actions()
	_decorate_mode = not filter_tag.is_empty()
	_bag_grid.set_required_tag(filter_tag)
	if _decorate_mode:
		_tab_container.current_tab = 1
		_subtitle_label.text = "Choose a stump decoration"
	_character_editor.load_saved()
	_refresh()
	_root.visible = true


func close_menu() -> void:
	if _editing_name:
		_cancel_name_edit()
	_character_editor.discard_unsaved()
	_hide_item_tooltip()
	_hide_item_actions()
	var was_decorate := _decorate_mode
	_decorate_mode = false
	_bag_grid.clear_required_tag()
	if _subtitle_label != null:
		_subtitle_label.text = _default_subtitle
	_root.visible = false
	if was_decorate:
		decorate_mode_closed.emit()


func _refresh() -> void:
	_name_value.text = GameState.player_name
	_gold_value.text = "✦ %d" % GameState.gold
	_bag_capacity_label.text = "%d / %d charms stowed" % [
		GameState.count_used_bag_slots(),
		GameState.BAG_SLOT_COUNT,
	]
	_bag_grid.refresh()
	_refresh_pets_tab()


func _refresh_pets_tab() -> void:
	if _pets_list == null:
		return
	for child in _pets_list.get_children():
		child.queue_free()
	_pet_row_edits.clear()
	_renaming_uid = ""
	var owned := GameState.get_owned_pets()
	if _pets_hint:
		if owned.is_empty():
			_pets_hint.text = "No pets yet — visit the Pet Keeper in Forest Two."
		else:
			_pets_hint.text = "%d / %d companions" % [owned.size(), PetCatalog.MAX_OWNED_PETS]
	var palette := ProfileMenuTheme.palette()
	for entry in owned:
		_pets_list.add_child(_make_pet_row(entry, palette))


func _make_pet_row(entry: Dictionary, palette: MiniGameTheme.Palette) -> Control:
	var uid := str(entry.get("uid", ""))
	var pet_type := str(entry.get("type", ""))
	var pet_name := str(entry.get("name", PetCatalog.display_name(pet_type)))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.custom_minimum_size = Vector2(0, 52)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(40, 40)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.texture = PetCatalog.icon_texture(pet_type, 40)
	row.add_child(icon)

	var name_label := Label.new()
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text = pet_name
	name_label.add_theme_color_override("font_color", palette.text)
	row.add_child(name_label)

	var name_edit := LineEdit.new()
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.visible = false
	name_edit.max_length = 16
	name_edit.text = pet_name
	row.add_child(name_edit)

	var rename_btn := Button.new()
	rename_btn.text = "Rename"
	rename_btn.custom_minimum_size = Vector2(84, 40)
	MiniGameTheme.style_button(rename_btn, palette, palette.accent.darkened(0.08))
	row.add_child(rename_btn)

	var save_btn := Button.new()
	save_btn.text = "Save"
	save_btn.visible = false
	save_btn.custom_minimum_size = Vector2(72, 40)
	MiniGameTheme.style_button(save_btn, palette, palette.gold.darkened(0.05))
	row.add_child(save_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.visible = false
	cancel_btn.custom_minimum_size = Vector2(72, 40)
	MiniGameTheme.style_button(cancel_btn, palette, palette.accent.darkened(0.2))
	row.add_child(cancel_btn)

	_pet_row_edits[uid] = {
		"label": name_label,
		"edit": name_edit,
		"rename": rename_btn,
		"save": save_btn,
		"cancel": cancel_btn,
		"original": pet_name,
	}

	rename_btn.pressed.connect(_start_pet_rename.bind(uid))
	save_btn.pressed.connect(_save_pet_rename.bind(uid))
	cancel_btn.pressed.connect(_cancel_pet_rename.bind(uid))
	name_edit.text_submitted.connect(func(_t: String) -> void: _save_pet_rename(uid))
	return row


func _start_pet_rename(uid: String) -> void:
	if _renaming_uid != "" and _renaming_uid != uid:
		_cancel_pet_rename(_renaming_uid)
	var row: Dictionary = _pet_row_edits.get(uid, {})
	if row.is_empty():
		return
	_renaming_uid = uid
	row["label"].visible = false
	row["edit"].visible = true
	row["edit"].text = str(row["original"])
	row["rename"].visible = false
	row["save"].visible = true
	row["cancel"].visible = true
	row["edit"].grab_focus()


func _save_pet_rename(uid: String) -> void:
	var row: Dictionary = _pet_row_edits.get(uid, {})
	if row.is_empty():
		return
	var cleaned: String = str(row["edit"].text).strip_edges()
	if cleaned.is_empty():
		_cancel_pet_rename(uid)
		return
	if GameState.rename_pet(uid, cleaned):
		row["original"] = cleaned
		row["label"].text = cleaned
	_end_pet_rename_ui(uid)
	profile_updated.emit()


func _cancel_pet_rename(uid: String) -> void:
	var row: Dictionary = _pet_row_edits.get(uid, {})
	if row.is_empty():
		return
	row["edit"].text = str(row["original"])
	_end_pet_rename_ui(uid)


func _end_pet_rename_ui(uid: String) -> void:
	var row: Dictionary = _pet_row_edits.get(uid, {})
	if row.is_empty():
		return
	row["label"].visible = true
	row["edit"].visible = false
	row["rename"].visible = true
	row["save"].visible = false
	row["cancel"].visible = false
	if _renaming_uid == uid:
		_renaming_uid = ""


func _apply_theme() -> void:
	apply_theme_palette(ProfileMenuTheme.palette())


func _build_emotes_tab() -> void:
	if _emotes_grid == null:
		return
	for child in _emotes_grid.get_children():
		child.queue_free()
	var palette := ProfileMenuTheme.palette()
	for emote_id in EmoteCatalog.EMOTE_ORDER:
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0, 52)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		MiniGameTheme.style_wood_button(btn, palette)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 10)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 10
		row.offset_right = -10
		var icon := TextureRect.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.custom_minimum_size = Vector2(36, 36)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.texture = EmoteCatalog.icon(emote_id)
		row.add_child(icon)
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.text = EmoteCatalog.display_name(emote_id)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(label)
		btn.add_child(row)
		btn.pressed.connect(_on_emote_pressed.bind(emote_id))
		_emotes_grid.add_child(btn)
	if _emotes_hint != null:
		_emotes_hint.add_theme_color_override("font_color", palette.muted)


func _on_emote_pressed(emote_id: String) -> void:
	close_menu()
	emote_requested.emit(emote_id)


func _on_tab_changed(_tab_index: int) -> void:
	_hide_item_tooltip()
	if _tab_container.current_tab == 1:
		_bag_grid.refresh()
	## Pets tab title is "Pets"
	if _tab_container.get_tab_title(_tab_container.current_tab) == "Pets":
		_refresh_pets_tab()


func _on_bag_slot_pressed(
	_slot_index: int,
	item_id: String,
	display_name: String,
	anchor_global_pos: Vector2,
) -> void:
	_pending_item_id = item_id
	if _decorate_mode and DecorCatalog.is_stump_decoration(item_id):
		## Hub applies the piece; closes on success so we don't cancel decorate mid-apply.
		decorate_item_requested.emit(item_id)
		return
	_show_item_actions(item_id, display_name, anchor_global_pos)


func close_after_decorate_success() -> void:
	## Close decorate inventory without treating it as a cancel.
	_decorate_mode = false
	_bag_grid.clear_required_tag()
	if _subtitle_label != null:
		_subtitle_label.text = _default_subtitle
	_hide_item_tooltip()
	_hide_item_actions()
	_root.visible = false


func _build_item_action_panel() -> void:
	_item_action_panel = PanelContainer.new()
	_item_action_panel.name = "ItemActionPanel"
	_item_action_panel.visible = false
	_item_action_panel.z_index = 20
	_root.add_child(_item_action_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	_item_action_panel.add_child(margin)
	_item_action_buttons = VBoxContainer.new()
	_item_action_buttons.add_theme_constant_override("separation", 6)
	margin.add_child(_item_action_buttons)


func _show_item_actions(item_id: String, display_name: String, anchor_global_pos: Vector2) -> void:
	_hide_item_tooltip()
	for child in _item_action_buttons.get_children():
		child.queue_free()
	var title := Label.new()
	title.text = display_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_item_action_buttons.add_child(title)
	if DecorCatalog.is_placeable(item_id):
		var place_btn := Button.new()
		place_btn.text = "Place"
		place_btn.focus_mode = Control.FOCUS_NONE
		place_btn.custom_minimum_size = Vector2(120, 36)
		MiniGameTheme.style_wood_button(place_btn, ProfileMenuTheme.palette())
		place_btn.pressed.connect(_on_place_pressed)
		_item_action_buttons.add_child(place_btn)
	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(120, 32)
	MiniGameTheme.style_wood_button(close_btn, ProfileMenuTheme.palette())
	close_btn.pressed.connect(_hide_item_actions)
	_item_action_buttons.add_child(close_btn)
	_item_action_panel.visible = true
	_item_action_panel.size = Vector2.ZERO
	await get_tree().process_frame
	var panel_size := _item_action_panel.get_combined_minimum_size()
	_item_action_panel.size = panel_size
	var viewport_size := get_viewport().get_visible_rect().size
	_item_action_panel.global_position = Vector2(
		clampf(anchor_global_pos.x - panel_size.x, 4.0, viewport_size.x - panel_size.x - 4.0),
		clampf(anchor_global_pos.y, 4.0, viewport_size.y - panel_size.y - 4.0)
	)


func _on_place_pressed() -> void:
	var item_id := _pending_item_id
	_hide_item_actions()
	if item_id.is_empty():
		return
	place_item_requested.emit(item_id)
	close_menu()


func _hide_item_actions() -> void:
	_pending_item_id = ""
	if _item_action_panel != null:
		_item_action_panel.visible = false


func _hide_item_tooltip() -> void:
	_item_tooltip.visible = false


func _on_dimmer_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close_menu()


func _start_name_edit() -> void:
	if _editing_name:
		return
	_editing_name = true
	_name_before_edit = GameState.player_name
	_name_value.visible = false
	_name_edit.visible = true
	_name_edit.text = _name_before_edit
	_edit_button.visible = false
	_save_button.visible = true
	_cancel_button.visible = true
	_name_edit.grab_focus()
	_name_edit.caret_column = _name_edit.text.length()


func _save_name_edit() -> void:
	var trimmed := _name_edit.text.strip_edges()
	if trimmed.is_empty():
		_cancel_name_edit()
		return
	GameState.set_player_name(trimmed)
	_end_name_edit()
	_refresh()
	profile_updated.emit()


func _cancel_name_edit() -> void:
	if not _editing_name:
		return
	_name_edit.text = _name_before_edit
	_end_name_edit()
	_refresh()


func _on_appearance_saved() -> void:
	profile_updated.emit()


func _end_name_edit() -> void:
	_editing_name = false
	_name_value.visible = true
	_name_edit.visible = false
	_edit_button.visible = true
	_save_button.visible = false
	_cancel_button.visible = false
