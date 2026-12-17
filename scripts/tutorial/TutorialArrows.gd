class_name TutorialArrows
extends CanvasLayer
## Big bobbing red arrows pointing at the tutorial's current targets. An arrow
## sits above its target pointing down, or below pointing up when the target
## is near the top of the screen.

## Above menus and panels, below tutorial popups (TutorialPopup.LAYER).
const LAYER := 60
const FILL := Color(0.9, 0.12, 0.1)
const OUTLINE := Color(0.25, 0.02, 0.02)
const LENGTH := 72.0
const HEAD_WIDTH := 56.0
const HEAD_LENGTH := 34.0
const SHAFT_WIDTH := 22.0
const GAP := 6.0
const BOB_PX := 8.0
const BOB_SPEED := 5.0
## Targets whose top is above this get the arrow underneath instead.
const TOP_ZONE := 150.0

var targets: Array[CanvasItem] = []

var _canvas: Control
var _time := 0.0


func _ready() -> void:
	layer = LAYER
	_canvas = Control.new()
	_canvas.name = "Arrows"
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_arrows)
	add_child(_canvas)


func _process(delta: float) -> void:
	_time += delta
	_canvas.queue_redraw()


## Where `item` is on screen.
static func screen_rect(item: CanvasItem) -> Rect2:
	if item is Control:
		var control := item as Control
		var xf := control.get_global_transform_with_canvas()
		return Rect2(xf.origin, control.size * xf.get_scale())
	if item.has_method("body_rect_screen"):
		return item.call("body_rect_screen")
	if item.has_method("talk_hit_rect_screen"):
		return item.call("talk_hit_rect_screen")
	var origin := item.get_global_transform_with_canvas().origin
	return Rect2(origin - Vector2(20.0, 40.0), Vector2(40.0, 40.0))


func _draw_arrows() -> void:
	var bob := (sin(_time * BOB_SPEED) * 0.5 + 0.5) * BOB_PX
	## Untyped, so a target freed since the guide set the list is just skipped.
	for raw: Variant in targets:
		if not is_instance_valid(raw) or not (raw as CanvasItem).is_visible_in_tree():
			continue
		var rect := screen_rect(raw as CanvasItem)
		if rect.position.y < TOP_ZONE:
			_draw_arrow(Vector2(rect.get_center().x, rect.end.y + GAP + bob), -1.0)
		else:
			_draw_arrow(Vector2(rect.get_center().x, rect.position.y - GAP - bob), 1.0)


## `tip` is the point; `dir` 1 points down (arrow above), -1 points up.
func _draw_arrow(tip: Vector2, dir: float) -> void:
	var back := -dir
	var head_base := tip.y + back * HEAD_LENGTH
	var tail := tip.y + back * LENGTH
	var points := PackedVector2Array([
		tip,
		Vector2(tip.x + HEAD_WIDTH * 0.5, head_base),
		Vector2(tip.x + SHAFT_WIDTH * 0.5, head_base),
		Vector2(tip.x + SHAFT_WIDTH * 0.5, tail),
		Vector2(tip.x - SHAFT_WIDTH * 0.5, tail),
		Vector2(tip.x - SHAFT_WIDTH * 0.5, head_base),
		Vector2(tip.x - HEAD_WIDTH * 0.5, head_base),
	])
	_canvas.draw_colored_polygon(points, FILL)
	var outline := points.duplicate()
	outline.append(points[0])
	_canvas.draw_polyline(outline, OUTLINE, 3.0, true)
