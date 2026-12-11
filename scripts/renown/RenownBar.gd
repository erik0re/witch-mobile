class_name RenownBar
extends Control
## Flat pixel progress bar (dark frame, gold fill) for renown: the HUD badge
## and the Renown page.

const FRAME := Color(0.2, 0.13, 0.08)
const TRACK := Color(0.36, 0.26, 0.17)
const FILL := Color(0.9, 0.7, 0.22)
const FILL_SHINE := Color(1.0, 0.86, 0.45)

## 0..1
var ratio := 0.0:
	set(value):
		ratio = clampf(value, 0.0, 1.0)
		queue_redraw()
## Frame thickness in px.
var border := 2.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, FRAME)
	var inner := rect.grow(-border)
	draw_rect(inner, TRACK)
	if ratio <= 0.0:
		return
	var fill := Rect2(inner.position, Vector2(roundf(inner.size.x * ratio), inner.size.y))
	draw_rect(fill, FILL)
	draw_rect(Rect2(fill.position, Vector2(fill.size.x, maxf(1.0, roundf(inner.size.y * 0.3)))), FILL_SHINE)
