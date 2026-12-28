class_name PetAdoptCard
extends FloatingPetCard
## Profile card that floats above a shop pet. Adopt is a two-tap confirm
## ("Adopt", then "Confirm"). Grey and inert if the player can't afford the
## current adopt slot.

signal buy_confirmed(pet: CottagePet)

const CARD_TEX := preload("res://assets/cottage/pet_shop/profile_card.png")
const INK := Color(51.0 / 255.0, 47.0 / 255.0, 6.0 / 255.0, 1.0)
## Regions on the 57×20 card art, in art pixels: the green portrait box, and
## the text panel right of it.
const PORTRAIT_RECT := Rect2(4, 4, 12, 12)
const TEXT_RECT := Rect2(18, 2, 37, 16)
## Adopt button, in screen pixels, its bottom-right corner on the text panel's.
const ADOPT_SIZE := Vector2(76, 28)
const ADOPT_FONT_SIZE := 14
const FONT_SIZE := 13
const GREY := Color(0.48, 0.48, 0.48, 1.0)

var _confirming := false
var _can_buy := true
var _portrait: TextureRect
var _name_label: Label
var _type_label: Label
var _price_label: Label
var _adopt: Button


func _build_card() -> void:
	var card := TextureRect.new()
	card.name = "Card"
	card.texture = CARD_TEX
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card.stretch_mode = TextureRect.STRETCH_SCALE
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(card)
	_card = card

	_portrait = TextureRect.new()
	_portrait.name = "Portrait"
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_portrait)

	_name_label = _make_label("NameLabel")
	_type_label = _make_label("TypeLabel")
	_price_label = _make_label("PriceLabel")
	_card.add_child(_name_label)
	_card.add_child(_type_label)
	_card.add_child(_price_label)

	_adopt = Button.new()
	_adopt.name = "Adopt"
	_adopt.text = "Adopt"
	_adopt.focus_mode = Control.FOCUS_NONE
	MiniGameTheme.style_wood_button(_adopt, ProfileMenuTheme.palette())
	_adopt.custom_minimum_size = Vector2.ZERO
	_adopt.add_theme_font_size_override("font_size", ADOPT_FONT_SIZE)
	_adopt.pressed.connect(_on_buy_pressed)
	_card.add_child(_adopt)

	_layout_card()


func adopt_button() -> Button:
	return _adopt


func _on_pet_changing(next: CottagePet) -> void:
	if next != _pet:
		_confirming = false


func _on_closed() -> void:
	_confirming = false


func _layout_card() -> void:
	var s := float(maxi(1, pixel_scale))
	var card_size := CARD_TEX.get_size() * s
	_card.size = card_size
	_card.custom_minimum_size = card_size
	_adopt.position = TEXT_RECT.end * s - ADOPT_SIZE
	_adopt.size = ADOPT_SIZE
	_portrait.position = PORTRAIT_RECT.position * s
	_portrait.size = PORTRAIT_RECT.size * s
	var text_x := TEXT_RECT.position.x * s
	var text_w := TEXT_RECT.size.x * s
	var line_h := TEXT_RECT.size.y * s / 3.0
	var top := TEXT_RECT.position.y * s
	_place_label(_name_label, text_x, top, text_w, line_h)
	_place_label(_type_label, text_x, top + line_h, text_w, line_h)
	## The price line shares its row with the adopt button; stop short of it.
	var price_w := _adopt.position.x - 4.0 - text_x
	_place_label(_price_label, text_x, top + line_h * 2.0, price_w, line_h)


## Keep a long adoption price inside the card, including 1000000g.
func _fit_price_font() -> void:
	var font_px := FONT_SIZE
	_price_label.add_theme_font_size_override("font_size", font_px)
	var font := _price_label.get_theme_font("font")
	if font == null:
		return
	while font_px > 9 and font.get_string_size(_price_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x > _price_label.size.x:
		font_px -= 1
		_price_label.add_theme_font_size_override("font_size", font_px)


func _place_label(label: Label, x: float, y: float, w: float, h: float) -> void:
	label.position = Vector2(x, y)
	label.size = Vector2(w, h)


func _make_label(node_name: String) -> Label:
	var label := Label.new()
	label.name = node_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", INK)
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	return label


func _refresh_copy() -> void:
	if _pet == null:
		return
	var pet_type := str(_pet.pet_id)
	_portrait.texture = PetCatalog.icon_texture(pet_type)
	_name_label.text = _pet.pet_name
	_type_label.text = PetCatalog.display_name(pet_type)
	var price := GameState.next_adopt_price()
	if price < 0:
		_price_label.text = "—"
		_can_buy = false
	else:
		_price_label.text = "Free" if price == 0 else "%dg" % price
		_can_buy = GameState.can_adopt_more() and GameState.gold >= price
	_fit_price_font()
	if not _can_buy:
		_confirming = false
	_adopt.text = "Confirm" if _confirming else "Adopt"
	_adopt.disabled = not _can_buy
	_adopt.mouse_filter = Control.MOUSE_FILTER_STOP if _can_buy else Control.MOUSE_FILTER_IGNORE
	if not _adopt.has_meta(TutorialGlow.META):
		_adopt.modulate = Color.WHITE if _can_buy else GREY


func _on_buy_pressed() -> void:
	if not _can_buy or _pet == null:
		return
	if not _confirming:
		_confirming = true
		_refresh_copy()
		return
	buy_confirmed.emit(_pet)
