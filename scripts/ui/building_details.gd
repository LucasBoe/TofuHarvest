class_name BuildingDetails
extends PanelContainer
## Details of the selected building (bottom left): name, the cell type it
## stands in, its crew and residents by name (click a name to select that
## villager), and while under construction the build progress and cost. A
## craft's building (Buildings.CRAFTS) shows its two seats instead of a crew:
## the master, and the apprentice learning there (or a button to take one
## on). A boatyard also shows its boats, a training camp the spearmen it
## trains, each with a button to queue more. A Folk crew's workplace has a
## button to stop it (its crew back to helping) and start it again. A bog
## pit has a choice of what it digs (mud or bog ore); a forge shows the
## tools in store and the one in hand.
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
## The selection panels' fixed width (px; this and NpcDetails, bottom
## left): what doesn't fit wraps, the panel doesn't grow.
const WIDTH := 185.0

var _building: PlacedBuilding
var _title: Label
var _subtitle: Label
var _rows: VBoxContainer
## Production queues (kept across row rebuilds so the queue animates): boats
## at a boatyard, spearmen at a training camp. Each {box, add, costs
## (resource -> Label), cost, tip} (_queue_box).
var _boats: Dictionary
var _spearmen: Dictionary
var _timer := 0.0
## What the rows currently show (rebuilt when this changes).
var _shown: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(WIDTH, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	add_child(box)
	_title = Label.new()
	_title.theme_type_variation = "TitleLabel"
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_title)
	_subtitle = Label.new()
	_subtitle.theme_type_variation = "DimLabel"
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_subtitle)
	box.add_child(HSeparator.new())
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 1)
	box.add_child(_rows)
	_boats = _queue_box(box, ProductionQueue.boat_icon(), "Queue boat", Villagers.BOAT_COST,
		"The boatwright builds the boats queued here, one after the other.\n"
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
	_update_queue_box(_boats, built and _building.def_id == "boatyard",
		map.villagers().boat_shortfall(_building) if _building.def_id == "boatyard" else {})
	_update_queue_box(_spearmen, built and _building.def_id == "training_camp",
		map.villagers().training_shortfall(_building) if _building.def_id == "training_camp" else {})
	var spec := _spec()
	if spec == _shown:
		return
	_shown = spec
	_show_rows(spec)


## Builds the rows from their spec (_spec).
func _show_rows(spec: Array) -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for r: Array in spec:
		match r[0]:
			"row": _add_row(r[1], r[2], r[3])
			"bar": _add_bar(r[1], r[2])
			"names": _add_names(r[1])
			"note": _add_note(r[1])
			"person": _add_person(r[1], r[2], r[3])
			"warn": _add_warning(r[1])
			"action": _add_action(r[1], r[2], r[3], r[4], r[5])
			"choice": _add_choice(r[1], r[2])


## The rows to show, as plain data: ["row", label, value, icon],
## ["bar", value, max], ["names", [[villager index or spearman, name], ...]], ["note", text],
## ["person", label, [villager index, name], after], ["warn", text],
## ["action", label, button text, tooltip, enabled, what] (_add_action),
## ["choice", label, [[text, what, picked, enabled, tooltip], ...]] (_add_choice).
func _spec() -> Array:
	var out: Array = []
	var site: Dictionary = construction.site_info(_building) if construction else {}
	if not site.is_empty():
		# Built (by the carpenters) of the cost; what the helpers brought and
		# still lies there; who builds it.
		out.append(["row", "Under construction", "%d / %d" % [site.built, site.total], ""])
		out.append(["bar", int(site.built), maxi(int(site.total), 1)])
		var lying := int(site.delivered) - int(site.built)
		if int(site.get("trees", 0)) > 0:
			var t := int(site.trees)
			out.append(["note", "%d %s to fell before building starts" % [t, "tree" if t == 1 else "trees"]])
		elif site.get("kept", false):
			pass # (a story's own crew builds it: no carpenter is waited for)
		elif map.villagers().carpenter_count() == 0:
			out.append(["note", "No carpenter: helpers bring the materials, but nobody builds. A wanderer may come by."])
		elif lying > 0:
			out.append(["note", "%d brought, waiting for a carpenter" % lying])
		var info := map.villagers().building_info(_building)
		if int(info.max_workers) > 0:
			out.append(["row", info.job + "s", "%d / %d" % [info.workers, info.max_workers], ""])
			out.append(["names", info.crew])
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
			"trainer":
				out.append(["note", "Waiting for a trainer at the camp."])
		if int(ti.queued) == 0:
			out.append(["note", "Queue spearmen: a free villager trains here, then guards the camp."])
		return out
	var info := map.villagers().building_info(_building)
	# A craft's building: its master and apprentice seats instead of a crew.
	var seats := map.villagers().seat_info(_building)
	if not seats.is_empty():
		_seat_spec(out, seats)
	elif info.job != "":
		var farm := _building.def_id == "farm" # (one farmer per field, even none)
		var stopped: bool = info.get("stopped", false)
		var count := "%d / %d" % [info.workers, info.max_workers] if info.max_workers > 0 or farm else str(info.workers)
		out.append(["row", info.job + "s", "Stopped" if stopped else count, ""])
		if not info.crew.is_empty():
			out.append(["names", info.crew])
		if stopped:
			out.append(["note", "Stopped - its crew took open places elsewhere, or went helping." if info.crew.is_empty() \
				else "Stopped - its crew move on once their loads are in."])
		elif farm:
			out.append(["note", "One farmer per field."])
		var open := int(info.max_workers) - int(info.workers)
		if open > 0:
			out.append(["note", "%d %s open - newcomers will take %s" % [open, "place" if open == 1 else "places", "it" if open == 1 else "them"]])
		# Stop it (its crew back to helping) or start it again.
		if info.get("can_stop", false):
			if stopped:
				out.append(["action", "", "Resume work", "Hire its crew again from the helpers.", true, "resume"])
			else:
				out.append(["action", "", "Stop work", "Its crew takes open places at other workplaces first, the rest help (building, carrying).", true, "stop"])
	if _building.def_id == "farm":
		# Fields: the farm ploughs them next to it, one after another.
		var fi := map.villagers().farm_info(_building)
		out.append(["row", "Fields", "%d / %d" % [fi.fields, fi.max], "food"])
		if float(fi.ploughing) >= 0.0:
			out.append(["note", "Ploughing a new field."])
			out.append(["bar", int(round(float(fi.ploughing) * 100.0)), 100])
		elif int(fi.fields) >= int(fi.max):
			out.append(["note", "All its fields are ploughed."])
		elif not fi.room:
			out.append(["note", "No open meadow next to the farm for another field."])
		else:
			var n := int(fi.next)
			out.append(["note", "A new field after %d more %s." % [n, "harvest" if n == 1 else "harvests"]])
		if int(fi.ripe) == 0 and float(fi.ploughing) < 0.0:
			out.append(["note", "No field yet, so no farmers."])
		if int(fi.fresh) > 0:
			out.append(["note", "Fresh soil: double crops for %d more %s." % [fi.fresh, "harvest" if int(fi.fresh) == 1 else "harvests"]])
		# The fence round the ripe fields, put up stretch by stretch.
		var fence: Vector2i = fi.fence
		if fence.y > 0:
			out.append(["row", "Fence", "%d / %d" % [fence.x, fence.y], ""])
			if fence.x < fence.y:
				out.append(["note", "A farmer walks the fields' edge, putting up a fence."])
	if _building.def_id == "boatyard":
		# Boats: queued here, the boatwright builds them.
		var bi := map.villagers().boat_info(_building)
		out.append(["row", "Boats built", str(bi.built), ""])
		if int(bi.queued) > 0:
			if not seats.is_empty() and (seats.master as Array).is_empty() and not seats.get("stand_in", false):
				out.append(["note", "No boatwright here: the boats wait."])
			elif not bi.crafting and String(bi.waiting) != "":
				out.append(["note", "Waiting for %s." % bi.waiting])
	if _building.def_id == "digpit":
		_dig_spec(out)
	if _building.def_id == "forge":
		_forge_spec(out, seats)
	if info.beds > 0:
		out.append(["row", "Residents", "%d / %d" % [info.residents, info.beds], ""])
		if not info.people.is_empty() or not info.guards.is_empty():
			out.append(["names", info.people + info.guards])
	if info.job == "" and info.beds == 0 and seats.is_empty():
		out.append(["row", "No workers or beds", "", ""])
	return out


## The seats of a craft's building (Villagers.seat_info) as rows: its master
## - or that there is none, and where one may come from - then its
## apprentice and how far they are (standing in for a missing master past
## halfway), one on the way (with a button to call them off), or a button to
## take one on.
func _seat_spec(out: Array, seats: Dictionary) -> void:
	var craft: String = seats.craft
	var trade := Buildings.craft_name(craft).to_lower()
	var master: Array = seats.master
	var apprentice: Array = seats.apprentice
	if not master.is_empty():
		out.append(["person", "Master:", [master[0], master[1]], ""])
	else:
		out.append(["warn", "No " + trade])
		var hint := "A wanderer may come by."
		if not apprentice.is_empty():
			hint = "%s becomes the master once taught." % apprentice[1]
		elif int(map.villagers().craft_counts().get(craft, {}).get("masters", 0)) > 0:
			hint = "Every %s works elsewhere." % trade
		out.append(["note", hint])
	if not apprentice.is_empty():
		out.append(["person", "Apprentice:", [apprentice[0], apprentice[1]],
			"· %d of %d days" % [floori(float(apprentice[2])), roundi(float(apprentice[3]))]])
		if seats.get("stand_in", false):
			out.append(["note", "Standing in: keeps it going alone."])
	elif seats.get("queued", false):
		out.append(["action", "Apprentice coming", "Cancel", "Call it off: they stay a helper.", true, "cancel"])
	else:
		var days := roundi(float(Buildings.CRAFTS.get(craft, {}).get("teach_days", 0.0)))
		var tip := "The nearest free helper comes to learn here: %d days, then they are a %s too.\n" % [days, trade] \
			+ "Past halfway they keep it going alone while the master is away."
		var held: String = seats.get("held_by", "")
		if held != "":
			out.append(["note", "Next apprentice once %s has a %s of their own." % [held, String(seats.get("place", "workshop"))]])
		if not seats.get("can_queue", false):
			tip += "\n" + ("No master here to teach." if master.is_empty() \
				else "%s, taught here, needs a %s of their own first." % [held, String(seats.get("place", "workshop"))] if held != "" \
				else "Nobody free to learn right now.")
		out.append(["action", "", "Take an apprentice", tip, bool(seats.get("can_queue", false)), "queue"])


## A bog pit: what it digs, mud or bog ore (bog ore once a smith is about),
## and what that is for.
func _dig_spec(out: Array) -> void:
	var v := map.villagers()
	var dig := v.dig_of(_building)
	var opts: Array = []
	for d: Array in [["mud", "Mud", "Dig mud: for building (a forge is mostly mud)."],
			["ore", "Bog ore", "Dig bog ore: the smith makes tools of it, with wood."]]:
		var why := v.dig_reason(d[0])
		opts.append([d[1], "dig:" + String(d[0]), dig == d[0], why == "", d[2] if why == "" else why + "."])
	out.append(["choice", "Digs", opts])
	out.append(["note", "Bog ore for the smith's tools." if dig == "ore" else "Mud for building."])


## A forge: the tools in store against what the smith keeps there, the one
## in hand, what they wait for, what a tool takes.
func _forge_spec(out: Array, seats: Dictionary) -> void:
	var fi := map.villagers().forge_info(_building)
	out.append(["row", "Tools in store", "%d / %d" % [fi.tools, fi.cap], "tools"])
	if int(fi.get("ready", 0)) > 0:
		out.append(["note", "%d made, by the anvil: carried to the store %d at a time." % [int(fi.ready), Villagers.CARRY_LOAD]])
	if bool(fi.making) or float(fi.progress) > 0.0:
		out.append(["note", "Making a tool."])
		out.append(["bar", int(round(float(fi.progress) * 100.0)), 100])
	elif bool(fi.smith) or seats.is_empty() or not (seats.master as Array).is_empty():
		match String(fi.waiting):
			"full":
				out.append(["note", "Enough tools in store: the smith rests."])
			"ore":
				out.append(["note", "Waiting for bog ore: a bog pit can dig it."])
			"wood":
				out.append(["note", "Waiting for wood."])
	out.append(["row", "Tools made", str(fi.made), ""])
	var cost := PackedStringArray()
	for r: String in Villagers.TOOL_COST:
		cost.append("%d %s" % [int(Villagers.TOOL_COST[r]), "bog ore" if r == "ore" else r])
	out.append(["note", "A tool takes %s." % " and ".join(cost)])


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
		flow.add_child(_name_link(p))
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 4)
	pad.add_child(flow)
	_rows.add_child(pad)


## A name to click (selects them): `p` [villager index or Spearmen.Spearman, name].
func _name_link(p: Array) -> LinkButton:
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
	return b


## A seat taken: "Master: Odo", the name to click; `after` dim behind it
## ("· 1 of 3 days").
func _add_person(label: String, p: Array, after: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var l := Label.new()
	l.text = label
	row.add_child(l)
	row.add_child(_name_link(p))
	if after != "":
		var a := Label.new()
		a.text = after
		a.theme_type_variation = "DimLabel"
		row.add_child(a)
	_rows.add_child(row)


## Something missing, in red ("No mason").
func _add_warning(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", UIPalette.XP)
	_rows.add_child(l)


## A button for the building's seats (`what`: "queue" takes on an apprentice,
## "cancel" calls off the one coming) or its work ("stop", "resume"), after
## `label` if any (then a small
## button at the row's end, else one across it). Disabled, it still tells
## why in its tooltip.
func _add_action(label: String, text: String, tip: String, enabled: bool, what: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	if label != "":
		var l := Label.new()
		l.text = label
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.disabled = not enabled
	b.focus_mode = Control.FOCUS_NONE
	if label != "":
		b.theme_type_variation = "HudButton"
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void: _seat_action(what))
	b.set_meta("seat_action", what)
	row.add_child(b)
	_rows.add_child(row)


## A choice of buttons after `label` (a bog pit: what it digs), the one
## picked held down; each [text, what (_seat_action), picked, enabled,
## tooltip]. Disabled, one still tells why in its tooltip.
func _add_choice(label: String, opts: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var l := Label.new()
	l.text = label
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	for o: Array in opts:
		var b := Button.new()
		b.text = o[0]
		b.toggle_mode = true
		b.button_pressed = bool(o[2])
		b.disabled = not bool(o[3])
		b.tooltip_text = o[4]
		b.focus_mode = Control.FOCUS_NONE
		b.theme_type_variation = "HudButton"
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var what: String = o[1]
		b.pressed.connect(func() -> void: _seat_action(what))
		b.set_meta("seat_action", what)
		row.add_child(b)
	_rows.add_child(row)


## The building shown (null: none, or hidden).
func shown_building() -> PlacedBuilding:
	return _building if is_visible_in_tree() else null


## The seat button `what` ("queue": take an apprentice) on screen, if it is
## there and can be pressed (empty: not) - for ClickGuide.
func action_rect(what: String) -> Rect2:
	if not is_visible_in_tree():
		return Rect2()
	var stack: Array[Node] = [_rows]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var b := n as Button
		if b and not b.is_queued_for_deletion() and b.get_meta("seat_action", "") == what and b.is_visible_in_tree() and not b.disabled:
			return b.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, b.size)
	return Rect2()


## A row button pressed: take on an apprentice ("queue") or call off the
## one coming ("cancel"); stop a workplace ("stop", its crew back to
## helping) or start it again ("resume"). The rows show it next frame
## (rebuilding them now would pull the pressed button out from under its
## own click).
func _seat_action(what: String) -> void:
	if _building == null:
		return
	if what.begins_with("dig:"):
		map.villagers().set_dig(_building, what.trim_prefix("dig:"))
		_shown = [] # (the picked one shows at once)
		_timer = 0.0
		return
	match what:
		"queue":
			map.villagers().queue_apprentice(_building)
		"stop", "resume":
			map.villagers().set_stopped(_building, what == "stop")
		_:
			map.villagers().cancel_apprentice(_building)
	_timer = 0.0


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
	if _building == null or _building.def_id != "boatyard" or not is_instance_valid(_building.node):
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
