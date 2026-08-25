class_name WoodlandUi
extends RefCounted
## Shared woodland UI textures + StyleBox helpers (cropped from 91×192 sheets).

const PATH_BRANCHES_BG := "res://assets/ui/branches_panel_bg.png"
const PATH_BRANCHES_BORDER := "res://assets/ui/branches_panel_border.png"
const PATH_ARROW_SIGN := "res://assets/ui/arrow_sign.png"
const PATH_SIGNPOST := "res://assets/ui/signpost.png"
const PATH_WOOD_SMALL := "res://assets/ui/wood_textbox_small.png"
const PATH_WOOD_MEDIUM := "res://assets/ui/wood_textbox_medium.png"
const PATH_WOOD_LARGE := "res://assets/ui/wood_textbox_large.png"
const PATH_PAPER_SMALL := "res://assets/ui/paper_textbox_small.png"
const PATH_PAPER_MEDIUM := "res://assets/ui/paper_textbox_medium.png"
const PATH_PAPER_LARGE := "res://assets/ui/paper_textbox_large.png"
const PATH_CHECK_BOX := "res://assets/ui/check_paper_box.png"
const PATH_CHECKMARK := "res://assets/ui/checkmark.png"
const PATH_COUNTER_4 := "res://assets/ui/point_counter_4slot.png"
const PATH_COUNTER_7 := "res://assets/ui/point_counter_7slot.png"

## Full-sheet cream hole for branches_panel_fullscreen.png (91×192).
const BRANCHES_TEX_W := 91.0
const BRANCHES_TEX_H := 192.0
const BRANCHES_CREAM_L := 8.0
const BRANCHES_CREAM_T := 9.0
const BRANCHES_CREAM_R := 7.0
const BRANCHES_CREAM_B := 9.0
## 9-slice on the branch border: corners keep the joins + leaf twigs.
const BRANCHES_SLICE_L := 20.0
const BRANCHES_SLICE_T := 48.0
const BRANCHES_SLICE_R := 20.0
const BRANCHES_SLICE_B := 62.0
## Tighter 9-slice for the cream paper fill (deckled outline only).
const BRANCHES_BG_SLICE_L := 8.0
const BRANCHES_BG_SLICE_T := 9.0
const BRANCHES_BG_SLICE_R := 8.0
const BRANCHES_BG_SLICE_B := 10.0

## Cream hole on cropped paper_textbox_* atlases (dark frame is 4px all around).
const PAPER_CREAM_L := 4.0
const PAPER_CREAM_T := 4.0
const PAPER_CREAM_R := 4.0
const PAPER_CREAM_B := 4.0
const PAPER_CREAM_PAD := 2.0
## Draw paper frames at 2× so the border still reads after 9-slice (cream center stretches).
const PAPER_DRAW_SCALE := 2.0
## Wood button/textbox rim used for 9-slice (source px on cropped atlas).
const WOOD_SLICE := 3.0
const WOOD_CONTENT_PAD := 2.0
const WOOD_DRAW_SCALE := 3

static var _atlas_cache: Dictionary = {}
static var _checked_box: Texture2D
static var _scaled_cache: Dictionary = {}


static func content_atlas(path: String) -> Texture2D:
	if _atlas_cache.has(path):
		return _atlas_cache[path] as Texture2D
	var tex := load(path) as Texture2D
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null:
		_atlas_cache[path] = tex
		return tex
	var used := img.get_used_rect()
	if used.size.x < 1 or used.size.y < 1:
		_atlas_cache[path] = tex
		return tex
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(used)
	atlas.filter_clip = true
	_atlas_cache[path] = atlas
	return atlas


static func branches_bg_texture() -> Texture2D:
	## Cream fill behind content.
	return load(PATH_BRANCHES_BG) as Texture2D


static func branches_border_texture() -> Texture2D:
	## Branch frame drawn above content so UI can tuck under the vines.
	return load(PATH_BRANCHES_BORDER) as Texture2D


static func arrow_sign_texture() -> Texture2D:
	return content_atlas(PATH_ARROW_SIGN)


static func signpost_texture() -> Texture2D:
	return content_atlas(PATH_SIGNPOST)


static func wood_textbox_small() -> Texture2D:
	return content_atlas(PATH_WOOD_SMALL)


static func wood_textbox_medium() -> Texture2D:
	return content_atlas(PATH_WOOD_MEDIUM)


static func wood_textbox_large() -> Texture2D:
	return content_atlas(PATH_WOOD_LARGE)


static func paper_textbox_small() -> Texture2D:
	return content_atlas(PATH_PAPER_SMALL)


static func paper_textbox_medium() -> Texture2D:
	return content_atlas(PATH_PAPER_MEDIUM)


static func paper_textbox_large() -> Texture2D:
	return content_atlas(PATH_PAPER_LARGE)


static func check_box_texture() -> Texture2D:
	return content_atlas(PATH_CHECK_BOX)


static func checkmark_texture() -> Texture2D:
	return content_atlas(PATH_CHECKMARK)


static func counter_4_texture() -> Texture2D:
	return content_atlas(PATH_COUNTER_4)


static func counter_7_texture() -> Texture2D:
	return content_atlas(PATH_COUNTER_7)


static func checked_paper_box_texture() -> Texture2D:
	if _checked_box != null:
		return _checked_box
	var box := check_box_texture()
	var mark := checkmark_texture()
	if box == null:
		return null
	var box_img := box.get_image()
	if box_img == null:
		_checked_box = box
		return _checked_box
	box_img = box_img.duplicate()
	if mark != null:
		var mark_img := mark.get_image()
		if mark_img != null:
			var ox := int((box_img.get_width() - mark_img.get_width()) * 0.5)
			var oy := int((box_img.get_height() - mark_img.get_height()) * 0.5)
			box_img.blend_rect(mark_img, Rect2i(Vector2i.ZERO, mark_img.get_size()), Vector2i(ox, oy))
	_checked_box = ImageTexture.create_from_image(box_img)
	return _checked_box


static func _scale_texture(tex: Texture2D, factor: int) -> Texture2D:
	if tex == null or factor <= 1:
		return tex
	var key := "%s@%d" % [str(tex.get_rid()), factor]
	if _scaled_cache.has(key):
		return _scaled_cache[key] as Texture2D
	var img := tex.get_image()
	if img == null:
		return tex
	img = img.duplicate()
	img.resize(img.get_width() * factor, img.get_height() * factor, Image.INTERPOLATE_NEAREST)
	var scaled := ImageTexture.create_from_image(img)
	_scaled_cache[key] = scaled
	return scaled


static func check_box_texture_scaled(factor: int = 2) -> Texture2D:
	return _scale_texture(check_box_texture(), factor)


static func checked_paper_box_texture_scaled(factor: int = 2) -> Texture2D:
	return _scale_texture(checked_paper_box_texture(), factor)


static func texture_style(
	tex: Texture2D,
	content_margin: Vector4 = Vector4(10, 4, 10, 4),
	modulate: Color = Color.WHITE,
) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = tex
	style.modulate_color = modulate
	style.content_margin_left = content_margin.x
	style.content_margin_top = content_margin.y
	style.content_margin_right = content_margin.z
	style.content_margin_bottom = content_margin.w
	return style


static func paper_content_margins(extra_right: float = 0.0, extra_pad: float = 0.0) -> Vector4:
	## Screen-pixel insets into the cream hole (matches 9-slice frame * PAPER_DRAW_SCALE).
	var pad := PAPER_CREAM_PAD + extra_pad
	var inset_l := PAPER_CREAM_L * PAPER_DRAW_SCALE + pad
	var inset_t := PAPER_CREAM_T * PAPER_DRAW_SCALE + pad
	var inset_r := PAPER_CREAM_R * PAPER_DRAW_SCALE + pad + extra_right
	var inset_b := PAPER_CREAM_B * PAPER_DRAW_SCALE + pad
	return Vector4(inset_l, inset_t, inset_r, inset_b)


static func paper_textbox_style(
	tex: Texture2D,
	extra_right: float = 0.0,
	modulate: Color = Color.WHITE,
	extra_pad: float = 0.0,
) -> StyleBoxTexture:
	## 9-slice keeps the dark frame fixed; only the cream middle stretches with the control.
	## StyleBoxTexture has no texture_scale — nearest-neighbor upscale the atlas instead.
	var scale_i := maxi(1, int(round(PAPER_DRAW_SCALE)))
	var draw_tex := _scale_texture(tex, scale_i)
	var frame_l := PAPER_CREAM_L * float(scale_i)
	var frame_t := PAPER_CREAM_T * float(scale_i)
	var frame_r := PAPER_CREAM_R * float(scale_i)
	var frame_b := PAPER_CREAM_B * float(scale_i)
	var style := StyleBoxTexture.new()
	style.texture = draw_tex
	style.modulate_color = modulate
	style.texture_margin_left = frame_l
	style.texture_margin_top = frame_t
	style.texture_margin_right = frame_r
	style.texture_margin_bottom = frame_b
	var margins := paper_content_margins(extra_right, extra_pad)
	style.content_margin_left = margins.x
	style.content_margin_top = margins.y
	style.content_margin_right = margins.z
	style.content_margin_bottom = margins.w
	return style


static func wood_textbox_style(
	tex: Texture2D,
	draw_scale: int = WOOD_DRAW_SCALE,
	content_pad: float = WOOD_CONTENT_PAD,
	modulate: Color = Color.WHITE,
) -> StyleBoxTexture:
	## Proportionally nearest-neighbor scaled wood box with 9-slice rim.
	var scale_i := maxi(1, draw_scale)
	var draw_tex := _scale_texture(tex, scale_i)
	var frame := WOOD_SLICE * float(scale_i)
	var inset := frame + content_pad
	var style := StyleBoxTexture.new()
	style.texture = draw_tex
	style.modulate_color = modulate
	style.texture_margin_left = frame
	style.texture_margin_top = frame
	style.texture_margin_right = frame
	style.texture_margin_bottom = frame
	style.content_margin_left = inset
	## Mild top/bottom bias so chip text optically centers with Poco metrics.
	style.content_margin_top = maxf(0.0, inset - 1.0)
	style.content_margin_right = inset
	style.content_margin_bottom = inset + 1.0
	return style


static func branches_draw_scale(panel_width: float, panel_height: float) -> int:
	## Nearest integer scale from panel width (art is a phone-tall 91×192 sheet),
	## clamped so 9-slice corners still fit.
	var w := panel_width if panel_width >= 1.0 else 320.0
	var h := panel_height if panel_height >= 1.0 else 520.0
	var s := maxi(1, int(round(w / BRANCHES_TEX_W)))
	var min_h := (BRANCHES_SLICE_T + BRANCHES_SLICE_B) * float(s)
	if min_h > h:
		s = maxi(1, int(floor(h / (BRANCHES_SLICE_T + BRANCHES_SLICE_B))))
	var min_w := (BRANCHES_SLICE_L + BRANCHES_SLICE_R) * float(s)
	if min_w > w:
		s = maxi(1, int(floor(w / (BRANCHES_SLICE_L + BRANCHES_SLICE_R))))
	return maxi(1, s)


static func branches_cream_margins(panel_width: float, panel_height: float) -> Vector4:
	var s := float(branches_draw_scale(panel_width, panel_height))
	return Vector4(
		BRANCHES_CREAM_L * s + 2.0,
		BRANCHES_CREAM_T * s + 2.0,
		BRANCHES_CREAM_R * s + 2.0,
		BRANCHES_CREAM_B * s + 2.0
	)


static func branches_border_slice() -> Vector4:
	return Vector4(BRANCHES_SLICE_L, BRANCHES_SLICE_T, BRANCHES_SLICE_R, BRANCHES_SLICE_B)


static func branches_bg_slice() -> Vector4:
	return Vector4(BRANCHES_BG_SLICE_L, BRANCHES_BG_SLICE_T, BRANCHES_BG_SLICE_R, BRANCHES_BG_SLICE_B)


static func make_slot_counter(scale: float = 2.5) -> SlotCounter:
	var counter := SlotCounter.new()
	counter.display_scale = scale
	return counter


static func signpost_display_size(display_scale: float = 2.0) -> Vector2:
	var tex := signpost_texture()
	var tex_size := tex.get_size() if tex != null else Vector2(22, 18)
	return tex_size * display_scale


static func make_signpost_marker(meters: int, display_scale: float = 2.0) -> Node2D:
	var root := Node2D.new()
	## Keep behind actors (witch/wolf sit above the overlay).
	root.z_index = 0
	var tex := signpost_texture()
	var size := signpost_display_size(display_scale)
	var sprite := Sprite2D.new()
	sprite.texture = tex
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(display_scale, display_scale)
	root.add_child(sprite)
	var label := Label.new()
	label.text = "%d" % meters
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", maxi(8, int(8.0 * display_scale * 0.55)))
	label.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	label.add_theme_color_override("font_outline_color", Color(0.18, 0.12, 0.08, 0.75))
	label.add_theme_constant_override("outline_size", 1)
	label.position = Vector2(0.0, size.y * 0.02)
	label.size = Vector2(size.x, size.y * 0.52)
	root.add_child(label)
	root.set_meta("sign_size", size)
	return root


static func signpost_marker_size(marker: Node2D) -> Vector2:
	if marker != null and marker.has_meta("sign_size"):
		return marker.get_meta("sign_size") as Vector2
	return signpost_display_size(2.0)
