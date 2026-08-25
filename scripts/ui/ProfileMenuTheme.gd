class_name ProfileMenuTheme
extends RefCounted

## Cozy cottage-witch palette for the grimoire / bag overlay (phone-first).


static func palette() -> MiniGameTheme.Palette:
	var p := MiniGameTheme.spell_palette()
	p.id = "profile"
	p.background = Color(0.05, 0.07, 0.11, 0.68)
	p.panel_fill = Color(0.93, 0.88, 0.78, 0.98)
	p.panel_border = Color(0.38, 0.24, 0.48)
	p.title = Color(0.26, 0.12, 0.36)
	p.subtitle = Color(0.38, 0.28, 0.46)
	p.text = Color(0.2, 0.14, 0.26)
	p.muted = Color(0.46, 0.38, 0.5)
	p.accent = Color(0.42, 0.58, 0.38)
	p.gold = Color(0.82, 0.62, 0.16)
	p.hud_fill = Color(0.88, 0.82, 0.72, 0.96)
	p.play_frame_fill = Color(0.84, 0.78, 0.68, 0.94)
	p.panel_corner = 22
	p.card_corner = 14
	p.button_corner = 12
	return p


static func header_bar_style(p: MiniGameTheme.Palette) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = p.title.darkened(0.12)
	style.border_color = p.panel_border
	style.border_width_bottom = 2
	style.set_corner_radius_all(p.panel_corner)
	style.corner_radius_bottom_left = 0
	style.corner_radius_bottom_right = 0
	style.content_margin_left = 14
	style.content_margin_top = 10
	style.content_margin_right = 10
	style.content_margin_bottom = 8
	return style


static func stat_card_style(p: MiniGameTheme.Palette) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = p.hud_fill
	style.border_color = p.panel_border.lightened(0.08)
	style.set_border_width_all(2)
	style.set_corner_radius_all(p.card_corner)
	style.content_margin_left = 12
	style.content_margin_top = 10
	style.content_margin_right = 12
	style.content_margin_bottom = 10
	return style


static func inventory_slot_style(p: MiniGameTheme.Palette, hovered: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	var base := Color(0.2, 0.16, 0.26, 0.92)
	if hovered:
		base = base.lerp(p.gold, 0.22)
	style.bg_color = base
	style.border_color = p.panel_border if not hovered else p.gold.darkened(0.1)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0, 0, 0, 0.25)
	style.shadow_size = 2 if hovered else 0
	style.shadow_offset = Vector2(0, 1)
	return style


static func tooltip_style(_p: MiniGameTheme.Palette) -> StyleBox:
	return MiniGameTheme.menu_frame_style(MiniGameTheme.MenuFrameKind.PANEL)


static func tab_bar_style(p: MiniGameTheme.Palette) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = p.hud_fill.darkened(0.04)
	style.border_color = p.panel_border.lightened(0.06)
	style.set_border_width_all(0)
	style.border_width_bottom = 2
	return style


static func tab_selected_style(p: MiniGameTheme.Palette) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = p.panel_fill
	style.border_color = p.accent
	style.border_width_bottom = 3
	style.content_margin_left = 12
	style.content_margin_top = 6
	style.content_margin_right = 12
	style.content_margin_bottom = 4
	return style


static func tab_unselected_style(_p: MiniGameTheme.Palette) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.content_margin_left = 12
	style.content_margin_top = 6
	style.content_margin_right = 12
	style.content_margin_bottom = 4
	return style


static func icon_button_style(_p: MiniGameTheme.Palette, fill: Color) -> StyleBoxFlat:
	return MiniGameTheme.button_style(fill, 12)


static func style_tab_button(button: Button, p: MiniGameTheme.Palette, selected: bool) -> void:
	if button == null:
		return
	var fill := p.accent.darkened(0.06) if selected else p.hud_fill.darkened(0.08)
	var text := Color(0.98, 0.97, 0.94) if selected else p.title
	button.add_theme_stylebox_override("normal", MiniGameTheme.button_style(fill, 14))
	button.add_theme_stylebox_override("hover", MiniGameTheme.button_style(fill.lightened(0.08), 14))
	button.add_theme_stylebox_override("pressed", MiniGameTheme.button_style(fill.darkened(0.08), 14))
	button.add_theme_stylebox_override("focus", MiniGameTheme.button_style(fill, 14))
	button.add_theme_color_override("font_color", text)
	button.add_theme_color_override("font_hover_color", text)
	button.add_theme_color_override("font_pressed_color", text)
	button.add_theme_font_size_override("font_size", 16)


static func apply_to_menu_nodes(
	panel: PanelContainer,
	dimmer: ColorRect,
	tab_container: TabContainer,
	bag_capacity_label: Label,
	name_label: Label,
	name_value: Label,
	name_edit: LineEdit,
	edit_button: Button,
	save_button: Button,
	cancel_button: Button,
	stat_card: PanelContainer,
	item_tooltip: PanelContainer,
	tooltip_label: Label,
	bag_grid: PlayerBagGrid,
	character_editor: PlayerCharacterEditor,
) -> void:
	var p := palette()
	dimmer.color = p.background
	MiniGameTheme.apply_menu_frame(panel, MiniGameTheme.MenuFrameKind.BRANCHES)
	if stat_card:
		stat_card.add_theme_stylebox_override("panel", stat_card_style(p))

	bag_capacity_label.add_theme_font_size_override("font_size", 15)
	bag_capacity_label.add_theme_color_override("font_color", p.muted)

	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", p.muted)
	name_value.add_theme_font_size_override("font_size", 18)
	name_value.add_theme_color_override("font_color", p.title)

	_style_line_edit(name_edit, p)
	_style_icon_button(edit_button, p, p.panel_border)
	_style_icon_button(save_button, p, p.accent)
	_style_icon_button(cancel_button, p, Color(0.52, 0.28, 0.3))
	_style_tab_container(tab_container, p)

	MiniGameTheme.apply_menu_frame(item_tooltip, MiniGameTheme.MenuFrameKind.PANEL)
	tooltip_label.add_theme_color_override("font_color", p.title)
	tooltip_label.add_theme_font_size_override("font_size", 14)

	bag_grid.apply_theme_palette(p)
	style_character_editor(character_editor, p)


static func style_character_editor(editor: PlayerCharacterEditor, p: MiniGameTheme.Palette) -> void:
	if editor == null:
		return
	var preview_frame := editor.get_node_or_null("EditorVBox/TopRow/PreviewFrame") as PanelContainer
	if preview_frame:
		preview_frame.add_theme_stylebox_override("panel", MiniGameTheme.play_frame_style(p))
	var save_button := editor.get_node_or_null("EditorVBox/Footer/SaveCharacterButton") as Button
	if save_button:
		save_button.custom_minimum_size = Vector2(0, 48)
		save_button.add_theme_font_size_override("font_size", 16)
		MiniGameTheme.style_button(save_button, p, p.panel_border.darkened(0.05))
	var unsaved := editor.get_node_or_null("EditorVBox/Footer/UnsavedHint") as Label
	if unsaved:
		unsaved.add_theme_color_override("font_color", p.gold)
		unsaved.add_theme_font_size_override("font_size", 13)
	var preview := editor.get_node_or_null("EditorVBox/TopRow/PreviewFrame/PreviewMargin/CharacterPreview") as Control
	if preview:
		preview.custom_minimum_size = Vector2(100, 136)
	var options_box := editor.get_node_or_null("EditorVBox/TopRow/OptionsScroll/OptionsBox") as VBoxContainer
	if options_box:
		for child in options_box.get_children():
			if child is CharacterOptionRow:
				style_option_row(child as CharacterOptionRow, p)


static func style_option_row(row: CharacterOptionRow, p: MiniGameTheme.Palette) -> void:
	var title := row.get_node_or_null("CenterBox/TitleLabel") as Label
	var value := row.get_node_or_null("CenterBox/ValueLabel") as Label
	var left := row.get_node_or_null("LeftButton") as Button
	var right := row.get_node_or_null("RightButton") as Button
	if title:
		title.add_theme_color_override("font_color", p.text)
		title.add_theme_font_size_override("font_size", 14)
	if value:
		value.add_theme_color_override("font_color", p.subtitle)
		value.add_theme_font_size_override("font_size", 13)
	var arrow_fill := p.hud_fill.darkened(0.06)
	if left:
		left.custom_minimum_size = Vector2(44, 44)
		_style_icon_button(left, p, arrow_fill)
	if right:
		right.custom_minimum_size = Vector2(44, 44)
		_style_icon_button(right, p, arrow_fill)


static func _style_tab_container(tab_container: TabContainer, p: MiniGameTheme.Palette) -> void:
	## Native tabs are hidden — custom TabBar buttons handle navigation.
	tab_container.tabs_visible = false
	tab_container.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	tab_container.add_theme_stylebox_override("tabbar_background", StyleBoxEmpty.new())
	tab_container.add_theme_stylebox_override("tab_selected", tab_selected_style(p))
	tab_container.add_theme_stylebox_override("tab_unselected", tab_unselected_style(p))
	tab_container.add_theme_stylebox_override("tab_disabled", tab_unselected_style(p))
	tab_container.add_theme_stylebox_override("tab_focus", tab_selected_style(p))


static func _style_line_edit(edit: LineEdit, p: MiniGameTheme.Palette) -> void:
	var style := MiniGameTheme.option_style(p)
	edit.add_theme_stylebox_override("normal", style)
	edit.add_theme_stylebox_override("focus", style)
	edit.add_theme_color_override("font_color", p.title)
	edit.add_theme_color_override("font_placeholder_color", p.muted)
	edit.add_theme_font_size_override("font_size", 16)
	edit.custom_minimum_size = Vector2(0, 48)


static func _style_icon_button(button: Button, p: MiniGameTheme.Palette, fill: Color) -> void:
	button.add_theme_stylebox_override("normal", icon_button_style(p, fill))
	button.add_theme_stylebox_override("hover", icon_button_style(p, fill.lightened(0.1)))
	button.add_theme_stylebox_override("pressed", icon_button_style(p, fill.darkened(0.08)))
	button.add_theme_color_override("font_color", Color(0.96, 0.94, 0.9))
	button.add_theme_font_size_override("font_size", 18)


static func _style_close_button(button: Button, p: MiniGameTheme.Palette) -> void:
	var fill := p.title.darkened(0.02)
	button.add_theme_stylebox_override("normal", icon_button_style(p, fill))
	button.add_theme_stylebox_override("hover", icon_button_style(p, fill.lightened(0.12)))
	button.add_theme_stylebox_override("pressed", icon_button_style(p, fill.darkened(0.1)))
	button.add_theme_color_override("font_color", Color(0.94, 0.88, 0.78))
	button.add_theme_font_size_override("font_size", 18)
