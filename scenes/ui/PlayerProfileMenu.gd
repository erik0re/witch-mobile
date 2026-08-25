class_name PlayerProfileMenu
extends CanvasLayer

signal profile_updated
signal place_item_requested(item_id: String)
signal decorate_item_requested(item_id: String)
signal decorate_mode_closed
signal emote_requested(emote_id: String)

## Same W×H on every page (content scrolls inside). Nearly full phone width.
const SIDE_CLEAR_PX := 10
const TOP_HUD_CLEAR_PX := 56
const BOTTOM_CLEAR_PX := 14
const EXTRA_SHORTEN_PX := 40
## Short labels for the custom touch tab bar (maps 1:1 to TabContainer pages).
const TAB_BUTTON_LABELS: PackedStringArray = ["Bag", "Witch", "Pets", "Emotes", "Set"]
const GRIMOIRE_SFX_PATH := "res://assets/audio/sfx/grimoire_paper.wav"

@onready var _root: Control = %Root
@onready var _name_value: Label = %NameValue
@onready var _name_edit: LineEdit = %NameEdit
@onready var _edit_button: Button = %EditButton
@onready var _save_button: Button = %SaveButton
@onready var _cancel_button: Button = %CancelButton
@onready var _panel: PanelContainer = %Panel
@onready var _panel_host: Control = %PanelHost
@onready var _tab_bar: HFlowContainer = %TabBar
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
@onready var _everything_free_check: CheckBox = %EverythingFreeCheck
@onready var _save_quit_button: Button = %SaveQuitButton
@onready var _dimmer: ColorRect = $Root/Dimmer
@onready var _stat_card: PanelContainer = %StatCard
@onready var _name_label: Label = %NameLabel
@onready var _shell: MarginContainer = $Root/Shell

var _editing_name := false
var _name_before_edit := ""
var _renaming_uid := ""
var _pet_row_edits: Dictionary = {}
var _item_action_panel: PanelContainer
var _item_action_buttons: VBoxContainer
var _pending_item_id := ""
var _decorate_mode := false
var _tab_buttons: Array[Button] = []


func _ready() -> void:
	_root.visible = false
	_item_tooltip.visible = false
	_tab_container.tabs_visible = false
	_build_tab_bar()
	_lock_panel_size()
	get_viewport().size_changed.connect(_lock_panel_size)
	_apply_theme()
	_edit_button.pressed.connect(_start_name_edit)
	_save_button.pressed.connect(_save_name_edit)
	_cancel_button.pressed.connect(_cancel_name_edit)
	_name_edit.text_submitted.connect(func(_text: String) -> void: _save_name_edit())
	_tab_container.tab_changed.connect(_on_tab_changed)
	_bag_grid.slot_pressed.connect(_on_bag_slot_pressed)
	_dimmer.gui_input.connect(_on_dimmer_input)
	_character_editor.appearance_saved.connect(_on_appearance_saved)
	_build_item_action_panel()
	_build_emotes_tab()
	_setup_settings_tab()
	_refresh_tab_bar_selection()


func _build_tab_bar() -> void:
	if _tab_bar == null:
		return
	for child in _tab_bar.get_children():
		child.queue_free()
	_tab_buttons.clear()
	var count := mini(_tab_container.get_tab_count(), TAB_BUTTON_LABELS.size())
	for i in count:
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = TAB_BUTTON_LABELS[i]
		btn.custom_minimum_size = Vector2(104, 48)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_on_tab_button_pressed.bind(i))
		_tab_bar.add_child(btn)
		_tab_buttons.append(btn)


func _on_tab_button_pressed(index: int) -> void:
	if _tab_container.current_tab == index:
		return
	_tab_container.current_tab = index


func _refresh_tab_bar_selection() -> void:
	var current := _tab_container.current_tab
	var palette := ProfileMenuTheme.palette()
	for i in _tab_buttons.size():
		ProfileMenuTheme.style_tab_button(_tab_buttons[i], palette, i == current)


func _lock_panel_size() -> void:
	if _shell != null:
		_shell.add_theme_constant_override("margin_left", SIDE_CLEAR_PX)
		_shell.add_theme_constant_override("margin_right", SIDE_CLEAR_PX)
		_shell.add_theme_constant_override("margin_top", TOP_HUD_CLEAR_PX)
		_shell.add_theme_constant_override("margin_bottom", BOTTOM_CLEAR_PX)
	if _panel_host == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var width := maxf(300.0, vp.x - float(SIDE_CLEAR_PX * 2))
	var height := maxf(360.0, vp.y - TOP_HUD_CLEAR_PX - BOTTOM_CLEAR_PX - EXTRA_SHORTEN_PX)
	var fixed := Vector2(width, height)
	## Host owns the size; anchored Panel cannot grow/shrink per-tab.
	_panel_host.custom_minimum_size = fixed
	_panel_host.size = fixed
	if _panel != null:
		_panel.clip_contents = true
	if _tab_container != null:
		_tab_container.clip_contents = true
		_tab_container.tabs_visible = false
		for i in _tab_container.get_child_count():
			var page := _tab_container.get_child(i) as Control
			if page == null:
				continue
			page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			page.size_flags_vertical = Control.SIZE_EXPAND_FILL
			page.custom_minimum_size = Vector2.ZERO
	_size_tab_buttons(width)


func _size_tab_buttons(panel_width: float) -> void:
	## Aim for ~3 buttons per row so labels stay readable on a phone.
	if _tab_buttons.is_empty():
		return
	var inner := panel_width - 28.0
	var btn_w := floorf((inner - 16.0) / 3.0)
	btn_w = clampf(btn_w, 96.0, 140.0)
	for btn in _tab_buttons:
		btn.custom_minimum_size = Vector2(btn_w, 48)


func apply_theme_palette(_p: MiniGameTheme.Palette) -> void:
	ProfileMenuTheme.apply_to_menu_nodes(
		_panel,
		_dimmer,
		_tab_container,
		_bag_capacity_label,
		_name_label,
		_name_value,
		_name_edit,
		_edit_button,
		_save_button,
		_cancel_button,
		_stat_card,
		_item_tooltip,
		_tooltip_label,
		_bag_grid,
		_character_editor,
	)
	if _pets_hint != null:
		_pets_hint.add_theme_font_size_override("font_size", 15)
		_pets_hint.add_theme_color_override("font_color", ProfileMenuTheme.palette().muted)
	if _emotes_hint != null:
		_emotes_hint.add_theme_font_size_override("font_size", 15)
		_emotes_hint.add_theme_color_override("font_color", ProfileMenuTheme.palette().muted)
	_style_settings_tab()
	_refresh_tab_bar_selection()


func is_open() -> bool:
	return _root.visible


func _play_grimoire_sfx() -> void:
	var player := get_node_or_null("GrimoireSfx") as AudioStreamPlayer
	if player == null:
		player = AudioStreamPlayer.new()
		player.name = "GrimoireSfx"
		player.bus = &"Master"
		player.volume_db = -8.0
		add_child(player)
	if player.stream == null:
		player.stream = load(GRIMOIRE_SFX_PATH)
	if player.stream != null:
		player.play()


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
	## Satchel is tab 0 (first).
	if _decorate_mode:
		_tab_container.current_tab = 0
	_character_editor.load_saved()
	_refresh()
	_lock_panel_size()
	var was_open := _root.visible
	_root.visible = true
	if not was_open:
		_play_grimoire_sfx()


func close_menu() -> void:
	if _editing_name:
		_cancel_name_edit()
	_character_editor.discard_unsaved()
	_hide_item_tooltip()
	_hide_item_actions()
	var was_open := _root.visible
	var was_decorate := _decorate_mode
	_decorate_mode = false
	_bag_grid.clear_required_tag()
	_root.visible = false
	if was_open:
		_play_grimoire_sfx()
	if was_decorate:
		decorate_mode_closed.emit()


func _refresh() -> void:
	_name_value.text = GameState.player_name
	_bag_capacity_label.text = "%d / %d charms stowed" % [
		GameState.count_used_bag_slots(),
		GameState.BAG_SLOT_COUNT,
	]
	_bag_grid.refresh()
	_refresh_pets_tab()
	_refresh_settings_tab()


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
	row.add_theme_constant_override("separation", 12)
	row.custom_minimum_size = Vector2(0, 64)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(52, 52)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.texture = PetCatalog.icon_texture(pet_type, 52)
	row.add_child(icon)

	var hat_id := str(entry.get("hat", "")).strip_edges()
	if PetHatCatalog.is_hat(hat_id):
		var hat_btn := Button.new()
		hat_btn.custom_minimum_size = Vector2(48, 48)
		hat_btn.focus_mode = Control.FOCUS_NONE
		hat_btn.tooltip_text = "Take off %s" % PetHatCatalog.display_name(hat_id)
		hat_btn.icon = ItemCatalog.get_icon(hat_id)
		hat_btn.expand_icon = true
		hat_btn.add_theme_constant_override("icon_max_width", 28)
		MiniGameTheme.style_wood_button(hat_btn, palette)
		hat_btn.pressed.connect(_on_take_hat_off.bind(uid))
		row.add_child(hat_btn)

	var name_label := Label.new()
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text = pet_name
	name_label.add_theme_font_size_override("font_size", 17)
	name_label.add_theme_color_override("font_color", palette.text)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_label)

	var name_edit := LineEdit.new()
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.visible = false
	name_edit.max_length = 16
	name_edit.text = pet_name
	name_edit.custom_minimum_size = Vector2(0, 48)
	row.add_child(name_edit)

	var rename_btn := Button.new()
	rename_btn.text = "Rename"
	rename_btn.custom_minimum_size = Vector2(96, 48)
	MiniGameTheme.style_button(rename_btn, palette, palette.accent.darkened(0.08))
	row.add_child(rename_btn)

	var save_btn := Button.new()
	save_btn.text = "Save"
	save_btn.visible = false
	save_btn.custom_minimum_size = Vector2(84, 48)
	MiniGameTheme.style_button(save_btn, palette, palette.gold.darkened(0.05))
	row.add_child(save_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.visible = false
	cancel_btn.custom_minimum_size = Vector2(84, 48)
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


func _on_take_hat_off(uid: String) -> void:
	if not GameState.try_unequip_pet_hat(uid):
		return
	_refresh()
	profile_updated.emit()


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


func _setup_settings_tab() -> void:
	if _everything_free_check != null:
		_everything_free_check.focus_mode = Control.FOCUS_NONE
		_everything_free_check.text = "everything's free"
		if not _everything_free_check.toggled.is_connected(_on_everything_free_toggled):
			_everything_free_check.toggled.connect(_on_everything_free_toggled)
	if _save_quit_button != null:
		_save_quit_button.focus_mode = Control.FOCUS_NONE
		if not _save_quit_button.pressed.is_connected(_on_save_quit_pressed):
			_save_quit_button.pressed.connect(_on_save_quit_pressed)
	_refresh_settings_tab()


func _style_settings_tab() -> void:
	var palette := ProfileMenuTheme.palette()
	if _everything_free_check != null:
		MiniGameTheme.style_check_button(_everything_free_check, palette)
		_everything_free_check.add_theme_font_size_override("font_size", 18)
	if _save_quit_button != null:
		MiniGameTheme.style_wood_button(_save_quit_button, palette)
		_save_quit_button.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)


func _refresh_settings_tab() -> void:
	if _everything_free_check == null:
		return
	_everything_free_check.set_block_signals(true)
	_everything_free_check.button_pressed = GameState.everything_free
	_everything_free_check.set_block_signals(false)


func _on_everything_free_toggled(pressed: bool) -> void:
	GameState.set_everything_free(pressed)


func _on_save_quit_pressed() -> void:
	close_menu()
	GameState.save_and_return_to_title()
	SceneManager.go_to_save_select()


func _build_emotes_tab() -> void:
	if _emotes_grid == null:
		return
	for child in _emotes_grid.get_children():
		child.queue_free()
	var palette := ProfileMenuTheme.palette()
	for emote_id in EmoteCatalog.EMOTE_ORDER:
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0, 64)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		MiniGameTheme.style_wood_button(btn, palette)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 14)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 14
		row.offset_right = -14
		var icon := TextureRect.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.custom_minimum_size = Vector2(44, 44)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.texture = EmoteCatalog.icon(emote_id)
		row.add_child(icon)
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.text = EmoteCatalog.display_name(emote_id)
		label.add_theme_font_size_override("font_size", 17)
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
	_refresh_tab_bar_selection()
	_lock_panel_size()
	if _tab_container.get_tab_title(_tab_container.current_tab) == "Satchel":
		_bag_grid.refresh()
	elif _tab_container.get_tab_title(_tab_container.current_tab) == "Pets":
		_refresh_pets_tab()
	elif _tab_container.get_tab_title(_tab_container.current_tab) == "Settings":
		_refresh_settings_tab()


func _on_bag_slot_pressed(
	_slot_index: int,
	item_id: String,
	display_name: String,
	anchor_global_pos: Vector2,
) -> void:
	_pending_item_id = item_id
	if _decorate_mode:
		## Hub applies the piece / hat; closes on success so we don't cancel mid-apply.
		decorate_item_requested.emit(item_id)
		return
	_show_item_actions(item_id, display_name, anchor_global_pos)


func close_after_decorate_success() -> void:
	## Close decorate inventory without treating it as a cancel.
	var was_open := _root.visible
	_decorate_mode = false
	_bag_grid.clear_required_tag()
	_hide_item_tooltip()
	_hide_item_actions()
	_root.visible = false
	if was_open:
		_play_grimoire_sfx()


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
	title.add_theme_font_size_override("font_size", 16)
	_item_action_buttons.add_child(title)
	if DecorCatalog.is_placeable(item_id):
		var place_btn := Button.new()
		place_btn.text = "Place"
		place_btn.focus_mode = Control.FOCUS_NONE
		place_btn.custom_minimum_size = Vector2(160, 48)
		MiniGameTheme.style_wood_button(place_btn, ProfileMenuTheme.palette())
		place_btn.pressed.connect(_on_place_pressed)
		_item_action_buttons.add_child(place_btn)
	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(160, 48)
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
