class_name BuildingDetails
extends PanelContainer
## Details of the selected building (bottom left), the basics only (the
## user, 2026-12-22: "show only the basics within the ui"): its name - click
## it and the camera centres on the building - with a torch at the right
## that stops a workplace and starts it again (lit while they work) and a
## pickaxe that has it taken down (two clicks: the user, 2026-12-27), then
## rows made of a few shared pieces: a crew or its residents in a foldout
## (names to click: selects them; hovered, they are outlined in the world),
## a craft's master and apprentice ("Nils (Master)"), what a camp gathers
## there (Yield), a choice as icons (a bog pit: "Dig for:"), what goes on
## now in a line, what blocks it in red (some to click: what fixes it), a
## building site's goods come of those it needs. A boatyard and a training
## camp queue their boats and men in rows whose card is the button (click:
## one more, right-click: one less). Explanations sit in tooltips.
## Checked a few times a second while shown; the rows are rebuilt only when
## their content changed (so the buttons stay clickable). While the same
## building stays selected the panel doesn't shrink (a click doesn't move
## what is under the mouse).

const ICON_DIR := "res://sprites/icons/icon_%s.png"
const ICON_FILE := {"reed": "grain"}
const REFRESH := 0.25
const NAME_COLOR := Color("e8cf9a")
const NAME_HOVER := Color("ffe9a8")

const ARCHER_TIP := "Taught by a veteran archer.\nHits hard from afar, weak up close. Shoots further from high ground."
## A training camp's arms: [arm, row name, one of them, what fetching takes].
const ARMS := [
	["spear", "Spearmen", "spearman", "Drills without a teacher.\nLongest reach up close."],
	["shield", "Shield-bearers", "shield-bearer", "Taught by a veteran shield-bearer.\nSlow with the shield raised in a fight. Catches arrows, for others too."],
	["axe", "Axemen", "axeman", "Taught by a veteran axeman.\nFast. Hits all around him, shield-bearers hardest."],
	["bow", "Archers", "archer", ARCHER_TIP],
]

## Small pixel marks: the foldout's arrow (shut, open), the arrow after a
## warning that selects what fixes it, the crosshair by a hovered title.
const FOLD_SHUT := ["#..", "##.", "###", "##.", "#.."]
const FOLD_OPEN := ["#####", ".###.", "..#.."]
const GO_TO := ["..#..", "...#.", "#####", "...#.", "..#.."]
const LOCATE := ["....#....", "..#####..", ".#..#..#.", ".#.....#.", "###.#.###", ".#.....#.", ".#..#..#.", "..#####..", "....#...."]

## The arrow on an upgrade's button.
## Room round what stands on the upgrade's button.
const UPGRADE_PAD := 5
const UPGRADE := ["....#....", "...###...", "..#####..", ".#######.", "...###...", "...###...", "...###..."]

## The pickaxe that has a building taken down, and in the colours of its
## states: can be, asked "sure?", can't be.
const PICK := [
	"..mmmmm.....",
	".mllllmmm...",
	"......hmmm..",
	".....hhdmmm.",
	"....hhd..mm.",
	"...hhd...mm.",
	"..hhd....mm.",
	".hhd.....m..",
	"hhd.........",
	"hd..........",
]
const PICK_COLORS := {"m": Color("9aa0a8"), "l": Color("d8dce0"), "h": Color("a8703c"), "d": Color("6e4626")}
const PICK_SURE := {"m": Color("d24a40"), "l": Color("f08a74"), "h": Color("f0e2c2"), "d": Color("b8a486")}
const PICK_OFF := {"m": Color("6a5c56"), "l": Color("7c6e66"), "h": Color("5a4a42"), "d": Color("483a34")}
## The second click has to come within this long (s, real time).
const SURE_FOR := 4.0

var map: Land
var construction: Construction
var storage: Storage
## Calls a site off (Zones.cancel_site).
var zones: Zones
## The camera (the title clicked: it centres on the building) and the view
## (what a hovered row stands for is outlined in the world); unset: neither.
var rig: CameraController
var pixel_view: PixelView
## The ox carriers' trips, popped out beside this panel (TripPlanner; null:
## none on this map).
var trips: Control
## The selection panels' fixed width (px; this and NpcDetails, bottom
## left): what doesn't fit wraps, the panel doesn't grow.
const WIDTH := 185.0

## Foldouts open or shut, by what they list ("residents", "crew"): kept
## over the session - open one hut's residents and the next opens so too.
static var _open := {}

var _building: PlacedBuilding
var _title: Label
var _locate: TextureRect
var _torch: Button
var _pick: Button
## "Sure?" over the panel after the first click on the pickaxe, up until
## _sure_till (ms of the engine's clock; 0: not asked).
var _sure: PanelContainer
var _sure_rows: VBoxContainer
var _sure_till := 0
var _rows: VBoxContainer
## The queue rows (kept across row rebuilds so the queues animate): key
## ("boat:small", "arm:spear") -> {row, queue, name, costs (resource ->
## Label), cost, tip}.
var _queues: VBoxContainer
var _qrows := {}
var _timer := 0.0
## What the rows currently show (rebuilt when this changes).
var _shown: Array = []
## The panel's height so far while this building is selected (it doesn't
## shrink meanwhile).
var _tall := 0.0
## Frames left before the height counts (the rows of a newly selected
## building laid out first).
var _settle := 0
## The bench good each workshop made last (its torch lit again: that).
var _last_arm := {}
## Field outlines' ground shapes while "Fields" is hovered.
var _field_marks: Array = []
var _ghost: StandardMaterial3D
var _icons := {}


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
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 3)
	box.add_child(head)
	_title = Label.new()
	_title.theme_type_variation = "TitleLabel"
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title.mouse_filter = Control.MOUSE_FILTER_STOP
	_title.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_title.gui_input.connect(_on_title_input)
	_title.mouse_entered.connect(_show_locate.bind(true))
	_title.mouse_exited.connect(_show_locate.bind(false))
	head.add_child(_title)
	_locate = TextureRect.new()
	_locate.texture = _pix(LOCATE, UIPalette.GOLD)
	_locate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_locate.visible = false
	_title.add_child(_locate)
	_torch = Button.new()
	_torch.theme_type_variation = "SlotButton"
	_torch.custom_minimum_size = Vector2(20, 20)
	_torch.toggle_mode = true
	_torch.focus_mode = Control.FOCUS_NONE
	_torch.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_torch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_torch.pressed.connect(_on_torch)
	_torch.visible = false
	head.add_child(_torch)
	_pick = Button.new()
	_pick.theme_type_variation = "SlotButton"
	_pick.custom_minimum_size = Vector2(20, 20)
	_pick.focus_mode = Control.FOCUS_NONE
	_pick.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pick.pressed.connect(_on_pick)
	_pick.visible = false
	head.add_child(_pick)
	# (Over the panel, not a row in it: the panel grows upward, a row would
	# move the pickaxe from under the cursor.)
	_sure = PanelContainer.new()
	_sure.top_level = true
	_sure.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sure.visible = false
	add_child(_sure)
	_sure_rows = VBoxContainer.new()
	_sure_rows.add_theme_constant_override("separation", 1)
	_sure.add_child(_sure_rows)
	box.add_child(HSeparator.new())
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 1)
	box.add_child(_rows)
	# The queues: a row per boat kind, per arm - the card is the button.
	_queues = VBoxContainer.new()
	_queues.add_theme_constant_override("separation", 2)
	box.add_child(_queues)
	for kind: StringName in Boats.KINDS:
		var spec: Dictionary = Boats.SPECS[kind]
		var icon := ProductionQueue.boat_icon() if kind == &"small" else _icon("big_boat")
		_qrows["boat:" + kind] = _queue_row(icon, String(spec.name).left(1).to_upper() + String(spec.name).substr(1), spec.cost,
			String(spec.tip),
			_boat_state.bind(kind), _queue_boat.bind(kind))
	for a: Array in ARMS:
		var icon: Texture2D = {"spear": BuildBar.spears_icon(), "shield": BuildBar.shield_icon(),
			"axe": BuildBar.axe_icon(), "bow": BuildBar.bow_icon()}[a[0]]
		_qrows["arm:" + a[0]] = _queue_row(icon, a[1], _arm_cost(a[0]), a[3],
			_training_state.bind(a[0]), _queue_training.bind(a[0]))
	_ghost = StandardMaterial3D.new()
	_ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost.albedo_color = Color(1, 1, 1, 0)
	_ghost.no_depth_test = true
	visible = false


func show_building(b: PlacedBuilding) -> void:
	_building = b
	if b: # (its own settlement's builders and goods)
		construction = map.town_of(b).construction
		storage = map.town_of(b).storage
	_show_rows([]) # (one with no rows of its own kept the last one's)
	_shown = []
	_tall = 0.0
	_settle = 3
	custom_minimum_size.y = 0.0
	_unlink()
	_ask_sure(false)
	visible = b != null
	_refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	# Steady: grown, it keeps its height while the building stays selected.
	if _settle > 0:
		_settle -= 1
		# (New wrapped lines are as tall as the screen until laid out; when the
		# panel's least height is then the last building's, the engine takes it
		# for no change, and the panel stayed that tall.)
		var least := get_combined_minimum_size().y
		if size.y > least + 0.5:
			var bottom := position.y + size.y
			size.y = least
			position.y = bottom - least
	elif size.y > _tall + 0.5:
		_tall = size.y
		custom_minimum_size.y = _tall
	if _sure.visible:
		if Time.get_ticks_msec() > _sure_till:
			_ask_sure(false)
			_update_pick()
		else:
			_sure.size = Vector2(size.x, 0.0)
			_sure.global_position = global_position - Vector2(0.0, _sure.size.y + 2.0)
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
	var built := (construction == null or construction.site_info(_building).is_empty()) and not map.damage.broken(_building)
	if construction != null and construction.coming_down(_building):
		built = false # (closed)
	_update_torch(built)
	_update_pick()
	var v := map.folk_at(_building)
	var yard := built and _building.def_id == "boatyard"
	for kind: StringName in Boats.KINDS:
		if yard:
			_price("boat:" + kind, v.boat_cost(kind))
		_update_queue("boat:" + kind, yard, v.boat_shortfall(_building, 1, kind) if yard else {})
	var camp := built and _building.def_id == "training_camp"
	for a: Array in ARMS:
		var shown: bool = camp and (a[0] == "spear" or v.archery)
		_update_queue("arm:" + a[0], shown, v.training_shortfall(_building, 1, a[0]) if shown else {},
			_arm_tip(a[0]) if shown else "")
	var spec := _spec()
	if more.is_valid():
		spec.append_array(more.call(_building))
	if spec == _shown:
		return
	_shown = spec
	_show_rows(spec)


## Builds the rows from their spec (_spec).
func _show_rows(spec: Array) -> void:
	_unlink()
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for r: Array in spec:
		match r[0]:
			"row": _add_row(r)
			"bar": _add_bar(r[1], r[2])
			"names": _add_names(r[1])
			"fold": _add_fold(r[1], r[2], r[3], r[4])
			"seat": _add_seat(r[1], r[2], r[3])
			"note": _add_note(r[1])
			"status": _add_note(r[1], UIPalette.TEXT)
			"person": _add_seat(r[2], String(r[1]).trim_suffix(":"), r[3])
			"warn": _add_warning(r[1], r[2] if r.size() > 2 else "", r.size() > 3 and bool(r[3]))
			"action": _add_action(r[1], r[2], r[3], r[4], r[5])
			"choice": _add_choice(r[1], r[2])
			"pick": _add_pick(r[1], r[2])
			"yield": _add_yield(r[1], r[2], r[3])
			"upgrade": _add_upgrade(r[1], r[2], r[3], r[4], r[5], r[6])
			"needs": _add_needs(r[1], r[2], r[3], r[4] if r.size() > 4 else [])
			"cost": _add_cost(r[1], r[2])
			"grid": _add_grid(r[1])
			"trip": _add_trip(r[1], r[2])


## The rows to show, as plain data:
## ["row", label, value, icon, tip, link, button, alert] (_add_row; all
## after value may be left off), ["fold", list, label, value, people],
## ["seat", [who, name], role, tip], ["status", text], ["note", text],
## ["warn", text, go, hidden], ["pick", label, [[icon, what, picked,
## enabled, tip], ...]], ["yield", 0..3, words, label], ["needs", label, have,
## need, button], ["cost", label, goods], ["grid", [[resource, n], ...]],
## ["trip", place, [resource, ...]], ["bar", value, max],
## ["action", label, button text, tooltip, enabled, what] (_add_action),
## ["upgrade", words, tip, enabled, have, need, reason] (_add_upgrade),
## ["names", people], ["choice", label, opts] (a level's own rows).
## A person is [villager index or Spearmen.Spearman, name]; a button
## [text, tip, enabled, what, pressed].
func _spec() -> Array:
	var out: Array = []
	var v := map.folk_at(_building)
	var site: Dictionary = construction.site_info(_building) if construction else {}
	if not site.is_empty():
		_site_spec(out, site)
		return out
	var down := construction.takedown_info(_building) if construction else {}
	if not down.is_empty():
		_down_spec(out, down)
		return out
	if _building.def_id == "fire":
		out.append(["row", "Keeps the village warm", "", ""])
		var hearth := map.town_of(_building).hearth
		if hearth != null and hearth.word() != "":
			out.append(["warn", hearth.word()])
		out.append(["note", "Burns wood or peat, whichever there is more of."])
		return out
	if _building.def_id == "campfire":
		return out # (no crew, no beds: a level's own rows tell its wood - ForwardFires)
	if map.damage.hurt(_building) > 0.0 and _harm_spec(out):
		return out
	if Buildings.is_storage(_building.def_id):
		_storage_spec(out)
		return out
	if _building.def_id == "training_camp":
		_training_spec(out)
		return out
	var info := v.building_info(_building)
	# A craft's building: its master and apprentice seats instead of a crew.
	var seats := v.seat_info(_building)
	if not seats.is_empty():
		_seat_spec(out, seats)
	elif info.job != "" and _building.def_id != "clan_hall":
		var farm := _building.def_id == "farm" # (one farmer per field, even none)
		var count := "%d / %d" % [info.workers, info.max_workers] if info.max_workers > 0 or farm else str(info.workers)
		out.append(["fold", "crew", _plural(info.job), count, info.crew])
		var y := v.camp_yield(_building)
		if not y.is_empty():
			out.append(["yield", y[0], y[1], "Iron" if _building.def_id == "digpit" else "Yield"])
	if _building.def_id == "farm":
		_farm_spec(out)
	if _building.def_id == "boatyard":
		var bi := v.boat_info(_building)
		var afloat := 0
		for k: StringName in bi.fleet:
			afloat += int(bi.fleet[k])
		out.append(["row", "Boats on the water", str(afloat), ""])
		if int(bi.queued) > 0:
			if not seats.is_empty() and (seats.master as Array).is_empty() and not seats.get("stand_in", false):
				out.append(["warn", "No boatwright here: the boats wait."])
			elif not bi.crafting and String(bi.waiting) != "":
				out.append(["status", "Waiting for %s: a ropemaker's work." % bi.waiting if bi.waiting in ["rope", "nets"] else "Waiting for %s." % bi.waiting])
	if _building.def_id == "ox_station" and map.ox_carts != null:
		map.ox_carts.spec(out, _building)
	if _building.def_id == "lookout" and map.watch != null:
		_watch_spec(out)
	if _building.def_id == "digpit":
		_dig_spec(out)
	if _building.def_id == "gatherers" and map.generator.settings.wild_finds:
		_forage_spec(out)
	if _building.def_id == "healer":
		_healer_spec(out)
	if _building.def_id == "carpenter" and v.archery:
		_bow_spec(out)
	if _building.def_id == "forge":
		_forge_spec(out, seats)
	if _building.def_id == "charcoal":
		_clamp_spec(out, seats)
	if _building.def_id == "ropewalk":
		_rope_spec(out, seats)
	if _building.def_id == "sawmill":
		var li := v.logs.info(_building)
		if not li.is_empty():
			out.append(["row", "Trunks waiting", str(li.logs), ""])
			out.append(["row", "On their way", str(li.coming), ""])
			out.append(["row", "A trunk gives", "%d planks" % Villagers.MILL_PLANKS, "planks", "A sawing woodcamp gets %d." % Villagers.SAWN_PLANKS])
			if int(li.logs) + int(li.coming) == 0:
				out.append(["status", "Waiting for trunks from a woodcamp." if v.wants_sawn() else v.why_unsawn()])
	if _building.def_id == "woodcamp" and v.logs.at_camp(_building) > 0:
		out.append(["row", "Trunks for the mill", str(v.logs.at_camp(_building)), ""])
	if _building.def_id == "woodcamp" and _building.upgrade != "":
		out.append(["row", "A trunk gives", "%d planks" % Villagers.SAWN_PLANKS, "planks", "The rest of the tree stays wood."])
	if info.beds > 0:
		out.append(["fold", "residents", "Residents", "%d / %d" % [info.residents, info.beds], info.people])
	if construction != null and Buildings.UPGRADES.has(_building.def_id):
		_upgrade_spec(out)
	if info.job == "" and info.beds == 0 and seats.is_empty() and _building.def_id != "lookout":
		out.append(["row", "No workers or beds", "", ""])
	return out


## A building site (or a palisade's breach mended): its two phases - the
## materials that have come, the button putting it first, how far it is built
## (the user, 2026-12-27: "Show both counts always") - the goods come of
## those it needs until all are there, and what keeps it from going on.
func _site_spec(out: Array, site: Dictionary) -> void:
	var v := map.folk_at(_building)
	var mends: bool = site.get("mends", false)
	out.append(["row", "Materials", "%d / %d" % [site.delivered, site.total], "", "", "", _first_button(mends)])
	var need: Dictionary = {String(site.stuff): int(site.total)} if mends and site.get("stuff", "") != "" \
		else site.get("upgrade", {"cost": Buildings.cost(_building.def_id)}).get("cost", {})
	if not need.is_empty() and int(site.delivered) < int(site.total):
		out.append(["needs", "Needs", _have(need, site.todo), need])
	out.append(["row", "Mended" if mends else ("Building " + String(site.upgrade.name) if site.has("upgrade") else "Building"), "%d / %d" % [site.built, site.total], "", ""])
	if int(site.get("trees", 0)) > 0:
		var t := int(site.trees)
		out.append(["status", "%d %s to fell before building starts." % [t, "tree" if t == 1 else "trees"]])
	elif site.get("kept", false) or mends:
		pass # (a story's own crew builds it, or the helpers mend a breach: no carpenter is waited for)
	elif site.trade == "carpenter" and v.carpenter_count() == 0:
		out.append(["warn", "No carpenter left: nobody builds"])
	elif not site.trade in ["carpenter", Buildings.ANYONE] and not v.has_master(site.trade):
		out.append(["warn", "Needs a %s to build it" % Buildings.craft_name(site.trade).to_lower()])
	else:
		out.append(["status", SiteLabels.status(site, map.town_of(_building)) + "."])
	if site.has("upgrade"):
		if site.droppable:
			out.append(["action", "Upgrade", "Call off", "What lies here goes back into the store.", true, "upgrade_off"])
	elif zones != null and not mends and not Zones.is_palisade(_building.def_id) and not _building.has_meta(Zones.NO_CANCEL):
		out.append(["action", "Building site", "Call off", "What lies here goes back into the store.", true, "call_off"])


## A building that can be upgraded (Buildings.UPGRADES): the button, what it
## takes and of that what the store has; under way, how far it is.
func _upgrade_spec(out: Array) -> void:
	var info := construction.upgrade_info(_building)
	if not info.is_empty():
		_site_spec(out, info)
		return
	var v := map.folk_at(_building)
	if not v.can_upgrade(_building):
		return
	var id := _building.def_id
	var up := Buildings.upgrade_of(id)
	var by := Buildings.upgrader_of(id)
	var tip := "{battle_axes}Makes battle-axes for axemen.\n{tools}Can still make tools."
	if id == "carpenter":
		tip = "{trebuchets}Makes trebuchets.\n{bows}Can still make all the rest."
	if id == "woodcamp":
		tip = "{planks}Saws a trunk into %d planks.\n{wood}The rest of the tree stays wood." % Villagers.SAWN_PLANKS
	if up.has("to"):
		tip = "{villagers}%d beds instead of %d.\nSpecialists move in first." % [Villagers.BEDS[up.to], Villagers.BEDS[id]]
	var able := by == Buildings.ANYONE or v.has_master(by)
	var shop := v.has_workshop()
	var whole := map.damage.hurt(_building) <= 0.0
	# (The name on the button: beside a plain "Upgrade" it read as a fact about
	# the hut; the user, 2026-12-27.)
	var why := ""
	if not able:
		why = "Needs a " + Buildings.craft_name(by).to_lower()
	elif not shop:
		why = Zones.NO_SHOP
	elif not whole:
		why = "Mended first."
	var have := {}
	for r: String in up.cost:
		have[r] = mini(storage.available(r) if storage else 0, int(up.cost[r]))
	out.append(["upgrade", "Upgrade to " + String(up.name), tip, why == "", have, up.cost, why])


## Being taken down (Construction.take_down): the units off it, what still
## comes back, what keeps it from going on.
func _down_spec(out: Array, down: Dictionary) -> void:
	out.append(["row", "Taking down", "%d / %d" % [down.built, down.total], "", "", "", _first_button(false)])
	if not (down.back as Dictionary).is_empty():
		out.append(["cost", "Still to come", down.back])
	if map.folk_at(_building).carpenter_count() == 0:
		out.append(["warn", "No carpenter left: nobody takes it down"])
	elif not down.busy:
		out.append(["warn", Zones.NO_SHOP] if down.no_shop else ["status", "Waiting for a carpenter."])


## Of each good `need` lists, those come already (not in `todo`, the units
## still to bring).
static func _have(need: Dictionary, todo: Array) -> Dictionary:
	var out := {}
	for r: String in need:
		out[r] = maxi(int(need[r]) - todo.count(r), 0)
	return out


## The button putting its site first (Construction.put_first) - a mend too
## (the user, 2026-12-22: "I wanna prioritize what is mended as well, not
## only what's build new"): held down once it is. [] if it can't be.
func _first_button(mends: bool) -> Array:
	if construction == null or not construction.can_put_first(_building):
		return []
	if construction.coming_down(_building):
		var is_it := construction.is_first(_building)
		return ["Prioritize", "The carpenters take it down before any other work.", not is_it, "first", is_it]
	if construction.is_first(_building):
		return ["Prioritize", "Mended before any other repair." if mends else "Its builders work here before any other new building.", false, "first", true]
	return ["Prioritize", "The helpers mend it before any other repair, until it is whole." if mends \
		else "Its builders work here before any other new building, until it stands.", true, "first", false]


## Beasts have damaged it (BuildingDamage): how badly and what that stops,
## what mending it needs (come of it so far) and what that waits for. True:
## nothing else goes on here meanwhile (a badly damaged one, but a storage,
## whose goods can be fetched).
func _harm_spec(out: Array) -> bool:
	var bad := map.damage.broken(_building)
	var store := Buildings.is_storage(_building.def_id)
	var what := "Damaged"
	if bad:
		var stops := "nobody works here"
		if store:
			stops = "takes nothing in"
		elif Villagers.BEDS.has(_building.def_id):
			stops = "nobody sleeps here"
		elif _building.def_id == "training_camp":
			stops = "nobody trains here"
		what = "Badly damaged: %s." % stops
	out.append(["warn", what])
	var info := construction.repair_info(_building) if construction else {}
	var stuff := str(info.get("stuff", map.damage.material_of(_building.def_id)))
	if info.is_empty():
		out.append(["needs", "Needs", {}, {stuff: map.damage.units_for(_building)}])
		out.append(["status", "The helpers see to it by day."])
	else:
		var need := {stuff: int(info.total)}
		out.append(["needs", "Needs", _have(need, info.todo), need, _first_button(true)])
		out.append(["row", "Mended", "%d / %d" % [info.built, info.total], "", ""])
		out.append(["status", SiteLabels.status(info, map.town_of(_building)) + "."])
	return bad and not store


## A storage: how full, a tooltip when full or empty, its goods in a grid.
func _storage_spec(out: Array) -> void:
	var food := _building.def_id == "food_storage"
	var held: Dictionary = storage.contents(_building) if storage else {}
	var full := storage != null and storage.room(_building) <= 0 and not map.damage.broken(_building)
	var tip := "Full - more is left lying loose." if full and not held.is_empty() else ""
	if held.is_empty():
		tip = "Empty - food is brought here." if food else "Empty - wood, reed and mud are brought here."
	out.append(["row", "Food" if food else "Building materials", "%d / %d" % [storage.stored(_building), Storage.CAPACITY] if storage else "",
		"", tip, "", [], full])
	if not held.is_empty():
		var goods: Array = []
		for r: String in held:
			goods.append([r, int(held[r])])
		out.append(["grid", goods])


## A training camp: what keeps an arm from training (no veteran of it
## here, while men of it are queued: the user, 2026-12-22, "I did not try to
## make archers"; click it, the nearest is selected), what the queued wait for; the
## queues themselves are rows of their own (_update_queue).
func _training_spec(out: Array) -> void:
	var v := map.folk_at(_building)
	var sp := map.spearmen()
	var waits := PackedStringArray()
	for a: Array in ARMS:
		var arm: String = a[0]
		if arm != "spear" and not v.archery:
			continue
		var ti := v.training_info(_building, arm)
		if int(ti.queued) > 0 and sp.veterans_at(_building, arm).is_empty() and (sp.arm_count(arm, v) > 0 or not sp.first_alone):
			if sp.first_alone or range(sp.count()).any(func(i: int) -> bool: return sp.man(i).veteran and sp.man(i).arm == arm):
				out.append(["warn", "No veteran %s here" % a[2], "go:vet:" + arm])
			else:
				out.append(["note", "No veteran %s yet: a mercenary camp trains one." % a[2]])
		var why := ""
		match String(ti.waiting):
			"wood": why = "Waiting for wood for a spear."
			"shields": why = "Waiting for a shield."
			"battle_axes": why = "Waiting for a battle-axe: a weapon smithy makes them."
			"bows": why = "Waiting for a bow."
			"villager": why = "Waiting for a free villager - everyone has a job."
		if why != "" and not waits.has(why):
			waits.append(why)
	for why in waits:
		out.append(["note", why])


## What a training row's name tells on hover: trained, recruits, trainer.
func _arm_tip(arm: String) -> String:
	var ti := map.folk_at(_building).training_info(_building, arm)
	var lines := PackedStringArray(["%d trained" % int(ti.trained)])
	if not (ti.recruits as Array).is_empty():
		lines.append("Recruits: " + ", ".join((ti.recruits as Array).map(func(p: Array) -> String: return String(p[1]))))
	var vets := map.spearmen().veterans_at(_building, arm)
	if not vets.is_empty():
		lines.append("Trainer: " + vets[0].name)
	elif map.spearmen().first_alone and map.spearmen().arm_count(arm, map.folk_at(_building)) == 0:
		lines.append("Your first %s train without a veteran." % Spearmen.ARM_PLURAL[arm])
	else:
		lines.append("Veterans fought on %d nights. Select one and right-click the camp." % Spearmen.VETERAN_NIGHTS)
	return "\n".join(lines)


## A farm: its fields (ploughed of the slots it can have; hovered, they are
## outlined), what its farmers are at, fresh soil.
func _farm_spec(out: Array) -> void:
	var fi := map.folk_at(_building).farm_info(_building)
	out.append(["row", "Fields", "%d / %d" % [fi.ploughed, fi.max], "fields", "", "fields"])
	if float(fi.ploughing) >= 0.0:
		out.append(["status", "Ploughing a new field."])
	elif int(fi.ripe) == 0:
		out.append(["status", "No field yet, so no farmers."])
	elif int(fi.fields) >= int(fi.max):
		out.append(["status", "All its fields are ploughed."])
	elif not fi.room:
		out.append(["status", "No open meadow next to the farm for another field."])
	else:
		var n := int(fi.next)
		out.append(["status", "A new field after %d more %s." % [n, "harvest" if n == 1 else "harvests"]])
	if int(fi.fresh) > 0:
		out.append(["note", "Fresh soil: double crops for %d more %s." % [fi.fresh, "harvest" if int(fi.fresh) == 1 else "harvests"]])


## The seats of a craft's building (Villagers.seat_info) as rows: its master
## - or that there is none - then its apprentice (how far: on hover), one on
## the way (with a button to call them off), or a button to take one on.
func _seat_spec(out: Array, seats: Dictionary) -> void:
	var craft: String = seats.craft
	var trade := Buildings.craft_name(craft).to_lower()
	var master: Array = seats.master
	var apprentice: Array = seats.apprentice
	if not master.is_empty():
		out.append(["seat", [master[0], master[1]], "Master", ""])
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
		var tip := "%d of %d days" % [floori(float(apprentice[2])), roundi(float(apprentice[3]))]
		if seats.get("stand_in", false):
			tip += "\nStanding in: keeps it going alone."
		elif seats.get("alone", false):
			tip += "\nLearning alone: half as fast."
		out.append(["seat", [apprentice[0], apprentice[1]], "Apprentice", tip])
	elif seats.get("queued", false):
		out.append(["action", "Apprentice coming", "Cancel", "Call it off: they stay a helper.", true, "cancel"])
	else:
		var days := roundi(float(Buildings.CRAFTS.get(craft, {}).get("teach_days", 0.0)))
		var tip := "The nearest free helper comes to learn here: %d days, then they are a %s too.\n" % [days, trade] \
			+ "Past halfway they keep it going alone while the master is away."
		var held: String = seats.get("held_by", "")
		if not seats.get("can_queue", false):
			tip += "\n" + ("No master here to teach." if master.is_empty() \
				else "%s, taught here, needs a %s of their own first." % [held, String(seats.get("place", "workshop"))] if held != "" \
				else "Nobody free to learn right now.")
		out.append(["action", "Apprentice", "Take on", tip, bool(seats.get("can_queue", false)), "queue"])


## A carpenter's workshop where there are arms to make: bows or shields as
## icons (the torch: whether he makes them, else he builds), what that stops,
## what he is at.
func _bow_spec(out: Array) -> void:
	var v := map.folk_at(_building)
	var bi := v.bench_info(_building)
	var opts: Array = []
	for item: String in Villagers.BENCH:
		var single: bool = Villagers.BENCH[item].get("single", false)
		if (single and not v.ram_out.is_valid()) or (Villagers.BENCH[item].get("upgraded", false) and _building.upgrade == ""):
			continue
		var takes := ""
		var cost := v.bench_cost(item)
		for res: String in cost:
			takes += "\n{%s}%d %s" % ["bog_ore" if res == "ore" else res, int(cost[res]), Villagers.stuff_name(res)]
		opts.append([item, "bench:" + item, bi.makes == item, true, "{%s}%s\nOne takes%s%s" % [item, \
			GoodTip.title(item), takes, {"rams": "\nSix men carry it.",
			"trebuchets": "\nFour men push it. Throws far, over walls."}.get(item, "")]])
	out.append(["pick", "Makes:", opts])
	# (The warning's line is kept while he builds: switching him over
	# doesn't move the icons under the mouse.)
	# (With nobody else to build he does in between: Villagers.BENCH_BUILDS.)
	out.append(["warn", "Building goes on slower", "", v.bowyer_count() == 0 or v.free_builder()])
	if bi.makes == "":
		return
	if bi.making or float(bi.progress) > 0.0:
		if bi.item != bi.makes:
			out.append(["status", "Finishing %s first." % Villagers.BENCH[bi.item].one])
		else:
			out.append(["status", "Making %s." % Villagers.BENCH[bi.item].one])
	elif String(bi.waiting) != "":
		out.append(["status", "Waiting for %s." % Villagers.stuff_name(bi.waiting)])


## A bog pit: what it digs, mud or bog ore (bog ore once a smith is about);
## peat comes along with either.
func _dig_spec(out: Array) -> void:
	var v := map.folk_at(_building)
	var dig := v.dig_of(_building)
	var opts: Array = []
	for d: Array in [["mud", "mud", "Mud"], ["ore", "bog_ore", "Bog ore"]]:
		var why := v.dig_reason(d[0], _building)
		opts.append([d[1], "dig:" + String(d[0]), dig == d[0], why == "", "{%s}%s" % [d[1], d[2]] + ("" if why == "" else "\n%s." % why)])
	out.append(["pick", "Dig for:", opts])
	if v.iron_dug_out(_building):
		out.append(["status", "The iron here is dug out."])
	if v.economy.in_play(Economy.PEAT):
		out.append(["note", "One load in %d is peat." % Villagers.PEAT_EVERY])


## A gatherers' hut: what they gather.
func _forage_spec(out: Array) -> void:
	var v := map.folk_at(_building)
	var after := v.forage_of(_building)
	var opts: Array = []
	for d: Array in [["food", "Mushrooms", "Food for the store"], ["herbs", "Herbs", "A healer treats the hurt with them"],
			["stone", "Loose stones", "Without a quarry, till none are left"]]:
		var why := v.forage_reason(d[0])
		opts.append([d[0], "forage:" + String(d[0]), after == d[0], why == "", "{%s}%s\n%s." % [d[0], d[1], d[2] if why == "" else why]])
	out.append(["pick", "Gather:", opts])
	if v.forage_gone(_building):
		out.append(["status", "%s: they pick mushrooms." % ("No herbs grown now" if after == "herbs" else "No loose stones left here")])


## A healer's hut: who lies in it, and what keeps them from being treated.
func _healer_spec(out: Array) -> void:
	var v := map.folk_at(_building)
	var lying := v.patients(_building).map(func(w: Villagers.Worker) -> Array: return [v.index_of_worker(w), w.name])
	out.append(["fold", "patients", "Patients", "%d / %d" % [lying.size(), Villagers.SICKBEDS], lying])
	if v.healer_of(_building) == null:
		out.append(["status", "Nobody is treated without a healer."])
	elif v.economy.amount("herbs") <= 0:
		out.append(["warn", "No herbs in store: nobody is treated"])
	else:
		out.append(["note", "The hurt come here by themselves. By day the healer also goes out to hurt soldiers."])


## A lookout: who keeps watch up there.
func _watch_spec(out: Array) -> void:
	var who: Object = map.watch.keeper(_building)
	if who == null:
		out.append(["note", "Sees farther with somebody up there: select anyone and right-click it."])
		return
	if who is Villagers.Worker:
		var w := who as Villagers.Worker
		out.append(["seat", [w.folk.index_of_worker(w), w.name], "On watch", "Keeps watch by day, sleeps at home."])
	elif who is Spearmen.Spearman:
		out.append(["seat", [who, (who as Spearmen.Spearman).name], "On watch", ""])
	else:
		out.append(["row", "On watch", "You", ""])
	out.append(["status", "Sees farther now." if map.watch.manned(_building) else "Nobody up there right now."])
	out.append(["action", "", "Call down", "", true, "watch_off"])


## A forge: what it makes and what the smith is at.
func _forge_spec(out: Array, seats: Dictionary) -> void:
	var v := map.folk_at(_building)
	var fi := v.forge_info(_building)
	var good: Dictionary = v.forge_good(fi.makes)
	if _building.upgrade != "":
		var opts: Array = []
		for item: String in ["battle_axes", ToolWear.RES]:
			opts.append([item, "forge:" + item, fi.makes == item, true, "{%s}%s\n" % [item, GoodTip.title(item)] + _takes(v.forge_good(item).cost)])
		out.append(["pick", "Makes:", opts])
	else:
		out.append(["row", "Makes", GoodTip.title(fi.makes), String(fi.makes), _takes(good.cost)])
	if bool(fi.making) or float(fi.progress) > 0.0:
		out.append(["status", ("Making %s." if fi.item == fi.makes else "Finishing %s first.") % Villagers.FORGE_GOODS[fi.item].one])
	elif bool(fi.smith) or seats.is_empty() or not (seats.master as Array).is_empty():
		match String(fi.waiting):
			"full":
				out.append(["status", "Enough %s in store: the smith rests." % good.many])
			"ore":
				out.append(["status", "Waiting for bog ore: dig where the water is red."])
			Economy.PEAT:
				out.append(["status", "Waiting for peat: every bog pit digs some."])
			"coal":
				out.append(["status", "Waiting for coal: a charburner makes it."])


## What one of a good takes, for a tooltip: a line each, with its icon.
static func _takes(cost: Dictionary) -> String:
	var lines := PackedStringArray(["One takes"])
	for r: String in cost:
		lines.append("{%s}%d %s" % [r, int(cost[r]), GoodTip.title(r).to_lower()])
	return "\n".join(lines)


## A coal clamp: how far its burn is, and what it waits for.
func _clamp_spec(out: Array, seats: Dictionary) -> void:
	var ci := map.folk_at(_building).clamp_info(_building)
	out.append(["row", "Makes", "Coal", "coal", "{wood}%d wood smoulder to\n{coal}%d coal" % [Villagers.CLAMP_WOOD, Villagers.CLAMP_COAL]])
	if float(ci.burning) >= 0.0:
		out.append(["row", "Burning", "%d%%" % (roundi(float(ci.burning) * 20.0) * 5), ""])
	if float(ci.building) >= 0.0:
		out.append(["row", "Going up", "%d%%" % (roundi(float(ci.building) * 20.0) * 5), ""])
	if int(ci.ready) > 0:
		out.append(["status", "Coal ready to rake out."])
	elif not (seats.get("master", []) as Array).is_empty():
		match String(ci.waiting):
			"full":
				out.append(["status", "Enough coal in store: the charburner rests."])
			"wood":
				out.append(["status", "Waiting for wood: some is left for the fires."])


## A ropewalk: how far its rope is, and what it waits for.
func _rope_spec(out: Array, seats: Dictionary) -> void:
	var ri := map.folk_at(_building).ropewalk_info(_building)
	var opts: Array = []
	for item: String in Villagers.ROPE_GOODS:
		var n := int(Villagers.ROPE_GOODS[item][0])
		opts.append([item, "ropewalk:" + item, ri.makes == item, true, "{%s}%s\n{reed}%d reed make %d.\n%s" % [item, GoodTip.title(item), Villagers.ROPE_REED, n,
			"For big boats and trebuchets." if item == "rope" else "Every small boat needs one."]])
	out.append(["pick", "Makes:", opts])
	if float(ri.work) > 0.0 and ri.item != ri.makes:
		out.append(["status", "Finishing the %s first." % ("net" if ri.item == "nets" else "rope")])
	if float(ri.work) > 0.0:
		out.append(["row", "In the making", "%d%%" % (roundi(float(ri.progress) * 20.0) * 5), ""])
	elif not (seats.get("master", []) as Array).is_empty():
		match String(ri.waiting):
			"full":
				out.append(["status", "Enough %s in store: the ropemaker rests." % ri.makes])
			"reed":
				out.append(["status", "Waiting for reed: some is left for the roofs."])


## "Ox Driver" -> "Ox drivers": a crew's name as a row's label.
static func _plural(job: String) -> String:
	return job.left(1) + job.substr(1).to_lower() + "s"


# --- the torch ----------------------------------------------------------

## The torch at the title: "" (none here), "on" or "off" - a stoppable
## workplace (lit: they work), a workshop making arms (lit: he makes them;
## out: he builds).
func _torch_state(built: bool) -> String:
	if not built:
		return ""
	var v := map.folk_at(_building)
	if _building.def_id == "carpenter" and v.archery:
		var makes := v.bench_of(_building)
		if makes != "":
			if not Villagers.BENCH[makes].get("single", false):
				_last_arm[_building] = makes
		return "on" if makes != "" else "off"
	if v.can_stop(_building):
		return "off" if v.stopped.has(_building) else "on"
	return ""


func _update_torch(built: bool) -> void:
	var state := _torch_state(built)
	_torch.visible = state != ""
	if state == "":
		return
	_torch.set_pressed_no_signal(state == "on")
	_torch.icon = _icon("torch_lit" if state == "on" else "torch_out")
	if _building.def_id == "carpenter":
		_torch.tooltip_text = "Back to building" if state == "on" else "Make %s again" % String(_last_arm.get(_building, "bows"))
	else:
		_torch.tooltip_text = "Stop work" if state == "on" else "Resume work"


func _on_torch() -> void:
	if _building == null:
		return
	var v := map.folk_at(_building)
	var on := _torch_state(true) == "on"
	if _building.def_id == "carpenter":
		v.set_bench(_building, "" if on else String(_last_arm.get(_building, "bows")))
	else:
		v.set_stopped(_building, on)
	_shown = []
	_refresh()


# --- the pickaxe --------------------------------------------------------

## The pickaxe at the title: takes the building down (the first click asks,
## the second does it), greyed with the reason while it can't be; while it
## waits for its carpenter it calls that off.
func _update_pick() -> void:
	if _building == null:
		return
	_pick.visible = construction != null and Construction.can_come_down(_building) and map.town_of(_building).owns(_building) \
		and construction.site_info(_building).is_empty()
	if not _pick.visible:
		_ask_sure(false)
		return
	var down := construction.coming_down(_building)
	var why := "" if down else construction.why_stays(_building)
	if why != "":
		_ask_sure(false)
	_pick.disabled = why != "" or (down and not construction.can_keep_up(_building))
	_pick.icon = _pick_icon("off" if _pick.disabled else "sure" if down or _sure.visible else "on")
	if why != "":
		_pick.tooltip_text = why
	elif down:
		_pick.tooltip_text = "Being taken down" if _pick.disabled else "Keep it after all"
	else:
		_pick.tooltip_text = "" if _sure.visible else "Take down"


static var _picks := {}

static func _pick_icon(state: String) -> Texture2D:
	if not _picks.has(state):
		_picks[state] = _pix_map(PICK, {"on": PICK_COLORS, "sure": PICK_SURE, "off": PICK_OFF}[state])
	return _picks[state]


func _on_pick() -> void:
	if _building == null or construction == null:
		return
	if construction.coming_down(_building):
		construction.keep_up(_building)
	elif _sure.visible:
		_ask_sure(false)
		construction.take_down(_building, map.damage.hurt(_building))
	else:
		_ask_sure(true)
	_shown = []
	_refresh()


## "Sure?" over the panel, with what would come back (`on`), or gone.
func _ask_sure(on: bool) -> void:
	_sure.visible = on
	_sure_till = Time.get_ticks_msec() + roundi(SURE_FOR * 1000.0) if on else 0
	if not on:
		return
	for c in _sure_rows.get_children():
		_sure_rows.remove_child(c)
		c.queue_free()
	var l := Label.new()
	l.text = "Take it down? Click again."
	l.add_theme_color_override("font_color", UIPalette.XP)
	_sure_rows.add_child(l)
	var back := Construction.goods_back(_building, map.damage.hurt(_building))
	if not back.is_empty():
		_add_cost("Comes back", back, _sure_rows)
	_sure.reset_size()
	_sure.size = Vector2(size.x, 0.0)
	_sure.global_position = global_position - Vector2(0.0, _sure.size.y + 2.0)


# --- the title ----------------------------------------------------------

## Clicked: the camera eases over to the building.
func _on_title_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and rig and _building and is_instance_valid(_building.node):
		var at := (_building.node as Node3D).global_position
		rig.pan_to(Vector2(at.x, at.z))
		_title.accept_event()


## The crosshair right after the title's text while it is hovered.
func _show_locate(on: bool) -> void:
	_locate.visible = on
	if not on:
		return
	var font := _title.get_theme_font("font")
	var fs := _title.get_theme_font_size("font_size")
	var w := font.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var line := font.get_height(fs)
	_locate.position = Vector2(minf(w + 3.0, _title.size.x - 9.0), floorf((line - 9.0) * 0.5)).floor()


# --- the rows -----------------------------------------------------------

## ["row", label, value, icon, tip (on the value), link (hovered: what it
## stands for is outlined), button, alert (the value in red)].
func _add_row(r: Array) -> void:
	var label: String = r[1]
	var value: String = r[2] if r.size() > 2 else ""
	var icon: String = r[3] if r.size() > 3 else ""
	var tip: String = r[4] if r.size() > 4 else ""
	var link: String = r[5] if r.size() > 5 else ""
	var btn: Array = r[6] if r.size() > 6 else []
	var alert: bool = r.size() > 7 and bool(r[7])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	if icon != "":
		var t := _icon_rect(icon)
		if t:
			if Economy.START.has(icon): # (not "fields")
				t.tooltip_text = GoodTip.text(icon)
				t.mouse_filter = Control.MOUSE_FILTER_PASS
			row.add_child(t)
	var l := Label.new()
	l.text = label
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	if value != "":
		var v := GoodTip.Words.new()
		v.text = value
		v.theme_type_variation = "GoldLabel"
		if alert:
			v.add_theme_color_override("font_color", UIPalette.XP)
		if tip != "":
			v.tooltip_text = tip
			v.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(v)
	if not btn.is_empty():
		row.add_child(_small_button(btn[0], btn[1], btn[2], btn[3], btn[4]))
	if link != "":
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.mouse_entered.connect(_link_to.bind(link))
		row.mouse_exited.connect(_unlink)
	_rows.add_child(row)


func _add_bar(value: int, max_value: int) -> void:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 5)
	bar.max_value = max_value
	bar.value = value
	_rows.add_child(bar)


## A list folded under its row (arrow, label, count): click the row to open
## or shut it; open, the names under it (click: selects them).
func _add_fold(list: String, label: String, value: String, people: Array) -> void:
	var open: bool = _open.get(list, false)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	var arrow := TextureRect.new()
	arrow.texture = _pix(FOLD_OPEN if open else FOLD_SHUT, UIPalette.GOLD if not people.is_empty() else UIPalette.TEXT_DIM)
	arrow.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	arrow.custom_minimum_size = Vector2(6, 0)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(arrow)
	var l := Label.new()
	l.text = label
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var v := Label.new()
	v.text = value
	v.theme_type_variation = "GoldLabel"
	row.add_child(v)
	if not people.is_empty():
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.gui_input.connect(func(e: InputEvent) -> void:
			var mb := e as InputEventMouseButton
			if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_open[list] = not open
				_shown = []
				_timer = 0.0
				row.accept_event())
	_rows.add_child(row)
	if open and not people.is_empty():
		_add_names(people, 9)


## Villager (or spearman) names that wrap like words; clicking one selects
## them. Each entry [villager index or Spearmen.Spearman, name].
func _add_names(people: Array, indent := 4) -> void:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 5)
	flow.add_theme_constant_override("v_separation", 0)
	for p: Array in people:
		flow.add_child(_name_link(p))
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", indent)
	pad.add_child(flow)
	_rows.add_child(pad)


## A name to click (selects them; hovered, they are outlined in the
## world): `p` [villager index or Spearmen.Spearman, name].
func _name_link(p: Array) -> LinkButton:
	var b := LinkButton.new()
	b.text = p[1]
	b.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_color_override("font_color", NAME_COLOR)
	b.add_theme_color_override("font_hover_color", NAME_HOVER)
	b.add_theme_color_override("font_pressed_color", NAME_HOVER)
	var who: Variant = p[0]
	b.pressed.connect(func() -> void: _select_person(who))
	b.mouse_entered.connect(_link_person.bind(who))
	b.mouse_exited.connect(_unlink)
	return b


## A seat taken: "Nils (Master)", the name to click; `tip` on the role.
func _add_seat(p: Array, role: String, tip: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.add_child(_name_link(p))
	var r := Label.new()
	r.text = "(%s)" % role
	r.theme_type_variation = "DimLabel"
	if tip != "":
		r.tooltip_text = tip
		r.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(r)
	_rows.add_child(row)


## Something missing, in red ("No mason"). `go` set: an arrow after it, and
## a click selects what fixes it (_go). `hidden`: its line kept, empty.
func _add_warning(text: String, go := "", hidden := false) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", UIPalette.XP)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if go == "":
		if hidden:
			l.modulate.a = 0.0
		_rows.add_child(l)
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var arrow := TextureRect.new()
	arrow.texture = _pix(GO_TO, UIPalette.XP)
	arrow.stretch_mode = TextureRect.STRETCH_KEEP
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(arrow)
	row.mouse_entered.connect(func() -> void: row.modulate = Color(1.25, 1.25, 1.25))
	row.mouse_exited.connect(func() -> void: row.modulate = Color.WHITE)
	row.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			row.accept_event()
			_go.call_deferred(go))
	_rows.add_child(row)


## A button for the building's seats (`what`: "queue" takes on an apprentice,
## "cancel" calls off the one coming) or a level's own: after `label` a small
## one at the row's end, else one across it. Disabled, it still tells why in
## its tooltip.
func _add_action(label: String, text: String, tip: String, enabled: bool, what: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	if label != "":
		var l := Label.new()
		l.text = label
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(_small_button(text, tip, enabled, what, false))
	else:
		var b := _small_button(text, tip, enabled, what, false) as SideTip.Push
		b.panel = self # (as wide as the panel: the tip beside it, not over it)
		b.theme_type_variation = ""
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	_rows.add_child(row)


## The upgrade's button: what it becomes, below it what that takes (of it
## there: `have`), all on the button (the user, 2026-12-30: the needs under it
## did "not feel like it belongs together"); `why`: what still stands against it.
func _add_upgrade(text: String, tip: String, enabled: bool, have: Dictionary, need: Dictionary, why: String) -> void:
	var b := _small_button("", tip, enabled, "upgrade", false) as SideTip.Push
	b.panel = self
	b.theme_type_variation = ""
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 3)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, UPGRADE_PAD)
	b.add_child(box)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 4)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	var mark := TextureRect.new()
	mark.texture = _pix(UPGRADE, UIPalette.GOLD if enabled else UIPalette.TEXT_DIM)
	mark.stretch_mode = TextureRect.STRETCH_KEEP
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(mark)
	var l := Label.new()
	l.text = text
	if not enabled:
		l.theme_type_variation = "DimLabel"
	head.add_child(l)
	box.add_child(head)
	var goods := HBoxContainer.new()
	goods.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goods.add_theme_constant_override("separation", 6)
	goods.alignment = BoxContainer.ALIGNMENT_CENTER
	for r: String in need:
		goods.add_child(_have_need(r, int(have.get(r, 0)), int(need[r])))
	box.add_child(goods)
	if why != "":
		var w := Label.new()
		w.text = why
		w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		w.add_theme_color_override("font_color", UIPalette.XP)
		box.add_child(w)
	var fit := func() -> void: b.custom_minimum_size = box.get_combined_minimum_size() + Vector2.ONE * UPGRADE_PAD * 2.0
	box.minimum_size_changed.connect(fit)
	_rows.add_child(b)
	fit.call()


## "2/8 [stone]", green once it is all there.
func _have_need(r: String, h: int, n: int) -> Control:
	var pair := GoodTip.pair(r)
	var v := Label.new()
	v.text = "%d/%d" % [h, n]
	v.theme_type_variation = "GoldLabel" if h > 0 else "DimLabel"
	if h >= n:
		v.add_theme_color_override("font_color", UIPalette.HP)
	pair.add_child(v)
	var t := _icon_rect(r)
	if t:
		pair.add_child(t)
	return pair


func _small_button(text: String, tip: String, enabled: bool, what: String, pressed: bool) -> Button:
	var b := SideTip.Push.new()
	b.text = text
	b.tooltip_text = tip
	b.disabled = not enabled
	b.focus_mode = Control.FOCUS_NONE
	b.theme_type_variation = "HudButton"
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if pressed:
		b.toggle_mode = true
		b.button_pressed = true
	b.pressed.connect(func() -> void: _seat_action(what))
	b.set_meta("seat_action", what)
	return b


## A choice of text buttons after `label` (a level's own rows); each [text,
## what (_seat_action), picked, enabled, tooltip].
func _add_choice(label: String, opts: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var l := Label.new()
	l.text = label
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	for o: Array in opts:
		var b := _small_button(o[0], o[4], bool(o[3]), o[1], false)
		b.toggle_mode = true
		b.button_pressed = bool(o[2])
		row.add_child(b)
	_rows.add_child(row)


## A choice as icons after `label` ("Dig for:"), flowing left with room
## between them; each [icon, what (_seat_action), picked, enabled, tooltip
## (its name)]. The one picked is held down.
func _add_pick(label: String, opts: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = label
	row.add_child(l)
	for o: Array in opts:
		var b := SideTip.Push.new()
		b.panel = self
		b.theme_type_variation = "SlotButton"
		b.icon = _icon(o[0])
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(20, 20)
		b.toggle_mode = true
		b.button_pressed = bool(o[2])
		b.disabled = not bool(o[3])
		b.tooltip_text = o[4]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var what: String = o[1]
		b.pressed.connect(func() -> void: _seat_action(what))
		b.set_meta("seat_action", what)
		row.add_child(b)
	_rows.add_child(row)


## How well a camp gathers there, or how much is left: three pips, `n` lit, and in words.
func _add_yield(n: int, words: String, label: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var l := Label.new()
	l.text = label
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var rows: Array = []
	for y in 4:
		var s := ""
		for i in 3:
			s += ("####" if i < n else "oooo") + ("." if i < 2 else "")
		rows.append(s)
	var pips := TextureRect.new()
	pips.texture = _pix_map(rows, {"#": UIPalette.GOLD, "o": Color("4a3c30")})
	pips.stretch_mode = TextureRect.STRETCH_KEEP
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pips)
	var w := Label.new()
	w.text = words
	w.theme_type_variation = "DimLabel"
	row.add_child(w)
	_rows.add_child(row)


## "Needs  4/6 [reed] 2/2 [mud] ...": of each good, come of needed - dim
## while none came, green once all are there; a button at the end.
func _add_needs(label: String, have: Dictionary, need: Dictionary, btn: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	var l := Label.new()
	l.text = label
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	for r: String in need:
		row.add_child(_have_need(r, int(have.get(r, 0)), int(need[r])))
		var g := Control.new()
		g.custom_minimum_size.x = 3
		row.add_child(g)
	if not btn.is_empty():
		row.add_child(_small_button(btn[0], btn[1], btn[2], btn[3], btn[4]))
	_rows.add_child(row)


## "On the cart  8 [wood] 4 [food]".
func _add_cost(label: String, goods: Dictionary, into: Container = _rows) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	var l := Label.new()
	l.text = label
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	for r: String in goods:
		var pair := GoodTip.pair(r)
		row.add_child(pair)
		var v := Label.new()
		v.text = str(goods[r])
		v.theme_type_variation = "GoldLabel"
		pair.add_child(v)
		var t := _icon_rect(r)
		if t:
			pair.add_child(t)
		var g := Control.new()
		g.custom_minimum_size.x = 3
		row.add_child(g)
	into.add_child(row)


## A storage's goods: icon and count, evenly spaced in four columns.
func _add_grid(goods: Array) -> void:
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	for it: Array in goods:
		var cell := GoodTip.pair(it[0], 3)
		cell.custom_minimum_size = Vector2(40, 14)
		var t := _icon_rect(it[0])
		if t:
			cell.add_child(t)
		var v := Label.new()
		v.text = str(it[1])
		v.theme_type_variation = "GoldLabel"
		cell.add_child(v)
		g.add_child(cell)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 2)
	pad.add_child(g)
	_rows.add_child(pad)


## An ox cart's trip: the place, the goods taken there.
func _add_trip(place: String, goods: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	var l := Label.new()
	l.text = "  " + place
	l.theme_type_variation = "DimLabel"
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	for r: String in goods:
		var t := _icon_rect(r)
		if t:
			t.tooltip_text = GoodTip.text(r)
			t.mouse_filter = Control.MOUSE_FILTER_PASS
			row.add_child(t)
	_rows.add_child(row)


## What is going on, in a line (`color`: TEXT; else dim, a note).
func _add_note(text: String, color := Color(0, 0, 0, 0)) -> void:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = "DimLabel"
	if color.a > 0.0:
		l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rows.add_child(l)


# --- the queues -----------------------------------------------------------

## A queue row, hidden: the card (click: one more; right-click: one less;
## the stack and the ring of the one in hand on it), the name, the cost.
## `state`: Callable -> {count, progress} (ProductionQueue.source);
## `change`: Callable(n) queuing n more (negative: one less).
func _queue_row(icon: Texture2D, title: String, cost: Dictionary, tip: String, state: Callable, change: Callable) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var q := ProductionQueue.new()
	q.icon = icon
	q.max_behind = 1
	q.idle = true
	q.tip_beside = self
	q.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	q.source = state
	q.add_one = func() -> void: change.call(1)
	q.remove_last = func() -> void: change.call(-1)
	q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(q)
	var title_l := SideTip.Name.new()
	title_l.panel = self
	title_l.text = title
	title_l.mouse_filter = Control.MOUSE_FILTER_PASS
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title_l)
	var costs := HBoxContainer.new()
	costs.add_theme_constant_override("separation", 1)
	costs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(costs)
	var labels := {}
	for r: String in cost:
		var v := Label.new()
		v.text = str(cost[r])
		v.theme_type_variation = "GoldLabel"
		var pair := GoodTip.pair(r)
		costs.add_child(pair)
		pair.add_child(v)
		labels[r] = v
		var t := _icon_rect(r)
		if t:
			pair.add_child(t)
	_queues.add_child(row)
	row.visible = false
	return {"row": row, "queue": q, "name": title_l, "costs": labels, "cost": cost, "tip": tip}


## A queue row's cost as this map has it (Villagers.boat_cost): goods out of
## play go off the row.
func _price(key: String, cost: Dictionary) -> void:
	var q: Dictionary = _qrows[key]
	q.cost = cost
	for r: String in q.costs:
		var l: Label = q.costs[r]
		(l.get_parent() as Control).visible = cost.has(r)
		l.text = str(cost.get(r, 0))


## Shows a queue row (`shown`); its card adds one only while the stock can
## pay for it (`short`: what it lacks, resource -> units; those in red, the
## row dimmed). `about`: the name's tooltip.
func _update_queue(key: String, shown: bool, short: Dictionary, about := "") -> void:
	var q: Dictionary = _qrows[key]
	(q.row as Control).visible = shown
	if not shown:
		return
	var cost: Dictionary = q.cost
	var queue: ProductionQueue = q.queue
	queue.enabled = short.is_empty()
	queue.tip = q.tip
	queue.tip_costs = cost.keys().map(func(r: String) -> Array: return [_icon(r), cost[r], short.has(r)])
	var title_l: Label = q.name
	title_l.theme_type_variation = "" if short.is_empty() else "DimLabel"
	title_l.tooltip_text = about
	for r: String in q.costs:
		var l: Label = q.costs[r]
		if short.has(r):
			l.add_theme_color_override("font_color", UIPalette.XP) # what's missing, in red
		else:
			l.remove_theme_color_override("font_color")


static func _arm_cost(arm: String) -> Dictionary:
	return {"spear": Villagers.SPEAR_COST, "shield": Villagers.SHIELD_COST, "axe": Villagers.AXE_COST, "bow": Villagers.ARCHER_COST}[arm]


## What a boat kind's card shows: those of the kind queued, and the progress
## of the one in hand if it is of the kind.
func _boat_state(kind: StringName) -> Dictionary:
	if _building == null or _building.def_id != "boatyard" or not is_instance_valid(_building.node):
		return {"count": 0, "progress": 0.0}
	var bi := map.folk_at(_building).boat_info(_building)
	var kinds: Array = bi.kinds
	return {"count": kinds.count(kind), "progress": float(bi.progress) if not kinds.is_empty() and kinds[0] == kind else 0.0}


func _queue_boat(n: int, kind: StringName) -> void:
	if _building:
		if n > 0:
			map.folk_at(_building).queue_boat(_building, n, kind)
		else:
			map.folk_at(_building).unqueue_boat(_building, kind)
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


# --- links to the world -------------------------------------------------

## A hovered row's thing outlined in the world: "fields" - the farm's.
func _link_to(link: String) -> void:
	_unlink()
	if pixel_view == null or _building == null or link != "fields":
		return
	var village := map.folk_at(_building).village
	for id in village.fields_of(_building):
		var area := village.field_area(id)
		var tris := Geometry2D.triangulate_polygon(area)
		if tris.is_empty():
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in range(0, tris.size(), 3):
			# (Both faces: seen from above whichever way it winds.)
			for i: int in [tris[k], tris[k + 1], tris[k + 2], tris[k + 2], tris[k + 1], tris[k]]:
				var p := area[i]
				st.add_vertex(Vector3(p.x, map.generator.height_at(p) + 0.25, p.y))
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _ghost
		mi.set_meta("outline_on_top", true) # (whole, over the bumps - PixelView)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		map.add_child(mi)
		_field_marks.append(mi)
	pixel_view.set_link_outlines(_field_marks.duplicate(), [])


## A hovered name: that villager (or spearman) outlined in the world.
func _link_person(who: Variant) -> void:
	_unlink()
	if pixel_view == null or _building == null:
		return
	var sprite: Sprite3D = null
	if who is int:
		var w := map.folk_at(_building).worker(who)
		sprite = w.sprite if w else null
	elif who is Spearmen.Spearman:
		sprite = (who as Spearmen.Spearman).sprite
	if sprite and sprite.is_visible_in_tree():
		pixel_view.set_link_outlines([], [sprite])


func _unlink() -> void:
	if pixel_view:
		pixel_view.set_link_outlines([], [])
	for mi: Node in _field_marks:
		if is_instance_valid(mi):
			mi.queue_free()
	_field_marks.clear()


## A warning clicked: what fixes it is selected - "go:carpenter" the
## workshop making arms, "go:vet:<arm>" the nearest veteran of that arm.
func _go(go: String) -> void:
	if _building == null:
		return
	var v := map.folk_at(_building)
	var at := Vector2(_building.node.global_position.x, _building.node.global_position.z)
	if go == "go:carpenter":
		for b in v.village.buildings:
			if b.def_id == "carpenter" and v.bench_of(b) != "":
				map.set_selected_building(b)
				return
	elif go.begins_with("go:vet:"):
		var arm := go.trim_prefix("go:vet:")
		var sp := map.spearmen()
		var best := -1
		var near := INF
		for i in sp.count():
			var s := sp.man(i)
			if s and s.veteran and s.arm == arm:
				var d := at.distance_to(Vector2(s.sprite.global_position.x, s.sprite.global_position.z))
				if d < near:
					near = d
					best = i
		if best >= 0:
			_select_person(sp.man(best))


# --- helpers ------------------------------------------------------------

## A 12 px icon by name ("wood", "torch_lit", "reed" -> grain), cached.
func _icon(id: String) -> Texture2D:
	if not _icons.has(id):
		_icons[id] = UIPalette.icon(ICON_DIR % ICON_FILE.get(id, id))
	return _icons[id]


func _icon_rect(id: String) -> TextureRect:
	var tex := _icon(id)
	if tex == null:
		return null
	var t := GoodTip.Icon.new()
	t.texture = tex
	t.stretch_mode = TextureRect.STRETCH_KEEP
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE # (its amount's tooltip: GoodTip.pair)
	return t


## A one-colour pixel mark from rows of "#" and ".".
static func _pix(rows: Array, color: Color) -> Texture2D:
	return _pix_map(rows, {"#": color})


static func _pix_map(rows: Array, colors: Dictionary) -> Texture2D:
	var w: int = (rows[0] as String).length()
	var img := Image.create(w, rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in w:
			var ch: String = (rows[y] as String)[x]
			if colors.has(ch):
				img.set_pixel(x, y, colors[ch])
	return ImageTexture.create_from_image(img)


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


## A training camp's card for `arm` (clicked: one more queued) on screen, if
## it is there and can be clicked (empty: not) - for ClickGuide.
func train_rect(arm: String) -> Rect2:
	var q: ProductionQueue = (_qrows.get("arm:" + arm, {}) as Dictionary).get("queue")
	if q == null or not q.is_visible_in_tree() or not q.enabled:
		return Rect2()
	return q.get_global_transform_with_canvas() * Rect2(Vector2(0, q.size.y - q.card.y), q.card)


## A row button pressed: take on an apprentice ("queue") or call off the
## one coming ("cancel"); what a bog pit digs ("dig:"), a
## workshop or a weapon smithy makes ("bench:", "forge:"); an upgrade ("upgrade", "upgrade_off"); put a site first ("first"); the ox
## cart's trips ("ox:"); a level's own ("more:"). The rows show it next
## frame (rebuilding them now would pull the pressed button out from under
## its own click).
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
	if what.begins_with("forage:"):
		map.folk_at(_building).set_forage(_building, what.trim_prefix("forage:"))
		_shown = []
		_timer = 0.0
		return
	if what == "watch_off":
		map.watch.clear(_building)
		_shown = []
		_timer = 0.0
		return
	if what == "ox:trips":
		trips.toggle(_building)
		return
	if what == "ox:new":
		map.ox_carts.buy_ox(map.ox_carts.cart_at(_building))
		_timer = 0.0
		return
	if what.begins_with("upgrade"):
		if what == "upgrade":
			construction.start_upgrade(_building)
		else:
			construction.drop_upgrade(_building)
		_shown = []
		_timer = 0.0
		return
	if what.begins_with("ropewalk:"):
		map.folk_at(_building).set_ropewalk(_building, what.trim_prefix("ropewalk:"))
		_shown = []
		_timer = 0.0
		return
	if what.begins_with("forge:"):
		map.folk_at(_building).set_forge(_building, what.trim_prefix("forge:"))
		_shown = [] # (the picked one shows at once)
		_timer = 0.0
		return
	if what.begins_with("bench:"):
		var item := what.trim_prefix("bench:")
		if not Villagers.BENCH[item].get("single", false):
			_last_arm[_building] = item
		map.folk_at(_building).set_bench(_building, item)
		_shown = [] # (the picked one shows at once)
		_timer = 0.0
		return
	match what:
		"queue":
			map.folk_at(_building).queue_apprentice(_building)
		"stop", "resume":
			map.folk_at(_building).set_stopped(_building, what == "stop")
		"call_off":
			var b := _building
			map.set_selected_building(null)
			zones.cancel_site(b)
			return
		"first":
			construction.put_first(_building)
		_:
			map.folk_at(_building).cancel_apprentice(_building)
	_timer = 0.0


## Same as clicking them in the world: the building selection clears and
## the villager's / spearman's panel takes this corner. `who`: a villager
## index or a Spearmen.Spearman.
func _select_person(who: Variant) -> void:
	_unlink()
	map.set_selected_building(null)
	if who is int:
		map.folk_at(_building).select_worker(who)
	else:
		var sp := map.spearmen()
		sp.select(sp.index_of(who))
