class_name PlayerProfileMenu
extends CanvasLayer

signal profile_updated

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
@onready var _dimmer: ColorRect = $Root/Dimmer
@onready var _close_button: Button = %CloseButton
@onready var _title_label: Label = %TitleLabel
@onready var _subtitle_label: Label = %SubtitleLabel
@onready var _stat_card: PanelContainer = %StatCard
@onready var _name_label: Label = %NameLabel
@onready var _gold_label: Label = %GoldLabel

var _editing_name := false
var _name_before_edit := ""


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
	get_viewport().size_changed.connect(_update_panel_size)
	call_deferred("_update_panel_size")


func apply_theme_palette(p: MiniGameTheme.Palette) -> void:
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


func open_menu() -> void:
	_cancel_name_edit()
	_hide_item_tooltip()
	_character_editor.load_saved()
	_refresh()
	_root.visible = true


func close_menu() -> void:
	if _editing_name:
		_cancel_name_edit()
	_character_editor.discard_unsaved()
	_hide_item_tooltip()
	_root.visible = false


func _refresh() -> void:
	_name_value.text = GameState.player_name
	_gold_value.text = "✦ %d" % GameState.gold
	_bag_capacity_label.text = "%d / %d charms stowed" % [
		GameState.count_used_bag_slots(),
		GameState.BAG_SLOT_COUNT,
	]
	_bag_grid.refresh()


func _apply_theme() -> void:
	apply_theme_palette(ProfileMenuTheme.palette())


func _update_panel_size() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	_panel.custom_minimum_size = Vector2(
		minf(viewport_size.x - 20.0, 360.0),
		minf(viewport_size.y - 48.0, 620.0)
	)


func _on_tab_changed(_tab_index: int) -> void:
	_hide_item_tooltip()
	if _tab_container.current_tab == 1:
		_bag_grid.refresh()


func _on_bag_slot_pressed(
	_slot_index: int,
	_item_id: String,
	display_name: String,
	anchor_global_pos: Vector2,
) -> void:
	_tooltip_label.text = display_name
	_item_tooltip.visible = true
	_item_tooltip.size = Vector2.ZERO
	await get_tree().process_frame
	var tooltip_size := _item_tooltip.get_minimum_size()
	_item_tooltip.custom_minimum_size = tooltip_size
	_item_tooltip.size = tooltip_size
	var viewport_size := get_viewport().get_visible_rect().size
	_item_tooltip.global_position = Vector2(
		clampf(anchor_global_pos.x - tooltip_size.x, 4.0, viewport_size.x - tooltip_size.x - 4.0),
		clampf(anchor_global_pos.y - tooltip_size.y, 4.0, viewport_size.y - tooltip_size.y - 4.0)
	)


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
