class_name BuildingDetails
extends PanelContainer
## Details of the selected building (bottom left): name, the cell type it
## stands in, its crew, beds, and while under construction the build
## progress and cost. Refreshes a few times a second while shown.

const ICON_DIR := "res://sprites/icons/icon_%s.png"
const ICON_FILE := {"reed": "grain"}
const REFRESH := 0.25

var map: WorldMap
var construction: WorldConstruction
var _building: WorldBuilding
var _title: Label
var _subtitle: Label
var _rows: VBoxContainer
var _timer := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(220, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	_title = Label.new()
	_title.theme_type_variation = "TitleLabel"
	box.add_child(_title)
	_subtitle = Label.new()
	_subtitle.theme_type_variation = "DimLabel"
	box.add_child(_subtitle)
	box.add_child(HSeparator.new())
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 2)
	box.add_child(_rows)
	visible = false


func show_building(b: WorldBuilding) -> void:
	_building = b
	visible = b != null
	_refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	_timer -= delta
	if _timer <= 0.0:
		_refresh()


func _refresh() -> void:
	_timer = REFRESH
	if _building == null:
		return
	if not is_instance_valid(_building.node):
		show_building(null)
		return
	_title.text = _building.display_name()
	var cell: WorldCell = map.cells[_building.cell_id]
	_subtitle.text = Buildings.TYPE_NAMES.get(cell.cell_type, "")
	for c in _rows.get_children():
		c.queue_free()
	var site: Dictionary = construction.site_info(_building) if construction else {}
	if not site.is_empty():
		_add_row("Under construction", "%d / %d" % [site.delivered, site.total])
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 10)
		bar.max_value = maxi(int(site.total), 1)
		bar.value = int(site.delivered)
		_rows.add_child(bar)
		var cost: Dictionary = Buildings.PLACEABLE.get(_building.def_id, {}).get("cost", {})
		for r: String in cost:
			_add_row(r.capitalize(), str(cost[r]), r)
		return
	if _building.def_id == "fire":
		_add_row("Keeps the village warm", "")
		return
	var info := map.villagers().building_info(_building)
	if info.job != "":
		_add_row(info.job + "s", "%d / %d" % [info.workers, info.max_workers])
	if info.beds > 0:
		_add_row("Residents", "%d / %d" % [info.residents, info.beds])
	if info.job == "" and info.beds == 0:
		_add_row("No workers or beds", "")


func _add_row(label: String, value: String, icon := "") -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	if icon != "":
		var path := ICON_DIR % ICON_FILE.get(icon, icon)
		if ResourceLoader.exists(path):
			var t := TextureRect.new()
			t.texture = load(path)
			t.custom_minimum_size = Vector2(24, 24)
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			row.add_child(t)
	var l := Label.new()
	l.text = label
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	if value != "":
		var v := Label.new()
		v.text = value
		v.theme_type_variation = "GoldLabel"
		row.add_child(v)
	_rows.add_child(row)
