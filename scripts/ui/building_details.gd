class_name BuildingDetails
extends PanelContainer
## Details of the selected building (bottom left): name, the cell type it
## stands in, its crew and residents by name (click a name to select that
## villager), and while under construction the build progress and cost. A
## fishers hut also shows its boats, a training camp the spearmen it trains,
## each with a button to queue more.
## Checked a few times a second while shown; the rows are rebuilt only when
## their content changed (so the name buttons stay clickable).

const ICON_DIR := "res://sprites/icons/icon_%s.png"
const ICON_FILE := {"reed": "grain"}
const REFRESH := 0.25
const NAME_COLOR := Color("e8cf9a")
const NAME_HOVER := Color("ffe9a8")

var map: Land
var construction: Construction
var storage: Storage
var _building: PlacedBuilding
var _title: Label
var _subtitle: Label
var _rows: VBoxContainer
## Production queues (kept across row rebuilds so the queue animates): boats
## at a fishers hut, spearmen at a training camp. Each {box, add, costs
## (resource -> Label), cost, tip} (_queue_box).
var _boats: Dictionary
var _spearmen: Dictionary
var _timer := 0.0
## What the rows currently show (rebuilt when this changes).
var _shown: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(110, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	add_child(box)
	_title = Label.new()
	_title.theme_type_variation = "TitleLabel"
	box.add_child(_title)
	_subtitle = Label.new()
	_subtitle.theme_type_variation = "DimLabel"
	box.add_child(_subtitle)
	box.add_child(HSeparator.new())
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 1)
	box.add_child(_rows)
	_boats = _queue_box(box, ProductionQueue.boat_icon(), "Queue boat", Villagers.BOAT_COST,
		"While a boat is built, fishers can not fish.\n"
		+ "Boats can be used by fishers for more efficient fishing, but also to traverse rivers.",
		_boat_state, _queue_boat)
	_spearmen = _queue_box(box, ZoneRing.spears_icon(), "Train spearman", Villagers.SPEAR_COST,
		"A free villager fetches wood for a spear, drills here and joins the spearmen.",
		_training_state, _queue_training)
	visible = false


func show_building(b: PlacedBuilding) -> void:
	_building = b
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
	if _building == null:
		return
	if not is_instance_valid(_building.node):
		show_building(null)
		return
	_title.text = _building.display_name()
	var cell: Cell = map.cells[_building.cell_id]
	_subtitle.text = Buildings.TYPE_NAMES.get(cell.cell_type, "")
	var built := construction == null or construction.site_info(_building).is_empty()
	_update_queue_box(_boats, built and _building.def_id == "fishers",
		map.villagers().boat_shortfall(_building) if _building.def_id == "fishers" else {})
	_update_queue_box(_spearmen, built and _building.def_id == "training_camp",
		map.villagers().training_shortfall(_building) if _building.def_id == "training_camp" else {})
	var spec := _spec()
	if spec == _shown:
		return
	_shown = spec
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for r: Array in spec:
		match r[0]:
			"row": _add_row(r[1], r[2], r[3])
			"bar": _add_bar(r[1], r[2])
			"names": _add_names(r[1])
			"note": _add_note(r[1])


## The rows to show, as plain data: ["row", label, value, icon],
## ["bar", value, max], ["names", [[villager index or spearman, name], ...]], ["note", text].
func _spec() -> Array:
	var out: Array = []
	var site: Dictionary = construction.site_info(_building) if construction else {}
	if not site.is_empty():
		out.append(["row", "Under construction", "%d / %d" % [site.delivered, site.total], ""])
		if int(site.get("trees", 0)) > 0:
			var t := int(site.trees)
			out.append(["note", "%d %s to fell before building starts" % [t, "tree" if t == 1 else "trees"]])
		out.append(["bar", int(site.delivered), maxi(int(site.total), 1)])
		var cost: Dictionary = Buildings.PLACEABLE.get(_building.def_id, {}).get("cost", {})
		for r: String in cost:
			out.append(["row", r.capitalize(), str(cost[r]), r])
		return out
	if _building.def_id == "fire":
		out.append(["row", "Keeps the village warm", "", ""])
		return out
	if Buildings.is_storage(_building.def_id):
		var held: Dictionary = storage.contents(_building) if storage else {}
		out.append(["row", "Food" if _building.def_id == "food_storage" else "Building materials", "%d / %d" % [storage.stored(_building), Storage.CAPACITY] if storage else "", ""])
		for r: String in held:
			out.append(["row", r.capitalize(), str(held[r]), r])
		if held.is_empty():
			out.append(["note", "Empty - food is brought here." if _building.def_id == "food_storage" else "Empty - wood, reed and mud are brought here."])
		elif storage and storage.room(_building) <= 0:
			out.append(["note", "Full - more is left lying loose."])
		return out
	if _building.def_id == "training_camp":
		# Spearmen: queued here; free villagers train and join them.
		var ti := map.villagers().training_info(_building)
		out.append(["row", "Spearmen trained", str(ti.trained), ""])
		var recruits: Array = ti.recruits
		if not recruits.is_empty():
			out.append(["row", "Recruits", str(recruits.size()), ""])
			out.append(["names", recruits])
		match String(ti.waiting):
			"wood":
				out.append(["note", "Waiting for wood for a spear."])
			"villager":
				out.append(["note", "Waiting for a free villager - everyone has a job."])
		if int(ti.queued) == 0:
			out.append(["note", "Queue spearmen: a free villager trains here, then guards the camp."])
		return out
	var info := map.villagers().building_info(_building)
	if info.job != "":
		var count := "%d / %d" % [info.workers, info.max_workers] if info.max_workers > 0 else str(info.workers)
		out.append(["row", info.job + "s", count, ""])
		if not info.crew.is_empty():
			out.append(["names", info.crew])
		var open := int(info.max_workers) - int(info.workers)
		if open > 0:
			out.append(["note", "%d %s open - newcomers will take %s" % [open, "place" if open == 1 else "places", "it" if open == 1 else "them"]])
	if _building.def_id == "fishers":
		# Boats: queued here, a fisher builds them instead of fishing.
		var bi := map.villagers().boat_info(_building)
		out.append(["row", "Boats built", str(bi.built), ""])
		if int(bi.queued) > 0:
			if not bi.crafting and String(bi.waiting) != "":
				out.append(["note", "Waiting for %s - the fishers fish meanwhile." % bi.waiting])
	if info.beds > 0:
		out.append(["row", "Residents", "%d / %d" % [info.residents, info.beds], ""])
		if not info.people.is_empty() or not info.guards.is_empty():
			out.append(["names", info.people + info.guards])
	if info.job == "" and info.beds == 0:
		out.append(["row", "No workers or beds", "", ""])
	return out


func _add_row(label: String, value: String, icon := "") -> void:
	var row := HBoxContainer.new()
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
	if value != "":
		var v := Label.new()
		v.text = value
		v.theme_type_variation = "GoldLabel"
		row.add_child(v)
	_rows.add_child(row)


func _add_bar(value: int, max_value: int) -> void:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 5)
	bar.max_value = max_value
	bar.value = value
	_rows.add_child(bar)


## Villager (or spearman) names that wrap like words; clicking one selects
## them. Each entry [villager index or Spearmen.Spearman, name].
func _add_names(people: Array) -> void:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 5)
	flow.add_theme_constant_override("v_separation", 0)
	for p: Array in people:
		var b := LinkButton.new()
		b.text = p[1]
		b.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_color_override("font_color", NAME_COLOR)
		b.add_theme_color_override("font_hover_color", NAME_HOVER)
		b.add_theme_color_override("font_pressed_color", NAME_HOVER)
		b.tooltip_text = "Select " + String(p[1])
		var who: Variant = p[0]
		b.pressed.connect(func() -> void: _select_person(who))
		flow.add_child(b)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 4)
	pad.add_child(flow)
	_rows.add_child(pad)


## A production queue row, added to `box` (hidden): the queue (left; right-
## click takes the last one off), a button to queue one more and its cost.
## `state`: Callable -> {count, progress} (ProductionQueue.source);
## `change`: Callable(n) queuing n more (negative: fewer). Returns {box, add,
## costs (resource -> Label), cost, tip} for _update_queue_box.
func _queue_box(box: VBoxContainer, icon: Texture2D, text: String, cost: Dictionary, tip: String,
		state: Callable, change: Callable) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var queue := ProductionQueue.new()
	queue.icon = icon
	queue.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue.source = state
	queue.remove_last = func() -> void: change.call(-1)
	row.add_child(queue)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(side)
	var add := Button.new()
	add.text = text
	add.focus_mode = Control.FOCUS_NONE
	add.pressed.connect(func() -> void: change.call(1))
	side.add_child(add)
	var costs := HBoxContainer.new()
	costs.add_theme_constant_override("separation", 2)
	costs.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_child(costs)
	var labels := {}
	for r: String in cost:
		var v := Label.new()
		v.text = str(cost[r])
		v.theme_type_variation = "GoldLabel"
		costs.add_child(v)
		labels[r] = v
		var path := ICON_DIR % ICON_FILE.get(r, r)
		if ResourceLoader.exists(path):
			var t := TextureRect.new()
			t.texture = UIPalette.icon(path)
			t.stretch_mode = TextureRect.STRETCH_KEEP
			t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			costs.add_child(t)
	box.add_child(row)
	row.visible = false
	return {"box": row, "add": add, "costs": labels, "cost": cost, "tip": tip}


## Shows a queue row (`shown`); its button only while the stock can pay for
## one more (`short`: what it lacks, resource -> units; missing costs in red).
func _update_queue_box(q: Dictionary, shown: bool, short: Dictionary) -> void:
	(q.box as Control).visible = shown
	if not shown:
		return
	var cost: Dictionary = q.cost
	var add: Button = q.add
	add.disabled = not short.is_empty()
	add.tooltip_text = String(q.tip) + "\nCost: " \
		+ ", ".join(cost.keys().map(func(r: String) -> String: return "%d %s" % [cost[r], r]))
	if not short.is_empty():
		add.tooltip_text += "\nNot enough: " + ", ".join(short.keys().map(func(r: String) -> String: return "%d more %s" % [short[r], r]))
	for r: String in q.costs:
		var l: Label = q.costs[r]
		if short.has(r):
			l.add_theme_color_override("font_color", UIPalette.XP) # what's missing, in red
		else:
			l.remove_theme_color_override("font_color")


## What the boat queue shows: boats queued, progress of the front one.
func _boat_state() -> Dictionary:
	if _building == null or _building.def_id != "fishers" or not is_instance_valid(_building.node):
		return {"count": 0, "progress": 0.0}
	var bi := map.villagers().boat_info(_building)
	return {"count": int(bi.queued), "progress": float(bi.progress)}


func _queue_boat(n: int) -> void:
	if _building:
		map.villagers().queue_boat(_building, n)
		_refresh()


## What the spearman queue shows: spearmen queued, how far along the recruit
## furthest in training is.
func _training_state() -> Dictionary:
	if _building == null or _building.def_id != "training_camp" or not is_instance_valid(_building.node):
		return {"count": 0, "progress": 0.0}
	var ti := map.villagers().training_info(_building)
	return {"count": int(ti.queued), "progress": float(ti.progress)}


func _queue_training(n: int) -> void:
	if _building:
		map.villagers().queue_training(_building, n)
		_refresh()


func _add_note(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = "DimLabel"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rows.add_child(l)


## Same as clicking them in the world: the building selection clears and
## the villager's / spearman's panel takes this corner. `who`: a villager
## index or a Spearmen.Spearman.
func _select_person(who: Variant) -> void:
	map.set_selected_building(null)
	if who is int:
		map.villagers().select_worker(who)
	else:
		var sp := map.spearmen()
		sp.select(sp.index_of(who))
