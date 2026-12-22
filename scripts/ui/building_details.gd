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
## pit has a choice of what it digs (mud or bog ore), a carpenter's workshop
## of what it does (building, bows or shields); a forge of
## tools or battle-axes, with those in store and the one in hand.
## Checked a few times a second while shown; the rows are rebuilt only when
## their content changed (so the name buttons stay clickable).

const ICON_DIR := "res://sprites/icons/icon_%s.png"
const ICON_FILE := {"reed": "grain"}
const REFRESH := 0.25
const NAME_COLOR := Color("e8cf9a")
const NAME_HOVER := Color("ffe9a8")

const ARCHER_TIP := "A free villager fetches a bow, learns here from a veteran archer and joins the archers.\nHits hard from afar, is easily hurt hand to hand, less by other archers."

var map: Land
var construction: Construction
var storage: Storage
## The ox carriers' trips, popped out beside this panel (TripPlanner; null:
## none on this map).
var trips: Control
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
## The boat kind the boat queue's button adds (Boats.KINDS), picked in the
## row of kinds over it (_kind_row: kind -> its toggle button).
var _boat_kind: StringName = Villagers.BOAT_KIND
var _kind_row: HBoxContainer
var _kind_buttons := {}
var _spearmen: Dictionary
var _archers: Dictionary
var _shields: Dictionary
var _axes: Dictionary
var _timer := 0.0
## What the rows currently show (rebuilt when this changes).
var _shown: Array = []


## A level's own rows for a building (_spec's kind; CircleRefuge), and what
## its buttons ("more:...") do.
var more := Callable()
var more_pressed := Callable()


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
	# The kind of boat to queue, then its queue (the button adds that kind).
	_kind_row = HBoxContainer.new()
	_kind_row.add_theme_constant_override("separation", 2)
	_kind_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_kind_row)
	var group := ButtonGroup.new()
	for kind: StringName in Boats.KINDS:
		var spec: Dictionary = Boats.SPECS[kind]
		var kb := Button.new()
		kb.text = {&"small": "Small", &"big": "Big"}.get(kind, String(kind))
		kb.toggle_mode = true
		kb.button_group = group
		kb.button_pressed = kind == _boat_kind
		kb.focus_mode = Control.FOCUS_NONE
		kb.theme_type_variation = "HudButton"
		kb.tooltip_text = "%s\n%s" % [spec.name, spec.tip]
		kb.pressed.connect(func() -> void:
			_boat_kind = kind
			_refresh())
		_kind_row.add_child(kb)
		_kind_buttons[kind] = kb
	_kind_row.visible = false
	_boats = _queue_box(box, ProductionQueue.boat_icon(), "Queue boat", Boats.SPECS[_boat_kind].cost,
		"The boatwright builds the boats queued here, one after the other.", _boat_state, _queue_boat)
	_spearmen = _queue_box(box, ZoneRing.spears_icon(), "Train spearman", Villagers.SPEAR_COST,
		"A free villager fetches wood for a spear, drills here and joins the spearmen.\nReaches farther than the others hand to hand.",
		_training_state.bind("spear"), _queue_training.bind("spear"))
	_shields = _queue_box(box, ZoneRing.shield_icon(), "Train shield-bearer", Villagers.SHIELD_COST,
		"A free villager fetches a shield, drills here under a spearman and joins the shield-bearers.\nVery slow. Arrows do him little harm, and he catches those flying past him at others.",
		_training_state.bind("shield"), _queue_training.bind("shield"))
	_axes = _queue_box(box, ZoneRing.axe_icon(), "Train axeman", Villagers.AXE_COST,
		"A free villager fetches a battle-axe, drills here under a spearman and joins the axemen.\nFast. Hits everyone round him, shield-bearers half as hard again.",
		_training_state.bind("axe"), _queue_training.bind("axe"))
	_archers = _queue_box(box, ZoneRing.bow_icon(), "Train archer", Villagers.ARCHER_COST,
		ARCHER_TIP, _training_state.bind("bow"), _queue_training.bind("bow"))
	visible = false


func show_building(b: PlacedBuilding) -> void:
	_building = b
	if b: # (its own settlement's builders and goods)
		construction = map.town_of(b).construction
		storage = map.town_of(b).storage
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
	var built := (construction == null or construction.site_info(_building).is_empty()) and not map.damage.broken(_building)
	var yard := built and _building.def_id == "boatyard"
	_kind_row.visible = yard
	if yard:
		var spec: Dictionary = Boats.SPECS[_boat_kind]
		_boats.cost = spec.cost
		_boats.tip = "%s: %s\nThe boatwright builds the boats queued here, one after the other." % [spec.name, spec.tip]
		(_boats.add as Button).text = "Queue " + String(spec.name).to_lower()
		for r: String in _boats.costs:
			(_boats.costs[r] as Label).text = str(int(spec.cost.get(r, 0)))
	_update_queue_box(_boats, yard,
		map.folk_at(_building).boat_shortfall(_building, 1, _boat_kind) if _building.def_id == "boatyard" else {})
	_update_queue_box(_spearmen, built and _building.def_id == "training_camp",
		map.folk_at(_building).training_shortfall(_building) if _building.def_id == "training_camp" else {})
	var archery := built and _building.def_id == "training_camp" and map.folk_at(_building).archery
	_update_queue_box(_shields, archery, map.folk_at(_building).training_shortfall(_building, 1, "shield") if archery else {})
	_update_queue_box(_axes, archery, map.folk_at(_building).training_shortfall(_building, 1, "axe") if archery else {})
	_update_queue_box(_archers, archery, map.folk_at(_building).training_shortfall(_building, 1, "bow") if archery else {})
	var spec := _spec()
	if more.is_valid():
		spec.append_array(more.call(_building))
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
		out.append(["row", "Being mended" if site.get("mends", false) else "Under construction", "%d / %d" % [site.built, site.total], ""])
		out.append(["bar", int(site.built), maxi(int(site.total), 1)])
		var lying := int(site.delivered) - int(site.built)
		if int(site.get("trees", 0)) > 0:
			var t := int(site.trees)
			out.append(["note", "%d %s to fell before building starts" % [t, "tree" if t == 1 else "trees"]])
		elif site.get("kept", false) or site.get("mends", false):
			pass # (a story's own crew builds it, or the helpers mend a breach: no carpenter is waited for)
		elif map.folk_at(_building).carpenter_count() == 0:
			out.append(["note", "The carpenter is making arms: nobody builds. Switch a workshop back to building."] \
				if map.folk_at(_building).bowyer_count() > 0 else ["note", "No carpenter left: helpers bring the materials, but nobody builds."])
		elif lying > 0:
			out.append(["note", "%d brought, waiting for a carpenter" % lying])
		# Put it first: ahead of the older sites (the user, 2026-12-21: "Put a
		# site first"); a palisade's breach ahead of the other mends.
		_first_spec(out, site.get("mends", false))
		var info := map.folk_at(_building).building_info(_building)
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
	if _building.def_id == "campfire":
		return out # (no crew, no beds: a level's own rows tell its wood - ForwardFires)
	if map.damage.hurt(_building) > 0.0 and _harm_spec(out):
		return out
	if Buildings.is_storage(_building.def_id):
		var held: Dictionary = storage.contents(_building) if storage else {}
		out.append(["row", "Food" if _building.def_id == "food_storage" else "Building materials", "%d / %d" % [storage.stored(_building), Storage.CAPACITY] if storage else "", ""])
		for r: String in held:
			out.append(["row", r.capitalize(), str(held[r]), r])
		if held.is_empty():
			out.append(["note", "Empty - food is brought here." if _building.def_id == "food_storage" else "Empty - wood, reed and mud are brought here."])
		elif storage and storage.room(_building) <= 0 and not map.damage.broken(_building):
			out.append(["note", "Full - more is left lying loose."])
		return out
	if _building.def_id == "training_camp":
		# Spearmen: queued here; free villagers train and join them.
		var ti := map.folk_at(_building).training_info(_building)
		if int(ti.queued) > 0 or int(ti.trained) > 0:
			_trainer_row(out, "spear")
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
				out.append(["note", "Waiting for a veteran spearman at the camp."])
		if int(ti.queued) == 0:
			out.append(["note", "Queue spearmen: a free villager trains here, then guards the camp."])
		if map.folk_at(_building).archery:
			_arm_spec(out, "shield", "Shield-bearer")
			_arm_spec(out, "axe", "Axeman")
			_archer_spec(out)
		return out
	var info := map.folk_at(_building).building_info(_building)
	# A craft's building: its master and apprentice seats instead of a crew.
	var seats := map.folk_at(_building).seat_info(_building)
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
		if _building.def_id == "gatherers":
			var at := Vector2(_building.node.global_position.x, _building.node.global_position.z)
			var forage := Villagers.forage_note(map.find_props, at, map.generator.settings.cell_size)
			if forage != "":
				out.append(["note", forage + "."])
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
		var fi := map.folk_at(_building).farm_info(_building)
		out.append(["row", "Field slots", "%d / %d" % [fi.fields, fi.max], "food"]) # (a whole field: 3)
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
		var bi := map.folk_at(_building).boat_info(_building)
		var fleet: Dictionary = bi.fleet
		var afloat := 0
		for k: StringName in fleet:
			afloat += int(fleet[k])
		out.append(["row", "Boats on the water", str(afloat), ""])
		if afloat > 0:
			var parts: Array = []
			for k: StringName in Boats.KINDS:
				if int(fleet.get(k, 0)) > 0:
					parts.append("%d %s" % [fleet[k], String(Boats.SPECS[k].name).to_lower()])
			out.append(["note", "Moored here: " + ", ".join(parts) + "."])
		if int(bi.queued) > 0:
			var next: StringName = (bi.kinds as Array)[0]
			out.append(["note", "Building: %s (%d queued)." % [String(Boats.SPECS[next].name).to_lower(), bi.queued]])
			if not seats.is_empty() and (seats.master as Array).is_empty() and not seats.get("stand_in", false):
				out.append(["note", "No boatwright here: the boats wait."])
			elif not bi.crafting and String(bi.waiting) != "":
				out.append(["note", "Waiting for %s." % bi.waiting])
	if _building.def_id == "ox_station" and map.ox_carts != null:
		map.ox_carts.spec(out, _building)
	if _building.def_id == "digpit":
		_dig_spec(out)
	if _building.def_id == "carpenter" and map.folk_at(_building).archery:
		_bow_spec(out)
	if _building.def_id == "forge":
		_forge_spec(out, seats)
	if info.beds > 0:
		out.append(["row", "Residents", "%d / %d" % [info.residents, info.beds], ""])
		if not info.people.is_empty() or not info.guards.is_empty():
			out.append(["names", info.people + info.guards])
	if info.job == "" and info.beds == 0 and seats.is_empty():
		out.append(["row", "No workers or beds", "", ""])
	return out


## Beasts have damaged it (BuildingDamage): how badly, what that stops, what
## mending it takes and what that waits for. True: nothing else goes on here
## meanwhile (a badly damaged one, but a storage, whose goods can be fetched).
func _harm_spec(out: Array) -> bool:
	var bad := map.damage.broken(_building)
	var store := Buildings.is_storage(_building.def_id)
	out.append(["warn", "Badly damaged" if bad else "Damaged"])
	if bad:
		var stops := "Nobody works here until it is mended."
		if store:
			stops = "Takes nothing in until it is mended."
		elif Villagers.BEDS.has(_building.def_id):
			stops = "Nobody sleeps here until it is mended."
		elif _building.def_id == "training_camp":
			stops = "Nobody trains here until it is mended."
		out.append(["note", stops])
	var info := construction.repair_info(_building) if construction else {}
	var units: int = int(info.total) - int(info.built) if not info.is_empty() else map.damage.units_for(_building)
	out.append(["row", "To mend it", str(units), str(info.get("stuff", map.damage.material_of(_building.def_id)))])
	if info.is_empty():
		out.append(["note", "The helpers see to it by day."])
	else:
		out.append(["bar", int(info.built), maxi(int(info.total), 1)])
		out.append(["note", SiteLabels.status(info, map.town_of(_building)) + "."])
		_first_spec(out, true)
	return bad and not store


## The button putting its site first (Construction.put_first) - a mend too
## (the user, 2026-12-22: "I wanna prioritize what is mended as well, not
## only what's build new") - or, once it is, that it is.
func _first_spec(out: Array, mends: bool) -> void:
	if construction == null or not construction.can_put_first(_building):
		return
	if mends:
		if construction.is_first(_building):
			out.append(["action", "", "Mended first", "The helpers mend it before any other repair.", false, "first"])
		else:
			out.append(["action", "", "Mend first", "The helpers mend it before any other repair, until it is whole.", true, "first"])
	elif construction.is_first(_building):
		out.append(["action", "", "Built first", "Its builders work here before any other new building.", false, "first"])
	else:
		out.append(["action", "", "Build first", "Its builders work here before any other new building, until it stands.", true, "first"])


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
		var hint := ""
		if not apprentice.is_empty():
			hint = "%s becomes the master once taught." % apprentice[1]
		elif int(map.folk_at(_building).craft_counts().get(craft, {}).get("masters", 0)) > 0:
			hint = "Every %s works elsewhere." % trade
		if hint != "":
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


## A training camp's men of `arm` (called `title`): those trained, the
## recruits and what they wait for - nothing while there are none.
func _arm_spec(out: Array, arm: String, title: String) -> void:
	var ti := map.folk_at(_building).training_info(_building, arm)
	if int(ti.queued) > 0 or int(ti.trained) > 0:
		_trainer_row(out, arm)
	if int(ti.trained) > 0:
		out.append(["row", (title + "s" if arm == "shield" else "Axemen") + " trained", str(ti.trained), ""])
	if not (ti.recruits as Array).is_empty():
		out.append(["row", title + " recruits", str((ti.recruits as Array).size()), ""])
		out.append(["names", ti.recruits])
	match String(ti.waiting):
		"shields":
			out.append(["note", "Waiting for a shield."])
		"battle_axes":
			out.append(["note", "Waiting for a battle-axe: a smith can make them."])
		"villager":
			out.append(["note", "Waiting for a free villager - everyone has a job."])
		"trainer":
			out.append(["note", "Waiting for a veteran %s at the camp." % title.to_lower()])


## A training camp's archers: their trainer, those trained, the recruits and
## what they wait for.
func _archer_spec(out: Array) -> void:
	var ti := map.folk_at(_building).training_info(_building, "bow")
	if int(ti.queued) > 0 or int(ti.trained) > 0:
		_trainer_row(out, "bow")
	out.append(["row", "Archers trained", str(ti.trained), ""])
	if not (ti.recruits as Array).is_empty():
		out.append(["row", "Archer recruits", str((ti.recruits as Array).size()), ""])
		out.append(["names", ti.recruits])
	match String(ti.waiting):
		"bows":
			out.append(["note", "Waiting for a bow."])
		"villager":
			out.append(["note", "Waiting for a free villager - everyone has a job."])
		"trainer":
			out.append(["note", "Waiting for a veteran archer at the camp."])
	if map.folk_at(_building).economy.amount("bows") == 0 and int(ti.queued) == 0:
		out.append(["note", "Bows and shields: a carpenter makes them. Battle-axes: a smith."])


## Who trains men of `arm` here: a veteran of that arm sent to the camp (a
## name to click) - else a warning (or that the first of an arm need none).
func _trainer_row(out: Array, arm: String) -> void:
	var sp := map.spearmen()
	var vets := sp.veterans_at(_building, arm)
	var title: String = {"spear": "spearman", "shield": "shield-bearer", "axe": "axeman", "bow": "archer"}[arm]
	if not vets.is_empty():
		out.append(["person", "Trainer:", [vets[0], vets[0].name], ""])
	elif sp.arm_count(arm, map.folk_at(_building)) == 0:
		out.append(["note", "Your first %s train without a veteran." % Spearmen.ARM_PLURAL[arm]])
	else:
		out.append(["warn", "No veteran %s here" % title])
		out.append(["note", "Veterans fought on %d nights. Select one and right-click the camp." % Spearmen.VETERAN_NIGHTS])


## A carpenter's workshop: building, or switched over to bows or shields -
## then those in store and the one in hand.
func _bow_spec(out: Array) -> void:
	var v := map.folk_at(_building)
	var bi := v.bench_info(_building)
	var opts := [["Build", "bench:", bi.makes == "", true, "The carpenter builds what is ordered."]]
	for item: String in Villagers.BENCH:
		opts.append([item.capitalize(), "bench:" + item, bi.makes == item, true,
			"The carpenter makes %s for %s (%d wood each) and builds nothing meanwhile." % [item,
				"archers" if item == "bows" else "shield-bearers", int(Villagers.BENCH[item].wood)]])
	out.append(["choice", "Makes", opts])
	if bi.makes == "":
		return
	if v.carpenter_count() == 0:
		out.append(["warn", "Nobody builds meanwhile"])
	out.append(["row", "%s in store" % String(bi.makes).capitalize(), "%d / %d" % [bi.stock, bi.cap], bi.makes])
	if int(bi.ready) > 0:
		out.append(["note", "%d %s made, by the bench." % [int(bi.ready), bi.item]])
	if bi.making or float(bi.progress) > 0.0:
		if bi.item != bi.makes:
			out.append(["note", "Finishing %s first." % Villagers.BENCH[bi.item].one])
		out.append(["bar", int(round(float(bi.progress) * 100.0)), 100])
	match String(bi.waiting):
		"full":
			out.append(["note", "Enough %s in store: the carpenter rests." % bi.makes])
		"wood":
			out.append(["note", "Waiting for wood."])


## A bog pit: what it digs, mud or bog ore (bog ore once a smith is about),
## and what that is for.
func _dig_spec(out: Array) -> void:
	var v := map.folk_at(_building)
	var dig := v.dig_of(_building)
	var opts: Array = []
	for d: Array in [["mud", "Mud", "Dig mud: for building (a forge is mostly mud)."],
			["ore", "Bog ore", "Dig bog ore: the smith makes tools of it, with wood."]]:
		var why := v.dig_reason(d[0])
		opts.append([d[1], "dig:" + String(d[0]), dig == d[0], why == "", d[2] if why == "" else why + "."])
	out.append(["choice", "Digs", opts])
	out.append(["note", "Bog ore for the smith's tools." if dig == "ore" else "Mud for building."])


## A forge: what it makes (tools or battle-axes, where there are axemen),
## those in store against what the smith keeps there, the one in hand, what
## they wait for, what one takes.
func _forge_spec(out: Array, seats: Dictionary) -> void:
	var v := map.folk_at(_building)
	var fi := v.forge_info(_building)
	var good: Dictionary = Villagers.FORGE_GOODS[fi.makes]
	if v.archery:
		out.append(["choice", "Makes", [
			["Tools", "forge:tools", fi.makes == "tools", true, "The smith makes tools: work wears them out."],
			["Battle-axes", "forge:battle_axes", fi.makes == "battle_axes", true,
				"The smith makes battle-axes for axemen, and no tools meanwhile."]]])
	var many := String(good.many)
	many = many.left(1).to_upper() + many.substr(1)
	out.append(["row", "%s in store" % many, "%d / %d" % [fi.stock, fi.cap], fi.makes])
	if int(fi.get("ready", 0)) > 0:
		out.append(["note", "%d made, by the anvil: carried to the store %d at a time." % [int(fi.ready), Villagers.CARRY_LOAD]])
	if bool(fi.making) or float(fi.progress) > 0.0:
		out.append(["note", "Making %s." % Villagers.FORGE_GOODS[fi.item].one])
		out.append(["bar", int(round(float(fi.progress) * 100.0)), 100])
	elif bool(fi.smith) or seats.is_empty() or not (seats.master as Array).is_empty():
		match String(fi.waiting):
			"full":
				out.append(["note", "Enough %s in store: the smith rests." % good.many])
			"ore":
				out.append(["note", "Waiting for bog ore: a bog pit can dig it."])
			"wood":
				out.append(["note", "Waiting for wood."])
	out.append(["row", "Made here", str(fi.made), ""])
	var cost := PackedStringArray()
	for r: String in good.cost:
		cost.append("%d %s" % [int(good.cost[r]), "bog ore" if r == "ore" else r])
	var one := String(good.one)
	out.append(["note", "%s takes %s." % [one.left(1).to_upper() + one.substr(1), " and ".join(cost)]])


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
	if what.begins_with("more:"):
		more_pressed.call(what)
		_timer = 0.0
		return
	if what.begins_with("dig:"):
		map.folk_at(_building).set_dig(_building, what.trim_prefix("dig:"))
		_shown = [] # (the picked one shows at once)
		_timer = 0.0
		return
	if what == "ox:trips":
		trips.toggle(_building)
		return
	if what == "ox:new":
		map.ox_carts.buy_ox(map.ox_carts.cart_at(_building))
		_timer = 0.0
		return
	if what.begins_with("forge:"):
		map.folk_at(_building).set_forge(_building, what.trim_prefix("forge:"))
		_shown = [] # (the picked one shows at once)
		_timer = 0.0
		return
	if what.begins_with("bench:"):
		map.folk_at(_building).set_bench(_building, what.trim_prefix("bench:"))
		_shown = [] # (the picked one shows at once)
		_timer = 0.0
		return
	match what:
		"queue":
			map.folk_at(_building).queue_apprentice(_building)
		"stop", "resume":
			map.folk_at(_building).set_stopped(_building, what == "stop")
		"first":
			construction.put_first(_building)
		_:
			map.folk_at(_building).cancel_apprentice(_building)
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
	var bi := map.folk_at(_building).boat_info(_building)
	return {"count": int(bi.queued), "progress": float(bi.progress)}


func _queue_boat(n: int) -> void:
	if _building:
		map.folk_at(_building).queue_boat(_building, n, _boat_kind)
		_refresh()


## What the queue of men with `arm` shows: how many queued, how far along the recruit
## furthest in training is.
func _training_state(arm := "spear") -> Dictionary:
	if _building == null or _building.def_id != "training_camp" or not is_instance_valid(_building.node):
		return {"count": 0, "progress": 0.0}
	var ti := map.folk_at(_building).training_info(_building, arm)
	return {"count": int(ti.queued), "progress": float(ti.progress)}


func _queue_training(n: int, arm := "spear") -> void:
	if _building:
		map.folk_at(_building).queue_training(_building, n, arm)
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
		map.folk_at(_building).select_worker(who)
	else:
		var sp := map.spearmen()
		sp.select(sp.index_of(who))
