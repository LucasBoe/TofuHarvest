class_name BoatDetails
extends PanelContainer
## Details of the selected transport boat (Boats.CAPTAINED; bottom left,
## the building panel's corner and look): its kind, its captain (click the
## name to select them) or that it waits for one, who is aboard, the goods
## on deck, and what a right click does with it. Rebuilt a few times a
## second while shown, only when the content changed.

const REFRESH := 0.25
const ICON_DIR := "res://sprites/icons/icon_%s.png"
const ICON_FILE := {"reed": "grain"}
const NAME_COLOR := Color("e8cf9a")

var map: Land
var _boat: Boats.Boat
var _title: Label
var _rows: VBoxContainer
var _timer := 0.0
var _shown: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(BuildingDetails.WIDTH, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	add_child(box)
	_title = Label.new()
	_title.theme_type_variation = "TitleLabel"
	box.add_child(_title)
	box.add_child(HSeparator.new())
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 1)
	box.add_child(_rows)
	visible = false


func show_boat(b: Boats.Boat) -> void:
	_boat = b
	_shown = []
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
	var boats := map.boat_folk().boats
	if _boat == null or boats == null or not boats.fleet.has(_boat):
		visible = false
		return
	_title.text = String(Boats.SPECS[_boat.kind].name)
	var spec := _spec(boats)
	if spec == _shown:
		return
	_shown = spec
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for r: Array in spec:
		match r[0]:
			"captain": _add_captain(r[1], r[2])
			"row": _add_row(r[1], r[2], r[3])
			"note": _add_note(r[1])


func _spec(boats: Boats) -> Array:
	var out := []
	var b := _boat
	var vs := map.boat_folk()
	var cap: Villagers.Worker = b.captain as Villagers.Worker
	if cap == null or not vs.has_worker(cap):
		out.append(["row", "Captain", "none", ""])
		out.append(["note", "Waits moored for a free helper to take it on."])
	else:
		out.append(["captain", vs.index_of_worker(cap), cap.name])
		if not cap.aboard:
			out.append(["note", "The captain is ashore." if cap.helm_step in ["fetch", "stow", "drop"] \
				else "The captain is on the way to the boat."])
	var seats := boats.room(b) - 1
	out.append(["row", "Aboard", "%d / %d" % [b.riders.size(), seats], ""])
	var cap_goods := int(Boats.CARGO_CAP.get(b.kind, 0))
	if cap_goods > 0:
		out.append(["row", "Cargo", "%d / %d" % [boats.cargo_total(b), cap_goods], ""])
		for r: String in Buildings.STORED:
			if int(b.cargo.get(r, 0)) > 0:
				out.append(["row", Economy.good_name(r).capitalize(), str(b.cargo[r]), r])
	var o := b.order
	if b.sailing:
		out.append(["note", "Under way."])
	elif not o.is_empty():
		out.append(["note", "Waiting for the captain to cast off."])
	# What a right click does.
	out.append(["note", "[RMB] water: sail there.\n[RMB] a shore or a deck: land there%s." \
		% (", unload" if cap_goods > 0 else "")])
	if cap_goods > 0:
		out.append(["note", "[RMB] a storage or pile by the water: load it."])
	out.append(["note", "Spearmen selected, [RMB] the boat: they board."])
	return out


func _add_captain(index: int, who: String) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = "Captain"
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b := Button.new()
	b.text = who
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_color_override("font_color", NAME_COLOR)
	b.tooltip_text = "Select %s" % who
	b.pressed.connect(func() -> void:
		var folk := map.boat_folk()
		folk.boats.select(null)
		folk.select_worker(index))
	row.add_child(b)
	_rows.add_child(row)


func _add_row(label: String, value: String, icon: String) -> void:
	var row := HBoxContainer.new() if icon == "" else GoodTip.pair(icon)
	row.add_theme_constant_override("separation", 3)
	if icon != "":
		var path := ICON_DIR % ICON_FILE.get(icon, icon)
		if ResourceLoader.exists(path):
			var t := TextureRect.new()
			t.texture = UIPalette.icon(path)
			t.stretch_mode = TextureRect.STRETCH_KEEP
			t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(t)
	var l := Label.new()
	l.text = label
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var v := Label.new()
	v.text = value
	v.theme_type_variation = "GoldLabel"
	row.add_child(v)
	_rows.add_child(row)


func _add_note(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = "DimLabel"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rows.add_child(l)
