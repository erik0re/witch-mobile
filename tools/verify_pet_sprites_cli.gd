extends SceneTree
## Godot_v4.x.exe --headless --path . -s res://tools/verify_pet_sprites_cli.gd

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for pet_id in [PetCatalog.PET_CAT, PetCatalog.PET_TOAD, PetCatalog.PET_CROW]:
		var frames := PetCatalog.sprite_frames(pet_id)
		var icon := PetCatalog.icon_texture(pet_id, 28)
		print(
			"pet=%s frames=%s icon=%s"
			% [pet_id, frames != null, icon != null]
		)
		if frames != null:
			for anim in frames.get_animation_names():
				print("  anim=%s frames=%d loop=%s" % [
					anim,
					frames.get_frame_count(anim),
					frames.get_animation_loop(anim),
				])
	var pet := CottagePet.new()
	root.add_child(pet)
	pet.setup(PetCatalog.PET_CAT, Vector2(80, 80), "TestCat", "uid1")
	var anim := pet.get_node("AnimSprite") as AnimatedSprite2D
	var ball := pet.get_node("BallSprite") as Sprite2D
	print("cat anim visible=%s playing=%s anim=%s" % [anim.visible, anim.is_playing(), anim.animation])
	pet.setup(PetCatalog.PET_TOAD, Vector2(100, 80), "TestToad", "uid2")
	print("toad anim=%s ball=%s" % [anim.animation, ball.visible])
	pet.setup(PetCatalog.PET_CROW, Vector2(120, 80), "TestCrow", "uid3")
	print("crow ball visible=%s anim visible=%s" % [ball.visible, anim.visible])
	quit()
