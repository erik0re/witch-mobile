extends Node2D
## Cyan ring with a charge bar in the middle. The bar fills while the circle
## charges and drops back to empty when a buff starts.


const BAR_W := 28.0
const BAR_H := 8.0


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	draw_arc(
		Vector2.ZERO,
		DecorCatalog.CIRCLE_RADIUS,
		0.0,
		TAU,
		72,
		DecorCatalog.CIRCLE_COLOR,
		DecorCatalog.CIRCLE_LINE,
		true
	)
	var ratio := GameState.circle_charge_ratio(Time.get_unix_time_from_system())
	var origin := Vector2(-BAR_W * 0.5, -BAR_H * 0.5)
	var track := Rect2(origin, Vector2(BAR_W, BAR_H))
	draw_rect(track, Color(0.04, 0.1, 0.12, 0.9), true)
	if ratio > 0.0:
		draw_rect(Rect2(origin, Vector2(BAR_W * ratio, BAR_H)), DecorCatalog.CIRCLE_COLOR, true)
	draw_rect(track, DecorCatalog.CIRCLE_COLOR, false, 1.0)
