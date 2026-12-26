class_name PickupPopup
extends RefCounted
## "Item Name +1" text that appears where an item was picked up, drifts up a
## little, and fades out.

const FONT_SIZE := 20
const OUTLINE_SIZE := 8
const OUTLINE_COLOR := Color8(51, 47, 6)
const HOLD_SEC := 1.0
const FADE_SEC := 0.4
const RISE_PX := 24.0
## Extra popups at the same spot (e.g. a bonus seed) stack this far above.
const STACK_PX := 22.0


## Shows "<item name> +<amount>" centered on `center` (in `parent`'s local px).
## `stack` lifts it above earlier popups for the same pickup.
static func spawn(parent: Control, item_id: String, center: Vector2, amount: int = 1, stack: int = 0, z: int = 40) -> void:
	spawn_text(parent, "%s +%d" % [ItemCatalog.get_display_name(item_id), amount], center, stack, z)


## Same rise-and-fade popup with arbitrary text (e.g. "Sold! +100g").
static func spawn_text(parent: Control, text: String, center: Vector2, stack: int = 0, z: int = 40) -> void:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ForestTopHud.style_cream_label(label)
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	## Thick dark outline so it reads over pale plots and grass.
	label.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	label.add_theme_constant_override("outline_size", OUTLINE_SIZE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.z_index = z
	parent.add_child(label)
	label.size = label.get_combined_minimum_size()
	label.position = center - label.size * 0.5 - Vector2(0.0, STACK_PX * stack)

	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - RISE_PX, HOLD_SEC + FADE_SEC)
	tween.tween_property(label, "modulate:a", 0.0, FADE_SEC).set_delay(HOLD_SEC)
	tween.chain().tween_callback(label.queue_free)
