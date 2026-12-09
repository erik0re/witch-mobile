class_name PetAdoptCard
extends Control
## Profile card that floats above a shop pet. Buy is a two-tap confirm:
## yellow (buy.png) then orange (buy_confirm.png). Grey and inert if the
## player can't afford the current adopt slot.

signal buy_confirmed(pet: CottagePet)
signal dismissed

const CARD_TEX := preload("res://assets/cottage/pet_shop/profile_card.png")
const BUY_TEX := preload("res://assets/cottage/pet_shop/buy.png")
const BUY_CONFIRM_TEX := preload("res://assets/cottage/pet_shop/buy_confirm.png")
const INK := Color(51.0 / 255.0, 47.0 / 255.0, 6.0 / 255.0, 1.0)
## Regions on the 57×20 card art, in art pixels: the green portrait box, the
## text panel right of it, and the buy button well in the bottom-right corner.
const PORTRAIT_RECT := Rect2(4, 4, 12, 12)
const TEXT_RECT := Rect2(18, 2, 37, 16)
const BUY_ART_POS := Vector2(48, 13)
const FONT_SIZE := 13
## Screen px between the top of the pet's art and the card's bottom edge.
const CARD_GAP := 6.0
const GREY := Color(0.48, 0.48, 0.48, 1.0)

var pixel_scale := 4
## (screen_pos: Vector2) -> CottagePet. Lets a tap on another pet swap cards.
var find_pet: Callable
## () -> float. Screen y the card must stay below (bottom of the top HUD).
var top_limit: Callable
var _pet: CottagePet
var _confirming := false
var _can_buy := true
var _card: TextureRect
var _portrait: TextureRect
var _name_label: Label
var _type_label: Label
var _price_label: Label
var _buy: TextureButton
var _dismiss: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_dismiss = Control.new()
	_dismiss.name = "Dismiss"
	_dismiss.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dismiss.mouse_filter = Control.MOUSE_FILTER_STOP
	_dismiss.gui_input.connect(_on_dismiss_gui_input)
	add_child(_dismiss)

	_card = TextureRect.new()
	_card.name = "Card"
	_card.texture = CARD_TEX
	_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_card.stretch_mode = TextureRect.STRETCH_SCALE
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_card)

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

	_buy = TextureButton.new()
	_buy.name = "Buy"
	_buy.texture_normal = BUY_TEX
	_buy.ignore_texture_size = true
	_buy.stretch_mode = TextureButton.STRETCH_SCALE
	_buy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_buy.focus_mode = Control.FOCUS_NONE
	_buy.pressed.connect(_on_buy_pressed)
	_card.add_child(_buy)

	_layout_card()


func is_open() -> bool:
	return visible and _pet != null


func shown_pet() -> CottagePet:
	return _pet


func show_for(pet: CottagePet) -> void:
	if pet == null:
		close()
		return
	if _pet != pet:
		_confirming = false
	_pet = pet
	_refresh_copy()
	visible = true
	_follow_pet()


func close() -> void:
	var was_open := visible
	visible = false
	_pet = null
	_confirming = false
	if was_open:
		dismissed.emit()


func refresh() -> void:
	if not is_open():
		return
	_refresh_copy()


func _process(_delta: float) -> void:
	if not is_open():
		return
	if _pet == null or not is_instance_valid(_pet) or not _pet.visible:
		close()
		return
	_follow_pet()


func _layout_card() -> void:
	var s := float(maxi(1, pixel_scale))
	var card_size := CARD_TEX.get_size() * s
	_card.size = card_size
	_card.custom_minimum_size = card_size
	_buy.position = BUY_ART_POS * s
	_buy.size = BUY_TEX.get_size() * s
	_portrait.position = PORTRAIT_RECT.position * s
	_portrait.size = PORTRAIT_RECT.size * s
	var text_x := TEXT_RECT.position.x * s
	var text_w := TEXT_RECT.size.x * s
	var line_h := TEXT_RECT.size.y * s / 3.0
	var top := TEXT_RECT.position.y * s
	_place_label(_name_label, text_x, top, text_w, line_h)
	_place_label(_type_label, text_x, top + line_h, text_w, line_h)
	## The price line shares its row with the buy button; stop short of it.
	var price_w := (BUY_ART_POS.x - 1.0) * s - text_x
	_place_label(_price_label, text_x, top + line_h * 2.0, price_w, line_h)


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
		_price_label.text = "%dg" % price
		_can_buy = GameState.can_adopt_more() and GameState.gold >= price
	if not _can_buy:
		_confirming = false
	_buy.texture_normal = BUY_CONFIRM_TEX if _confirming and _can_buy else BUY_TEX
	_buy.disabled = not _can_buy
	_buy.modulate = Color.WHITE if _can_buy else GREY
	_buy.mouse_filter = Control.MOUSE_FILTER_STOP if _can_buy else Control.MOUSE_FILTER_IGNORE


func _follow_pet() -> void:
	if _pet == null or not _pet.is_inside_tree():
		return
	var head := _pet.get_global_transform_with_canvas() * Vector2(0.0, _pet.visual_top_local())
	var pos := head - Vector2(_card.size.x * 0.5, _card.size.y + CARD_GAP)
	var min_y := float(top_limit.call()) if top_limit.is_valid() else 0.0
	if pos.y < min_y:
		var feet := _pet.get_global_transform_with_canvas() * Vector2.ZERO
		pos.y = feet.y + CARD_GAP
	var view := get_viewport_rect().size
	pos.x = clampf(pos.x, 0.0, maxf(0.0, view.x - _card.size.x))
	pos.y = clampf(pos.y, min_y, maxf(min_y, view.y - _card.size.y))
	_card.position = pos.round()


func _on_buy_pressed() -> void:
	if not _can_buy or _pet == null:
		return
	if not _confirming:
		_confirming = true
		_refresh_copy()
		return
	buy_confirmed.emit(_pet)


func _on_dismiss_gui_input(event: InputEvent) -> void:
	var screen := Vector2.ZERO
	var pressed := false
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		pressed = touch.pressed
		screen = touch.position
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		pressed = mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
		screen = mouse.position
	if not pressed:
		return
	if find_pet.is_valid():
		var other: CottagePet = find_pet.call(screen) as CottagePet
		if other != null:
			show_for(other)
			_dismiss.accept_event()
			return
	close()
	_dismiss.accept_event()
