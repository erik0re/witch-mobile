class_name PetShopHub
extends CottagePlayHubBase
## Pet adoption shop: walk the wood floor, tap a wandering pet to see its card.


func _map_node_name() -> String:
	return "PetShopMap"


func _background_color() -> Color:
	return ForestTopHud.INTERIOR_BG


func _tutorial_place() -> StringName:
	return HomeButtonCatalog.PET_ADOPTION


## Every pet for sale glows until one's card is up, then its Adopt button.
func _tutorial_targets(step: String) -> Array:
	if step != Tutorial.ADOPT or _home_menu.is_open():
		return []
	var card := _adopt_card()
	if card != null and card.is_open():
		return [card.adopt_button()]
	var map := _play_map as PetShopMap
	return map.shop_pets().duplicate() if map != null else []


func _configure_joystick() -> void:
	if _joystick != null and _joystick.has_method("set_press_filter"):
		_joystick.call("set_press_filter", Callable(self, "try_tap_at_screen"))


func _hub_ready() -> void:
	var layer := CanvasLayer.new()
	layer.name = "AdoptCardLayer"
	layer.layer = 9
	add_child(layer)
	var card := PetAdoptCard.new()
	card.name = "PetAdoptCard"
	card.pixel_scale = ForestTopHud.HOTBAR_SCALE
	layer.add_child(card)
	card.buy_confirmed.connect(_on_buy_confirmed)
	card.find_pet = Callable(self, "_pet_at_screen")
	card.top_limit = func() -> float:
		return _top_bar.get_global_rect().end.y if _top_bar != null else 0.0


func try_tap_at_screen(screen_pos: Vector2) -> bool:
	if _home_menu != null and _home_menu.is_open():
		return false
	if _profile_menu != null and _profile_menu.is_open():
		return false
	var map := _play_map as PetShopMap
	if map == null:
		return false
	var pet := _pet_at_screen(screen_pos)
	if pet != null:
		_adopt_card().show_for(pet)
		return true
	return false


func _pet_at_screen(screen_pos: Vector2) -> CottagePet:
	var map := _play_map as PetShopMap
	if map == null:
		return null
	return map.pet_at_screen(screen_pos)


func _on_buy_confirmed(pet: CottagePet) -> void:
	if pet == null:
		return
	var map := _play_map as PetShopMap
	if not GameState.adopt_pet(pet.pet_id, pet.pet_name):
		_adopt_card().refresh()
		_refresh_player_labels()
		return
	_refresh_player_labels()
	_adopt_card().close()
	if map != null:
		map.remove_shop_pet(pet)
	Tutorial.finish(Tutorial.ADOPT)
	SceneManager.go_to_cottage()


func _adopt_card() -> PetAdoptCard:
	return get_node_or_null("AdoptCardLayer/PetAdoptCard") as PetAdoptCard


func _hub_process(_delta: float) -> void:
	var card := _adopt_card()
	if card != null and card.is_open():
		card.refresh()
