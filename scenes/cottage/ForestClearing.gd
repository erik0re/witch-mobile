@tool
extends Node2D

## Target map size in 16px tiles — paint inside this rectangle first.
@export var map_size_tiles: Vector2i = Vector2i(20, 28)
@export_range(24.0, 96.0, 1.0) var screen_tile_size: float = 48.0
@export var bottom_ui_reserve: float = 120.0
@export var show_map_bounds: bool = true
@export var show_map_bounds_in_game: bool = false
@export var map_bounds_color: Color = Color(1.0, 0.92, 0.35, 0.9)
@export var map_bounds_fill: Color = Color(1.0, 0.92, 0.35, 0.07)


func _ready() -> void:
	_ensure_tileset()
	if Engine.is_editor_hint():
		_fit_to_parent()
		queue_redraw()
		var parent := get_parent() as Control
		if parent and not parent.resized.is_connected(_fit_to_parent):
			parent.resized.connect(_fit_to_parent)
		return
	var hub := get_parent() as Control
	if hub and not hub.resized.is_connected(_fit_to_parent):
		hub.resized.connect(_fit_to_parent)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() and show_map_bounds:
		queue_redraw()


func _draw() -> void:
	if not show_map_bounds:
		return
	if not Engine.is_editor_hint() and not show_map_bounds_in_game:
		return
	var size_px := Vector2(float(map_size_tiles.x * 16), float(map_size_tiles.y * 16))
	var rect := Rect2(Vector2.ZERO, size_px)
	draw_rect(rect, map_bounds_fill, true)
	draw_rect(rect, map_bounds_color, false, 2.0)


func _ensure_tileset() -> void:
	var tileset: TileSet = _find_layer_tileset()
	if tileset != null and tileset.get_source_count() > 0:
		_apply_tileset(tileset)
		return
	if ResourceLoader.exists(ForestTileSetBuilder.TILESET_PATH):
		tileset = load(ForestTileSetBuilder.TILESET_PATH) as TileSet
	if tileset == null or tileset.get_source_count() == 0:
		tileset = ForestTileSetBuilder.build_and_save()
	_apply_tileset(tileset)


func _find_layer_tileset() -> TileSet:
	for child in get_children():
		if child is TileMapLayer:
			var layer := child as TileMapLayer
			if layer.tile_set != null:
				return layer.tile_set
	return null


func _apply_tileset(tileset: TileSet) -> void:
	for child in get_children():
		if child is TileMapLayer:
			(child as TileMapLayer).tile_set = tileset


func fit_to_viewport() -> void:
	_fit_to_parent()


func get_map_size_tiles() -> Vector2i:
	return map_size_tiles


func get_map_size_pixels() -> Vector2:
	return Vector2(float(map_size_tiles.x * 16), float(map_size_tiles.y * 16))


@export_tool_button("Expand all layers to map bounds", "Expand")
var expand_all_layers_to_map_bounds_action = expand_all_layers_to_map_bounds


func expand_all_layers_to_map_bounds() -> void:
	if not Engine.is_editor_hint():
		return
	var max_cell := map_size_tiles - Vector2i(1, 1)
	for child in get_children():
		if child is TileMapLayer:
			_expand_layer_to_bounds(child as TileMapLayer, max_cell)


func _expand_layer_to_bounds(layer: TileMapLayer, max_cell: Vector2i) -> void:
	var source_id := layer.get_cell_source_id(Vector2i.ZERO)
	var atlas := layer.get_cell_atlas_coords(Vector2i.ZERO)
	if source_id == -1:
		var used := layer.get_used_rect()
		if used.size == Vector2i.ZERO:
			return
		source_id = layer.get_cell_source_id(used.position)
		atlas = layer.get_cell_atlas_coords(used.position)
	if source_id == -1:
		return
	for x: int in [0, max_cell.x]:
		for y: int in [0, max_cell.y]:
			var cell := Vector2i(x, y)
			if layer.get_cell_source_id(cell) == -1:
				layer.set_cell(cell, source_id, atlas)


func _fit_to_parent() -> void:
	if Engine.is_editor_hint():
		# Keep 1:1 tile pixels in the editor so panning matches the yellow guide box.
		scale = Vector2.ONE
		position = Vector2.ZERO
		queue_redraw()
		return
	var parent := get_parent() as Control
	if parent == null or parent.size.x <= 0.0:
		return
	var fit := screen_tile_size / 16.0
	scale = Vector2(fit, fit)
	position = Vector2.ZERO
	queue_redraw()
