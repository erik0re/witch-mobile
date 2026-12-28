class_name ForestTopHud
extends RefCounted
## Single source of truth for forest play HUD chrome (indoor + outdoor).
## `mount` builds the node tree; `setup` styles the top bar (gold, G, camera).

const CHIP_DRAW_SCALE := 2
const CHIP_CONTENT_PAD := 1.0
const BUTTON_MIN := Vector2(40, 36)
const LABEL_FONT_SIZE := 23
const CURRENCY_TEX := preload("res://assets/ui/currency_gem.png")
const CURRENCY_REGION := Rect2(10, 58, 13, 16)
## 38×17 frame: 4px rim around a 30×9 cream window. Drawn at hotbar scale.
const GOLD_COUNTER_TEX := preload("res://assets/ui/gold_counter.png")
const GOLD_COUNTER_RIM := 4.0
const GOLD_COUNTER_SCALE := 3
const GOLD_COUNTER_PAD := Vector2(8.0, 0.0)
const GOLD_COUNTER_INK := Color(0.447, 0.333, 0.216)
## Spent gold: the counter ticks down about this many coins a second (one per
## frame for small amounts), but never faster than MIN or slower than MAX.
const GOLD_TICK_PER_SEC := 60.0
const GOLD_TICK_MIN_SEC := 0.2
const GOLD_TICK_MAX_SEC := 0.8
const GOLD_SPENT_COLOR := Color(1.0, 0.42, 0.36)
const GOLD_SPENT_OUTLINE := Color(0.18, 0.05, 0.03)
const GOLD_SPENT_FONT_SIZE := 30
const GOLD_POPUP_LAYER := 50
const GOLD_SPENT_SEC := 1.2
const GOLD_SPENT_FADE_SEC := 0.4
const GOLD_SPENT_DRIFT_PX := 10.0
const TOP_EDGE_MARGIN := 8.0
const PIXEL_OUTLINE_FILL := preload("res://shaders/pixel_outline_fill_material.tres")
## Loaded when used: a preload here makes a load cycle through the menu's script.
const PROFILE_MENU_PATH := "res://scenes/ui/PlayerProfileMenu.tscn"
const FOREST_BG := Color(0.02149, 0.019294, 0.014118, 1)
const INTERIOR_BG := Color(0.12, 0.1, 0.09, 1)
## Integer scale for the hotbar's wood frame and the pixel-art cards / lists
## that match it (the hotbar's icons are drawn 1:1, see Hotbar.ICON_PX).
const HOTBAR_SCALE := 4
const HOTBAR_MARGIN_B := 8.0
## Above UICanvas (bottom prompt bar), below the profile menu (20).
const HOTBAR_LAYER := 11


## Builds background, top bar, bottom prompt bar, hotbar + home menu, and profile menu on `host`.
## Returns { background, top_bar, gold_label,
## profile_menu, bottom_bar, hotbar, home_menu }.
static func mount(host: Control, bg_color: Color = FOREST_BG) -> Dictionary:
	var empty := {
		"background": null,
		"top_bar": null,
		"gold_label": null,
		"profile_menu": null,
		"bottom_bar": null,
		"hotbar": null,
		"home_menu": null,
	}
	if host == null:
		return empty

	var bg_canvas := CanvasLayer.new()
	bg_canvas.name = "BackgroundCanvas"
	bg_canvas.layer = -1
	host.add_child(bg_canvas)
	var background := ColorRect.new()
	background.name = "Background"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.color = bg_color
	bg_canvas.add_child(background)

	var ui_canvas := CanvasLayer.new()
	ui_canvas.name = "UICanvas"
	ui_canvas.layer = 10
	host.add_child(ui_canvas)

	var hotbar_canvas := CanvasLayer.new()
	hotbar_canvas.name = "HotbarCanvas"
	hotbar_canvas.layer = HOTBAR_LAYER
	host.add_child(hotbar_canvas)
	var bar := add_hotbar(hotbar_canvas)
	var hotbar := bar["hotbar"] as Hotbar
	var home_menu := bar["home_menu"] as HomeMenuOverlay
	var hotbar_reserve := Hotbar.bar_size().y + HOTBAR_MARGIN_B

	var profile_menu := (load(PROFILE_MENU_PATH) as PackedScene).instantiate() as PlayerProfileMenu
	profile_menu.name = "PlayerProfileMenu"
	ui_canvas.add_child(profile_menu)

	var bottom_bar := MarginContainer.new()
	bottom_bar.name = "BottomBar"
	bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_bar.anchor_top = 1.0
	bottom_bar.anchor_bottom = 1.0
	bottom_bar.offset_top = -76.0 - hotbar_reserve
	bottom_bar.offset_bottom = -hotbar_reserve
	bottom_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom_bar.add_theme_constant_override("margin_left", 24)
	bottom_bar.add_theme_constant_override("margin_top", 8)
	bottom_bar.add_theme_constant_override("margin_right", 24)
	bottom_bar.add_theme_constant_override("margin_bottom", 16)
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_canvas.add_child(bottom_bar)
	var bottom_col := VBoxContainer.new()
	bottom_col.name = "VBoxContainer"
	bottom_col.add_theme_constant_override("separation", 8)
	bottom_col.alignment = BoxContainer.ALIGNMENT_END
	bottom_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(bottom_col)

	var top_canvas := CanvasLayer.new()
	top_canvas.name = "TopControlsCanvas"
	top_canvas.layer = 30
	host.add_child(top_canvas)
	var top_bar := MarginContainer.new()
	top_bar.name = "TopBar"
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	## Tall enough for a second wrapped row of buttons. Empty space lets taps
	## through to menus underneath, including the Settings back arrow.
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.offset_bottom = 108.0
	top_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top_canvas.add_child(top_bar)
	var flow := HFlowContainer.new()
	flow.name = "TopBarRow"
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	top_bar.add_child(flow)

	var gold := Label.new()
	gold.name = "GoldLabel"
	gold.text = "0"
	gold.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	flow.add_child(gold)

	return {
		"background": background,
		"top_bar": top_bar,
		"gold_label": gold,
		"profile_menu": profile_menu,
		"bottom_bar": bottom_bar,
		"hotbar": hotbar,
		"home_menu": home_menu,
	}


## Home menu + hotbar pinned to the bottom of `canvas`.
## Returns { hotbar, home_menu }.
static func add_hotbar(canvas: CanvasLayer) -> Dictionary:
	## Before the hotbar so the hotbar stays on top of the dim.
	var home_menu := HomeMenuOverlay.new()
	home_menu.name = "HomeMenuOverlay"
	home_menu.pixel_scale = HOTBAR_SCALE
	canvas.add_child(home_menu)
	var hotbar := Hotbar.new()
	hotbar.name = "Hotbar"
	hotbar.pixel_scale = HOTBAR_SCALE
	var hotbar_size := Hotbar.bar_size()
	hotbar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hotbar.offset_left = -hotbar_size.x * 0.5
	hotbar.offset_right = hotbar_size.x * 0.5
	hotbar.offset_top = -hotbar_size.y - HOTBAR_MARGIN_B
	hotbar.offset_bottom = -HOTBAR_MARGIN_B
	hotbar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hotbar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	canvas.add_child(hotbar)
	home_menu.hotbar = hotbar
	home_menu._refresh_locks()
	return {"hotbar": hotbar, "home_menu": home_menu}


static func setup(
	top_bar: MarginContainer,
	gold_label: Label,
	buttons: Array,
	opts: Dictionary = {},
) -> Dictionary:
	## Returns { "flow": HFlowContainer, "fps_label": Label } (fps_label may be null).
	var result := {"flow": null, "fps_label": null}
	if top_bar == null:
		return result
	top_bar.add_theme_constant_override("margin_left", 8)
	top_bar.add_theme_constant_override("margin_top", 8)
	top_bar.add_theme_constant_override("margin_right", 8)
	top_bar.add_theme_constant_override("margin_bottom", 0)
	top_bar.clip_contents = true

	var flow := _ensure_flow(top_bar)
	result["flow"] = flow

	## Row order: FPS? | buttons…, with the gold counter pinned top-right past them.
	var fps_label: Label = null
	if bool(opts.get("show_fps", false)):
		fps_label = opts.get("fps_label", null) as Label
		if fps_label == null:
			fps_label = _make_fps_label()
		var fps_chip := _ensure_label_chip(flow, fps_label, "FpsChip", 0)
		_lock_fps_chip_size(fps_chip, fps_label)
		result["fps_label"] = fps_label

	if gold_label != null:
		_ensure_gold_counter(top_bar, gold_label)
	_ensure_renown_badge(top_bar)

	for button_v in buttons:
		var button := button_v as Button
		if button == null:
			continue
		_style_top_button(button)
		if button.get_parent() != flow:
			var old_parent := button.get_parent()
			if old_parent != null:
				old_parent.remove_child(button)
			flow.add_child(button)

	return result


static func format_gold_amount(label: Label) -> void:
	if label == null:
		return
	_stop_gold_tick(label)
	label.text = str(GameState.gold)
	style_cream_label(label)
	## Cream text would vanish on the counter's cream window.
	label.add_theme_color_override("font_color", GOLD_COUNTER_INK)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


## Gold went down from `from` to `to`: a "-amount" popup appears under the
## counter and the number ticks down to the new total.
static func show_gold_spent(label: Label, from: int, to: int) -> void:
	if label == null or to >= from:
		format_gold_amount(label)
		return
	_spawn_spent_popup(label, from - to)
	var shown := int(label.text) if label.text.is_valid_int() else from
	_stop_gold_tick(label)
	var seconds := clampf(float(shown - to) / GOLD_TICK_PER_SEC, GOLD_TICK_MIN_SEC, GOLD_TICK_MAX_SEC)
	var tick := label.create_tween()
	tick.tween_method(func(value: float) -> void: label.text = str(roundi(value)), float(shown), float(to), seconds)
	label.set_meta(&"gold_tick", tick)


static func _stop_gold_tick(label: Label) -> void:
	if not label.has_meta(&"gold_tick"):
		return
	var tick := label.get_meta(&"gold_tick") as Tween
	if tick != null and tick.is_valid():
		tick.kill()
	label.remove_meta(&"gold_tick")


static func _spawn_spent_popup(label: Label, amount: int) -> void:
	var chip := _find_ancestor_chip(label)
	if chip == null or chip.get_parent() == null or chip.get_parent().get_parent() == null:
		return
	## Its own layer so it shows over open menus (the upgrades panel sits above the top bar).
	var scene := chip.get_parent().get_parent()
	var host := scene.get_node_or_null("GoldPopupCanvas") as CanvasLayer
	if host == null:
		host = CanvasLayer.new()
		host.name = "GoldPopupCanvas"
		host.layer = GOLD_POPUP_LAYER
		scene.add_child(host)
	var stack := 0
	for child in host.get_children():
		if child.has_meta(&"gold_spent"):
			stack += 1
	var popup := Label.new()
	popup.name = "GoldSpentPopup"
	popup.set_meta(&"gold_spent", true)
	popup.text = "-%d" % amount
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style_cream_label(popup)
	popup.add_theme_font_size_override("font_size", GOLD_SPENT_FONT_SIZE)
	popup.add_theme_color_override("font_color", GOLD_SPENT_COLOR)
	popup.add_theme_color_override("font_outline_color", GOLD_SPENT_OUTLINE)
	popup.add_theme_constant_override("outline_size", 6)
	host.add_child(popup)
	popup.size = popup.get_combined_minimum_size()
	var rect := chip.get_rect()
	var center := Vector2(
		rect.get_center().x,
		rect.end.y + popup.size.y * float(stack) + popup.size.y * 0.5,
	)
	PickupPopup.fit_on_screen(popup, center, Vector2(0.0, GOLD_SPENT_DRIFT_PX), 6.0)
	var fade := popup.create_tween()
	fade.set_parallel(true)
	fade.tween_property(popup, "position:y", popup.position.y + GOLD_SPENT_DRIFT_PX, GOLD_SPENT_SEC)
	fade.tween_property(popup, "modulate:a", 0.0, GOLD_SPENT_FADE_SEC).set_delay(GOLD_SPENT_SEC - GOLD_SPENT_FADE_SEC)
	fade.chain().tween_callback(popup.queue_free)


static func currency_icon_texture() -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = CURRENCY_TEX
	atlas.region = CURRENCY_REGION
	atlas.filter_clip = true
	return atlas


static func make_currency_icon(icon_size: Vector2) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = "CurrencyIcon"
	icon.texture = currency_icon_texture()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = icon_size
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.material = PIXEL_OUTLINE_FILL
	return icon


static func style_cream_label(label: Label) -> void:
	if label == null:
		return
	label.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	label.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.03, 0.8))
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_font_size_override("font_size", LABEL_FONT_SIZE)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL


static func _ensure_flow(top_bar: MarginContainer) -> HFlowContainer:
	var existing := top_bar.get_node_or_null("TopBarRow")
	if existing is HFlowContainer:
		var reused := existing as HFlowContainer
		reused.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reused.alignment = FlowContainer.ALIGNMENT_END
		reused.add_theme_constant_override("h_separation", 6)
		reused.add_theme_constant_override("v_separation", 6)
		return reused
	var children: Array[Node] = []
	if existing != null:
		for child in existing.get_children():
			children.append(child)
		for child in children:
			existing.remove_child(child)
		existing.free()
	var flow := HFlowContainer.new()
	flow.name = "TopBarRow"
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.alignment = FlowContainer.ALIGNMENT_END
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	top_bar.add_child(flow)
	for child in children:
		flow.add_child(child)
	return flow


## Gold counter art pinned to the screen's top-right corner (outside the
## button row); the row's right margin grows to stay clear of it.
static func _ensure_gold_counter(top_bar: MarginContainer, label: Label) -> PanelContainer:
	var host := top_bar.get_parent()
	if host == null:
		return null
	var chip := host.get_node_or_null("GoldChip") as PanelContainer
	if chip == null:
		chip = PanelContainer.new()
		chip.name = "GoldChip"
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", gold_counter_style())
		chip.custom_minimum_size = GOLD_COUNTER_TEX.get_size() * GOLD_COUNTER_SCALE
		chip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		chip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		chip.offset_top = TOP_EDGE_MARGIN
		chip.offset_right = -TOP_EDGE_MARGIN
		chip.offset_left = chip.offset_right - chip.custom_minimum_size.x
		chip.offset_bottom = chip.offset_top + chip.custom_minimum_size.y
		host.add_child(chip)
		var gold_row := HBoxContainer.new()
		gold_row.name = "GoldRow"
		gold_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gold_row.add_theme_constant_override("separation", 6)
		gold_row.alignment = BoxContainer.ALIGNMENT_CENTER
		gold_row.add_child(make_currency_icon(Vector2(16, 20)))
		chip.add_child(gold_row)
		chip.resized.connect(_reserve_gold_counter_space.bind(top_bar, chip))
	var row := chip.get_node("GoldRow") as HBoxContainer
	if label.get_parent() != row:
		var old_parent := label.get_parent()
		if old_parent != null:
			old_parent.remove_child(label)
		row.add_child(label)
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_reserve_gold_counter_space(top_bar, chip)
	return chip


## Renown level + bar pinned to the screen's top-left corner (outside the
## button row); the row's left margin grows to stay clear of it.
static func _ensure_renown_badge(top_bar: MarginContainer) -> RenownBadge:
	var host := top_bar.get_parent()
	if host == null:
		return null
	var badge := host.get_node_or_null("RenownBadge") as RenownBadge
	if badge == null:
		badge = RenownBadge.new()
		badge.name = "RenownBadge"
		badge.set_anchors_preset(Control.PRESET_TOP_LEFT)
		badge.offset_left = TOP_EDGE_MARGIN
		badge.offset_top = TOP_EDGE_MARGIN
		host.add_child(badge)
		badge.resized.connect(_reserve_renown_space.bind(top_bar, badge))
	_reserve_renown_space(top_bar, badge)
	var gold_chip := host.get_node_or_null("GoldChip") as Control
	if gold_chip != null:
		_fit_gold_counter_to_renown(gold_chip, badge)
		if not badge.resized.is_connected(_fit_gold_counter_to_renown.bind(gold_chip, badge)):
			badge.resized.connect(_fit_gold_counter_to_renown.bind(gold_chip, badge))
	return badge


## Money overlay matches the renown button's height and top edge.
static func _fit_gold_counter_to_renown(chip: Control, badge: Control) -> void:
	if not is_instance_valid(chip) or not is_instance_valid(badge):
		return
	var height := badge.size.y
	if height <= 1.0:
		height = badge.get_combined_minimum_size().y
	if height <= 1.0:
		return
	var width := maxf(chip.custom_minimum_size.x, GOLD_COUNTER_TEX.get_size().x * GOLD_COUNTER_SCALE)
	chip.custom_minimum_size = Vector2(width, height)
	chip.offset_top = badge.offset_top
	chip.offset_bottom = chip.offset_top + height
	chip.offset_left = chip.offset_right - width


static func _reserve_renown_space(top_bar: MarginContainer, badge: Control) -> void:
	if not is_instance_valid(top_bar) or not is_instance_valid(badge):
		return
	var width := maxf(badge.size.x, badge.get_combined_minimum_size().x)
	top_bar.add_theme_constant_override("margin_left", int(TOP_EDGE_MARGIN + width + 6.0))


static func _reserve_gold_counter_space(top_bar: MarginContainer, chip: Control) -> void:
	if not is_instance_valid(top_bar) or not is_instance_valid(chip):
		return
	var width := maxf(chip.size.x, chip.custom_minimum_size.x)
	top_bar.add_theme_constant_override("margin_right", int(TOP_EDGE_MARGIN + width + 6.0))


static func gold_counter_style(scale: int = GOLD_COUNTER_SCALE) -> StyleBoxTexture:
	var rim := GOLD_COUNTER_RIM * scale
	var style := StyleBoxTexture.new()
	style.texture = WoodlandUi._scale_texture(GOLD_COUNTER_TEX, scale)
	style.texture_margin_left = rim
	style.texture_margin_top = rim
	style.texture_margin_right = rim
	style.texture_margin_bottom = rim
	style.content_margin_left = rim + GOLD_COUNTER_PAD.x
	style.content_margin_right = rim + GOLD_COUNTER_PAD.x
	style.content_margin_top = rim + GOLD_COUNTER_PAD.y
	style.content_margin_bottom = rim + GOLD_COUNTER_PAD.y
	return style


static func _find_ancestor_chip(label: Label) -> PanelContainer:
	var node: Node = label
	while node != null:
		if node is PanelContainer:
			return node as PanelContainer
		node = node.get_parent()
	return null


static func _ensure_label_chip(
	flow: HFlowContainer,
	label: Label,
	chip_name: String,
	insert_index: int,
) -> PanelContainer:
	if label == null or flow == null:
		return null
	var chip := _find_ancestor_chip(label)
	if chip == null:
		chip = PanelContainer.new()
		chip.name = chip_name
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var parent := label.get_parent()
		if parent != null:
			parent.remove_child(label)
		chip.add_child(label)
		flow.add_child(chip)
	_apply_wood_chip_style(chip)
	style_cream_label(label)
	var idx := clampi(insert_index, 0, flow.get_child_count() - 1)
	if chip.get_parent() == flow:
		flow.move_child(chip, idx)
	return chip


static func _apply_wood_chip_style(chip: PanelContainer) -> void:
	var tex := WoodlandUi.wood_textbox_medium()
	if tex == null:
		return
	chip.add_theme_stylebox_override(
		"panel",
		WoodlandUi.wood_textbox_style(tex, CHIP_DRAW_SCALE, CHIP_CONTENT_PAD)
	)


static func _style_top_button(button: Button) -> void:
	if button == null:
		return
	var tex := WoodlandUi.wood_textbox_medium()
	if tex == null:
		MiniGameTheme.style_wood_button(button, MiniGameTheme.map_palette())
		return
	var style := WoodlandUi.wood_textbox_style(tex, CHIP_DRAW_SCALE, CHIP_CONTENT_PAD)
	var hover := WoodlandUi.wood_textbox_style(
		tex, CHIP_DRAW_SCALE, CHIP_CONTENT_PAD, Color(1.08, 1.08, 1.05, 1.0)
	)
	var pressed := WoodlandUi.wood_textbox_style(
		tex, CHIP_DRAW_SCALE, CHIP_CONTENT_PAD, Color(0.88, 0.86, 0.82, 1.0)
	)
	button.custom_minimum_size = BUTTON_MIN
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", pressed)
	button.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	button.add_theme_color_override("font_hover_color", MiniGameTheme.CREAM_TEXT)
	button.add_theme_color_override("font_pressed_color", MiniGameTheme.CREAM_TEXT.darkened(0.06))
	button.add_theme_color_override("font_disabled_color", Color(MiniGameTheme.CREAM_TEXT, 0.55))
	button.add_theme_font_size_override("font_size", LABEL_FONT_SIZE)


static func _make_fps_label() -> Label:
	var fps := Label.new()
	fps.name = "FpsLabel"
	fps.text = "FPS --"
	fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style_cream_label(fps)
	## Don't expand with siblings — width is locked by `_lock_fps_chip_size`.
	fps.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return fps


## Keep the FPS chip wide enough for "FPS 999" so 2-digit vs 3-digit values don't resize it.
static func _lock_fps_chip_size(chip: PanelContainer, label: Label) -> void:
	if label == null:
		return
	var sample := "FPS 999"
	var font := label.get_theme_font("font")
	var text_w := 90.0
	if font != null:
		text_w = font.get_string_size(
			sample, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE
		).x
	var min_size := Vector2(ceili(text_w), BUTTON_MIN.y)
	label.custom_minimum_size = min_size
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if chip != null:
		chip.custom_minimum_size = min_size
