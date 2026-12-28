class_name MenuFrameBackground
extends Control

## Draws the wood menu frame scaled to this control's width (proportional).
## If taller than the scaled art: top half + cream/side middle + bottom half.
## NINE_SLICE keeps corners (and branch leaves) fixed; only the middle stretches.

const CREAM_FILL := Color(0.9608, 0.9608, 0.8706, 1.0)
## Widest cream span in menu_panel.png (70×64 source).
const CREAM_SRC_LEFT := 9.0
const CREAM_SRC_WIDTH := 55.0
const CREAM_SRC_RIGHT := 6.0

enum DrawMode { MENU_PANEL, STRETCH, NINE_SLICE }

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

## Source-pixel 9-slice margins (left, top, right, bottom).
var nine_slice_margins := Vector4(8, 8, 8, 8):
	set(value):
		nine_slice_margins = value
		queue_redraw()

## Nearest integer scale applied to source patches before they fill this control.
var nine_slice_scale := 1:
	set(value):
		nine_slice_scale = maxi(1, value)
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
	if draw_mode == DrawMode.NINE_SLICE:
		_draw_nine_slice(frame_texture, size, nine_slice_margins, nine_slice_scale, tint)
		return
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


func _draw_nine_slice(
	tex: Texture2D,
	dest: Vector2,
	src_m: Vector4,
	pixel_scale: int,
	tint: Color,
) -> void:
	var tex_w := float(tex.get_width())
	var tex_h := float(tex.get_height())
	var sl := clampf(src_m.x, 0.0, tex_w)
	var st := clampf(src_m.y, 0.0, tex_h)
	var sr := clampf(src_m.z, 0.0, tex_w - sl)
	var sb := clampf(src_m.w, 0.0, tex_h - st)
	var sc := float(maxi(1, pixel_scale))
	var dl := sl * sc
	var dt := st * sc
	var dr := sr * sc
	var db := sb * sc
	if dest.x < dl + dr and (dl + dr) > 0.0:
		var fx := dest.x / (dl + dr)
		dl *= fx
		dr *= fx
	if dest.y < dt + db and (dt + db) > 0.0:
		var fy := dest.y / (dt + db)
		dt *= fy
		db *= fy
	var mid_src_w := maxf(tex_w - sl - sr, 0.0)
	var mid_src_h := maxf(tex_h - st - sb, 0.0)
	var mid_dst_w := maxf(dest.x - dl - dr, 0.0)
	var mid_dst_h := maxf(dest.y - dt - db, 0.0)
	var src_x := [0.0, sl, tex_w - sr]
	var src_y := [0.0, st, tex_h - sb]
	var src_w := [sl, mid_src_w, sr]
	var src_h := [st, mid_src_h, sb]
	var dst_x := [0.0, dl, dest.x - dr]
	var dst_y := [0.0, dt, dest.y - db]
	var dst_w := [dl, mid_dst_w, dr]
	var dst_h := [dt, mid_dst_h, db]
	for row in range(3):
		for col in range(3):
			if src_w[col] < 0.5 or src_h[row] < 0.5 or dst_w[col] < 0.5 or dst_h[row] < 0.5:
				continue
			draw_texture_rect_region(
				tex,
				Rect2(dst_x[col], dst_y[row], dst_w[col], dst_h[row]),
				Rect2(src_x[col], src_y[row], src_w[col], src_h[row]),
				tint
			)
