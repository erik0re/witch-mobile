class_name RenownBadge
extends PanelContainer
## Top-left HUD chip: the player's renown level and a bar filling toward the
## next one. Tapping it opens the Renown page (RenownMenu).

const BAR_SIZE := Vector2(88.0, 14.0)
const LEVEL_FONT_SIZE := 23

var _level_label: Label
var _bar: RenownBar
var _menu: RenownMenu


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	ForestTopHud._apply_wood_chip_style(self)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	_level_label = Label.new()
	_level_label.name = "LevelLabel"
	_level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ForestTopHud.style_cream_label(_level_label)
	_level_label.add_theme_font_size_override("font_size", LEVEL_FONT_SIZE)
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_level_label.custom_minimum_size = Vector2(30.0, ForestTopHud.BUTTON_MIN.y)
	row.add_child(_level_label)
	_bar = RenownBar.new()
	_bar.name = "Bar"
	_bar.custom_minimum_size = BAR_SIZE
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_bar)
	GameState.renown_changed.connect(refresh)
	refresh()


func refresh() -> void:
	_level_label.text = str(GameState.get_renown_level())
	_bar.ratio = RenownLevels.progress(GameState.renown_xp)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		open_menu()


func open_menu() -> void:
	if _menu == null or not is_instance_valid(_menu):
		_menu = RenownMenu.new()
		_menu.name = "RenownMenu"
		var host := get_tree().current_scene
		if host == null:
			host = get_tree().root
		host.add_child(_menu)
	if _menu.is_open():
		_menu.close()
	else:
		_menu.open()
