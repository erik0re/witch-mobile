class_name BroomFlightPlatform
extends Node2D

const SURFACE_THICKNESS := 18.0
const TOP_CAP_HEIGHT := 5.0
const EDGE_WIDTH := 5.0

const COLOR_TOP := Color(0.66, 0.52, 0.34, 1.0)
const COLOR_BODY := Color(0.5, 0.36, 0.24, 1.0)
const COLOR_EDGE := Color(0.34, 0.23, 0.14, 1.0)
const COLOR_SUPPORT := Color(0.42, 0.3, 0.2, 1.0)


func setup(width: float, surface_y: float) -> void:
	for child in get_children():
		child.queue_free()

	var half := width * 0.5

	var top_cap := ColorRect.new()
	top_cap.color = COLOR_TOP
	top_cap.position = Vector2(-half, surface_y - TOP_CAP_HEIGHT)
	top_cap.size = Vector2(width, TOP_CAP_HEIGHT)
	add_child(top_cap)

	var body := ColorRect.new()
	body.color = COLOR_BODY
	body.position = Vector2(-half, surface_y)
	body.size = Vector2(width, SURFACE_THICKNESS)
	add_child(body)

	var left_edge := ColorRect.new()
	left_edge.color = COLOR_EDGE
	left_edge.position = Vector2(-half, surface_y)
	left_edge.size = Vector2(EDGE_WIDTH, SURFACE_THICKNESS)
	add_child(left_edge)

	var right_edge := ColorRect.new()
	right_edge.color = COLOR_EDGE
	right_edge.position = Vector2(half - EDGE_WIDTH, surface_y)
	right_edge.size = Vector2(EDGE_WIDTH, SURFACE_THICKNESS)
	add_child(right_edge)

	var support_w := 14.0
	var support_h := 28.0
	for side in [-1.0, 1.0]:
		var support := ColorRect.new()
		support.color = COLOR_SUPPORT
		support.position = Vector2(
			side * (half - support_w - 6.0),
			surface_y + SURFACE_THICKNESS
		)
		support.size = Vector2(support_w, support_h)
		add_child(support)
