extends Node
## Central scene changes with a fade-to-black loading screen.
## Black covers threaded load + destination initial setup; stays up at least 1s.

const CHARACTER_CREATION := "res://scenes/character_creation/CharacterCreation.tscn"
const COTTAGE_HUB := "res://scenes/cottage/CottageHub.tscn"
const FORAGING_HUB := "res://scenes/foraging/ForagingHub.tscn"
const FARM_HUB := "res://scenes/farm/FarmHub.tscn"
const PET_SHOP_HUB := "res://scenes/pet_shop/PetShopHub.tscn"
const ITEM_SHOP_HUB := "res://scenes/item_shop/ItemShopHub.tscn"
const WORKSHOP_HUB := "res://scenes/workshop/WorkshopHub.tscn"
const RANCH_HUB := "res://scenes/ranch/RanchHub.tscn"
const FASHION_HUB := "res://scenes/fashion/FashionHub.tscn"
const MINING_HUB := "res://scenes/mining/MiningHub.tscn"
const MIN_BLACK_SECONDS := 0.2
const FADE_IN_SECONDS := 0.28
const FADE_OUT_SECONDS := 0.35
const OVERLAY_LAYER := 128

var _layer: CanvasLayer
var _rect: ColorRect
var _label: Label
var _busy := false
var _catchup_overlay := false
var _queued_path := ""
var _adventure_menu_requested := false
var _fade_tween: Tween
var _sfx: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_overlay()
	_sfx = AudioStreamPlayer.new()
	_sfx.name = "Sfx"
	_sfx.bus = &"Master"
	add_child(_sfx)


func go_to(path: String) -> void:
	if path.is_empty():
		push_warning("SceneManager: empty scene path.")
		return
	if _busy:
		_queued_path = path
		return
	_busy = true
	_queued_path = ""
	_transition(path)


## True while the loading screen is covering a scene change.
func is_busy() -> bool:
	return _busy


## Keeps the black loading screen up while a long away catch-up is still running.
## A scene change that is already covering the screen keeps ownership of the fade.
func set_catchup_overlay(on: bool) -> void:
	_catchup_overlay = on
	if _rect == null:
		return
	if on:
		## A scene change already owns the fade. Stopping that fade leaves the
		## transition waiting on a finished signal that a stopped tween never sends.
		if not _busy:
			_kill_fade_tween()
		_rect.visible = true
		_rect.modulate.a = 1.0
		_rect.mouse_filter = Control.MOUSE_FILTER_STOP
		if _label != null:
			_label.text = "Loading..."
		return
	if _busy:
		return
	_rect.modulate.a = 0.0
	_rect.visible = false
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func go_to_character_creation() -> void:
	go_to(CHARACTER_CREATION)


func go_to_cottage() -> void:
	go_to(COTTAGE_HUB)


## Leaving a mini game: back home with the Adventure (mini game list) popup open.
func go_to_adventure_menu() -> void:
	_adventure_menu_requested = true
	go_to(COTTAGE_HUB)


## True once after go_to_adventure_menu(); the arriving hub opens the popup.
func take_adventure_menu_request() -> bool:
	var requested := _adventure_menu_requested
	_adventure_menu_requested = false
	return requested


func go_to_level(level: LevelDefinition) -> void:
	if level == null or level.scene_path.is_empty():
		push_warning("SceneManager: missing level scene path.")
		return
	GameState.current_level = level
	go_to(level.scene_path)


func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "SceneLoadingLayer"
	_layer.layer = OVERLAY_LAYER
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)

	_rect = ColorRect.new()
	_rect.name = "FadeRect"
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_rect.grow_vertical = Control.GROW_DIRECTION_BOTH
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_rect.modulate.a = 0.0
	_rect.visible = false
	_layer.add_child(_rect)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.grow_horizontal = Control.GROW_DIRECTION_BOTH
	center.grow_vertical = Control.GROW_DIRECTION_BOTH
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.add_child(center)

	_label = Label.new()
	_label.text = "Loading..."
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.9, 1.0))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_label)


func _transition(path: String) -> void:
	get_tree().paused = false

	await _fade_to(1.0)
	var started_ms := Time.get_ticks_msec()

	var loaded := await _load_and_change_scene(path)
	if loaded:
		await get_tree().process_frame
		await get_tree().process_frame
		await _await_destination_initial_load()
		await _await_catchup()

	var elapsed := float(Time.get_ticks_msec() - started_ms) / 1000.0
	if elapsed < MIN_BLACK_SECONDS:
		await get_tree().create_timer(MIN_BLACK_SECONDS - elapsed).timeout

	await _fade_to(0.0)
	_busy = false

	if not _queued_path.is_empty():
		var next := _queued_path
		_queued_path = ""
		go_to(next)


func _load_and_change_scene(path: String) -> bool:
	## Prefer threaded load so the black screen can stay up while the pack loads.
	if not ResourceLoader.exists(path):
		push_error("SceneManager: scene does not exist: %s" % path)
		return false

	var err := ResourceLoader.load_threaded_request(path)
	if err != OK:
		## Fallback for already-in-flight or unsupported paths.
		err = get_tree().change_scene_to_file(path)
		if err != OK:
			push_error("SceneManager: change_scene_to_file failed (%s): %s" % [err, path])
			return false
		return true

	while true:
		var progress: Array = []
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			break
		if status == ResourceLoader.THREAD_LOAD_FAILED \
			or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_error("SceneManager: threaded load failed: %s" % path)
			return false
		await get_tree().process_frame

	var packed := ResourceLoader.load_threaded_get(path) as PackedScene
	if packed == null:
		push_error("SceneManager: loaded null PackedScene: %s" % path)
		return false
	err = get_tree().change_scene_to_packed(packed)
	if err != OK:
		push_error("SceneManager: change_scene_to_packed failed (%s): %s" % [err, path])
		return false
	return true


## Stay on the loading screen until away time has been fully applied.
func _await_catchup() -> void:
	if not GameState.is_in_session():
		return
	await get_tree().process_frame
	while GameState.is_catching_up() or GameState.catchup_pending():
		await get_tree().process_frame


func _await_destination_initial_load() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	if scene.has_method("await_initial_load"):
		await scene.await_initial_load()
		return
	for child in scene.get_children():
		if child.has_method("await_initial_load"):
			await child.await_initial_load()
			return


func _fade_to(target_alpha: float) -> void:
	if _rect == null:
		return
	_kill_fade_tween()
	_rect.visible = true
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var duration := FADE_IN_SECONDS if target_alpha > 0.5 else FADE_OUT_SECONDS
	## Skip a pointless tween if already there.
	if is_equal_approx(_rect.modulate.a, target_alpha):
		if target_alpha <= 0.0:
			_rect.visible = false
			_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	var tween := create_tween()
	_fade_tween = tween
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_OUT if target_alpha > 0.5 else Tween.EASE_IN
	)
	tween.tween_property(_rect, "modulate:a", target_alpha, duration)
	## Poll instead of awaiting finished. A stopped tween never emits finished,
	## and that wait would leave the loading screen up for good.
	while _fade_tween == tween and is_instance_valid(tween) and tween.is_valid() and tween.is_running():
		await get_tree().process_frame
	if _fade_tween != tween:
		return
	_fade_tween = null
	_rect.modulate.a = target_alpha
	if target_alpha <= 0.0:
		_rect.visible = false
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _kill_fade_tween() -> void:
	if _fade_tween != null:
		_fade_tween.kill()
		_fade_tween = null
