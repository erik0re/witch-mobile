class_name NpcSpeechBubble
extends Node2D
## Speech-bubble prompt above an NPC (or player emote). Uses the interior bubble art.

const BOB_PX := 0.35
const BOB_HZ := 0.75
const DEFAULT_ANCHOR_Y := -34.0

var _bubble: Sprite2D
var _content: Sprite2D
var _lifetime := -1.0
var _elapsed := 0.0


func _ready() -> void:
	## Stay in the character's local space (same as emote icons).
	z_index = 12
	z_as_relative = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_sprites()
	set_process(true)


func _ensure_sprites() -> void:
	if _bubble != null:
		return
	_bubble = Sprite2D.new()
	_bubble.name = "Bubble"
	_bubble.centered = true
	_bubble.z_as_relative = true
	_bubble.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bubble.texture = EmoteCatalog.bubble_texture()
	## Pixel bubble/emote scales (60% smaller than the prior 2.0 / 1.5 read size).
	_bubble.scale = Vector2(0.8, 0.8)
	## Tip faces left toward the character (art points right by default).
	_bubble.flip_h = true
	add_child(_bubble)
	_content = Sprite2D.new()
	_content.name = "Content"
	_content.centered = true
	_content.z_as_relative = true
	_content.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_content.position = Vector2(0.0, -0.8)
	_content.scale = Vector2(0.6, 0.6)
	_content.visible = false
	add_child(_content)
	set_anchor_y(DEFAULT_ANCHOR_Y)


func set_anchor_y(base_y: float) -> void:
	set_meta("base_y", base_y)
	position.y = base_y


func set_content_texture(tex: Texture2D) -> void:
	_ensure_sprites()
	_content.texture = tex
	_content.visible = tex != null


func clear_content() -> void:
	set_content_texture(null)


func show_emote(emote_id: String, duration_sec: float = 5.0) -> void:
	_ensure_sprites()
	set_content_texture(EmoteCatalog.icon(emote_id))
	visible = true
	_lifetime = duration_sec
	_elapsed = 0.0


func hit_rect_global() -> Rect2:
	_ensure_sprites()
	var half := Vector2(14.0, 12.0)
	return Rect2(global_position - half, half * 2.0)


func _process(delta: float) -> void:
	if not visible:
		return
	var base_y := float(get_meta("base_y", DEFAULT_ANCHOR_Y))
	var bob := sin(Time.get_ticks_msec() * 0.001 * TAU * BOB_HZ) * BOB_PX
	position = Vector2(position.x, base_y + bob)
	if _lifetime < 0.0:
		return
	_elapsed += delta
	if _elapsed >= _lifetime:
		visible = false
		clear_content()
		_lifetime = -1.0
