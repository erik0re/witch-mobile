class_name PickupPopup
extends RefCounted
## "Item Name +1" text that appears where an item was picked up, drifts up a
## little, and fades out. A label that would cross the screen edge wraps onto
## two lines, then moves inward if it still would be cut off.

const FONT_SIZE := 20
const OUTLINE_SIZE := 8
const OUTLINE_COLOR := Color8(51, 47, 6)
const HOLD_SEC := 1.0
const FADE_SEC := 0.4
const RISE_PX := 24.0
## Extra popups at the same spot (e.g. a bonus seed) stack this far above.
const STACK_PX := 22.0
const EDGE_PAD := 4.0
## Foraging and mining pickup labels cycle these pastels, with no outline.
const GAIN_COLORS: Array[Color] = [
	Color(1.0, 0.90, 0.47),
	Color(0.59, 0.78, 1.0),
	Color(1.0, 0.62, 0.62),
	Color(0.82, 0.68, 0.98),
]
static var _gain_color_i := 0


## Shows "<item name> +<amount>" centered on `center` (in `parent`'s local px).
## `stack` lifts it above earlier popups for the same pickup.
static func spawn(parent: Control, item_id: String, center: Vector2, amount: int = 1, stack: int = 0, z: int = 40) -> void:
	spawn_text(parent, "%s +%d" % [ItemCatalog.get_display_name(item_id), amount], center, stack, z)


## Same rise-and-fade popup with arbitrary text (e.g. "Sold! +100g").
static func spawn_text(parent: Control, text: String, center: Vector2, stack: int = 0, z: int = 40) -> void:
	_spawn_label(parent, text, center, stack, z, true, Color.TRANSPARENT)


## Foraging and mining gain text: no outline, next pastel in the cycle.
static func spawn_gain(parent: Control, item_id: String, center: Vector2, amount: int = 1, stack: int = 0, z: int = 40) -> void:
	spawn_gain_text(parent, "%s +%d" % [ItemCatalog.get_display_name(item_id), amount], center, stack, z)


## Same pastel cycle and no outline, with arbitrary text (shop "Sold! +100g").
static func spawn_gain_text(parent: Control, text: String, center: Vector2, stack: int = 0, z: int = 40) -> void:
	var color := GAIN_COLORS[_gain_color_i]
	_gain_color_i = (_gain_color_i + 1) % GAIN_COLORS.size()
	_spawn_label(parent, text, center, stack, z, false, color)


static func _spawn_label(
	parent: Control,
	text: String,
	center: Vector2,
	stack: int,
	z: int,
	outlined: bool,
	font_color: Color,
) -> void:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ForestTopHud.style_cream_label(label)
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	if font_color.a > 0.0:
		label.add_theme_color_override("font_color", font_color)
	var outline_px := 0.0
	if outlined:
		## Thick dark outline so it reads over pale plots and grass.
		label.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
		label.add_theme_constant_override("outline_size", OUTLINE_SIZE)
		outline_px = float(OUTLINE_SIZE)
	else:
		label.add_theme_constant_override("outline_size", 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.z_index = z
	parent.add_child(label)
	fit_on_screen(
		label,
		center - Vector2(0.0, STACK_PX * float(stack)),
		Vector2(0.0, -RISE_PX),
		outline_px,
	)

	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - RISE_PX, HOLD_SEC + FADE_SEC)
	tween.tween_property(label, "modulate:a", 0.0, FADE_SEC).set_delay(HOLD_SEC)
	tween.chain().tween_callback(label.queue_free)


## Places `label` on `center`. Stays one line unless that line would leave the
## screen. Then it wraps to two lines, and shifts inward if it still would clip.
## `travel` is how far the label moves while it is showing, in the label's own
## pixels, so that travel stays on screen too. `outline_px` is the drawn outline
## past the label rect.
static func fit_on_screen(
	label: Label,
	center: Vector2,
	travel: Vector2 = Vector2.ZERO,
	outline_px: float = 0.0,
) -> void:
	if label == null or label.get_viewport() == null:
		return
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.custom_minimum_size = Vector2.ZERO
	label.reset_size()
	label.size = label.get_combined_minimum_size()
	var pos := center - label.size * 0.5
	if _off_screen(label, pos, travel, outline_px):
		var wrapped := two_line_text(label)
		if wrapped != label.text:
			label.text = wrapped
			label.reset_size()
			label.size = label.get_combined_minimum_size()
			pos = center - label.size * 0.5
	label.position = _nudged(label, pos, travel, outline_px)


## Splits `label.text` onto two lines at the space that best balances the widths.
## Text with no space stays one line.
static func two_line_text(label: Label) -> String:
	var text := label.text.replace("\n", " ")
	var words := text.split(" ", false)
	if words.size() < 2:
		return text
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	if font == null:
		var mid := int(words.size() / 2.0)
		return " ".join(words.slice(0, mid)) + "\n" + " ".join(words.slice(mid))
	var best_at := 1
	var best_diff := INF
	for i in range(1, words.size()):
		var left := " ".join(words.slice(0, i))
		var right := " ".join(words.slice(i))
		var left_w := font.get_string_size(left, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var right_w := font.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var diff := absf(left_w - right_w)
		if diff < best_diff:
			best_diff = diff
			best_at = i
	return " ".join(words.slice(0, best_at)) + "\n" + " ".join(words.slice(best_at))


static func _off_screen(label: Label, pos: Vector2, travel: Vector2, outline_px: float) -> bool:
	var rect := _screen_rect(label, pos, travel, outline_px)
	var view := label.get_viewport().get_visible_rect()
	return (
		rect.position.x < view.position.x + EDGE_PAD
		or rect.position.y < view.position.y + EDGE_PAD
		or rect.end.x > view.end.x - EDGE_PAD
		or rect.end.y > view.end.y - EDGE_PAD
	)


static func _nudged(label: Label, pos: Vector2, travel: Vector2, outline_px: float) -> Vector2:
	var rect := _screen_rect(label, pos, travel, outline_px)
	var view := label.get_viewport().get_visible_rect()
	var shift := Vector2.ZERO
	if rect.position.x < view.position.x + EDGE_PAD:
		shift.x = view.position.x + EDGE_PAD - rect.position.x
	elif rect.end.x > view.end.x - EDGE_PAD:
		shift.x = view.end.x - EDGE_PAD - rect.end.x
	if rect.position.y < view.position.y + EDGE_PAD:
		shift.y = view.position.y + EDGE_PAD - rect.position.y
	elif rect.end.y > view.end.y - EDGE_PAD:
		shift.y = view.end.y - EDGE_PAD - rect.end.y
	if shift == Vector2.ZERO:
		label.position = pos
		return pos
	label.position = pos
	var local_shift := label.get_global_transform_with_canvas().affine_inverse().basis_xform(shift)
	return pos + local_shift


static func _screen_rect(label: Label, pos: Vector2, travel: Vector2, outline_px: float) -> Rect2:
	label.position = pos
	var xf := label.get_global_transform_with_canvas()
	var pad := Vector2(outline_px, outline_px)
	var start := Rect2(-pad, label.size + pad * 2.0)
	var finish := Rect2(travel - pad, label.size + pad * 2.0)
	var bounds := start.merge(finish)
	var corners := [
		xf * bounds.position,
		xf * Vector2(bounds.end.x, bounds.position.y),
		xf * bounds.end,
		xf * Vector2(bounds.position.x, bounds.end.y),
	]
	var min_p: Vector2 = corners[0]
	var max_p: Vector2 = corners[0]
	for corner in corners:
		min_p = min_p.min(corner)
		max_p = max_p.max(corner)
	return Rect2(min_p, max_p - min_p)
