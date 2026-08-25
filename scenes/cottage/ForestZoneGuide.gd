@tool
extends Node2D

## Draws a filled/outlined zone above the map (tile rect, world rect, or circle).
@export var zone_rect: Rect2i = Rect2i(17, 1, 2, 2)
@export var world_rect: Rect2 = Rect2()
@export var use_world_pixels: bool = false
@export var world_circle_center: Vector2 = Vector2.ZERO
@export var world_circle_radius: float = 0.0
@export var use_world_circle: bool = false
@export var outline_color: Color = Color(0.15, 0.78, 0.72, 1.0)
@export var fill_color: Color = Color(0.15, 0.78, 0.72, 0.45)
@export var tile_size: int = 16
@export var show_guide: bool = true


func _ready() -> void:
	z_as_relative = false
	z_index = 100
	queue_redraw()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() and show_guide:
		queue_redraw()


func set_zone_rect(rect: Rect2i) -> void:
	use_world_pixels = false
	use_world_circle = false
	zone_rect = rect
	queue_redraw()


func set_zone_world_rect(rect: Rect2) -> void:
	use_world_pixels = true
	use_world_circle = false
	world_rect = rect
	queue_redraw()


func set_zone_world_circle(center: Vector2, radius: float) -> void:
	use_world_circle = true
	use_world_pixels = false
	world_circle_center = center
	world_circle_radius = radius
	queue_redraw()


func _draw() -> void:
	if not show_guide:
		return
	if use_world_circle:
		if world_circle_radius <= 0.0:
			return
		draw_circle(world_circle_center, world_circle_radius, fill_color)
		draw_arc(world_circle_center, world_circle_radius, 0.0, TAU, 48, outline_color, 1.0, true)
		return
	var r := Rect2()
	if use_world_pixels:
		if world_rect.size.x <= 0.0 or world_rect.size.y <= 0.0:
			return
		r = world_rect
	else:
		if zone_rect.size.x <= 0 or zone_rect.size.y <= 0:
			return
		r = Rect2(
			Vector2(float(zone_rect.position.x * tile_size), float(zone_rect.position.y * tile_size)),
			Vector2(float(zone_rect.size.x * tile_size), float(zone_rect.size.y * tile_size))
		)
	draw_rect(r, fill_color, true)
	draw_rect(r, outline_color, false, 1.0)
