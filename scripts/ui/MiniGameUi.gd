class_name MiniGameUi
extends RefCounted

const SCREEN_MARGIN := 18
const PLAY_CHROME_EDGE_GAP := 6
const PLAY_HEADER_HEIGHT := 44
const PLAY_HUD_BAR_HEIGHT := 52
const PLAY_CONTENT_GAP := 6
const BROOM_HUD_STRIP_HEIGHT := 64
const COMPACT_HEIGHT_THRESHOLD := 720
const SETUP_PANEL_WIDTH := 328
const NEW_HIGH_SCORE_HEADLINE := "New high score!!"


static func with_high_score_headline(body: String, new_high_score: bool) -> String:
	if not new_high_score:
		return body
	return "%s\n\n%s" % [NEW_HIGH_SCORE_HEADLINE, body]


static func attach_loading_overlay(
	parent: Control,
	palette: MiniGameTheme.Palette = null,
) -> MiniGameLoadingOverlay:
	var overlay := MiniGameLoadingOverlay.new()
	if palette != null:
		overlay.apply_palette(palette)
	parent.add_child(overlay)
	parent.move_child(overlay, parent.get_child_count() - 1)
	return overlay


static func elevate_result_panel(
	root: Control,
	panel: Control,
	dim_color: Color = Color(0.0, 0.0, 0.0, 0.55),
	layer_num: int = 90,
) -> ColorRect:
	if panel.get_parent() is CanvasLayer:
		var existing := panel.get_parent().get_node_or_null("ResultDimmer") as ColorRect
		if existing != null:
			return existing
	var layer := CanvasLayer.new()
	layer.name = "ResultOverlayLayer"
	layer.layer = layer_num
	root.add_child(layer)
	var dimmer := ColorRect.new()
	dimmer.name = "ResultDimmer"
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dimmer.grow_vertical = Control.GROW_DIRECTION_BOTH
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	dimmer.color = dim_color
	dimmer.visible = false
	layer.add_child(dimmer)
	panel.reparent(layer)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.visible = false
	return dimmer


static func set_result_panel_visible(panel: Control, dimmer: ColorRect, visible: bool) -> void:
	if dimmer != null:
		dimmer.visible = visible
	if panel != null:
		panel.visible = visible


static func decorate_setup_screen(root: Node, palette: MiniGameTheme.Palette) -> void:
	var background := root.get_node_or_null("Background") as ColorRect
	if background != null:
		background.color = palette.background
	var outer := root.get_node_or_null("OuterMargin") as MarginContainer
	if outer != null:
		outer.add_theme_constant_override("margin_left", 10)
		outer.add_theme_constant_override("margin_top", 12)
		outer.add_theme_constant_override("margin_right", 10)
		outer.add_theme_constant_override("margin_bottom", 10)
	var panel := root.get_node_or_null("OuterMargin/MainPanel") as PanelContainer
	if panel != null:
		panel.custom_minimum_size = Vector2.ZERO
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		MiniGameTheme.apply_menu_frame(panel, MiniGameTheme.MenuFrameKind.BRANCHES)
	_style_setup_labels(root, palette)
	_style_setup_buttons(root, palette)
	_style_setup_options(root, palette)
	_style_setup_checks(root, palette)


static func decorate_level_select_exports(
	select: MiniGameLevelSelect, palette: MiniGameTheme.Palette
) -> void:
	select.background_color = palette.background
	select.panel_border_color = palette.panel_border
	select.panel_fill_color = palette.panel_fill
	select.panel_corner_radius = palette.panel_corner
	select.panel_max_width = SETUP_PANEL_WIDTH


static func decorate_world_map(root: Node, palette: MiniGameTheme.Palette) -> void:
	var background := root.get_node_or_null("Background") as ColorRect
	if background != null:
		background.color = palette.background
	var outer := root.get_node_or_null("OuterMargin") as MarginContainer
	if outer != null:
		outer.add_theme_constant_override("margin_left", 8)
		outer.add_theme_constant_override("margin_top", 10)
		outer.add_theme_constant_override("margin_right", 8)
		outer.add_theme_constant_override("margin_bottom", 8)
	var panel := root.get_node_or_null("OuterMargin/ChallengePanel") as PanelContainer
	if panel == null:
		panel = root.get_node_or_null("OuterMargin/MainVBox/ChallengePanel") as PanelContainer
	if panel != null:
		MiniGameTheme.apply_menu_frame(panel, MiniGameTheme.MenuFrameKind.BRANCHES)
	var title: Label = null
	if panel != null:
		title = panel.find_child("TitleLabel", true, false) as Label
	if title != null:
		title.add_theme_color_override("font_color", palette.title)
		title.add_theme_font_size_override("font_size", 26)
		title.text = "Mini games"
	var back := root.get_node_or_null("%BackButton") as Button
	if back != null:
		back.custom_minimum_size = Vector2(0, 48)
		MiniGameTheme.style_wood_button(back, palette)
	var list := root.get_node_or_null("%ChallengeList") as VBoxContainer
	if list != null:
		list.add_theme_constant_override("separation", 8)
	## Extra inset so paper cards stay inside the cream hole / away from dark branch edges.
	var panel_margin := root.find_child("Margin", true, false) as MarginContainer
	if panel_margin != null and panel_margin.get_parent() != null and "ChallengePanel" in str(panel_margin.get_parent().name):
		panel_margin.add_theme_constant_override("margin_left", 18)
		panel_margin.add_theme_constant_override("margin_right", 18)
		panel_margin.add_theme_constant_override("margin_top", 12)
		panel_margin.add_theme_constant_override("margin_bottom", 12)


static func make_world_map_card(
	challenge: LevelDefinition,
	palette: MiniGameTheme.Palette,
	accent: Color,
	on_play: Callable,
) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 56
	MiniGameTheme.style_paper_card(card, palette)
	var _accent := accent
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 1)
	row.add_child(info)
	var name_label := Label.new()
	name_label.text = challenge.display_name
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", palette.text)
	info.add_child(name_label)
	var play := Button.new()
	play.text = "Play"
	play.custom_minimum_size = Vector2(68, 34)
	play.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	play.size_flags_horizontal = Control.SIZE_SHRINK_END
	MiniGameTheme.style_wood_button(play, palette)
	play.pressed.connect(func() -> void: on_play.call(challenge))
	row.add_child(play)
	return card


static func decorate_play_screen(root: Node, palette: MiniGameTheme.Palette) -> void:
	var background := root.get_node_or_null("Background") as ColorRect
	if background != null:
		background.color = palette.background
	ensure_play_layout_helper(root)
	apply_play_shell_layout(root as Control)
	var hud := find_play_hud(root)
	if hud != null:
		hud.apply_theme(palette)
	var board_panel := root.find_child("BoardPanel", true, false) as PanelContainer
	if board_panel != null:
		board_panel.add_theme_stylebox_override("panel", MiniGameTheme.play_frame_style(palette))
	var play_frame := root.find_child("PlayFrame", true, false) as PanelContainer
	if play_frame != null:
		play_frame.add_theme_stylebox_override("panel", MiniGameTheme.play_frame_style(palette))
	_style_play_labels(root, palette)
	_style_play_action_buttons(root, palette)
	if root is Control:
		_tune_play_layout(root as Control)


static func decorate_pause_overlay(overlay: CanvasLayer, palette: MiniGameTheme.Palette) -> void:
	var menu_panel := overlay.get_node_or_null("MenuRoot/Center/MenuPanel") as PanelContainer
	if menu_panel != null:
		menu_panel.custom_minimum_size.x = 280
		MiniGameTheme.apply_menu_frame(menu_panel, MiniGameTheme.MenuFrameKind.RESULT)
	var title := overlay.get_node_or_null("MenuRoot/Center/MenuPanel/PanelMargin/VBox/TitleLabel") as Label
	if title == null:
		title = overlay.get_node_or_null("MenuRoot/Center/MenuPanel/VBox/TitleLabel") as Label
	if title != null:
		title.add_theme_color_override("font_color", palette.title)
	var resume := overlay.get_node_or_null("%ResumeButton") as Button
	var restart := overlay.get_node_or_null("%RestartButton") as Button
	var book := overlay.get_node_or_null("%BookButton") as Button
	var hint := overlay.get_node_or_null("%HintButton") as Button
	var ret := overlay.get_node_or_null("%ReturnButton") as Button
	for button in [resume, restart, book, hint, ret]:
		if button == null:
			continue
		button.custom_minimum_size = Vector2(0, 46)
		MiniGameTheme.style_wood_button(button, palette)


static func decorate_play_header(header: CanvasLayer, palette: MiniGameTheme.Palette) -> void:
	var panel := header.get_node_or_null("HeaderRoot/HeaderPanel") as PanelContainer
	if panel != null:
		MiniGameTheme.style_paper_hud_bar(panel)
	var pause_button := header.get_node_or_null("%PauseButton") as Button
	var book_button := header.get_node_or_null("%EncyclopediaButton") as Button
	for button in [pause_button, book_button]:
		if button == null:
			continue
		button.custom_minimum_size = Vector2(72, 34)
		MiniGameTheme.style_paper_button(button, palette)


static func decorate_encyclopedia_overlay(overlay: CanvasLayer, palette: MiniGameTheme.Palette) -> void:
	var book_panel := overlay.get_node_or_null("OverlayRoot/Center/BookPanel") as PanelContainer
	if book_panel != null:
		book_panel.custom_minimum_size.x = 300
		MiniGameTheme.apply_menu_frame(book_panel, MiniGameTheme.MenuFrameKind.RESULT)
	var title := overlay.get_node_or_null("OverlayRoot/Center/BookPanel/PanelMargin/VBox/TitleLabel") as Label
	if title != null:
		title.add_theme_color_override("font_color", palette.title)
	var close_hint := overlay.get_node_or_null("OverlayRoot/Center/BookPanel/PanelMargin/VBox/CloseHint") as Label
	if close_hint != null:
		close_hint.add_theme_color_override("font_color", palette.muted)


static func configure_play_chrome(root: Node, theme_id: String, palette: MiniGameTheme.Palette) -> void:
	ensure_play_layout_helper(root)
	var header := root.find_child("MiniGamePlayHeader", true, false) as CanvasLayer
	if header != null and find_play_hud(root) == null:
		header.theme_id = theme_id
		decorate_play_header(header, palette)
		apply_play_header_layout(header)
	var encyclopedia := root.find_child("MiniGameEncyclopediaOverlay", true, false) as CanvasLayer
	if encyclopedia != null:
		encyclopedia.theme_id = theme_id
		decorate_encyclopedia_overlay(encyclopedia, palette)
	var pause := root.find_child("MiniGamePauseOverlay", true, false) as CanvasLayer
	if pause != null:
		pause.theme_id = theme_id
		decorate_pause_overlay(pause, palette)
	var hud := find_play_hud(root)
	if hud != null:
		hud.apply_theme(palette)
		apply_play_hud_layout(hud)
	if root is Control:
		apply_play_shell_layout(root)


static func ensure_play_layout_helper(root: Node) -> void:
	if root == null:
		return
	if root.find_child("MiniGamePlayLayoutHelper", true, false) != null:
		return
	var helper := MiniGamePlayLayoutHelper.new()
	helper.name = "MiniGamePlayLayoutHelper"
	root.add_child(helper)


static func play_header_top(viewport: Viewport) -> int:
	var safe := _safe_area_insets(viewport)
	return safe.top + PLAY_CHROME_EDGE_GAP


static func chrome_top_inset(viewport: Viewport) -> int:
	return hud_bar_top(viewport) + PLAY_HUD_BAR_HEIGHT + PLAY_CONTENT_GAP


static func hud_bar_top(viewport: Viewport) -> int:
	return play_header_top(viewport)


static func play_content_top_inset(viewport: Viewport) -> int:
	return chrome_top_inset(viewport)


static func apply_play_shell_layout(root: Control) -> void:
	if root == null:
		return
	var viewport := root.get_viewport()
	var safe := _safe_area_insets(viewport)
	var margin := root.get_node_or_null("MarginContainer") as MarginContainer
	if margin != null:
		margin.clip_contents = true
		margin.add_theme_constant_override("margin_left", SCREEN_MARGIN + safe.left)
		margin.add_theme_constant_override("margin_right", SCREEN_MARGIN + safe.right)
		margin.add_theme_constant_override("margin_bottom", SCREEN_MARGIN + safe.bottom)
		margin.add_theme_constant_override("margin_top", play_content_top_inset(viewport))
	_tune_play_layout(root)
	apply_broom_shell_layout(root)


static func apply_play_header_layout(header: CanvasLayer) -> void:
	var header_root := header.get_node_or_null("HeaderRoot") as Control
	if header_root == null:
		return
	var viewport := header.get_viewport()
	var safe := _safe_area_insets(viewport)
	header_root.anchor_left = 0.0
	header_root.anchor_top = 0.0
	header_root.anchor_right = 1.0
	header_root.anchor_bottom = 0.0
	var top := play_header_top(viewport)
	header_root.offset_left = safe.left + SCREEN_MARGIN
	header_root.offset_top = top
	header_root.offset_right = -(safe.right + SCREEN_MARGIN)
	header_root.offset_bottom = top + PLAY_HEADER_HEIGHT
	header_root.grow_horizontal = Control.GROW_DIRECTION_BOTH


static func find_play_hud(root: Node) -> MiniGamePlayHud:
	if root == null:
		return null
	for name in ["MiniGamePlayHud", "Match3Hud"]:
		var node := root.find_child(name, true, false)
		if node is MiniGamePlayHud:
			return node as MiniGamePlayHud
	return null


static func apply_play_hud_layout(hud: CanvasLayer) -> void:
	if hud == null:
		return
	var leftover_header := hud.get_node_or_null("HeaderRoot") as Control
	if leftover_header != null:
		leftover_header.visible = false
	var hud_root := hud.get_node_or_null("HudRoot") as Control
	if hud_root == null:
		return
	var viewport := hud.get_viewport()
	var safe := _safe_area_insets(viewport)
	var top := hud_bar_top(viewport)
	hud_root.anchor_left = 0.0
	hud_root.anchor_top = 0.0
	hud_root.anchor_right = 1.0
	hud_root.anchor_bottom = 0.0
	hud_root.offset_left = safe.left + SCREEN_MARGIN
	hud_root.offset_top = top
	hud_root.offset_right = -(safe.right + SCREEN_MARGIN)
	hud_root.offset_bottom = top + PLAY_HUD_BAR_HEIGHT
	hud_root.grow_horizontal = Control.GROW_DIRECTION_BOTH


static func apply_broom_shell_layout(root: Control) -> void:
	var top_hud := root.find_child("TopHud", true, false) as PanelContainer
	if top_hud == null:
		return
	var viewport := root.get_viewport()
	var top := float(chrome_top_inset(viewport))
	top_hud.anchor_left = 0.0
	top_hud.anchor_top = 0.0
	top_hud.anchor_right = 1.0
	top_hud.anchor_bottom = 0.0
	top_hud.offset_left = 0.0
	top_hud.offset_top = top
	top_hud.offset_right = 0.0
	top_hud.offset_bottom = top + float(BROOM_HUD_STRIP_HEIGHT)
	top_hud.grow_horizontal = Control.GROW_DIRECTION_BOTH


static func broom_play_top_inset(viewport: Viewport, _endless_mode: bool) -> float:
	return float(play_content_top_inset(viewport))


static func _tune_play_layout(root: Control) -> void:
	var compact := root.size.y > 0.0 and root.size.y < float(COMPACT_HEIGHT_THRESHOLD)
	var main_vbox := root.get_node_or_null("MarginContainer/MainVBox") as VBoxContainer
	if main_vbox != null:
		main_vbox.add_theme_constant_override("separation", 4 if compact else 8)
	var title := root.find_child("TitleLabel", true, false) as Label
	if title != null:
		title.add_theme_font_size_override("font_size", 18 if compact else 22)
	var hint_block := root.find_child("HintBlock", true, false) as VBoxContainer
	if hint_block != null:
		hint_block.custom_minimum_size.y = 0.0
	for label_name in [
		"TimerLabel", "MovesLabel", "FloorLabel", "ScoreLabel", "DistanceLabel",
		"MentorLabel", "ChainLabel",
	]:
		var label := root.find_child(label_name, true, false) as Label
		if label != null:
			label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			label.custom_minimum_size.y = 0.0
	for button_name in ["CastButton", "ShuffleButton", "RestartButton", "SkipButton"]:
		var button := root.find_child(button_name, true, false) as Button
		if button != null:
			button.custom_minimum_size.y = 40.0 if compact else 44.0
	var hint := root.find_child("MiniGameHintControl", true, false) as Control
	if hint != null:
		hint.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		hint.custom_minimum_size.y = 36.0


static func _safe_area_insets(viewport: Viewport) -> Dictionary:
	var result := {"left": 0, "top": 0, "right": 0, "bottom": 0}
	if viewport == null:
		return result
	var window := viewport.get_window()
	if window == null:
		return result
	var screen := DisplayServer.window_get_current_screen()
	var safe := DisplayServer.get_display_safe_area()
	var screen_size := DisplayServer.screen_get_size(screen)
	if safe.size.x <= 0 or safe.size.y <= 0 or screen_size.x <= 0 or screen_size.y <= 0:
		return result
	var win_size := window.size
	var scale_x := float(win_size.x) / float(screen_size.x)
	var scale_y := float(win_size.y) / float(screen_size.y)
	var win_pos := DisplayServer.window_get_position(window.get_window_id())
	result.top = int(maxf(0.0, (safe.position.y - win_pos.y) * scale_y))
	result.left = int(maxf(0.0, (safe.position.x - win_pos.x) * scale_x))
	result.bottom = int(maxf(0.0, (win_pos.y + win_size.y - safe.end.y) * scale_y))
	result.right = int(maxf(0.0, (win_pos.x + win_size.x - safe.end.x) * scale_x))
	return result


static func apply_play_header_clearance(_root: Node) -> void:
	pass


static func decorate_broom_top_hud(hud: PanelContainer, palette: MiniGameTheme.Palette) -> void:
	if hud == null:
		return
	hud.add_theme_stylebox_override("panel", MiniGameTheme.hud_style(palette))


static func make_process_always(node: Node) -> void:
	node.process_mode = Node.PROCESS_MODE_ALWAYS
	for child in node.get_children():
		make_process_always(child)


static func decorate_result_panel(panel: Control, palette: MiniGameTheme.Palette) -> void:
	if panel == null:
		return
	var card := panel.find_child("ResultCard", true, false) as PanelContainer
	if card == null:
		var center := panel.find_child("CenterContainer", false, false) as CenterContainer
		if center != null and panel is PanelContainer:
			## Fullscreen result shells: keep the outer panel clear and frame only the card.
			(panel as PanelContainer).add_theme_stylebox_override("panel", StyleBoxEmpty.new())
			card = center.get_node_or_null("ResultCard") as PanelContainer
			if card == null:
				card = PanelContainer.new()
				card.name = "ResultCard"
				var content: Node = null
				if center.get_child_count() > 0:
					content = center.get_child(0)
				center.add_child(card)
				if content != null and content != card:
					content.reparent(card)
		elif panel is PanelContainer:
			card = panel as PanelContainer
	if card == null:
		return
	MiniGameTheme.apply_menu_frame(card, MiniGameTheme.MenuFrameKind.RESULT)
	card.custom_minimum_size.x = maxf(card.custom_minimum_size.x, 260.0)
	for child in panel.find_children("*", "Label", true, false):
		var label := child as Label
		if label != null:
			label.add_theme_color_override("font_color", palette.text)
	for child in panel.find_children("*", "Button", true, false):
		var button := child as Button
		if button != null:
			button.custom_minimum_size = Vector2(120, 44)
			MiniGameTheme.style_wood_button(button, palette)


static func _set_uniform_margin(margin: MarginContainer, value: int) -> void:
	margin.add_theme_constant_override("margin_left", value)
	margin.add_theme_constant_override("margin_top", value)
	margin.add_theme_constant_override("margin_right", value)
	margin.add_theme_constant_override("margin_bottom", value)


static func _style_setup_labels(root: Node, palette: MiniGameTheme.Palette) -> void:
	for name in ["TitleLabel", "SubtitleLabel", "BestLabel", "ModifiersLabel", "GoldLabel"]:
		var label := _find_descendant_label(root, name)
		if label == null:
			continue
		match name:
			"TitleLabel":
				label.add_theme_color_override("font_color", palette.title)
				label.add_theme_font_size_override("font_size", 26)
			"SubtitleLabel":
				label.add_theme_color_override("font_color", palette.subtitle)
			"BestLabel":
				label.add_theme_color_override("font_color", palette.gold)
			"ModifiersLabel":
				label.add_theme_color_override("font_color", palette.text)
				label.add_theme_font_size_override("font_size", 16)
			"GoldLabel":
				label.add_theme_color_override("font_color", palette.gold)


static func _style_setup_buttons(root: Node, palette: MiniGameTheme.Palette) -> void:
	for child in root.find_children("*", "Button", true, false):
		var button := child as Button
		if button == null:
			continue
		if button is OptionButton or button is CheckButton:
			continue
		if button.custom_minimum_size.y < 40:
			button.custom_minimum_size.y = 44
		MiniGameTheme.style_wood_button(button, palette)


static func _style_setup_options(root: Node, palette: MiniGameTheme.Palette) -> void:
	for child in root.find_children("*", "OptionButton", true, false):
		MiniGameTheme.style_option_button(child as OptionButton, palette)


static func _style_setup_checks(root: Node, palette: MiniGameTheme.Palette) -> void:
	for child in root.find_children("*", "CheckButton", true, false):
		MiniGameTheme.style_check_button(child as BaseButton, palette)
	for child in root.find_children("*", "CheckBox", true, false):
		MiniGameTheme.style_check_button(child as BaseButton, palette)


static func _style_play_labels(root: Node, palette: MiniGameTheme.Palette) -> void:
	for name in ["TitleLabel", "ModeLabel", "HintLabel", "MentorLabel", "ChainLabel", "ScrollLabel", "ScoreLabel"]:
		var label := _find_descendant_label(root, name)
		if label == null:
			continue
		match name:
			"TitleLabel":
				label.add_theme_color_override("font_color", palette.title)
			"ModeLabel", "HintLabel":
				label.add_theme_color_override("font_color", palette.subtitle)
			"MentorLabel":
				label.add_theme_color_override("font_color", palette.gold)
			"ChainLabel", "ScrollLabel", "ScoreLabel":
				label.add_theme_color_override("font_color", palette.text)


static func _style_play_action_buttons(root: Node, palette: MiniGameTheme.Palette) -> void:
	for name in ["CastButton", "ShuffleButton", "RestartButton", "SkipButton"]:
		var button := root.find_child(name, true, false) as Button
		if button == null:
			continue
		button.custom_minimum_size.y = 44
		MiniGameTheme.style_wood_button(button, palette)


static func _style_hud_labels(hud: PanelContainer, palette: MiniGameTheme.Palette) -> void:
	for child in hud.find_children("*", "Label", true, false):
		var label := child as Label
		if label == null:
			continue
		label.add_theme_color_override("font_color", palette.text)
		if label.name == "TimerLabel":
			label.add_theme_font_size_override("font_size", 24)


static func _style_hud_buttons(hud: PanelContainer, palette: MiniGameTheme.Palette) -> void:
	for child in hud.find_children("*", "Button", true, false):
		var button := child as Button
		if button == null:
			continue
		button.custom_minimum_size = Vector2(80, 36)
		MiniGameTheme.style_wood_button(button, palette)


static func _find_descendant_label(root: Node, node_name: String) -> Label:
	var node := root.find_child(node_name, true, false)
	return node as Label
