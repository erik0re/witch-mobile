class_name PotionPipeCell
extends Control
## One pipe tile. Sources and sinks stay locked; play tiles rotate on click.

enum Kind { EMPTY, STRAIGHT, ELBOW, TEE, CROSS, SOURCE, SINK }
enum Fruit { NONE, BERRY, STAR, CORE }

const OPEN_N := 1
const OPEN_E := 2
const OPEN_S := 4
const OPEN_W := 8

const C_NONE := 0
const C_RED := 1
const C_YELLOW := 2
const C_BLUE := 4
const C_ORANGE := C_RED | C_YELLOW
const C_PURPLE := C_RED | C_BLUE
const C_GREEN := C_YELLOW | C_BLUE
const C_PINK := C_RED | C_YELLOW | C_BLUE

signal rotate_requested(cell: PotionPipeCell)

const PIPE_PX := 15
const FUNNEL_FRAME_SEC := 0.18
const LIQUID_LAYERS := 7

var grid_pos: Vector2i = Vector2i.ZERO
var kind: Kind = Kind.EMPTY
var rotation_steps: int = 0
var color_mask: int = C_NONE
var fruit: Fruit = Fruit.NONE
var bottle_color: int = C_NONE
var locked := false
var style_index: int = 0
var liquid_lo: int = 0
var liquid_hi: int = -1
var _funnel_frame: int = 0
var _funnel_dir: int = 1
var _funnel_t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func configure(pos: Vector2i, new_kind: Kind, rot: int = 0) -> void:
	grid_pos = pos
	kind = new_kind
	rotation_steps = posmod(rot, 4)
	locked = kind == Kind.SOURCE or kind == Kind.SINK or kind == Kind.EMPTY
	if kind != Kind.SINK:
		bottle_color = C_NONE
	style_index = randi() % maxi(1, PotionPipeArt.style_count(kind))
	snap_liquid_empty()
	if kind == Kind.SOURCE:
		snap_liquid_full()
	set_process(kind == Kind.SOURCE)
	queue_redraw()


func set_flow_color(mask: int) -> void:
	if color_mask == mask:
		return
	color_mask = mask
	queue_redraw()


func set_bottle(mask: int) -> void:
	bottle_color = mask
	queue_redraw()


func clear_bottle() -> void:
	bottle_color = C_NONE
	queue_redraw()


func rotate_clockwise() -> void:
	if locked or kind == Kind.EMPTY:
		return
	rotation_steps = (rotation_steps + 1) % 4
	queue_redraw()


func has_liquid() -> bool:
	return liquid_hi >= liquid_lo and liquid_hi >= 0


func is_liquid_full() -> bool:
	if kind == Kind.SOURCE:
		return has_liquid()
	return liquid_lo == 0 and liquid_hi >= LIQUID_LAYERS - 1


func snap_liquid_empty() -> void:
	liquid_lo = 0
	liquid_hi = -1
	queue_redraw()


func snap_liquid_full() -> void:
	liquid_lo = 0
	liquid_hi = 0 if kind == Kind.SOURCE else LIQUID_LAYERS - 1
	queue_redraw()


func add_liquid_layer() -> bool:
	if kind == Kind.SOURCE:
		snap_liquid_full()
		return true
	## A cancelled drain leaves liquid_lo > 0. Put those layers back first so
	## fill can actually reach is_liquid_full() instead of spinning on a half stack.
	if not has_liquid():
		liquid_lo = 0
		liquid_hi = 0
	elif liquid_lo > 0:
		liquid_lo -= 1
	elif liquid_hi < LIQUID_LAYERS - 1:
		liquid_hi += 1
	queue_redraw()
	return is_liquid_full()


func peel_liquid_layer() -> bool:
	if kind == Kind.SOURCE:
		snap_liquid_empty()
		return true
	if not has_liquid():
		return true
	liquid_lo += 1
	if liquid_lo > liquid_hi:
		snap_liquid_empty()
		return true
	queue_redraw()
	return false


func _process(delta: float) -> void:
	if kind != Kind.SOURCE:
		return
	_funnel_t += delta
	if _funnel_t < FUNNEL_FRAME_SEC:
		return
	_funnel_t = 0.0
	_funnel_frame += _funnel_dir
	if _funnel_frame >= 2:
		_funnel_frame = 2
		_funnel_dir = -1
	elif _funnel_frame <= 0:
		_funnel_frame = 0
		_funnel_dir = 1
	queue_redraw()


func openings() -> int:
	return openings_for(kind, rotation_steps)


static func openings_for(pipe_kind: Kind, rot: int) -> int:
	var steps := posmod(rot, 4)
	match pipe_kind:
		Kind.STRAIGHT:
			return OPEN_E | OPEN_W if steps % 2 == 0 else OPEN_N | OPEN_S
		Kind.ELBOW:
			match steps:
				0:
					return OPEN_N | OPEN_E
				1:
					return OPEN_E | OPEN_S
				2:
					return OPEN_S | OPEN_W
				_:
					return OPEN_W | OPEN_N
		Kind.TEE:
			match steps:
				0:
					return OPEN_E | OPEN_S | OPEN_W
				1:
					return OPEN_N | OPEN_S | OPEN_W
				2:
					return OPEN_N | OPEN_E | OPEN_W
				_:
					return OPEN_N | OPEN_E | OPEN_S
		Kind.CROSS:
			return OPEN_N | OPEN_E | OPEN_S | OPEN_W
		Kind.SOURCE:
			return OPEN_S
		Kind.SINK:
			return OPEN_N
		_:
			return 0


static func kind_can_open(pipe_kind: Kind, need_mask: int) -> bool:
	for rot in range(4):
		if (openings_for(pipe_kind, rot) & need_mask) == need_mask:
			return true
	return false


static func color_for_mask(mask: int) -> Color:
	match mask:
		C_RED:
			return Color(0.82, 0.18, 0.2)
		C_YELLOW:
			return Color(0.98, 0.9, 0.12)
		C_BLUE:
			return Color(0.22, 0.42, 0.86)
		C_ORANGE:
			return Color(0.92, 0.46, 0.1)
		C_PURPLE:
			return Color(0.62, 0.28, 0.78)
		C_GREEN:
			return Color(0.22, 0.68, 0.32)
		C_PINK:
			return Color(0.92, 0.42, 0.68)
		_:
			return Color(0.86, 0.84, 0.8)


func opens(dir_bit: int) -> bool:
	return (openings() & dir_bit) != 0


func is_playable() -> bool:
	return kind == Kind.STRAIGHT or kind == Kind.ELBOW or kind == Kind.TEE or kind == Kind.CROSS


func _gui_input(event: InputEvent) -> void:
	if locked or not is_playable():
		return
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
			rotate_requested.emit(self)
			accept_event()
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			rotate_requested.emit(self)
			accept_event()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if rect.size.x < 4.0 or rect.size.y < 4.0:
		return
	if kind == Kind.EMPTY:
		return
	var ink := _draw_ink()
	var thick := minf(rect.size.x, rect.size.y) * 0.28
	var center := rect.get_center()
	if kind == Kind.SOURCE:
		_draw_funnel(center, minf(size.x, size.y), color_for_mask(color_mask))
		return
	if kind == Kind.SINK:
		draw_fitting(self, center, minf(size.x, size.y), Kind.STRAIGHT, 1, ink, style_index, liquid_lo, liquid_hi)
		return
	draw_fitting(self, center, minf(size.x, size.y), kind, rotation_steps, ink, style_index, liquid_lo, liquid_hi)
	_draw_fruit(center, thick)


func _draw_ink() -> Color:
	if color_mask != C_NONE:
		return color_for_mask(color_mask)
	if kind == Kind.SINK and bottle_color != C_NONE:
		var tint := color_for_mask(bottle_color)
		tint.a = 0.7
		return tint
	if kind == Kind.SOURCE:
		return color_for_mask(color_mask)
	return Color(1, 1, 1)


static func draw_fitting(
	ci: CanvasItem,
	center: Vector2,
	tile: float,
	pipe_kind: Kind,
	rot: int,
	ink: Color,
	style: int = 0,
	lo: int = 0,
	hi: int = LIQUID_LAYERS - 1,
) -> void:
	if ci == null or tile < 2.0:
		return
	var half := tile * 0.5
	var dest := Rect2(-half, -half, tile, tile)
	var region := PotionPipeArt.tile_region(int(pipe_kind), style)
	var steps := _art_rotation_steps(pipe_kind, rot)
	ci.draw_set_transform_matrix(Transform2D(float(steps) * 0.5 * PI, center))
	if hi >= lo and hi >= 0 and ink.a > 0.04 and (ink.r < 0.95 or ink.g < 0.95 or ink.b < 0.95):
		for layer in range(lo, hi + 1):
			var liq := PotionPipeArt.liquid(int(pipe_kind), style, layer)
			if liq != null:
				ci.draw_texture_rect_region(liq, dest, region, ink)
	var tex := PotionPipeArt.glass(int(pipe_kind), style)
	if tex != null:
		ci.draw_texture_rect_region(tex, dest, region, Color.WHITE)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _art_rotation_steps(pipe_kind: Kind, rot: int) -> int:
	## PNG orientations: straight = N/S, elbow = N/W, tee = N/S/E, cross = all.
	var steps := posmod(rot, 4)
	match pipe_kind:
		Kind.STRAIGHT, Kind.SINK:
			return 0 if steps % 2 == 1 else 1
		Kind.ELBOW, Kind.TEE:
			return posmod(steps + 1, 4)
		_:
			return 0


func _draw_funnel(center: Vector2, tile: float, ink: Color) -> void:
	if tile < 4.0:
		return
	var dest := Rect2(center.x - tile * 0.5, center.y - tile * 0.5, tile, tile)
	if has_liquid() and ink.a > 0.04:
		var liq := PotionPipeArt.funnel_liquid(_funnel_frame)
		if liq != null:
			draw_texture_rect_region(liq, dest, PotionPipeArt.FUNNEL_REGION, ink)
	var glass := PotionPipeArt.funnel_glass(_funnel_frame)
	if glass != null:
		draw_texture_rect_region(glass, dest, PotionPipeArt.FUNNEL_REGION, Color.WHITE)


func _draw_fruit(center: Vector2, thick: float) -> void:
	match fruit:
		Fruit.BERRY:
			draw_circle(center + Vector2(thick * 0.55, -thick * 0.4), thick * 0.28, Color(0.82, 0.22, 0.38))
		Fruit.STAR:
			draw_circle(center + Vector2(thick * 0.55, -thick * 0.4), thick * 0.3, Color(0.95, 0.78, 0.18))
		Fruit.CORE:
			draw_circle(center + Vector2(thick * 0.55, -thick * 0.4), thick * 0.26, Color(0.42, 0.32, 0.18))
		_:
			pass
