class_name ProfileMenuTheme
extends RefCounted

## Cozy cottage-witch palette for the profile / bag overlay.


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
	style.content_margin_left = 10
	style.content_margin_top = 8
	style.content_margin_right = 10
	style.content_margin_bottom = 8
	return style


static func inventory_slot_style(p: MiniGameTheme.Palette, hovered: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	var base := Color(0.2, 0.16, 0.26, 0.92)
	if hovered:
		base = base.lerp(p.gold, 0.22)
	style.bg_color = base
	style.border_color = p.panel_border if not hovered else p.gold.darkened(0.1)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0, 0, 0, 0.25)
	style.shadow_size = 2 if hovered else 0
	style.shadow_offset = Vector2(0, 1)
	return style


static func tooltip_style(p: MiniGameTheme.Palette) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = p.panel_fill
	style.border_color = p.panel_border
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 8
	style.content_margin_top = 4
	style.content_margin_right = 8
	style.content_margin_bottom = 4
	return style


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


static func tab_unselected_style(p: MiniGameTheme.Palette) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.content_margin_left = 12
	style.content_margin_top = 6
	style.content_margin_right = 12
	style.content_margin_bottom = 4
	return style


static func icon_button_style(p: MiniGameTheme.Palette, fill: Color) -> StyleBoxFlat:
	return MiniGameTheme.button_style(fill, 10)


static func apply_to_menu_nodes(
	panel: PanelContainer,
	header_bar: PanelContainer,
	dimmer: ColorRect,
	tab_container: TabContainer,
	title_label: Label,
	subtitle_label: Label,
	bag_capacity_label: Label,
	name_label: Label,
	gold_label: Label,
	gold_value: Label,
	name_value: Label,
	name_edit: LineEdit,
	edit_button: Button,
	save_button: Button,
	cancel_button: Button,
	close_button: Button,
	stat_card: PanelContainer,
	item_tooltip: PanelContainer,
	tooltip_label: Label,
	bag_grid: PlayerBagGrid,
	character_editor: PlayerCharacterEditor,
) -> void:
	var p := palette()
	dimmer.color = p.background
	panel.add_theme_stylebox_override("panel", MiniGameTheme.panel_style(p))
	if header_bar:
		header_bar.add_theme_stylebox_override("panel", header_bar_style(p))
	if stat_card:
		stat_card.add_theme_stylebox_override("panel", stat_card_style(p))

	title_label.add_theme_font_size_override("font_size", 22)
	title_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.78))
	subtitle_label.add_theme_font_size_override("font_size", 12)
	subtitle_label.add_theme_color_override("font_color", p.subtitle)

	bag_capacity_label.add_theme_font_size_override("font_size", 12)
	bag_capacity_label.add_theme_color_override("font_color", p.muted)

	name_label.add_theme_color_override("font_color", p.muted)
	gold_label.add_theme_color_override("font_color", p.muted)
	name_value.add_theme_font_size_override("font_size", 16)
	name_value.add_theme_color_override("font_color", p.title)
	gold_value.add_theme_font_size_override("font_size", 16)
	gold_value.add_theme_color_override("font_color", p.gold)

	_style_line_edit(name_edit, p)
	_style_icon_button(edit_button, p, p.panel_border)
	_style_icon_button(save_button, p, p.accent)
	_style_icon_button(cancel_button, p, Color(0.52, 0.28, 0.3))
	_style_close_button(close_button, p)
	_style_tab_container(tab_container, p)

	item_tooltip.add_theme_stylebox_override("panel", tooltip_style(p))
	tooltip_label.add_theme_color_override("font_color", p.title)
	tooltip_label.add_theme_font_size_override("font_size", 12)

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
		MiniGameTheme.style_button(save_button, p, p.panel_border.darkened(0.05))
	var unsaved := editor.get_node_or_null("EditorVBox/Footer/UnsavedHint") as Label
	if unsaved:
		unsaved.add_theme_color_override("font_color", p.gold)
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
		title.add_theme_font_size_override("font_size", 12)
	if value:
		value.add_theme_color_override("font_color", p.subtitle)
	var arrow_fill := p.hud_fill.darkened(0.06)
	if left:
		_style_icon_button(left, p, arrow_fill)
	if right:
		_style_icon_button(right, p, arrow_fill)


static func _style_tab_container(tab_container: TabContainer, p: MiniGameTheme.Palette) -> void:
	tab_container.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	tab_container.add_theme_stylebox_override("tabbar_background", tab_bar_style(p))
	tab_container.add_theme_stylebox_override("tab_selected", tab_selected_style(p))
	tab_container.add_theme_stylebox_override("tab_unselected", tab_unselected_style(p))
	tab_container.add_theme_stylebox_override("tab_disabled", tab_unselected_style(p))
	tab_container.add_theme_stylebox_override("tab_focus", tab_selected_style(p))
	tab_container.add_theme_font_size_override("font_size", 13)
	tab_container.add_theme_color_override("font_selected_color", p.title)
	tab_container.add_theme_color_override("font_unselected_color", p.muted)
	tab_container.add_theme_color_override("font_hover_color", p.subtitle)


static func _style_line_edit(edit: LineEdit, p: MiniGameTheme.Palette) -> void:
	var style := MiniGameTheme.option_style(p)
	edit.add_theme_stylebox_override("normal", style)
	edit.add_theme_stylebox_override("focus", style)
	edit.add_theme_color_override("font_color", p.title)
	edit.add_theme_color_override("font_placeholder_color", p.muted)


static func _style_icon_button(button: Button, p: MiniGameTheme.Palette, fill: Color) -> void:
	button.add_theme_stylebox_override("normal", icon_button_style(p, fill))
	button.add_theme_stylebox_override("hover", icon_button_style(p, fill.lightened(0.1)))
	button.add_theme_stylebox_override("pressed", icon_button_style(p, fill.darkened(0.08)))
	button.add_theme_color_override("font_color", Color(0.96, 0.94, 0.9))


static func _style_close_button(button: Button, p: MiniGameTheme.Palette) -> void:
	var fill := p.title.darkened(0.02)
	button.add_theme_stylebox_override("normal", icon_button_style(p, fill))
	button.add_theme_stylebox_override("hover", icon_button_style(p, fill.lightened(0.12)))
	button.add_theme_stylebox_override("pressed", icon_button_style(p, fill.darkened(0.1)))
	button.add_theme_color_override("font_color", Color(0.94, 0.88, 0.78))
	button.add_theme_font_size_override("font_size", 18)
