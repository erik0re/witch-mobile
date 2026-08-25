class_name DoorPromptController
extends Node
## When the player is in a DoorLink end, show a proximity "Go in" button
## (same pattern as Read). Walk away and it hides; no Stay prompt.

var _hub: Node
var _map_getter: Callable
var _block_getter: Callable
var _button: Button
var _hit: Dictionary = {}


func setup(hub: Node, map_getter: Callable, block_getter: Callable = Callable()) -> void:
	_hub = hub
	_map_getter = map_getter
	_block_getter = block_getter
	name = "DoorPromptController"
	_ensure_button()


func is_open() -> bool:
	## No modal lock — the button is optional.
	return false


func has_prompt() -> bool:
	return _button != null and _button.visible


func poll() -> void:
	if _block_getter.is_valid() and bool(_block_getter.call()):
		_hide()
		return
	var map := _map_of()
	if map == null:
		_hide()
		return
	if map.get("_transitioning") == true:
		_hide()
		return
	var player := map.get_node_or_null("Player") as Node2D
	if player == null:
		_hide()
		return
	var tile_px := TileMath.TILE_PX
	if map.has_method("get_tile_size"):
		tile_px = int(map.call("get_tile_size"))
	var hit := DoorTravel.probe(DoorTravel.scene_id_of(map), player.position, tile_px)
	var inside := not hit.is_empty()
	if GameState.door_ignore_until_exit:
		if not inside:
			GameState.door_ignore_until_exit = false
		_hide()
		return
	if inside:
		_show(hit)
	else:
		_hide()


func _ensure_button() -> void:
	if _button != null and is_instance_valid(_button):
		return
	if _hub == null or not _hub.has_method("get_bottom_bar"):
		return
	var bar: MarginContainer = _hub.call("get_bottom_bar") as MarginContainer
	if bar == null or bar.get_child_count() < 1:
		return
	var col := bar.get_child(0)
	var palette := ProfileMenuTheme.palette()
	_button = Button.new()
	_button.name = "DoorGoButton"
	_button.text = "Go in"
	_button.custom_minimum_size = Vector2(120, 48)
	_button.visible = false
	MiniGameTheme.style_button(_button, palette, palette.gold.darkened(0.05))
	_button.pressed.connect(_on_go_pressed)
	col.add_child(_button)
	col.move_child(_button, 0)


func _show(hit: Dictionary) -> void:
	_ensure_button()
	if _button == null:
		return
	_hit = hit
	var rec := DoorLinkCatalog.link(hit.get("link_id") as StringName)
	_button.text = str(rec.get("go_label", "Go in"))
	_button.visible = true


func _hide() -> void:
	_hit = {}
	if _button != null:
		_button.visible = false


func _on_go_pressed() -> void:
	if _hit.is_empty():
		return
	var map := _map_of()
	if map != null and map.has_method("begin_scene_transition"):
		map.call("begin_scene_transition")
	elif map != null and "_transitioning" in map:
		map.set("_transitioning", true)
	var link_id := hit_link_id()
	var from_end := hit_from_end()
	_hide()
	DoorTravel.go(link_id, from_end)


func hit_link_id() -> StringName:
	return _hit.get("link_id") as StringName


func hit_from_end() -> String:
	return str(_hit.get("from_end", "a"))


func _map_of() -> Node2D:
	if not _map_getter.is_valid():
		return null
	return _map_getter.call() as Node2D
