class_name MushroomPulseRing
extends Control

const RING_COLOR := Color(0.78, 1.0, 0.68, 1.0)
const RING_WIDTH := 3.5


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		set_process(is_visible_in_tree())


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if modulate.a <= 0.001:
		return
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.44
	var color := RING_COLOR
	color.a *= modulate.a
	draw_arc(center, radius, 0.0, TAU, 72, color, RING_WIDTH, true)
