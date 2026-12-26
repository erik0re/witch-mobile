class_name HarvestHelpStar
extends Control
## Gold star drawn at the point where the player is holding to help harvest.

const STAR_SIZE := 28.0
const STAR_GOLD := Color(0.95, 0.78, 0.22)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(STAR_SIZE, STAR_SIZE)
	size = custom_minimum_size
	visible = false


## `local_pos` is in the parent field's coordinates.
func show_at(local_pos: Vector2) -> void:
	position = local_pos - size * 0.5
	visible = true
	queue_redraw()


func hide_star() -> void:
	visible = false


func _draw() -> void:
	var center := size * 0.5
	draw_colored_polygon(_points(center, 11.0), STAR_GOLD)


static func _points(center: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		var angle := -PI * 0.5 + float(i) * PI / 5.0
		var reach := radius if i % 2 == 0 else radius * 0.42
		points.append(center + Vector2(cos(angle), sin(angle)) * reach)
	return points
