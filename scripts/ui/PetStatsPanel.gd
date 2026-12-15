class_name PetStatsPanel
extends TextureRect
## Panel that unfolds under a pet's cell (My Pets list, pet card): one row per
## job (PetLevels.JOBS). Line one is "Lv X Name description"; line two is the
## XP bar with earned/needed in black. As wide as CellList's cell art, with no
## top edge (it hangs off the cell's bottom border). Call `update()` to refresh.

const INK := Color8(51, 47, 6)
const PAPER := Color8(138, 130, 78)
const WELL := Color8(164, 193, 107)
const XP_FILL := Color8(96, 128, 52)
## Art pixels.
const ROW_H := 10
const LABEL_RECT := Rect2i(2, 1, 53, 4)
const BAR_RECT := Rect2i(3, 6, 51, 3)
const LABEL_FONT_SIZE := 12
const XP_FONT_SIZE := 10
const XP_INK := Color(0, 0, 0, 1)

static var _art: Texture2D

var pet_uid := ""
var pixel_scale := 1
var _levels: Array[Label] = []
var _xp_labels: Array[Label] = []
var _fills: Array[ColorRect] = []


static func create(uid: String, scale: int) -> PetStatsPanel:
	var panel := PetStatsPanel.new()
	panel.pet_uid = uid
	panel.pixel_scale = scale
	panel._build()
	return panel


func _build() -> void:
	name = "Stats"
	texture = art()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	custom_minimum_size = Vector2(texture.get_size()) * pixel_scale
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_PASS
	for i in PetLevels.JOBS.size():
		var top := Vector2i(0, i * ROW_H)
		var level := CellList.make_label("Level%d" % i, "", LABEL_FONT_SIZE)
		_place(level, Rect2i(LABEL_RECT.position + top, LABEL_RECT.size))
		add_child(level)
		_levels.append(level)
		var fill := ColorRect.new()
		fill.name = "Xp%d" % i
		fill.color = XP_FILL
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(fill)
		_fills.append(fill)
		var xp_label := CellList.make_label("XpText%d" % i, "", XP_FONT_SIZE)
		xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		xp_label.add_theme_color_override("font_color", XP_INK)
		xp_label.add_theme_constant_override("outline_size", 0)
		_place(xp_label, _bar_rect(i))
		add_child(xp_label)
		_xp_labels.append(xp_label)
	update()


func update() -> void:
	for i in PetLevels.JOBS.size():
		var job := PetLevels.JOBS[i]
		var xp := GameState.get_pet_job_xp(pet_uid, job)
		var level := PetLevels.level_for(xp)
		_levels[i].text = "Lv %d %s %s" % [level, PetLevels.job_name(job), bonus_text(pet_uid, job)]
		var need := PetLevels.xp_to_next(level)
		var into := PetLevels.xp_into_level(xp)
		_xp_labels[i].text = "Max" if need <= 0 else "%d/%d" % [into, need]
		var ratio := 1.0 if need <= 0 else clampf(float(into) / float(need), 0.0, 1.0)
		var bar := _bar_rect(i)
		_place(_fills[i], Rect2i(bar.position, bar.size))
		_fills[i].size.x *= ratio
		_fills[i].visible = ratio > 0.0


## The bonus `job`'s level gives pet `uid`, e.g. "Gather radius -15%". Farming
## shows harvest speed (1 / harvest time multiplier), the rate pets harvest at.
static func bonus_text(uid: String, job: String) -> String:
	return bonus_text_for_level(job, GameState.get_pet_job_level(uid, job))


## The bonus a pet has at `level` of `job`, e.g. "Gather radius -9%".
static func bonus_text_for_level(job: String, level: int) -> String:
	var steps := maxi(0, level - 1)
	if job == IdleSim.JOB_FORAGING:
		var reach := PetLevels.GATHER_RADIUS_BASE + PetLevels.GATHER_RADIUS_BONUS_PER_LEVEL * float(steps)
		return "Gather radius %s" % _signed_percent(reach - 1.0)
	if job == IdleSim.JOB_FARM:
		var harvest := PetLevels.HARVEST_TIME_BASE - PetLevels.HARVEST_TIME_CUT_PER_LEVEL * float(steps)
		return "Harvest speed %s" % _signed_percent(1.0 / harvest - 1.0)
	if job == IdleSim.JOB_SHOP:
		var walk := PetLevels.WALK_SPEED_BASE + PetLevels.WALK_SPEED_BONUS_PER_LEVEL * float(steps)
		return "Walk speed %s" % _signed_percent(walk - 1.0)
	if job == IdleSim.JOB_CRAFTING:
		var craft := maxf(PetLevels.MIN_TIME_MULT, PetLevels.DRYING_TIME_BASE - PetLevels.DRYING_TIME_CUT_PER_LEVEL * float(steps))
		return "Craft speed %s" % _signed_percent(1.0 / craft - 1.0)
	if job == IdleSim.JOB_BEEKEEPING:
		var hive := maxf(PetLevels.MIN_TIME_MULT, PetLevels.HIVE_TIME_BASE - PetLevels.HIVE_TIME_CUT_PER_LEVEL * float(steps))
		return "Hive speed %s" % _signed_percent(1.0 / hive - 1.0)
	if job == IdleSim.JOB_MINING:
		var reach := PetLevels.GATHER_RADIUS_BASE + PetLevels.GATHER_RADIUS_BONUS_PER_LEVEL * float(steps)
		return "Gather radius %s" % _signed_percent(reach - 1.0)
	return ""


static func _signed_percent(fraction: float) -> String:
	var body := _percent(absf(fraction))
	if fraction < -0.0001:
		return "-%s%%" % body
	return "+%s%%" % body


## "10" or "2.5" (whole percents drop the ".0").
static func _percent(fraction: float) -> String:
	var value := snappedf(fraction * 100.0, 0.1)
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return String.num(value, 1)


static func _bar_rect(row: int) -> Rect2i:
	return Rect2i(BAR_RECT.position + Vector2i(0, row * ROW_H), BAR_RECT.size)


static func art() -> Texture2D:
	if _art != null:
		return _art
	var w := CellList.CELL_TEX.get_width()
	var h := ROW_H * PetLevels.JOBS.size() + 1
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(PAPER)
	img.fill_rect(Rect2i(0, 0, 1, h), INK)
	img.fill_rect(Rect2i(w - 1, 0, 1, h), INK)
	img.fill_rect(Rect2i(0, h - 1, w, 1), INK)
	for i in PetLevels.JOBS.size():
		if i > 0:
			img.fill_rect(Rect2i(2, i * ROW_H, w - 4, 1), INK)
		var bar := _bar_rect(i)
		img.fill_rect(bar.grow(1), INK)
		img.fill_rect(bar, WELL)
	_art = ImageTexture.create_from_image(img)
	return _art


func _place(control: Control, art_rect: Rect2i) -> void:
	control.position = Vector2(art_rect.position * pixel_scale)
	control.size = Vector2(art_rect.size * pixel_scale)
