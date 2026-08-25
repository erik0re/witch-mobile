extends SceneTree
## Bake face + scalp anchors for the layered human character.
##
## Idle / front walk: Y body-bob within the stride (no X slide from legs).
## Side walks: place idle head art using torso-center X (stable — legs don't
## pull it sideways) and skin-top Y (intentional vertical bob).
##
## Godot_v4.x.exe --headless --path . -s res://tools/bake_character_anchors_cli.gd

const CATALOG := preload("res://scripts/character/CharacterPartCatalog.gd")
const STORE_SCRIPT := preload("res://scripts/character/CharacterAnchorStore.gd")

const STATES: Array[Dictionary] = [
	{"pose": "front", "stride": "idle", "frames": 9},
	{"pose": "front", "stride": "front", "frames": 14},
	{"pose": "back", "stride": "idle", "frames": 9},
	{"pose": "back", "stride": "back", "frames": 14},
	{"pose": "se", "stride": "idle", "frames": 8},
	{"pose": "sw", "stride": "idle", "frames": 8},
	{"pose": "se", "stride": "side_r", "frames": 19},
	{"pose": "sw", "stride": "side_l", "frames": 19},
	## Wand wave reuses idle head art; bake per-body-frame face/scalp so eyes
	## and hair track the crown when mid-wave frames shift 1px.
	{"pose": "front", "stride": "wand_wave", "frames": 7},
	{"pose": "back", "stride": "wand_wave", "frames": 7},
	{"pose": "se", "stride": "wand_wave", "frames": 8},
	{"pose": "sw", "stride": "wand_wave", "frames": 8},
]

const BODY_TYPES: Array[String] = ["short"]
const HAIR_STYLE_INDICES: Array[int] = [0, 1, 2, 3]
## Top fraction of opaque body used as the stable torso landmark for side X.
const TORSO_HEIGHT_FRACTION := 0.5


func _init() -> void:
	call_deferred("_run")


func _content_center(texture: Texture2D) -> Vector2:
	var bounds: Vector4i = CATALOG.texture_content_bounds(texture)
	if bounds.z < bounds.x:
		return Vector2.INF
	return Vector2(
		float(bounds.x + bounds.z + 1) * 0.5,
		float(bounds.y + bounds.w + 1) * 0.5,
	)


## Bottom-center of opaque eye pixels — sits ~1px lower than midpoint.
func _eye_face_point(texture: Texture2D) -> Vector2:
	var bounds: Vector4i = CATALOG.texture_content_bounds(texture)
	if bounds.z < bounds.x:
		return Vector2.INF
	return Vector2(
		float(bounds.x + bounds.z + 1) * 0.5,
		float(bounds.w) + 0.5,
	)


func _skin_top(appearance: CharacterAppearance, pose: String, stride: String, frame: int) -> float:
	var tex: Texture2D = CATALOG.reference_texture_human(pose, stride, frame, appearance)
	if tex == null:
		return 0.0
	var bounds: Vector4i = CATALOG.texture_content_bounds(tex)
	if bounds.z < bounds.x:
		return 0.0
	return float(bounds.y)


## Center X of the upper body only — ignores swinging legs on side walks.
func _torso_center_x(
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
	frame: int,
) -> float:
	var tex: Texture2D = CATALOG.reference_texture_human(pose, stride, frame, appearance)
	if tex == null:
		return 0.0
	var img := tex.get_image()
	if img == null:
		return 0.0
	if img.get_format() != Image.FORMAT_RGBA8:
		img = img.duplicate()
		img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var min_y := h
	var max_y := -1
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.01:
				min_y = mini(min_y, y)
				max_y = maxi(max_y, y)
				break
	if max_y < min_y:
		return 0.0
	var cut := min_y + int(ceil(float(max_y - min_y + 1) * TORSO_HEIGHT_FRACTION))
	var min_x := w
	var max_x := -1
	for y in range(min_y, cut):
		for x in w:
			if img.get_pixel(x, y).a > 0.01:
				min_x = mini(min_x, x)
				max_x = maxi(max_x, x)
	if max_x < min_x:
		return 0.0
	return float(min_x + max_x + 1) * 0.5


## Center X of the crown (top opaque rows) — ignores a raised wand arm.
const CROWN_ROWS := 8


func _crown_center_x(
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
	frame: int,
) -> float:
	var tex: Texture2D = CATALOG.reference_texture_human(pose, stride, frame, appearance)
	if tex == null:
		return 0.0
	var img := tex.get_image()
	if img == null:
		return 0.0
	if img.get_format() != Image.FORMAT_RGBA8:
		img = img.duplicate()
		img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var top := -1
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.01:
				top = y
				break
		if top >= 0:
			break
	if top < 0:
		return 0.0
	var sum_x := 0.0
	var n := 0
	var y_end := mini(h, top + CROWN_ROWS)
	for y in range(top, y_end):
		for x in w:
			if img.get_pixel(x, y).a > 0.01:
				sum_x += float(x) + 0.5
				n += 1
	if n <= 0:
		return 0.0
	return sum_x / float(n)


func _is_side_walk(stride: String) -> bool:
	return (
		stride == "side_l"
		or stride == "side_r"
		or stride == "up_l"
		or stride == "up_r"
	)


func _is_wand_wave(stride: String) -> bool:
	return stride == CATALOG.ANIM_WAND_WAVE


## Foot-aligned world Y for a texture-space anchor (matches LayeredCharacterSprite).
func _anchor_world_y(
	appearance: CharacterAppearance,
	pose: String,
	stride: String,
	frame: int,
	anchor_y: float,
) -> float:
	var tex: Texture2D = CATALOG.reference_texture_human(pose, stride, frame, appearance)
	if tex == null:
		return anchor_y
	var h := float(tex.get_height())
	var pad := CATALOG.texture_bottom_pad(tex)
	return anchor_y - h + pad


func _run() -> void:
	## Preserve hand anchors if present (baked separately).
	var existing = STORE_SCRIPT.load_store()
	var store = STORE_SCRIPT.new()
	if existing != null:
		store.hand = existing.hand.duplicate()
	var face_baked := 0
	var scalp_baked := 0
	var skipped := 0
	CATALOG.use_face_anchors = false
	CATALOG.clear_texture_cache()
	for body: String in BODY_TYPES:
		var appearance := CharacterAppearance.from_dict({
			"art_style": "human",
			"body_type": body,
			"bangs": 0,
		})
		var root := CATALOG.asset_root(appearance)
		for state in STATES:
			var pose: String = state.pose
			var stride: String = state.stride
			var frames: int = int(state.frames)
			var wand_wave := _is_wand_wave(stride)
			if stride == "idle":
				frames = CATALOG.human_idle_frame_count(pose, appearance)
			elif wand_wave:
				frames = CATALOG.human_wand_wave_frame_count(pose)
			elif stride != "idle":
				frames = CATALOG.human_frame_count(
					CATALOG.ANIM_WALK, stride, pose, appearance
				)
			var head_side: String = CATALOG.human_head_sheet_side(pose, stride)
			var head_anim: String = CATALOG.human_head_anim(stride)
			var head_frame_count: int = CATALOG.human_frame_count(
				head_anim, stride, pose, appearance
			)
			var baseline_skin_top := _skin_top(appearance, pose, stride, 1)
			var baseline_eye_y := 0.0
			var baseline_eye_ready := false
			var side_walk := _is_side_walk(stride)
			var idle_torso_cx := _torso_center_x(appearance, pose, "idle", 1)
			var idle_crown_cx := _crown_center_x(appearance, pose, "idle", 1)
			var idle_skin_top := _skin_top(appearance, pose, "idle", 1)
			for frame in range(1, frames + 1):
				## Walks / wand wave pin head art to idle frame 1. Idle uses its own frame.
				var head_frame: int = 1
				if stride == "idle":
					head_frame = clampi(frame, 1, head_frame_count)
				var reg := Vector2.ZERO
				if wand_wave:
					## Crown X (not full torso — raised arm would bias it) + skin-top Y.
					reg = Vector2(
						_crown_center_x(appearance, pose, stride, frame) - idle_crown_cx,
						_skin_top(appearance, pose, stride, frame) - idle_skin_top,
					)
				elif side_walk:
					## X from stable torso; Y from skin bob — matches idle without leg sway.
					reg = Vector2(
						_torso_center_x(appearance, pose, stride, frame) - idle_torso_cx,
						_skin_top(appearance, pose, stride, frame) - idle_skin_top,
					)
				else:
					var body_bob := _skin_top(appearance, pose, stride, frame) - baseline_skin_top
					reg = Vector2(0.0, body_bob)
				## Side idle/walk: seed face/scalp from current eye/hair art centers only
				## (no legacy 1px lift / mirror nudge — those fought the new side faces).
				var side_view := pose == "se" or pose == "sw"
				## Face needs eyes; back views have none — still bake scalp from body bob.
				var eyes_path := "%s%s/%s/frame_%d/eyes_rest.png" % [
					root, head_side, head_anim, head_frame,
				]
				if ResourceLoader.exists(eyes_path):
					var eyes := load(eyes_path) as Texture2D
					## Side: opaque midpoint. Front: bottom-center (existing front contract).
					var face_base := (
						_content_center(eyes) if side_view else _eye_face_point(eyes)
					)
					if face_base.is_finite():
						if not baseline_eye_ready:
							baseline_eye_y = face_base.y
							baseline_eye_ready = true
						var face_reg := reg
						if not side_walk and not wand_wave:
							## Cancel eye-sheet bob so only body bob moves the face.
							var eye_bob := face_base.y - baseline_eye_y
							face_reg = Vector2(0.0, reg.y - eye_bob)
						var face: Vector2 = face_base + face_reg
						## SW eye sheets sit 1px out (left) and 1px low vs the new left face.
						if pose == "sw":
							face += Vector2(1.0, -1.0)
						## Sit eyes 1px higher on the head (all facings).
						face.y -= 1.0
						store.set_face_anchor(body, pose, stride, frame, face)
						face_baked += 1
						print(
							"  face %s %s/%s frame %d: base=%s reg=%s -> %s"
							% [body, pose, stride, frame, face_base, face_reg, face]
						)
					else:
						print("  skip face %s %s/%s frame %d (empty art)" % [body, pose, stride, frame])
						skipped += 1
				else:
					print("  skip face %s %s/%s frame %d (no eyes)" % [body, pose, stride, frame])
				for bangs_index in HAIR_STYLE_INDICES:
					appearance.bangs_index = bangs_index
					var style: int = CATALOG.human_hair_style_id(appearance)
					var hair_center: Vector2 = CATALOG.human_hair_content_center(
						appearance, pose, stride
					)
					if not hair_center.is_finite():
						print(
							"  skip scalp %s %s/%s frame %d style %d (missing hair)"
							% [body, pose, stride, frame, style]
						)
						skipped += 1
						continue
					var scalp: Vector2 = hair_center + reg
					## Side hair sheets sit too low on the new SE/SW heads.
					if side_view:
						scalp.y -= 3.0
					## Front/back: nudge hair 2px up on the head.
					elif pose == "front" or pose == "back":
						scalp.y -= 2.0
					## Curly / Hair Buns / Short Swoop sit 1px high vs Long Hair.
					if style in [1, 2, 3]:
						scalp.y += 1.0
					store.set_scalp_anchor(body, pose, stride, frame, style, scalp)
					scalp_baked += 1
					if bangs_index == 0:
						print(
							"  scalp %s %s/%s frame %d style %d: base=%s -> %s"
							% [body, pose, stride, frame, style, hair_center, scalp]
						)
	CATALOG.use_face_anchors = true
	if face_baked == 0 and scalp_baked == 0:
		push_error("bake_character_anchors: nothing baked — refusing to save.")
		quit()
		return
	var dir := ProjectSettings.globalize_path(STORE_SCRIPT.STORE_PATH).get_base_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var err: Error = store.save()
	if err != OK:
		push_error("bake_character_anchors: save failed (%s)" % err)
		quit()
		return
	print(
		"Baked %d face + %d scalp anchors (%d skipped) -> %s"
		% [face_baked, scalp_baked, skipped, STORE_SCRIPT.STORE_PATH]
	)
	quit()
