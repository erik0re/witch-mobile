class_name DarkingSprite
extends Node2D
## Layered soot-blob: four body quartiles + two eyes, idle pulse / snail walk.

const CANVAS := 32
const FEET_Y := 26.0
const ORIGIN := Vector2(-16.0, -FEET_Y)

const QUAD_DIRS := {
	"bl": Vector2(-1.0, 1.0),
	"tl": Vector2(-1.0, -1.0),
	"br": Vector2(1.0, 1.0),
	"tr": Vector2(1.0, -1.0),
}

var _quads: Dictionary = {} ## name -> Sprite2D
var _eye_r: Sprite2D
var _eye_l: Sprite2D
var _phase := 0.0
var _moving := false
var _variant := 1
var _feet_shadow: GroundShadow2D


func setup(variant: int) -> void:
	_variant = clampi(variant, 1, 5)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_layers()
	_apply_textures()
	visible = true
	set_process(true)


func set_moving(moving: bool) -> void:
	_moving = moving
	_refresh_feet_shadow()


## Same feet oval CottagePet uses. Opt-in so cottage darkings, which already
## have a shadow on the pet node, do not draw a second one.
func enable_feet_shadow() -> void:
	_feet_shadow = GroundShadow2D.ensure_child(self, "FeetShadow")
	_refresh_feet_shadow()


func _refresh_feet_shadow() -> void:
	if _feet_shadow == null:
		return
	## Keep the oval on this darking's band so a parent floor cannot cover it.
	_feet_shadow.z_as_relative = true
	_feet_shadow.z_index = 0
	## Unscaled body width: this node's scale enlarges the oval with the darking.
	var size := GroundShadow2D.pet_size(20.0, _moving)
	var alpha := GroundShadow2D.walk_alpha() if _moving else GroundShadow2D.idle_alpha()
	_feet_shadow.apply_size(size, alpha, GroundShadow2D.PET_CONTACT_NUDGE_FRAC)


func set_body_tint(tint: Color) -> void:
	for spr in _quads.values():
		if spr is Sprite2D:
			(spr as Sprite2D).modulate = tint


func _ensure_layers() -> void:
	if not _quads.is_empty():
		return
	for key in ["bl", "br", "tl", "tr"]:
		var spr := Sprite2D.new()
		spr.name = "Quad_%s" % key
		spr.centered = false
		spr.position = ORIGIN
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(spr)
		_quads[key] = spr
	_eye_r = Sprite2D.new()
	_eye_r.name = "EyeR"
	_eye_r.centered = false
	_eye_r.position = ORIGIN
	_eye_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_eye_r)
	_eye_l = Sprite2D.new()
	_eye_l.name = "EyeL"
	_eye_l.centered = false
	_eye_l.position = ORIGIN
	_eye_l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_eye_l)


func _apply_textures() -> void:
	var layers: Dictionary = PetCatalog.darking_layer_paths(_variant)
	for key in _quads.keys():
		var spr: Sprite2D = _quads[key]
		spr.texture = PetCatalog.load_texture(str(layers.get(key, "")))
	if _eye_r != null:
		_eye_r.texture = PetCatalog.load_texture(str(layers.get("eye_r", "")))
	if _eye_l != null:
		_eye_l.texture = PetCatalog.load_texture(str(layers.get("eye_l", "")))


func _quad_stagger(key: String) -> float:
	match key:
		"bl":
			return 0.0
		"br":
			return 0.4
		"tl":
			return PI * 0.85
		"tr":
			return PI * 0.85 + 0.4
	return 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	var speed := 6.2 if _moving else 2.2
	_phase += delta * speed
	## Authored quad positions are already max spread — only squeeze inward.
	var amp := 1.7 if _moving else 0.75
	for key in QUAD_DIRS.keys():
		var spr: Sprite2D = _quads.get(key)
		if spr == null:
			continue
		var outward: Vector2 = (QUAD_DIRS[key] as Vector2).normalized()
		var stagger := _quad_stagger(str(key))
		## 0 = rest (furthest apart). 1 = most overlap toward the body center.
		var squeeze := 0.5 * (1.0 - cos(_phase + stagger))
		if _moving:
			var bunch := 0.5 * (1.0 - cos(_phase + stagger + 0.55))
			squeeze = clampf(squeeze * 0.7 + bunch * 0.6, 0.0, 1.0)
		spr.position = ORIGIN - outward * squeeze * amp
	var top_squeeze := 0.5 * (1.0 - cos(_phase + PI * 0.85))
	var look := Vector2(0.0, top_squeeze * amp * 0.28)
	if _eye_r != null:
		_eye_r.position = ORIGIN + look
	if _eye_l != null:
		_eye_l.position = ORIGIN + look
