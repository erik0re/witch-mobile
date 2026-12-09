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


## Dark brown text on the name card's cream paper.
const NAME_CARD_INK := Color(0.36, 0.25, 0.18)


## Name card: the medium paper textbox, with room inside its dark frame.
static func stat_card_style(_p: MiniGameTheme.Palette) -> StyleBox:
	return WoodlandUi.paper_textbox_style(WoodlandUi.paper_textbox_medium(), 0.0, Color.WHITE, 6.0)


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

	name_label.add_theme_font_size_override("font_size", 18)
	name_label.add_theme_color_override("font_color", NAME_CARD_INK.lightened(0.2))
	name_value.add_theme_font_size_override("font_size", 24)
	name_value.add_theme_color_override("font_color", NAME_CARD_INK)

	_style_name_edit(name_edit)
	for button in [edit_button, save_button, cancel_button]:
		MiniGameTheme.style_wood_button(button, p)
		button.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
		button.add_theme_font_size_override("font_size", 18)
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
		preview_frame.add_theme_stylebox_override(
			"panel", WoodlandUi.paper_textbox_style(WoodlandUi.paper_textbox_medium())
		)
	var save_button := editor.get_node_or_null("EditorVBox/Footer/SaveCharacterButton") as Button
	if save_button:
		save_button.custom_minimum_size = Vector2(0, 48)
		MiniGameTheme.style_wood_button(save_button, p)
		save_button.add_theme_font_size_override("font_size", 22)
	## The Save button greys out when nothing changed, so the hint's row is
	## better spent on swatches.
	var unsaved := editor.get_node_or_null("EditorVBox/Footer/UnsavedHint") as Label
	if unsaved:
		unsaved.visible = false
	var picker := editor.get_node_or_null("EditorVBox/CharacterColorPicker") as CharacterColorPicker
	if picker:
		for button in picker.get_part_buttons():
			_style_part_button(button, p)
	var preview := editor.get_node_or_null("EditorVBox/TopRow/PreviewFrame/PreviewMargin/CharacterPreview") as Control
	if preview:
		preview.custom_minimum_size = Vector2(88, 120)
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
		title.add_theme_color_override("font_color", NAME_CARD_INK)
		title.add_theme_font_size_override("font_size", 17)
	if value:
		value.add_theme_color_override("font_color", p.subtitle)
		value.add_theme_font_size_override("font_size", 15)
	for arrow: Button in [left, right]:
		if arrow == null:
			continue
		arrow.custom_minimum_size = Vector2(30, 44)
		MiniGameTheme.style_wood_button(arrow, p)
		arrow.add_theme_font_size_override("font_size", 22)


## Recolor tabs: wood when idle, cream paper with ink text when selected.
static func _style_part_button(button: Button, p: MiniGameTheme.Palette) -> void:
	MiniGameTheme.style_wood_button(button, p)
	button.custom_minimum_size.y = 36.0
	var selected := WoodlandUi.paper_textbox_style(WoodlandUi.paper_textbox_small(), 0.0, Color.WHITE, -6.0)
	button.add_theme_stylebox_override("pressed", selected)
	button.add_theme_stylebox_override("hover_pressed", selected)
	button.add_theme_color_override("font_pressed_color", NAME_CARD_INK)
	button.add_theme_color_override("font_hover_pressed_color", NAME_CARD_INK)
	button.add_theme_font_size_override("font_size", 16)


static func _style_tab_container(tab_container: TabContainer, p: MiniGameTheme.Palette) -> void:
	## Native tabs are hidden — each page is opened directly.
	tab_container.tabs_visible = false
	tab_container.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	tab_container.add_theme_stylebox_override("tabbar_background", StyleBoxEmpty.new())
	tab_container.add_theme_stylebox_override("tab_selected", tab_selected_style(p))
	tab_container.add_theme_stylebox_override("tab_unselected", tab_unselected_style(p))
	tab_container.add_theme_stylebox_override("tab_disabled", tab_unselected_style(p))
	tab_container.add_theme_stylebox_override("tab_focus", tab_selected_style(p))


static func _style_name_edit(edit: LineEdit) -> void:
	var style := WoodlandUi.paper_textbox_style(WoodlandUi.paper_textbox_small())
	edit.add_theme_stylebox_override("normal", style)
	edit.add_theme_stylebox_override("focus", style)
	edit.add_theme_color_override("font_color", NAME_CARD_INK)
	edit.add_theme_color_override("font_placeholder_color", NAME_CARD_INK.lightened(0.35))
	edit.add_theme_color_override("caret_color", NAME_CARD_INK)
	edit.add_theme_font_size_override("font_size", 16)
	edit.custom_minimum_size = Vector2(0, 48)


static func _style_close_button(button: Button, p: MiniGameTheme.Palette) -> void:
	var fill := p.title.darkened(0.02)
	button.add_theme_stylebox_override("normal", icon_button_style(p, fill))
	button.add_theme_stylebox_override("hover", icon_button_style(p, fill.lightened(0.12)))
	button.add_theme_stylebox_override("pressed", icon_button_style(p, fill.darkened(0.1)))
	button.add_theme_color_override("font_color", Color(0.94, 0.88, 0.78))
	button.add_theme_font_size_override("font_size", 18)
