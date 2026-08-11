class_name WandModeHud
extends CanvasLayer
## Right-side "W" wood button for mobile wand targeting.
## Active state draws a light ring; tap toggles wand mode on CottagePlayer.
## When wand mode is on, a small tool button (hoe) appears above W.

const BUTTON_SIZE := Vector2(56, 52)
const TOOL_BUTTON_SIZE := Vector2(44, 36)
const RING_PAD := 8.0
const TOOL_GAP := 8.0

var _player: CottagePlayer
var _root: Control
var _ring: Panel
var _button: Button
var _hoe_button: Button


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	set_process(true)


func bind_player(player: CottagePlayer) -> void:
	_player = player
	_refresh_active_visual()
	_hook_joystick_filter()


func _build() -> void:
	_root = Control.new()
	_root.name = "WandHudRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_ring = Panel.new()
	_ring.name = "ActiveRing"
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.visible = false
	var ring_style := StyleBoxFlat.new()
	ring_style.bg_color = Color(1.0, 0.96, 0.82, 0.14)
	ring_style.border_color = Color(1.0, 0.95, 0.78, 0.95)
	ring_style.set_border_width_all(3)
	ring_style.set_corner_radius_all(18)
	_ring.add_theme_stylebox_override("panel", ring_style)
	_root.add_child(_ring)

	_hoe_button = Button.new()
	_hoe_button.name = "HoeToolButton"
	_hoe_button.text = "hoe"
	_hoe_button.focus_mode = Control.FOCUS_NONE
	_hoe_button.custom_minimum_size = TOOL_BUTTON_SIZE
	_hoe_button.add_theme_font_size_override("font_size", maxi(10, ForestTopHud.LABEL_FONT_SIZE - 4))
	MiniGameTheme.style_wood_button(_hoe_button, MiniGameTheme.map_palette())
	_hoe_button.visible = false
	_hoe_button.pressed.connect(_on_hoe_pressed)
	_root.add_child(_hoe_button)

	_button = Button.new()
	_button.name = "WandButton"
	_button.text = "W"
	_button.focus_mode = Control.FOCUS_NONE
	_button.custom_minimum_size = BUTTON_SIZE
	_button.add_theme_font_size_override("font_size", ForestTopHud.LABEL_FONT_SIZE)
	MiniGameTheme.style_wood_button(_button, MiniGameTheme.map_palette())
	_button.pressed.connect(_on_wand_pressed)
	_root.add_child(_button)
	_layout_button()
	if not _root.resized.is_connected(_layout_button):
		_root.resized.connect(_layout_button)


func _layout_button() -> void:
	if _root == null or _button == null:
		return
	var margin_r := 16.0
	var margin_b := 148.0
	var pos := Vector2(
		_root.size.x - BUTTON_SIZE.x - margin_r,
		_root.size.y - BUTTON_SIZE.y - margin_b,
	)
	_button.position = pos
	_button.size = BUTTON_SIZE
	if _ring != null:
		_ring.position = pos - Vector2(RING_PAD, RING_PAD)
		_ring.size = BUTTON_SIZE + Vector2(RING_PAD * 2.0, RING_PAD * 2.0)
	if _hoe_button != null:
		var hoe_x := pos.x + (BUTTON_SIZE.x - TOOL_BUTTON_SIZE.x) * 0.5
		var hoe_y := pos.y - TOOL_BUTTON_SIZE.y - TOOL_GAP
		_hoe_button.position = Vector2(hoe_x, hoe_y)
		_hoe_button.size = TOOL_BUTTON_SIZE


func _process(_delta: float) -> void:
	_refresh_active_visual()
	if _button != null:
		var show_wand := _player != null and is_instance_valid(_player) and _player.can_use_wand()
		_button.visible = show_wand
		if _ring != null and not show_wand:
			_ring.visible = false
	_refresh_tool_buttons()


func _refresh_active_visual() -> void:
	if _ring == null or _player == null or not is_instance_valid(_player):
		return
	_ring.visible = _button != null and _button.visible and _player.is_wand_mode()


func _refresh_tool_buttons() -> void:
	if _hoe_button == null:
		return
	var wand_on := (
		_player != null
		and is_instance_valid(_player)
		and _player.can_use_wand()
		and _player.is_wand_mode()
	)
	_hoe_button.visible = wand_on
	if not wand_on:
		return
	var selected := _player.get_wand_tool() == "hoe"
	_hoe_button.modulate = Color(1.15, 1.1, 0.9, 1.0) if selected else Color.WHITE


func _on_wand_pressed() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_player.toggle_wand_mode()
	_refresh_active_visual()
	_refresh_tool_buttons()


func _on_hoe_pressed() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_player.set_wand_tool("hoe")
	_refresh_tool_buttons()


func _hook_joystick_filter() -> void:
	var hub := get_parent()
	if hub == null:
		return
	var stick := hub.get_node_or_null("VirtualJoystick")
	if stick != null and stick.has_method("chain_press_filter"):
		stick.call("chain_press_filter", Callable(self, "_on_world_press"))
		return
	## Joystick may spawn a frame later.
	call_deferred("_hook_joystick_filter_deferred")


func _hook_joystick_filter_deferred() -> void:
	var hub := get_parent()
	if hub == null:
		return
	var stick := hub.get_node_or_null("VirtualJoystick")
	if stick != null and stick.has_method("chain_press_filter"):
		stick.call("chain_press_filter", Callable(self, "_on_world_press"))


func _on_world_press(screen_pos: Vector2) -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	return _player.try_wand_target_tap(screen_pos)
