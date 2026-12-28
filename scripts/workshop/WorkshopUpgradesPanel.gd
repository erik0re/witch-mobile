class_name WorkshopUpgradesPanel
extends UpgradesPanel
## Workshop upgrades. Each unlocked station has a row that buys one more table
## of that kind for TABLE_PRICE, until the shared grid has no open cells.
## Below those rows, each owned table has a speed row. Buy adds
## WorkshopCatalog.SPEED_BONUS_PER_BUY crafting speed to that table.

var _spots: Label
var _kinds := WorkshopStations.all_kinds()
var _rows: Array[BuyRow] = []
var _slot2: BuyRow
var _slot3: BuyRow
var _speed_divider: HSeparator
var _speed_rows: Array[BuyRow] = []
var _speed_kinds: Array[String] = []
var _speed_tables: Array[int] = []


func _title() -> String:
	return "Workshop Upgrades"


func _build_rows() -> void:
	_spots = make_label()
	_column.add_child(_spots)
	for kind in _kinds:
		_rows.append(add_buy_row(StringName("buy_%s" % kind), WorkshopFloor.table_texture(kind), WorkshopStations.table_name(kind), GameState.try_buy_workshop_table.bind(kind)))
	_slot2 = add_buy_row(&"workshop_slot_2", WorkshopFloor.table_texture("dry"), "Second Pet", GameState.try_buy_job_slot.bind("workshop", 2))
	_slot3 = add_buy_row(&"workshop_slot_3", WorkshopFloor.table_texture("dry"), "Third Pet", GameState.try_buy_job_slot.bind("workshop", 3))
	_speed_divider = HSeparator.new()
	_speed_divider.name = "SpeedDivider"
	_column.add_child(_speed_divider)
	GameState.workshop_tables_changed.connect(_refresh)
	GameState.renown_changed.connect(_refresh)
	GameState.job_slots_changed.connect(_refresh)


func _refresh() -> void:
	var open_cells := GameState.workshop_open_cells()
	_spots.text = "Open spots %d / %d" % [open_cells, WorkshopCatalog.GRID_COUNT]
	for i in _kinds.size():
		var row := _rows[i]
		row.box.visible = GameState.workshop_station_unlocked(_kinds[i])
		if row.box.visible:
			var owned := GameState.get_workshop_table_count(_kinds[i])
			set_row(row, "Owned %d" % owned, WorkshopCatalog.TABLE_PRICE, open_cells <= 0)
	set_pet_slot_row(_slot2, "workshop", 2, RenownUnlocks.DRYING_LEVEL)
	set_pet_slot_row(_slot3, "workshop", 3, RenownUnlocks.DRYING_LEVEL)
	_sync_speed_rows()
	for i in _speed_rows.size():
		var kind := _speed_kinds[i]
		var table := _speed_tables[i]
		var level := GameState.workshop_speed_level(kind, table)
		var row := _speed_rows[i]
		row.name_label.text = "%s %d" % [WorkshopStations.table_name(kind), table + 1]
		set_row(row, WorkshopCatalog.speed_bonus_text(level), GameState.workshop_speed_cost(kind, table), false)


func _sync_speed_rows() -> void:
	var kinds: Array[String] = []
	var tables: Array[int] = []
	for kind in _kinds:
		if not GameState.workshop_station_unlocked(kind):
			continue
		for table in GameState.get_workshop_table_count(kind):
			kinds.append(kind)
			tables.append(table)
	if kinds == _speed_kinds and tables == _speed_tables:
		return
	for row in _speed_rows:
		row.box.queue_free()
	_speed_rows.clear()
	_speed_kinds = kinds
	_speed_tables = tables
	_speed_divider.visible = not kinds.is_empty()
	for i in kinds.size():
		var kind := kinds[i]
		var table := tables[i]
		var row := add_buy_row(
			StringName("speed_%s_%d" % [kind, table]),
			WorkshopFloor.table_texture(kind),
			"%s %d" % [WorkshopStations.table_name(kind), table + 1],
			GameState.try_buy_workshop_speed.bind(kind, table)
		)
		_speed_rows.append(row)
