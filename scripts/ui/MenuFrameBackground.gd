class_name MenuFrameBackground
extends Control

## Draws the wood menu frame scaled to this control's width (proportional).
## If taller than the scaled art: top half + cream/side middle + bottom half.
## STRETCH mode fills the control (used for branches cream bg + branch border layers).

const CREAM_FILL := Color(0.9608, 0.9608, 0.8706, 1.0)
## Widest cream span in menu_panel.png (70×64 source).
const CREAM_SRC_LEFT := 9.0
const CREAM_SRC_WIDTH := 55.0
const CREAM_SRC_RIGHT := 6.0

enum DrawMode { MENU_PANEL, STRETCH }

var frame_texture: Texture2D:
	set(value):
		frame_texture = value
		queue_redraw()

var completed_tint := false:
	set(value):
		completed_tint = value
		queue_redraw()

var draw_mode: DrawMode = DrawMode.MENU_PANEL:
	set(value):
		draw_mode = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	## PanelContainer parents assign size directly — anchors are ignored there.
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	if frame_texture == null:
		return
	var tex_w := float(frame_texture.get_width())
	var tex_h := float(frame_texture.get_height())
	if tex_w < 1.0 or tex_h < 1.0 or size.x < 1.0 or size.y < 1.0:
		return

	var tint := Color(0.9, 1.0, 0.88, 1.0) if completed_tint else Color.WHITE
	if draw_mode == DrawMode.STRETCH:
		draw_texture_rect(frame_texture, Rect2(Vector2.ZERO, size), false, tint)
		return

	## Fit to width, keep aspect (never squash axes independently).
	var fit_scale := size.x / tex_w
	var scaled_full_h := tex_h * fit_scale

	if size.y <= scaled_full_h + 0.5:
		## Short panel: stretch the frame to the full control (never float a centered stamp).
		draw_texture_rect(
			frame_texture,
			Rect2(0.0, 0.0, size.x, size.y),
			false,
			tint
		)
		return

	## Tall panel: top half of art, cream + side wood middle, bottom half of art.
	var half_src_h := tex_h * 0.5
	var half_dst_h := half_src_h * fit_scale
	draw_texture_rect_region(
		frame_texture,
		Rect2(0.0, 0.0, size.x, half_dst_h),
		Rect2(0.0, 0.0, tex_w, half_src_h),
		tint
	)
	var mid_h := size.y - half_dst_h * 2.0
	if mid_h > 0.0:
		var cream := CREAM_FILL
		if completed_tint:
			cream = cream.lerp(Color(0.9, 1.0, 0.88, 1.0), 0.35)
		var cream_x := CREAM_SRC_LEFT * fit_scale
		var cream_w := CREAM_SRC_WIDTH * fit_scale
		draw_rect(Rect2(cream_x, half_dst_h, cream_w, mid_h), cream)
		## Stretch a mid-row slice of the side wood so the frame runs the full height.
		var src_mid_y := maxf(half_src_h - 2.0, 0.0)
		var left_w := CREAM_SRC_LEFT * fit_scale
		var right_w := CREAM_SRC_RIGHT * fit_scale
		draw_texture_rect_region(
			frame_texture,
			Rect2(0.0, half_dst_h, left_w, mid_h),
			Rect2(0.0, src_mid_y, CREAM_SRC_LEFT, 2.0),
			tint
		)
		draw_texture_rect_region(
			frame_texture,
			Rect2(size.x - right_w, half_dst_h, right_w, mid_h),
			Rect2(tex_w - CREAM_SRC_RIGHT, src_mid_y, CREAM_SRC_RIGHT, 2.0),
			tint
		)
	draw_texture_rect_region(
		frame_texture,
		Rect2(0.0, size.y - half_dst_h, size.x, half_dst_h),
		Rect2(0.0, half_src_h, tex_w, half_src_h),
		tint
	)
