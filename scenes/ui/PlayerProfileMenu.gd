class_name PlayerProfileMenu
extends CanvasLayer

signal profile_updated
signal place_item_requested(item_id: String)
signal decorate_item_requested(item_id: String)
signal decorate_mode_closed
signal emote_requested(emote_id: String)
## Settings' Home zoom was changed (index into CottagePlayer.CAMERA_ZOOM_LEVELS).
signal home_zoom_changed(index: int)
## A back arrow (Character or Settings page) was tapped.
signal back_requested
signal menu_opened
signal menu_closed

## Same W×H on every page (content scrolls inside). Nearly full phone width.
## Single-page views (Character / Settings) use MenuPanelLayout's
## size and placement, shared with the home menu and Adventure.
const SIDE_CLEAR_PX := MenuPanelLayout.SIDE_CLEAR_PX
const TOP_HUD_CLEAR_PX := MenuPanelLayout.TOP_HUD_CLEAR_PX
const BOTTOM_CLEAR_PX := 14
const EXTRA_SHORTEN_PX := 40
## Character / Settings back arrow: how much the arrow_sign art is enlarged.
const BACK_ARROW_SCALE := 1.5
## Each page opens on its own (Witch / Settings from the home menu,
## Satchel as the item picker in decorate mode); there is no tab bar.
const DEFAULT_PAGE := "Witch"
const SATCHEL_PAGE := "Satchel"
const SETTINGS_PAGE := "Settings"
const GRIMOIRE_SFX_PATH := "res://assets/audio/sfx/grimoire_paper.wav"
const RESTART_TEXT := "Restart"
const RESTART_CONFIRM_TEXT := "Tap again to restart"
## A first Restart tap only arms it; a second one within this long restarts.
const RESTART_CONFIRM_SEC := 3.0

@onready var _root: Control = %Root
@onready var _name_value: Label = %NameValue
@onready var _name_edit: LineEdit = %NameEdit
@onready var _edit_button: Button = %EditButton
@onready var _save_button: Button = %SaveButton
@onready var _cancel_button: Button = %CancelButton
@onready var _panel: PanelContainer = %Panel
@onready var _panel_host: Control = %PanelHost
@onready var _tab_container: TabContainer = %TabContainer
@onready var _bag_grid: PlayerBagGrid = %BagGrid
@onready var _bag_capacity_label: Label = %BagCapacityLabel
@onready var _item_tooltip: PanelContainer = %ItemTooltip
@onready var _tooltip_label: Label = %TooltipLabel
@onready var _character_editor: PlayerCharacterEditor = %CharacterEditor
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
var _item_action_panel: PanelContainer
var _item_action_buttons: VBoxContainer
var _item_action_pad: Control
var _pending_item_id := ""
var _decorate_mode := false
## A single-page view is open (MenuPanelLayout); false for the full Grimoire.
var _compact := false
var _home_zoom_button: Button
var _show_fps_check: CheckBox
var _money_edit: LineEdit
var _renown_edit: LineEdit
var _restart_button: Button
var _restart_armed := false
var _restart_arm_id := 0
var _back_button: TextureButton
var _logs_button: Button
var _logs_page: Control
var _logs_list: VBoxContainer
var _logs_scroll: DragScrollContainer
var _logs_open := false


func _ready() -> void:
	_root.visible = false
	_item_tooltip.visible = false
	_tab_container.tabs_visible = false
	_tab_container.current_tab = _page_index(DEFAULT_PAGE)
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
	_build_back_buttons()
	_build_logs_button()
	_build_logs_page()


## Back arrows at the top left of the Character page (in a row with the name
## card) and the Settings page (first item).
func _build_back_buttons() -> void:
	_back_button = _make_back_button()
	_back_button.visible = false
	var card_margin := _stat_card.get_parent() as Control
	var page := card_margin.get_parent()
	var row := HBoxContainer.new()
	row.name = "HeaderRow"
	row.add_theme_constant_override("separation", 0)
	page.add_child(row)
	page.move_child(row, card_margin.get_index())
	card_margin.reparent(row, false)
	card_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_back_button)
	row.move_child(_back_button, 0)
	var settings_back := _make_back_button()
	settings_back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var settings_box := _everything_free_check.get_parent()
	settings_box.add_child(settings_back)
	settings_box.move_child(settings_back, 0)


func _make_back_button() -> TextureButton:
	var button := make_back_arrow()
	button.pressed.connect(func() -> void: back_requested.emit())
	return button


## The left-pointing arrow_sign back button used on the menu pages.
static func make_back_arrow() -> TextureButton:
	var tex := WoodlandUi.arrow_sign_texture()
	var button := TextureButton.new()
	button.name = "BackButton"
	button.texture_normal = tex
	button.flip_h = true
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = "Back"
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if tex != null:
		button.custom_minimum_size = tex.get_size() * BACK_ARROW_SCALE
	button.button_down.connect(func() -> void: button.modulate = Color(0.75, 0.75, 0.75))
	button.button_up.connect(func() -> void: button.modulate = Color.WHITE)
	return button


func _page_index(page_name: String) -> int:
	var page := _tab_container.get_node_or_null(page_name) as Control
	if page == null:
		return -1
	return _tab_container.get_tab_idx_from_control(page)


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
	if _compact:
		## Between the top bar and the hotbar; shorter pages center in that gap.
		if _shell != null:
			_shell.add_theme_constant_override("margin_top", TOP_HUD_CLEAR_PX)
			_shell.add_theme_constant_override("margin_bottom", int(MenuPanelLayout.hotbar_reserve()))
		var s := MenuPanelLayout.scale_for(vp)
		var layout := MenuPanelLayout.layout_size(vp)
		fixed = layout * s
		width = layout.x
		_fit_character_swatches(layout.x)
		if _panel != null:
			_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
			_panel.position = Vector2.ZERO
			_panel.size = layout
			_panel.scale = Vector2(s, s)
	elif _panel != null:
		_clear_character_swatch_cap()
		_panel.scale = Vector2.ONE
		_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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


func _fit_character_swatches(panel_width: float) -> void:
	var picker := _color_picker()
	if picker == null or _panel == null:
		return
	var style := _panel.get_theme_stylebox("panel")
	var frame := 0.0
	if style != null:
		frame = style.get_content_margin(SIDE_LEFT) + style.get_content_margin(SIDE_RIGHT)
	## Witch page margins, plus the scroll gutter and the editor inset.
	picker.fit_to_width(panel_width - frame - 34.0)


func _clear_character_swatch_cap() -> void:
	var picker := _color_picker()
	if picker != null:
		picker.clear_width_cap()


func _color_picker() -> CharacterColorPicker:
	if _character_editor == null:
		return null
	return _character_editor.get_node_or_null("EditorVBox/CharacterColorPicker") as CharacterColorPicker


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
	if _emotes_hint != null:
		_emotes_hint.add_theme_font_size_override("font_size", 15)
		_emotes_hint.add_theme_color_override("font_color", ProfileMenuTheme.palette().muted)
	_style_settings_tab()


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


func open_menu(filter_tag: String = "") -> void:
	_compact = false
	_back_button.visible = false
	_dimmer.color = ProfileMenuTheme.palette().background
	_cancel_name_edit()
	_hide_item_tooltip()
	_hide_item_actions()
	_decorate_mode = not filter_tag.is_empty()
	_bag_grid.set_required_tag(filter_tag)
	var satchel := _page_index(SATCHEL_PAGE)
	if _decorate_mode:
		_tab_container.current_tab = satchel
	elif _tab_container.current_tab == satchel or _tab_container.current_tab == _page_index(SETTINGS_PAGE):
		_tab_container.current_tab = _page_index(DEFAULT_PAGE)
	_character_editor.load_saved()
	_refresh()
	_lock_panel_size()
	var was_open := _root.visible
	_root.visible = true
	if not was_open:
		_play_grimoire_sfx()
		menu_opened.emit()


## Just the Witch page (name, appearance, and emotes).
func open_character() -> void:
	_open_single_page(DEFAULT_PAGE)
	_back_button.visible = true
	var scroll := _emotes_grid.get_parent().get_parent() as ScrollContainer
	if scroll != null:
		scroll.scroll_vertical = 0


## Just the Settings page.
func open_settings() -> void:
	_close_logs_page()
	_open_single_page(SETTINGS_PAGE)


func logs_open() -> bool:
	return _logs_open


func open_logs() -> void:
	if not is_open():
		open_settings()
	_logs_open = true
	if _tab_container != null:
		_tab_container.visible = false
	if _logs_page != null:
		_logs_page.visible = true
	_refresh_logs_page()
	if _logs_scroll != null:
		_logs_scroll.scroll_vertical = 0


func _close_logs_page() -> void:
	_logs_open = false
	if _logs_page != null:
		_logs_page.visible = false
	if _tab_container != null:
		_tab_container.visible = true


func _open_single_page(page_name: String) -> void:
	open_menu()
	_compact = true
	_dimmer.color = HomeMenuOverlay.DIM_COLOR
	_tab_container.current_tab = _page_index(page_name)
	_lock_panel_size()
	## The previous page's minimum size lingers until the next layout pass and
	## can stretch the panel, so size it again once that has settled.
	_lock_panel_size.call_deferred()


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
	_close_logs_page()
	_root.visible = false
	if was_open:
		_play_grimoire_sfx()
		menu_closed.emit()
	if was_decorate:
		decorate_mode_closed.emit()


func _refresh() -> void:
	_name_value.text = GameState.player_name
	_bag_capacity_label.text = "%d / %d charms stowed" % [
		GameState.count_used_bag_slots(),
		GameState.BAG_SLOT_COUNT,
	]
	_bag_grid.refresh()
	_refresh_settings_tab()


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
	_build_home_zoom_row()
	_build_show_fps_check()
	_build_cheat_rows()
	_build_restart_button()
	_wrap_settings_in_scroll()
	_style_settings_tab()
	_refresh_settings_tab()


## The settings column scrolls once it's taller than the page.
func _wrap_settings_in_scroll() -> void:
	var settings_box := _everything_free_check.get_parent() as Control if _everything_free_check != null else null
	if settings_box == null or settings_box.get_parent() is ScrollContainer:
		return
	var page := settings_box.get_parent()
	var scroll := DragScrollContainer.new()
	scroll.name = "SettingsScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	page.move_child(scroll, settings_box.get_index())
	settings_box.reparent(scroll, false)
	settings_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Logs sits at the top of Settings, under the back arrow.
func _build_logs_button() -> void:
	var settings_box := _everything_free_check.get_parent() if _everything_free_check != null else null
	if settings_box == null or _logs_button != null:
		return
	_logs_button = _make_settings_button("Logs")
	_logs_button.name = "LogsButton"
	_logs_button.pressed.connect(_on_logs_pressed)
	settings_box.add_child(_logs_button)
	var back := settings_box.get_node_or_null("BackButton")
	settings_box.move_child(_logs_button, 1 if back != null else 0)
	_style_settings_tab()


func _on_logs_pressed() -> void:
	if _settings_dragged():
		return
	open_logs()


func _build_logs_page() -> void:
	if _panel == null or _logs_page != null:
		return
	var host := _tab_container.get_parent() as Control
	if host == null:
		return
	_logs_page = MarginContainer.new()
	_logs_page.name = "LogsPage"
	_logs_page.visible = false
	_logs_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_logs_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_logs_page.add_theme_constant_override("margin_left", 14)
	_logs_page.add_theme_constant_override("margin_right", 14)
	_logs_page.add_theme_constant_override("margin_top", 8)
	_logs_page.add_theme_constant_override("margin_bottom", 14)
	host.add_child(_logs_page)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_logs_page.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	box.add_child(header)
	var back := make_back_arrow()
	back.pressed.connect(_on_logs_back)
	header.add_child(back)
	var title := Label.new()
	title.text = "Logs"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", ProfileMenuTheme.palette().title)
	header.add_child(title)
	var balance := Control.new()
	balance.custom_minimum_size.x = back.custom_minimum_size.x
	balance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(balance)

	_logs_scroll = DragScrollContainer.new()
	_logs_scroll.name = "LogsScroll"
	_logs_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_logs_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_logs_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	box.add_child(_logs_scroll)

	_logs_list = VBoxContainer.new()
	_logs_list.name = "LogsList"
	_logs_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_logs_list.add_theme_constant_override("separation", 6)
	_logs_scroll.add_child(_logs_list)


func _on_logs_back() -> void:
	_close_logs_page()
	_refresh_settings_tab()


func _refresh_logs_page() -> void:
	if _logs_list == null:
		return
	for child in _logs_list.get_children():
		child.queue_free()
	var palette := ProfileMenuTheme.palette()
	if GameState.game_logs.is_empty():
		var empty := Label.new()
		empty.name = "LogsEmpty"
		empty.text = "No logs yet."
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_font_size_override("font_size", 16)
		empty.add_theme_color_override("font_color", palette.muted)
		_logs_list.add_child(empty)
		return
	for i in range(GameState.game_logs.size() - 1, -1, -1):
		var line := Label.new()
		line.text = GameState.game_logs[i]
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_theme_font_size_override("font_size", 16)
		line.add_theme_color_override("font_color", palette.text)
		_logs_list.add_child(line)


func _build_restart_button() -> void:
	var settings_box := _everything_free_check.get_parent() if _everything_free_check != null else null
	if settings_box == null or _restart_button != null:
		return
	_restart_button = _make_settings_button(RESTART_TEXT)
	_restart_button.name = "RestartButton"
	_restart_button.pressed.connect(_on_restart_pressed)
	settings_box.add_child(_restart_button)
	if _save_quit_button != null:
		settings_box.move_child(_save_quit_button, settings_box.get_child_count() - 1)


func _build_home_zoom_row() -> void:
	var settings_box := _everything_free_check.get_parent() if _everything_free_check != null else null
	if settings_box == null or _home_zoom_button != null:
		return
	var row := HBoxContainer.new()
	row.name = "HomeZoomRow"
	row.add_theme_constant_override("separation", 12)
	var label := Label.new()
	label.name = "HomeZoomLabel"
	label.text = "Home zoom"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 18)
	row.add_child(label)
	_home_zoom_button = Button.new()
	_home_zoom_button.name = "HomeZoomButton"
	_home_zoom_button.focus_mode = Control.FOCUS_NONE
	_home_zoom_button.custom_minimum_size = Vector2(88, 52)
	_home_zoom_button.add_theme_font_size_override("font_size", 18)
	_home_zoom_button.pressed.connect(_on_home_zoom_pressed)
	row.add_child(_home_zoom_button)
	settings_box.add_child(row)
	settings_box.move_child(row, 0)


func _build_show_fps_check() -> void:
	var settings_box := _everything_free_check.get_parent() if _everything_free_check != null else null
	if settings_box == null or _show_fps_check != null:
		return
	_show_fps_check = CheckBox.new()
	_show_fps_check.name = "ShowFpsCheck"
	_show_fps_check.focus_mode = Control.FOCUS_NONE
	_show_fps_check.text = "Show FPS"
	_show_fps_check.toggled.connect(_on_show_fps_toggled)
	settings_box.add_child(_show_fps_check)
	settings_box.move_child(_show_fps_check, 1)


func _build_cheat_rows() -> void:
	var settings_box := _everything_free_check.get_parent() if _everything_free_check != null else null
	if settings_box == null or _money_edit != null:
		return
	_money_edit = _make_number_edit("MoneyEdit")
	_money_edit.text_submitted.connect(func(text: String) -> void: _apply_money(text))
	_money_edit.focus_exited.connect(func() -> void: _apply_money(_money_edit.text))
	var money_row := _make_labeled_row("Money", _money_edit)
	settings_box.add_child(money_row)

	_renown_edit = _make_number_edit("RenownEdit")
	_renown_edit.text_submitted.connect(func(_text: String) -> void: _apply_renown())
	var renown_row := _make_labeled_row("Renown", _renown_edit)
	settings_box.add_child(renown_row)
	var set_renown := _make_settings_button("Set renown")
	set_renown.pressed.connect(func() -> void:
		if _settings_dragged():
			return
		_apply_renown()
	)
	settings_box.add_child(set_renown)

	var clear_bag := _make_settings_button("Clear inventory")
	clear_bag.pressed.connect(_on_clear_bag_pressed)
	settings_box.add_child(clear_bag)
	var reset_levels := _make_settings_button("Reset pet levels")
	reset_levels.pressed.connect(_on_reset_pet_levels_pressed)
	settings_box.add_child(reset_levels)
	var reset_shop := _make_settings_button("Reset shop to 2 tables")
	reset_shop.pressed.connect(_on_reset_shop_tables_pressed)
	settings_box.add_child(reset_shop)
	var reset_farm := _make_settings_button("Reset farm to 4 plots")
	reset_farm.pressed.connect(_on_reset_farm_plots_pressed)
	settings_box.add_child(reset_farm)
	var reset_workshop := _make_settings_button("Reset workshop to 1 table")
	reset_workshop.pressed.connect(_on_reset_workshop_tables_pressed)
	settings_box.add_child(reset_workshop)
	if _save_quit_button != null:
		settings_box.move_child(_save_quit_button, settings_box.get_child_count() - 1)


func _make_labeled_row(caption: String, edit: LineEdit) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var label := Label.new()
	label.name = "Label"
	label.text = caption
	label.custom_minimum_size = Vector2(88, 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 18)
	row.add_child(label)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(edit)
	return row


func _make_number_edit(node_name: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.name = node_name
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	edit.context_menu_enabled = false
	edit.max_length = 9
	edit.custom_minimum_size = Vector2(0, 48)
	return edit


func _make_settings_button(caption: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 52)
	button.add_theme_font_size_override("font_size", 18)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


func _apply_money(text: String) -> void:
	var trimmed := text.strip_edges()
	if not trimmed.is_valid_int():
		if _money_edit != null:
			_money_edit.text = str(GameState.gold)
		return
	GameState.set_gold(int(trimmed))
	if _money_edit != null:
		_money_edit.text = str(GameState.gold)


func _on_show_fps_toggled(pressed: bool) -> void:
	if _settings_dragged():
		if _show_fps_check != null:
			_show_fps_check.set_pressed_no_signal(not pressed)
		return
	GameState.set_show_fps(pressed)


func _apply_renown() -> void:
	if _settings_dragged():
		return
	if _renown_edit == null:
		return
	var trimmed := _renown_edit.text.strip_edges()
	if not trimmed.is_valid_int():
		_renown_edit.text = str(GameState.get_renown_level())
		return
	GameState.set_renown_level(int(trimmed))
	_renown_edit.text = str(GameState.get_renown_level())


func _settings_dragged() -> bool:
	return _everything_free_check != null and DragScrollContainer.blocks_click(_everything_free_check)


func _on_clear_bag_pressed() -> void:
	if _settings_dragged():
		return
	GameState.clear_bag()
	_bag_capacity_label.text = "%d / %d charms stowed" % [
		GameState.count_used_bag_slots(),
		GameState.BAG_SLOT_COUNT,
	]
	_bag_grid.refresh()


func _on_reset_pet_levels_pressed() -> void:
	if _settings_dragged():
		return
	GameState.reset_pet_levels()


func _on_reset_shop_tables_pressed() -> void:
	if _settings_dragged():
		return
	GameState.reset_shop_tables()


func _on_reset_farm_plots_pressed() -> void:
	if _settings_dragged():
		return
	GameState.reset_farm_plots()


func _on_reset_workshop_tables_pressed() -> void:
	if _settings_dragged():
		return
	GameState.reset_workshop_tables()


func _style_settings_tab() -> void:
	var palette := ProfileMenuTheme.palette()
	if _everything_free_check != null:
		MiniGameTheme.style_check_button(_everything_free_check, palette)
		_everything_free_check.add_theme_font_size_override("font_size", 18)
	if _show_fps_check != null:
		MiniGameTheme.style_check_button(_show_fps_check, palette)
		_show_fps_check.add_theme_font_size_override("font_size", 18)
	if _save_quit_button != null:
		MiniGameTheme.style_wood_button(_save_quit_button, palette)
		_save_quit_button.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	if _home_zoom_button != null:
		MiniGameTheme.style_wood_button(_home_zoom_button, palette)
		_home_zoom_button.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
		var label := _home_zoom_button.get_parent().get_node_or_null("HomeZoomLabel") as Label
		if label != null:
			label.add_theme_color_override("font_color", palette.text)
	for edit in [_money_edit, _renown_edit]:
		if edit == null:
			continue
		var box := WoodlandUi.paper_textbox_style(WoodlandUi.paper_textbox_small())
		edit.add_theme_stylebox_override("normal", box)
		edit.add_theme_stylebox_override("focus", box)
		edit.add_theme_color_override("font_color", ProfileMenuTheme.NAME_CARD_INK)
		edit.add_theme_color_override("caret_color", ProfileMenuTheme.NAME_CARD_INK)
		edit.add_theme_font_size_override("font_size", 18)
		var caption := edit.get_parent().get_node_or_null("Label") as Label
		if caption != null:
			caption.add_theme_color_override("font_color", palette.text)
	var settings_box := _everything_free_check.get_parent() if _everything_free_check != null else null
	if settings_box != null:
		for child in settings_box.get_children():
			var button := child as Button
			if button == null or button == _save_quit_button:
				continue
			MiniGameTheme.style_wood_button(button, palette)
			button.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)


func _refresh_settings_tab() -> void:
	if _home_zoom_button != null:
		_home_zoom_button.text = CottagePlayer.CAMERA_ZOOM_LABELS[_home_zoom_index()]
	if _show_fps_check != null:
		_show_fps_check.set_block_signals(true)
		_show_fps_check.button_pressed = GameState.show_fps
		_show_fps_check.set_block_signals(false)
	if _money_edit != null and not _money_edit.has_focus():
		_money_edit.text = str(GameState.gold)
	if _renown_edit != null and not _renown_edit.has_focus():
		_renown_edit.text = str(GameState.get_renown_level())
	if _everything_free_check == null:
		return
	_everything_free_check.set_block_signals(true)
	_everything_free_check.button_pressed = GameState.everything_free
	_everything_free_check.set_block_signals(false)


func _home_zoom_index() -> int:
	return clampi(GameState.cottage_camera_zoom_index, 0, CottagePlayer.CAMERA_ZOOM_LEVELS.size() - 1)


func _on_home_zoom_pressed() -> void:
	if _settings_dragged():
		return
	var next := (_home_zoom_index() + 1) % CottagePlayer.CAMERA_ZOOM_LEVELS.size()
	GameState.cottage_camera_zoom_index = next
	_refresh_settings_tab()
	home_zoom_changed.emit(next)


func _on_everything_free_toggled(pressed: bool) -> void:
	if _settings_dragged():
		_everything_free_check.set_pressed_no_signal(not pressed)
		return
	GameState.set_everything_free(pressed)


## Deletes this save and starts a new one from character creation.
func _on_restart_pressed() -> void:
	if _settings_dragged():
		return
	if not _restart_armed:
		_restart_armed = true
		_restart_arm_id += 1
		_restart_button.text = RESTART_CONFIRM_TEXT
		get_tree().create_timer(RESTART_CONFIRM_SEC).timeout.connect(_disarm_restart.bind(_restart_arm_id))
		return
	_disarm_restart(_restart_arm_id)
	close_menu()
	GameState.delete_active_save()
	SceneManager.go_to_character_creation()


func _disarm_restart(arm_id: int) -> void:
	if arm_id != _restart_arm_id:
		return
	_restart_armed = false
	if _restart_button != null:
		_restart_button.text = RESTART_TEXT


func _on_save_quit_pressed() -> void:
	if _settings_dragged():
		return
	close_menu()
	GameState.save()
	get_tree().quit()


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
	if DragScrollContainer.blocks_click(_emotes_grid):
		return
	close_menu()
	emote_requested.emit(emote_id)


func _on_tab_changed(_tab_index: int) -> void:
	_hide_item_tooltip()
	_lock_panel_size()
	if _tab_container.get_tab_title(_tab_container.current_tab) == "Satchel":
		_bag_grid.refresh()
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


func _build_item_action_panel() -> void:
	_item_action_pad = Control.new()
	_item_action_pad.name = "ItemActionPad"
	_item_action_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_item_action_pad.mouse_filter = Control.MOUSE_FILTER_STOP
	_item_action_pad.visible = false
	_item_action_pad.z_index = 19
	_item_action_pad.gui_input.connect(_on_item_action_pad_input)
	_root.add_child(_item_action_pad)
	_item_action_panel = PanelContainer.new()
	_item_action_panel.name = "ItemActionPanel"
	_item_action_panel.visible = false
	_item_action_panel.z_index = 20
	_item_action_panel.mouse_filter = Control.MOUSE_FILTER_STOP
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
	if _item_action_pad != null:
		_item_action_pad.visible = true
		_root.move_child(_item_action_pad, _root.get_child_count() - 1)
		_root.move_child(_item_action_panel, _root.get_child_count() - 1)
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
	if _item_action_pad != null:
		_item_action_pad.visible = false


func _on_item_action_pad_input(event: InputEvent) -> void:
	var tap := false
	var screen := Vector2.INF
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap = true
		screen = (event as InputEventMouseButton).global_position
	elif event is InputEventScreenTouch and event.pressed:
		tap = true
		screen = (event as InputEventScreenTouch).position
	if not tap:
		return
	_item_action_pad.accept_event()
	if _item_action_panel != null and _item_action_panel.get_global_rect().has_point(screen):
		return
	_hide_item_actions()
	if _panel != null and not _panel.get_global_rect().has_point(screen):
		close_menu()


func _hide_item_tooltip() -> void:
	_item_tooltip.visible = false


func _on_dimmer_input(event: InputEvent) -> void:
	var tap := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap = true
	elif event is InputEventScreenTouch and event.pressed:
		tap = true
	if tap:
		_dimmer.accept_event()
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
