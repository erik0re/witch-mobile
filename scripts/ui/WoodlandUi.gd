class_name WoodlandUi
extends RefCounted
## Shared woodland UI textures + StyleBox helpers (cropped from 91×192 sheets).

const PATH_BRANCHES := "res://assets/ui/branches_panel_fullscreen.png"
const PATH_ARROW_SIGN := "res://assets/ui/arrow_sign.png"
const PATH_SIGNPOST := "res://assets/ui/signpost.png"
const PATH_WOOD_SMALL := "res://assets/ui/wood_textbox_small.png"
const PATH_PAPER_SMALL := "res://assets/ui/paper_textbox_small.png"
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


static func branches_texture() -> Texture2D:
	## Keep full sheet so cream inset ratios stay aligned with stretch.
	return load(PATH_BRANCHES) as Texture2D


static func arrow_sign_texture() -> Texture2D:
	return content_atlas(PATH_ARROW_SIGN)


static func signpost_texture() -> Texture2D:
	return content_atlas(PATH_SIGNPOST)


static func wood_textbox_small() -> Texture2D:
	return content_atlas(PATH_WOOD_SMALL)


static func paper_textbox_small() -> Texture2D:
	return content_atlas(PATH_PAPER_SMALL)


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


static func branches_cream_margins(panel_width: float, panel_height: float) -> Vector4:
	var w := panel_width if panel_width >= 1.0 else 320.0
	var h := panel_height if panel_height >= 1.0 else 520.0
	var sx := w / BRANCHES_TEX_W
	var sy := h / BRANCHES_TEX_H
	return Vector4(
		BRANCHES_CREAM_L * sx + 2.0,
		BRANCHES_CREAM_T * sy + 2.0,
		BRANCHES_CREAM_R * sx + 2.0,
		BRANCHES_CREAM_B * sy + 2.0
	)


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
