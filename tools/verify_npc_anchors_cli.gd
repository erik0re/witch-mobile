extends SceneTree
## Confirm Forest Two NPC / Pet Keeper appearance seeds use baked face/scalp
## anchors for eye + hair placement (same pipeline as the player).
##
## Godot_v4.x.exe --headless --path . -s res://tools/verify_npc_anchors_cli.gd

const CATALOG := preload("res://scripts/character/CharacterPartCatalog.gd")

const NPCS: Array[Dictionary] = [
	{"name": "PetKeeper", "seed": 90210},
	{"name": "Ash", "seed": 0},
	{"name": "Indigo", "seed": 0},
	{"name": "Tess", "seed": 0},
	{"name": "Mira", "seed": 0},
	{"name": "Lila", "seed": 0},
	{"name": "Ren", "seed": 0},
	{"name": "Nova", "seed": 0},
	{"name": "Elara", "seed": 0},
]

const CHECK_STATES: Array[Dictionary] = [
	{"pose": "front", "stride": "idle", "anim": "idle", "frame": 1},
	{"pose": "se", "stride": "idle", "anim": "idle", "frame": 1},
	{"pose": "sw", "stride": "idle", "anim": "idle", "frame": 1},
	{"pose": "se", "stride": "side_r", "anim": "walk", "frame": 1},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	CATALOG.reload_anchor_store()
	CATALOG.use_face_anchors = true
	var failures := 0
	var checked := 0
	for entry in NPCS:
		var npc_name: String = entry.name
		var seed_value: int = int(entry.seed)
		if seed_value == 0:
			seed_value = int(hash(npc_name))
		var appearance := _make_appearance_from_seed(seed_value)
		print(
			"NPC %s seed=%d body=%s hair_style=%d"
			% [npc_name, seed_value, appearance.body_type, CATALOG.human_hair_style_id(appearance)]
		)
		for state in CHECK_STATES:
			var pose: String = state.pose
			var stride: String = state.stride
			var anim: String = state.anim
			var frame: int = int(state.frame)
			var face: Vector2 = CATALOG.human_face_anchor(appearance, pose, stride, frame)
			var scalp: Vector2 = CATALOG.human_scalp_anchor(appearance, pose, stride, frame)
			var eye_center: Vector2 = CATALOG.human_eye_content_center(
				appearance, pose, stride, frame
			)
			var hair_center: Vector2 = CATALOG.human_hair_content_center(appearance, pose, stride)
			if (
				not face.is_finite()
				or not scalp.is_finite()
				or not eye_center.is_finite()
				or not hair_center.is_finite()
			):
				print("  MISSING anchors/art %s/%s frame %d" % [pose, stride, frame])
				failures += 1
				continue
			var eye_got: Vector2 = CATALOG.side_clothing_layer_offset(
				appearance, pose, frame, "eyes_rest", anim, stride
			)
			var hair_got: Vector2 = CATALOG.side_clothing_layer_offset(
				appearance, pose, frame, "hair_top_medium", anim, stride
			)
			var eye_expected := face - eye_center
			var hair_expected := scalp - hair_center
			checked += 2
			if not eye_got.is_equal_approx(eye_expected):
				failures += 1
				print("  FAIL eyes %s/%s: expected=%s got=%s" % [pose, stride, eye_expected, eye_got])
			elif not hair_got.is_equal_approx(hair_expected):
				failures += 1
				print("  FAIL hair %s/%s: expected=%s got=%s" % [pose, stride, hair_expected, hair_got])
			else:
				print(
					"  ok %s/%s eyes=%s hair=%s"
					% [pose, stride, eye_got, hair_got]
				)
	print("verify_npc_anchors: %d checked, %d failures" % [checked, failures])
	quit(1 if failures > 0 else 0)


## Mirrors ForestNpc.make_appearance_from_seed (kept local so -s tools
## don't need to compile LayeredCharacterSprite / GameState).
func _make_appearance_from_seed(seed_value: int) -> CharacterAppearance:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value if seed_value != 0 else 1
	var appearance := CharacterAppearance.defaults()
	appearance.art_style = CharacterAppearance.ART_STYLE_HUMAN
	appearance.set_index("body_type", 1 if rng.randf() < 0.4 else 0)
	appearance.set_index("skin_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	appearance.set_index("hair_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	appearance.set_index("eye_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	var hair_style := rng.randi_range(0, maxi(0, CharacterPartCatalog.HUMAN_HAIR_STYLE_COUNT - 1))
	appearance.set_index("bangs", hair_style)
	appearance.set_index("hair", hair_style)
	appearance.set_index("top", rng.randi())
	appearance.set_index("top_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	appearance.set_index("bottoms", rng.randi())
	appearance.set_index("bottoms_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	appearance.set_index("shoes_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	if rng.randf() < 0.35:
		appearance.set_index("hair_highlights", 1)
		appearance.set_index(
			"hair_highlight_color",
			rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1)
		)
	return appearance
