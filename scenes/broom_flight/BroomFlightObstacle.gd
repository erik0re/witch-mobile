class_name BroomFlightObstacle
extends AnimatableBody2D

var _passed := false
var _width := 0.0

signal passed(obstacle: BroomFlightObstacle)


func setup(rect: Rect2, color: Color) -> void:
	var shape_node := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	shape_node.shape = shape
	shape_node.position = rect.position + rect.size * 0.5
	add_child(shape_node)
	_width = maxf(_width, rect.position.x + rect.size.x)

	var visual := ColorRect.new()
	visual.position = rect.position
	visual.size = rect.size
	visual.color = color
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(visual)


func try_mark_passed(player_x: float) -> void:
	if _passed:
		return
	if player_x > position.x + _width:
		_passed = true
		passed.emit(self)
