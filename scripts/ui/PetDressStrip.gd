class_name PetDressStrip
extends TextureRect
## Dress up row under a pet's PetStatsPanel (pet card, My Pets list): a square
## showing the hat the pet wears (tap it, or its caption, to pick one), Take off
## (shown while wearing something) and an optional Swap button. As wide as
## CellList's cell art, with no top edge. Call `refresh()` after the hat changes.

signal dress_up_pressed
signal take_off_pressed
signal swap_pressed

const INK := PetStatsPanel.INK
const PAPER := PetStatsPanel.PAPER
const WELL := PetStatsPanel.WELL
## Art pixels.
const STRIP_H := 17
const SLOT_RECT := Rect2i(4, 2, 12, 12)
## Tappable area for Dress up: the square plus its caption.
const DRESS_HIT_RECT := Rect2i(1, 0, 35, 16)
const DRESS_TEXT_RECT := Rect2i(18, 1, 19, 7)
const ITEM_TEXT_RECT := Rect2i(18, 8, 19, 7)
const TAKE_OFF_RECT := Rect2i(37, 2, 18, 6)
const SWAP_RECT := Rect2i(37, 9, 18, 6)
const FONT_SIZE := 13
const SMALL_FONT_SIZE := 11

static var _art: Texture2D

var pet_uid := ""
var pixel_scale := 1
var _item_icon: TextureRect
var _item_label: Label
var _take_off: Button
var _swap: Button


static func create(uid: String, scale: int, with_swap := false) -> PetDressStrip:
	var strip := PetDressStrip.new()
	strip.pet_uid = uid
	strip.pixel_scale = scale
	strip._build()
	strip.set_swap_visible(with_swap)
	return strip


func _build() -> void:
	name = "DressStrip"
	texture = art()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	custom_minimum_size = Vector2(texture.get_size()) * pixel_scale
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_PASS

	_item_icon = TextureRect.new()
	_item_icon.name = "ItemIcon"
	_item_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_item_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_item_icon, SLOT_RECT)
	add_child(_item_icon)
	var dress_label := CellList.make_label("DressLabel", "Dress up", FONT_SIZE)
	_place(dress_label, DRESS_TEXT_RECT)
	add_child(dress_label)
	_item_label = CellList.make_label("ItemLabel", "", SMALL_FONT_SIZE)
	_place(_item_label, ITEM_TEXT_RECT)
	add_child(_item_label)

	var dress_button := Button.new()
	dress_button.name = "DressUp"
	dress_button.flat = true
	dress_button.focus_mode = Control.FOCUS_NONE
	dress_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	dress_button.pressed.connect(func() -> void:
		if DragScrollContainer.blocks_click(dress_button):
			return
		dress_up_pressed.emit()
	)
	_place(dress_button, DRESS_HIT_RECT)
	add_child(dress_button)

	_take_off = _make_small_button("Take off", func() -> void: take_off_pressed.emit())
	_place(_take_off, TAKE_OFF_RECT)
	add_child(_take_off)
	_swap = _make_small_button("Swap", func() -> void: swap_pressed.emit())
	_place(_swap, SWAP_RECT)
	add_child(_swap)
	refresh()


func set_swap_visible(on: bool) -> void:
	_swap.visible = on


func refresh() -> void:
	var item_id := GameState.get_pet_hat(pet_uid) if not pet_uid.is_empty() else ""
	var wearing := not item_id.is_empty()
	var icon := ItemCatalog.get_icon(item_id) if wearing else null
	if wearing and icon == null:
		icon = PetHatCatalog.load_texture(item_id)
	_item_icon.texture = icon
	_item_label.text = PetHatCatalog.display_name(item_id) if wearing else "Tap the box"
	_take_off.visible = wearing


## Paper strip with the dress-up square's well; frame on the sides and bottom.
static func art() -> Texture2D:
	if _art != null:
		return _art
	var w := CellList.CELL_TEX.get_width()
	var img := Image.create(w, STRIP_H, false, Image.FORMAT_RGBA8)
	img.fill(PAPER)
	img.fill_rect(Rect2i(0, 0, 1, STRIP_H), INK)
	img.fill_rect(Rect2i(w - 1, 0, 1, STRIP_H), INK)
	img.fill_rect(Rect2i(0, STRIP_H - 1, w, 1), INK)
	img.fill_rect(SLOT_RECT.grow(1), INK)
	img.fill_rect(SLOT_RECT, WELL)
	_art = ImageTexture.create_from_image(img)
	return _art


## Green box with a 1 art px ink frame, like the dress-up square's well.
func _make_small_button(text: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.name = text.replace(" ", "")
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = true
	var frame := maxi(1, pixel_scale)
	for state in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = WELL.darkened(0.15) if state == "pressed" else WELL
		box.border_color = INK
		box.set_border_width_all(frame)
		box.set_content_margin_all(0)
		button.add_theme_stylebox_override(state, box)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, INK)
	button.add_theme_font_size_override("font_size", SMALL_FONT_SIZE)
	button.pressed.connect(func() -> void:
		if DragScrollContainer.blocks_click(button):
			return
		on_pressed.call()
	)
	return button


func _place(control: Control, art_rect: Rect2i) -> void:
	control.position = Vector2(art_rect.position * pixel_scale)
	control.size = Vector2(art_rect.size * pixel_scale)
