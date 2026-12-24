class_name RanchUpgradesPanel
extends UpgradesPanel
## Ranch upgrades: one row per animal kind, each buying one more animal into
## the next open cell of the grid until it is full.

var _spots: Label
var _rows: Dictionary = {}


func _title() -> String:
	return "Ranch Upgrades"


func _build_rows() -> void:
	_spots = make_label()
	_column.add_child(_spots)
	for kind in RanchCatalog.KINDS:
		_rows[kind] = add_buy_row(
			StringName("buy_%s" % kind),
			RanchCatalog.animal_tex(kind),
			RanchCatalog.animal_name(kind),
			GameState.try_buy_ranch_animal.bind(kind)
		)
	GameState.apiary_upgrades_changed.connect(_refresh)
	GameState.renown_changed.connect(_refresh)


func _refresh() -> void:
	var owned := GameState.get_ranch_animal_count()
	var full := owned >= RanchCatalog.MAX_ANIMALS
	_spots.text = "Open spots %d / %d" % [RanchCatalog.MAX_ANIMALS - owned, RanchCatalog.MAX_ANIMALS]
	for kind in RanchCatalog.KINDS:
		var row: BuyRow = _rows[kind]
		row.box.visible = RanchCatalog.animal_unlocked(kind, GameState.get_renown_level())
		if row.box.visible:
			set_row(row, "Owned %d" % GameState.get_ranch_kind_count(kind), RanchCatalog.animal_price(kind), full)
