extends SceneTree
## Mockups of the building panels, in the game's own theme: per window the
## panel as it is now (its screenshot) and three directions -
##   A Trim:           today's layout, cut down (no subtitle, explanations in
##                     tooltips, small buttons on the row they act on).
##   B Status first:   a status chip by the title, what needs the player on
##                     top, icon rows, actions in a footer.
##   C Slots & icons:  people, goods and choices as slots and icons, few words.
## godot --path . -s panel_mockups.gd -- <out_dir> <now_dir>

const P := preload("res://scripts/ui/ui_palette.gd")
const ICON := "res://sprites/icons/icon_%s.png"
const W := 185.0
const NAME_COLOR := Color("e8cf9a")
const BG := Color("1b1712")
const SPACING := 0 # wrapped notes' line spacing in the new variants (theme: 3)

var out_dir := ""
var now_dir := ""
var theme: Theme
var _cur: VBoxContainer
var _title: Label


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out_dir = a[0]
	now_dir = a[1]
	theme = load("res://ui/default_theme.tres")
	_run.call_deferred()


func _run() -> void:
	var sheets := {
		"1_workplaces": [["Gatherers Hut", "also Woodcamp, Fishers Hut, Reedcamp", "gatherers", _gatherers],
			["Bog Pit", "", "digpit", _digpit], ["Farm", "", "farm", _farm]],
		"2_homes_stores": [["Hut", "", "hut", _hut], ["Storage", "also Pantry", "storage", _storage],
			["Old Tower", "the clan hall", "clan_hall", _old_tower]],
		"3_crafts": [["Carpenter", "also Quarry: seats only", "carpenter", _carpenter], ["Forge", "", "forge", _forge],
			["Boatyard", "", "boatyard", _boatyard]],
		"4_training_camp": [["Training Camp", "", "training_camp", _training]],
		"5_site_damage_carts": [["Building site", "", "site", _site], ["Badly damaged", "damaged: same strip, no Mend first", "broken", _broken],
			["Ox Carriers", "Trips pop-out unchanged", "ox_station", _ox]],
	}
	var mode: String = OS.get_cmdline_user_args()[2] if OS.get_cmdline_user_args().size() > 2 else ""
	if mode == "ideas":
		sheets = _idea_sheets()
	if mode == "v3":
		sheets = _v3_sheets()
	if mode == "v2":
		sheets = _v2_sheets()
	if mode == "basics":
		sheets = _basic_sheets()
	if mode == "tips":
		sheets = _tip_sheets()
	for sheet_name: String in sheets:
		if mode == "v2" or mode == "v3" or mode == "ideas":
			await _v2_sheet(sheet_name, sheets[sheet_name])
		elif mode == "basics":
			await _basic_sheet(sheet_name, sheets[sheet_name])
		elif mode == "tips":
			await _tip_sheet(sheet_name, sheets[sheet_name])
		else:
			await _sheet(sheet_name, sheets[sheet_name])
	quit()


## One sheet: per window a caption, then Now | A | B | C side by side.
func _sheet(sheet_name: String, windows: Array) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1400, 1400)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = BG
	bg.size = Vector2(vp.size)
	vp.add_child(bg)
	var sheet := VBoxContainer.new()
	sheet.theme = theme
	sheet.position = Vector2(10, 8)
	sheet.add_theme_constant_override("separation", 6)
	vp.add_child(sheet)
	for w: Array in windows:
		var cap := HBoxContainer.new()
		cap.add_theme_constant_override("separation", 8)
		cap.add_child(_label(w[0], "HeaderLabel"))
		if w[1] != "":
			var sub := _label(w[1], "DimLabel")
			sub.size_flags_vertical = Control.SIZE_SHRINK_END
			cap.add_child(sub)
		sheet.add_child(cap)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		sheet.add_child(row)
		var panels: Array = (w[3] as Callable).call()
		var heads := ["Now", "A  Trim", "B  Status first", "C  Slots & icons"]
		var cols: Array = [_now(String(w[2]))] + panels
		for i in cols.size():
			var col := VBoxContainer.new()
			col.add_theme_constant_override("separation", 2)
			col.add_child(_label(heads[i], "GoldLabel" if i > 0 else "DimLabel"))
			var c: Control = cols[i]
			c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			col.add_child(c)
			row.add_child(col)
		var gap := Control.new()
		gap.custom_minimum_size.y = 6
		sheet.add_child(gap)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var r := Rect2i(Vector2i.ZERO, Vector2i(sheet.get_combined_minimum_size()) + Vector2i(20, 12))
	r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var part := img.get_region(r)
	part.resize(r.size.x * 2, r.size.y * 2, Image.INTERPOLATE_NEAREST)
	var path := out_dir.path_join(sheet_name + ".png")
	part.save_png(path)
	print("MOCKUP ", path, " ", part.get_size())
	vp.queue_free()


## The panel as it is now: its 3x screenshot, back at 1x.
func _now(id: String) -> Control:
	var img := Image.load_from_file(now_dir.path_join(id + ".png"))
	img.resize(img.get_width() / 3, img.get_height() / 3, Image.INTERPOLATE_NEAREST)
	var t := TextureRect.new()
	t.texture = ImageTexture.create_from_image(img)
	t.stretch_mode = TextureRect.STRETCH_KEEP
	return t


# --- building blocks (they add to the panel begun last: _cur) ------------

func _panel(title: String, right: Control = null) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(W, 0)
	p.set_meta("panel", true)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	p.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 3)
	box.add_child(head)
	var t := _label(title, "TitleLabel")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	_title = t
	if right:
		right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(right)
	box.add_child(HSeparator.new())
	_cur = VBoxContainer.new()
	_cur.add_theme_constant_override("separation", 1)
	box.add_child(_cur)
	return p


func _label(text: String, variation := "", color := Color(0, 0, 0, 0)) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	if color.a > 0.0:
		l.add_theme_color_override("font_color", color)
	return l


func _icon(what: Variant, dim := false) -> TextureRect:
	var t := TextureRect.new()
	t.texture = what if what is Texture2D else load(ICON % String(what))
	t.stretch_mode = TextureRect.STRETCH_KEEP
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if dim:
		t.modulate = Color(1, 1, 1, 0.25)
	return t


func _hb(parts: Array, sep := 3, into: Container = null) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", sep)
	for c: Control in parts:
		row.add_child(c)
	(into if into else _cur).add_child(row)
	return row


func _fill() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## label ......... value (gold), an icon before it, a control after it.
func _row(label: String, value := "", icon: Variant = null, after: Control = null, value_color := Color(0, 0, 0, 0)) -> HBoxContainer:
	var parts: Array = []
	if icon != null:
		parts.append(_icon(icon))
	var l := _label(label)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parts.append(l)
	if value != "":
		parts.append(_label(value, "GoldLabel", value_color))
	if after:
		after.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		parts.append(after)
	return _hb(parts)


func _names(names: Array, more := 0) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 5)
	flow.add_theme_constant_override("v_separation", 0)
	for n: String in names:
		flow.add_child(_label(n, "", NAME_COLOR))
	if more > 0:
		flow.add_child(_label("+%d more" % more, "DimLabel"))
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 4)
	pad.add_child(flow)
	_cur.add_child(pad)
	return flow


func _note(text: String, color := P.TEXT_DIM, tight := true) -> Label:
	var l := _label(text, "DimLabel", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 60
	if tight:
		l.add_theme_constant_override("line_spacing", SPACING)
	_cur.add_child(l)
	return l


func _warn(text: String) -> Label:
	return _note(text, P.XP)


func _bar(value: float, max_value := 100.0, variation := "", h := 5) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, h)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.max_value = max_value
	bar.value = value
	bar.theme_type_variation = variation
	return bar


func _btn(text: String, small := true, enabled := true, pressed := false) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	b.focus_mode = Control.FOCUS_NONE
	if pressed:
		b.toggle_mode = true
		b.button_pressed = true
	if small:
		b.theme_type_variation = "HudButton"
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


## A whole-width button.
func _wide(text: String, enabled := true) -> void:
	_hb([_btn(text, false, enabled)])


## Small buttons, right-aligned, at the panel's foot.
func _footer(buttons: Array) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = 2
	_cur.add_child(gap)
	_hb([_fill()] + buttons, 3)


func _choice(label: String, opts: Array) -> HBoxContainer:
	var parts: Array = []
	if label != "":
		var l := _label(label)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parts.append(l)
	for o: Array in opts:
		var b := _btn(o[0], true, o.size() < 3 or bool(o[2]))
		b.toggle_mode = true
		b.button_pressed = bool(o[1])
		parts.append(b)
	return _hb(parts)


## A status chip for the title row: one word in a recessed slot.
func _chip(text: String, color: Color) -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = "InsetPanel"
	p.add_child(_label(text, "", color))
	return p


## A square slot holding an icon (dim: empty), a count under it if given.
func _slot(icon: Variant, filled := true, size := 16) -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = "IconSlot"
	p.custom_minimum_size = Vector2(size, size)
	var t := _icon(icon, not filled)
	t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.add_child(t)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


## An icon button in a slot (a choice, as icons), held down when picked.
func _slot_btn(icon: Variant, picked := false, enabled := true) -> Button:
	var b := Button.new()
	b.theme_type_variation = "SlotButton"
	b.icon = icon if icon is Texture2D else load(ICON % String(icon))
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(20, 20)
	b.toggle_mode = true
	b.button_pressed = picked
	b.disabled = not enabled
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return b


## "2 [wood] 5 [reed]": a cost; `short` resources in red.
func _cost(cost: Dictionary, short: Array = []) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	for r: String in cost:
		row.add_child(_label(str(cost[r]), "GoldLabel", P.XP if r in short else Color(0, 0, 0, 0)))
		row.add_child(_icon({"reed": "grain"}.get(r, r)))
		var g := Control.new()
		g.custom_minimum_size.x = 3
		row.add_child(g)
	return row


func _queue(icon: Texture2D, count: int, progress: float) -> ProductionQueue:
	var q := ProductionQueue.new()
	q.icon = icon
	q.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	q.reduced_motion = true
	q.source = func() -> Dictionary: return {"count": count, "progress": progress}
	return q


## People as slots: `filled` of `total`, names after them (or a count).
func _people(filled: int, total: int, after := "") -> HBoxContainer:
	var parts: Array = []
	for i in total:
		parts.append(_slot("villagers", i < filled))
	parts.append(_fill())
	if after != "":
		parts.append(_label(after, "GoldLabel"))
	return _hb(parts, 2)


func _vb(parts: Array, sep := 1) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	for c: Control in parts:
		v.add_child(c)
	return v


# --- the windows: [A, B, C] ------------------------------------------------

func _gatherers() -> Array:
	var a := _panel("Gatherers Hut")
	_row("Gatherers", "0 / 2", null, _btn("Stop"))
	_note("A few mushrooms near.")
	var b := _panel("Gatherers Hut", _chip("Hiring", P.GOLD))
	_note("A few mushrooms near.", P.TEXT)
	_row("Gatherers", "0 / 2", "villagers")
	_footer([_btn("Stop work")])
	var c := _panel("Gatherers Hut", _btn("Stop"))
	_people(0, 2, "0 / 2")
	_note("Few mushrooms near.")
	return [a, b, c]


func _digpit() -> Array:
	var a := _panel("Bog Pit")
	_row("Diggers", "0 / 2", null, _btn("Stop"))
	_choice("Digs", [["Mud", false], ["Bog ore", true]])
	var b := _panel("Bog Pit", _chip("Hiring", P.GOLD))
	_row("Diggers", "0 / 2", "villagers")
	_choice("Digs", [["Mud", false], ["Bog ore", true]])
	_footer([_btn("Stop work")])
	var c := _panel("Bog Pit", _btn("Stop"))
	_people(0, 2, "0 / 2")
	_hb([_label("Digs"), _fill(), _slot_btn("mud"), _slot_btn("ore", true)], 2)
	return [a, b, c]


func _farm() -> Array:
	var a := _panel("Farm")
	_row("Farmers", "2 / 3")
	_names(["Nils", "Ilse"])
	_row("Fields", "9 / 9", "food")
	_hb([_label("Ploughing", "DimLabel"), _bar(75)])
	_note("Fresh soil: double crops, 8 more harvests.")
	var b := _panel("Farm", _chip("Ploughing", P.HP))
	_note("Fresh soil: double crops for 8 more harvests.", P.HP)
	_row("Farmers", "2 / 3", "villagers")
	_names(["Nils", "Ilse"])
	_row("Fields", "9 / 9", "food")
	_hb([_bar(75)])
	var c := _panel("Farm", _chip("x2 soil", P.HP))
	_people(2, 3, "2 / 3")
	var f: Array = []
	for i in 9:
		f.append(_icon("food"))
	_hb(f, 1)
	_hb([_label("new field", "DimLabel"), _bar(75)])
	return [a, b, c]


func _hut() -> Array:
	var names := ["Lom", "Brit", "Tobin", "Arn", "Ulf", "Runa"]
	var a := _panel("Hut")
	_row("Residents", "6 / 6")
	_names(names)
	var b := _panel("Hut", _chip("Full", P.TEXT_DIM))
	_row("Residents", "6 / 6", "villagers")
	_names(names)
	var c := _panel("Hut")
	_people(6, 6, "6 / 6")
	return [a, b, c]


func _goods_grid(goods: Array, cols: int, with_names: bool) -> void:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 0)
	for it: Array in goods:
		var parts: Array = [_icon(it[0])]
		if with_names:
			var l := _label(String(it[0]).capitalize())
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			parts.append(l)
		parts.append(_label(str(it[1]), "GoldLabel"))
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 3)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for p: Control in parts:
			cell.add_child(p)
		g.add_child(cell)
	_cur.add_child(g)


func _storage() -> Array:
	var goods := [["wood", 10], ["stone", 8], ["mud", 4], ["tools", 7], ["bows", 1]]
	var a := _panel("Storage")
	_row("Materials", "30 / 30")
	_goods_grid(goods, 2, true)
	_warn("Full: more is left lying loose.")
	var b := _panel("Storage", _chip("Full", P.XP))
	_note("More is left lying loose.", P.TEXT)
	_hb([_bar(30, 30, "XPBar"), _label("30 / 30", "GoldLabel")])
	_goods_grid(goods, 3, false)
	var c := _panel("Storage", _chip("30 / 30", P.XP))
	var slots: Array = []
	for it: Array in goods:
		slots.append(_vb([_slot(it[0], true, 18), _label(str(it[1]), "GoldLabel")], 0))
	_hb(slots, 4)
	_hb([_bar(30, 30, "XPBar")])
	return [a, b, c]


func _old_tower() -> Array:
	var helpers := ["Nils", "Garrick", "Ulf", "Vesna", "Silke", "Ora", "Wenna", "Wido", "Rurik", "Eskel"]
	var a := _panel("Old Tower")
	_row("Helpers", "25")
	_names(helpers.slice(0, 7), 18)
	_row("Residents", "8 / 8")
	_names(["Arn", "Corin", "Jory", "Nils", "Garrick"], 3)
	_wide("Call the people")
	var b := _panel("Old Tower")
	_row("Helpers", "25", "villagers", _btn("Names"))
	_row("Residents", "8 / 8", "villagers", _btn("Names"))
	_footer([_btn("Call the people")])
	var c := _panel("Old Tower")
	_hb([_slot("villagers"), _label("25", "GoldLabel"), _label("helpers", "DimLabel"), _fill(),
		_slot("villagers"), _label("8 / 8", "GoldLabel"), _label("beds", "DimLabel")], 3)
	_wide("Call the people")
	return [a, b, c]


func _seats_a(master: String, app: String, days: String) -> void:
	_hb([_label("Master:"), _label(master, "", NAME_COLOR)])
	_hb([_label("Apprentice:"), _label(app, "", NAME_COLOR), _label(days, "DimLabel")])


func _seats_b(master: String, app: String, days: String) -> void:
	_hb([_icon("villagers"), _label(master, "", NAME_COLOR), _label("master", "DimLabel"), _fill(),
		_label(app, "", NAME_COLOR), _label(days, "DimLabel")])


func _seats_c(master: String, app: String, done: float) -> void:
	var learn := _bar(done * 100.0, 100.0, "", 4)
	learn.custom_minimum_size.x = 30
	_hb([_slot("villagers"), _label(master, "", NAME_COLOR), _fill(), _slot("villagers"), _vb([_label(app, "", NAME_COLOR), learn], 0)], 3)


func _carpenter() -> Array:
	var a := _panel("Carpenter")
	_seats_a("Nils", "Vesna", "· 1 / 2 days")
	_choice("Makes", [["Build", false], ["Bows", true], ["Shields", false]])
	_warn("Nobody builds meanwhile.")
	_row("Bows", "10 / 10", "bows")
	_note("Enough in store: resting.")
	var b := _panel("Carpenter", _chip("Resting", P.TEXT_DIM))
	_warn("Making bows: nobody builds.")
	_seats_b("Nils", "Vesna", "1/2 d")
	_choice("Makes", [["Build", false], ["Bows", true], ["Shields", false]])
	_row("Bows in store", "10 / 10", "bows")
	var c := _panel("Carpenter", _chip("Resting", P.TEXT_DIM))
	_seats_c("Nils", "Vesna", 0.5)
	_hb([_label("Makes"), _fill(), _slot_btn("planks"), _slot_btn("bows", true), _slot_btn("shields")], 2)
	_hb([_icon("bows"), _bar(10, 10), _label("10 / 10", "GoldLabel")])
	_warn("Nobody builds.")
	return [a, b, c]


func _forge() -> Array:
	var a := _panel("Forge")
	_seats_a("Brit", "Runa", "· 1 / 3 days")
	_choice("Makes", [["Tools", false], ["Battle-axes", true]])
	_row("Battle-axes", "3 / 10", "battle_axes")
	_note("2 more at the anvil.")
	_hb([_label("Making one", "DimLabel"), _bar(80)])
	var b := _panel("Forge", _chip("Making", P.HP))
	_seats_b("Brit", "Runa", "1/3 d")
	_choice("Makes", [["Tools", false], ["Battle-axes", true]])
	_row("In store", "3 / 10", "battle_axes")
	_hb([_label("+2 at the anvil", "DimLabel")])
	_hb([_label("Making one", "DimLabel"), _bar(80)])
	_hb([_label("One takes", "DimLabel"), _fill(), _cost({"ore": 2, "wood": 2})])
	var c := _panel("Forge", _chip("Making", P.HP))
	_seats_c("Brit", "Runa", 0.33)
	_hb([_label("Makes"), _fill(), _cost({"ore": 2, "wood": 2}), _slot_btn("tools"), _slot_btn("battle_axes", true)], 2)
	_hb([_icon("battle_axes"), _bar(3, 10), _label("3 / 10", "GoldLabel")])
	_hb([_label("anvil", "DimLabel"), _bar(80, 100, "", 4)])
	return [a, b, c]


func _boatyard() -> Array:
	var boat := ProductionQueue.boat_icon()
	var a := _panel("Boatyard")
	_seats_a("Harl", "Silke", "· 1 / 3 days")
	_row("Moored", "2 small")
	_hb([_queue(boat, 1, 0.3), _fill(),
		_vb([_btn("+ Small"), _cost({"wood": 2, "reed": 5})]), _vb([_btn("+ Big"), _cost({"wood": 4, "reed": 9})])], 4)
	var b := _panel("Boatyard", _chip("Building", P.HP))
	_seats_b("Harl", "Silke", "1/3 d")
	_row("Moored", "2 small", boat)
	_hb([_queue(boat, 1, 0.3), _vb([_label("Big boat"), _label("1 queued", "DimLabel")], 0)], 4)
	_footer([_btn("+ Small"), _btn("+ Big")])
	var c := _panel("Boatyard", _chip("Building", P.HP))
	_seats_c("Harl", "Silke", 0.33)
	_hb([_slot(boat), _slot(boat), _slot(boat, false), _fill(), _queue(boat, 1, 0.3)], 2)
	_hb([_slot_btn(boat), _vb([_label("small", "DimLabel"), _cost({"wood": 2, "reed": 5})], 0), _fill(),
		_slot_btn(boat), _vb([_label("big", "DimLabel"), _cost({"wood": 4, "reed": 9})], 0)], 3)
	return [a, b, c]


func _training() -> Array:
	var arms := [
		[ZoneRing.spears_icon(), "Spearmen", 0, 2, {"wood": 2}, [], true],
		[ZoneRing.shield_icon(), "Shield-bearers", 0, 0, {"shields": 1}, ["shields"], false],
		[ZoneRing.axe_icon(), "Axemen", 0, 0, {"battle_axes": 1}, [], true],
		[ZoneRing.bow_icon(), "Archers", 0, 0, {"bows": 1}, [], true],
	]
	var a := _panel("Training Camp")
	_warn("No veteran spearman here.")
	_note("Select one and right-click the camp.")
	for arm: Array in arms:
		var plus := _btn("+", true, arm[6])
		_hb([_icon(arm[0]), _label(arm[1]), _fill(), _label(str(arm[2]), "GoldLabel"), plus])
		if arm[3] > 0:
			_hb([_label("  training", "DimLabel"), _label("Rurik", "", NAME_COLOR), _label("Yrsa", "", NAME_COLOR)], 4)
		if not (arm[5] as Array).is_empty():
			_note("  No shields: a carpenter makes them.")
	var b := _panel("Training Camp", _chip("Waiting", P.GOLD))
	_warn("Needs a veteran spearman: select one, right-click here.")
	var t := GridContainer.new()
	t.columns = 6
	t.add_theme_constant_override("h_separation", 4)
	t.add_theme_constant_override("v_separation", 1)
	for h: String in ["", "", "done", "queue", "cost", ""]:
		t.add_child(_label(h, "DimLabel"))
	for arm: Array in arms:
		var name_l := _label({"Spearmen": "Spears", "Shield-bearers": "Shields", "Axemen": "Axes", "Archers": "Bows"}[arm[1]])
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var done := _label(str(arm[2]), "GoldLabel")
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var queued := _label(str(arm[3]), "GoldLabel" if arm[3] > 0 else "DimLabel")
		queued.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for c: Control in [_icon(arm[0]), name_l, done, queued, _cost(arm[4], arm[5]), _btn("+", true, arm[6])]:
			t.add_child(c)
	_cur.add_child(t)
	_hb([_label("Training:", "DimLabel"), _label("Rurik", "", NAME_COLOR), _label("Yrsa", "", NAME_COLOR)], 4)
	var c := _panel("Training Camp", _chip("Waiting", P.GOLD))
	_warn("No veteran spearman")
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 3)
	g.add_theme_constant_override("v_separation", 3)
	for arm: Array in arms:
		var card := PanelContainer.new()
		card.theme_type_variation = "InsetPanel"
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var inner := HBoxContainer.new()
		inner.add_theme_constant_override("separation", 3)
		inner.add_child(_queue(arm[0], arm[3], 0.3) if arm[3] > 0 else _slot(arm[0], true, 24))
		inner.add_child(_vb([_done_row(arm[2]), _plus_row(arm)], 1))
		card.add_child(inner)
		g.add_child(card)
	_cur.add_child(g)
	return [a, b, c]


func _done_row(n: int) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 2)
	r.add_child(_label(str(n), "GoldLabel"))
	r.add_child(_label("done", "DimLabel"))
	return r


func _plus_row(arm: Array) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 2)
	r.add_child(_btn("+", true, arm[6]))
	r.add_child(_cost(arm[4], arm[5]))
	return r


func _site() -> Array:
	var a := _panel("Hut")
	_row("Building", "0 / 10", null, _btn("First"))
	_hb([_bar(0, 10)])
	_warn("No builder: the carpenter makes arms.")
	_hb([_label("Needs", "DimLabel"), _fill(), _cost({"reed": 6, "mud": 2, "wood": 2})])
	var b := _panel("Hut", _chip("Site", P.GOLD))
	_warn("Nobody builds: the carpenter makes arms.")
	_hb([_bar(0, 10), _label("0 / 10", "GoldLabel")])
	_row("Needs", "")
	_cur.get_child(_cur.get_child_count() - 1).add_child(_cost({"reed": 6, "mud": 2, "wood": 2}))
	_footer([_btn("Build first")])
	var c := _panel("Hut", _btn("First"))
	var parts: Array = []
	for r: Array in [["grain", "0/6"], ["mud", "0/2"], ["wood", "0/2"]]:
		parts.append(_vb([_slot(r[0], true, 18), _label(r[1], "GoldLabel")], 0))
	parts.append(_fill())
	_hb(parts, 4)
	_hb([_bar(0, 10), _label("0 / 10", "GoldLabel")])
	_warn("No builder")
	return [a, b, c]


func _broken() -> Array:
	var a := _panel("Hut")
	_warn("Badly damaged: nobody sleeps here.")
	_row("To mend", "0 / 2", "grain", _btn("First"))
	_hb([_bar(0, 2)])
	_note("Waiting for free hands.")
	var b := _panel("Hut", _chip("Broken", P.XP))
	_note("Nobody sleeps here until it is mended.", P.TEXT)
	_row("To mend", "0 / 2", "grain")
	_hb([_bar(0, 2)])
	_note("Waiting for free hands.")
	_footer([_btn("Mend first")])
	var c := _panel("Hut", _chip("Broken", P.XP))
	_hb([_slot("grain", true, 18), _vb([_bar(0, 2), _label("0 / 2  waiting for hands", "DimLabel")], 0), _btn("First")], 3)
	_people(0, 6, "")
	return [a, b, c]


func _ox() -> Array:
	var a := _panel("Ox Carriers")
	_row("Ox drivers", "1 / 1", null, _btn("Stop"))
	_names(["Jory"])
	_row("No trips set.", "", null, _btn("Trips"))
	(_cur.get_child(_cur.get_child_count() - 1).get_child(0) as Label).theme_type_variation = "DimLabel"
	var b := _panel("Ox Carriers", _chip("Idle", P.TEXT_DIM))
	_note("No trips set: pick goods for each place.", P.GOLD)
	_row("Ox drivers", "1 / 1", "villagers")
	_names(["Jory"])
	_footer([_btn("Trips"), _btn("Stop")])
	var c := _panel("Ox Carriers", _btn("Stop"))
	_hb([_slot("villagers"), _label("Jory", "", NAME_COLOR), _fill(), _btn("Trips")], 3)
	_hb([_label("Refuge", "DimLabel"), _fill(), _label("-", "DimLabel")])
	_hb([_label("Quarry", "DimLabel"), _fill(), _label("-", "DimLabel")])
	return [a, b, c]


# --- tooltips (mode "tips") ------------------------------------------------
# Per window: the lean panel in A and in C, a numbered marker on everything
# that has a tooltip, and the tooltips themselves beside them.

## Marks on the panels built last: [control, number], badged once laid out.
var _marks: Array = []

const STOP_TIP := [["h", "Stop work"], ["d", "Its crew takes open places at other workplaces first, the rest help (building, carrying)."],
	["d", "Stopped, it says Resume: its crew is hired again from the helpers."]]


## A gold marker with a number in TinyFont.
class Badge extends Control:
	var n := 1

	func _init(p_n: int) -> void:
		n = p_n
		size = Vector2(TinyFont.width(str(n)) * 2 + 4, 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("120c10"))
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), Color("eab53e"))
		var x := 2.0
		for c in str(n):
			x += TinyFont.draw_char(self, Vector2(x, 2), c, 2.0, Color("1e1418"))


## A faint gold tint: what the numbered tooltip belongs to.
class Outline extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.918, 0.71, 0.243, 0.16))


func _tip_sheets() -> Dictionary:
	return {
		"1_workplaces_tips": [["Gatherers Hut", "also Woodcamp, Fishers Hut, Reedcamp", _t_gatherers],
			["Bog Pit", "", _t_digpit], ["Farm", "", _t_farm]],
		"2_homes_stores_tips": [["Hut", "", _t_hut], ["Storage", "also Pantry", _t_storage],
			["Old Tower", "the clan hall", _t_old_tower]],
		"3_crafts_tips": [["Carpenter", "also Quarry: seats only", _t_carpenter], ["Forge", "", _t_forge],
			["Boatyard", "", _t_boatyard]],
		"4_training_camp_tips": [["Training Camp", "", _t_training]],
		"5_site_damage_carts_tips": [["Building site", "", _t_site], ["Badly damaged", "", _t_broken],
			["Ox Carriers", "Trips pop-out unchanged", _t_ox]],
	}


func _m(c: Control, n: int, side := 0) -> Control:
	_marks.append([c, n, side])
	return c


func _last(k := 1) -> Control:
	return _cur.get_child(_cur.get_child_count() - k)


## One sheet: per window A | C (marked) | the tooltips.
func _tip_sheet(sheet_name: String, windows: Array) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1400, 1600)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = BG
	bg.size = Vector2(vp.size)
	vp.add_child(bg)
	var sheet := VBoxContainer.new()
	sheet.theme = theme
	sheet.position = Vector2(32, 8)
	sheet.add_theme_constant_override("separation", 6)
	vp.add_child(sheet)
	var marks: Array = []
	for w: Array in windows:
		var cap := HBoxContainer.new()
		cap.add_theme_constant_override("separation", 8)
		cap.add_child(_label(w[0], "HeaderLabel"))
		if w[1] != "":
			var sub := _label(w[1], "DimLabel")
			sub.size_flags_vertical = Control.SIZE_SHRINK_END
			cap.add_child(sub)
		sheet.add_child(cap)
		_marks = []
		var parts: Array = (w[2] as Callable).call()
		marks.append_array(_marks)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 34)
		sheet.add_child(row)
		for i in 2:
			var col := VBoxContainer.new()
			col.add_theme_constant_override("separation", 2)
			col.add_child(_label(["A  Trim", "C  Slots & icons"][i], "GoldLabel"))
			var p: Control = parts[i]
			p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			col.add_child(p)
			row.add_child(col)
		var tcol := VBoxContainer.new()
		tcol.add_theme_constant_override("separation", 2)
		tcol.add_child(_label("On hover", "GoldLabel"))
		var flow := HFlowContainer.new()
		flow.custom_minimum_size.x = 2 * (160 + 12 + 14) + 6
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		for t: Array in parts[2]:
			var item := HBoxContainer.new()
			item.add_theme_constant_override("separation", 2)
			var holder := Control.new()
			holder.custom_minimum_size = Vector2(12, 14)
			holder.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			holder.add_child(Badge.new(t[0]))
			item.add_child(holder)
			var tip := _tip(t[1], 160.0)
			tip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			item.add_child(tip)
			flow.add_child(item)
		tcol.add_child(flow)
		row.add_child(tcol)
		var gap := Control.new()
		gap.custom_minimum_size.y = 8
		sheet.add_child(gap)
	for i in 4:
		await process_frame
	# A faint gold tint on what you hover; its number in the gutter beside
	# the panel, level with it (left or right, whichever side is nearer),
	# so nothing covers the text.
	var taken: Array = []
	for mk: Array in marks:
		var c: Control = mk[0]
		var hr := c.get_global_rect()
		var o := Outline.new()
		o.position = hr.position.floor()
		o.size = hr.size.ceil()
		vp.add_child(o)
		var pnl: Control = c
		while not pnl.has_meta("panel"):
			pnl = pnl.get_parent()
		var pr := pnl.get_global_rect()
		var b := Badge.new(mk[1])
		var side: int = mk[2] if mk.size() > 2 else 0
		var left := side < 0 or (side == 0 and hr.get_center().x < pr.get_center().x + 20.0)
		var at := Vector2(pr.position.x - b.size.x - 2 if left else pr.end.x + 2, roundf(hr.get_center().y - b.size.y / 2.0))
		while taken.any(func(t: Rect2) -> bool: return t.intersects(Rect2(at, b.size))):
			at.x += -(b.size.x + 1) if left else b.size.x + 1
		taken.append(Rect2(at, b.size))
		b.position = at
		vp.add_child(b)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var r := Rect2i(Vector2i.ZERO, Vector2i(sheet.get_combined_minimum_size()) + Vector2i(32 + 40, 12))
	r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var part := img.get_region(r)
	part.resize(r.size.x * 2, r.size.y * 2, Image.INTERPOLATE_NEAREST)
	var path := out_dir.path_join(sheet_name + ".png")
	part.save_png(path)
	print("MOCKUP ", path, " ", part.get_size())
	vp.queue_free()


## A tooltip as the game shows one (TooltipPanel, like the resource bar's):
## `lines` each ["h", text] bright, ["d", text] dim, ["g", text] gold,
## ["r", text] red, ["kv", label, value], ["cost", label, {res: n}, short],
## ["names", [names]].
func _tip(lines: Array, w: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "TooltipPanel"
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.custom_minimum_size.x = w
	p.add_child(v)
	for ln: Array in lines:
		match String(ln[0]):
			"h", "d", "g", "r":
				var l := _label(ln[1], "", {"h": P.TEXT, "d": P.TEXT_DIM, "g": P.GOLD, "r": P.XP}[ln[0]])
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.add_theme_constant_override("line_spacing", SPACING)
				v.add_child(l)
			"kv":
				var row := HBoxContainer.new()
				var k := _label(ln[1], "", P.TEXT_DIM)
				k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(k)
				row.add_child(_label(ln[2], "GoldLabel"))
				v.add_child(row)
			"cost":
				var row := HBoxContainer.new()
				var k := _label(ln[1], "", P.TEXT_DIM)
				k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(k)
				row.add_child(_cost(ln[2], ln[3] if ln.size() > 3 else []))
				v.add_child(row)
			"names":
				var flow := HFlowContainer.new()
				flow.add_theme_constant_override("h_separation", 5)
				flow.add_theme_constant_override("v_separation", 0)
				for n: String in ln[1]:
					flow.add_child(_label(n, "", NAME_COLOR))
				v.add_child(flow)
	return p


func _crew_tip(job: String, have: int, most: int, names: Array = []) -> Array:
	var out: Array = [["h", "%s %d / %d" % [job, have, most]]]
	if most > have:
		out.append(["g", "%d %s open: newcomers take %s first." % [most - have, "place" if most - have == 1 else "places", "it" if most - have == 1 else "them"]])
	if not names.is_empty():
		out.append(["names", names])
		out.append(["d", "Click a name: select them."])
	return out


func _t_gatherers() -> Array:
	var a := _panel("Gatherers Hut")
	_m(_title, 1)
	var r := _row("Gatherers", "0 / 2", null, _btn("Stop"))
	_m(r.get_child(0), 2)
	_m(r.get_child(2), 3)
	_m(_note("A few mushrooms near."), 4)
	var stop := _btn("Stop")
	var c := _panel("Gatherers Hut", stop)
	_m(_title, 1)
	_m(stop, 3)
	_m(_people(0, 2, "0 / 2"), 2)
	_m(_note("Few mushrooms near."), 4)
	return [a, c, [
		[1, [["h", "Gatherers Hut"], ["d", "Settlement cell"], ["d", "Gatherers bring mushrooms to the hall: food, one a trip."]]],
		[2, _crew_tip("Gatherers", 0, 2)],
		[3, STOP_TIP],
		[4, [["h", "Foraging"], ["d", "What they find depends on what grows round the hut."], ["kv", "Woods nearby", "full loads"],
			["kv", "Some mushrooms", "fewer"], ["kv", "Open ground", "small finds"]]],
	]]


func _t_digpit() -> Array:
	var a := _panel("Bog Pit")
	_m(_title, 1)
	var r := _row("Diggers", "0 / 2", null, _btn("Stop"))
	_m(r.get_child(0), 2)
	_m(r.get_child(2), 3)
	var ch := _choice("Digs", [["Mud", false], ["Bog ore", true]])
	_m(ch.get_child(1), 4)
	_m(ch.get_child(2), 5)
	var stop := _btn("Stop")
	var c := _panel("Bog Pit", stop)
	_m(_title, 1)
	_m(stop, 3)
	_m(_people(0, 2, "0 / 2"), 2)
	var mud := _slot_btn("mud")
	var ore := _slot_btn("ore", true)
	_hb([_label("Digs"), _fill(), mud, ore], 2)
	_m(mud, 4)
	_m(ore, 5)
	return [a, c, [
		[1, [["h", "Bog Pit"], ["d", "Settlement cell, in the swamp"], ["d", "Its diggers dig mud or bog ore, as you pick."]]],
		[2, _crew_tip("Diggers", 0, 2)],
		[3, STOP_TIP],
		[4, [["h", "Dig mud"], ["d", "For building (a forge is mostly mud)."]]],
		[5, [["h", "Dig bog ore"], ["g", "Digging it now"], ["d", "The smith makes tools of it, with wood."]]],
	]]


func _t_farm() -> Array:
	var a := _panel("Farm")
	_m(_title, 1)
	_m(_row("Farmers", "2 / 3").get_child(0), 2)
	_names(["Nils", "Ilse"])
	_m(_row("Fields", "9 / 9", "food").get_child(1), 3)
	_m(_hb([_label("Ploughing", "DimLabel"), _bar(75)]).get_child(0), 4)
	_m(_note("Fresh soil: double crops, 8 more harvests."), 5)
	var chip := _chip("x2 soil", P.HP)
	var c := _panel("Farm", chip)
	_m(_title, 1)
	_m(chip, 5)
	_m(_people(2, 3, "2 / 3"), 2)
	var f: Array = []
	for i in 9:
		f.append(_icon("food"))
	_m(_hb(f, 1).get_child(0), 3)
	_m(_hb([_label("new field", "DimLabel"), _bar(75)]).get_child(0), 4)
	return [a, c, [
		[1, [["h", "Farm"], ["d", "Settlement cell, on meadow"], ["d", "Farmers bring grain to the hall: food, one a trip."]]],
		[2, [["h", "Farmers 2 / 3"], ["d", "One farmer per field."], ["g", "1 place open: a newcomer takes it first."], ["names", ["Nils", "Ilse"]]]],
		[3, [["h", "Fields 9 / 9"], ["d", "It ploughs the free slots by it, one field after another."], ["kv", "Fence", "36 / 36"],
			["d", "A farmer puts it up round the ripe fields."]]],
		[4, [["h", "Ploughing a new field"], ["kv", "Done", "75%"]]],
		[5, [["h", "Fresh soil"], ["d", "Double crops for 8 more harvests."]]],
	]]


func _t_hut() -> Array:
	var names := ["Lom", "Brit", "Tobin", "Arn", "Ulf", "Runa"]
	var a := _panel("Hut")
	_m(_title, 1)
	_m(_row("Residents", "6 / 6").get_child(0), 2)
	_m(_names(names).get_child(0), 3)
	var c := _panel("Hut")
	_m(_title, 1)
	var ppl := _people(6, 6, "6 / 6")
	_m(ppl.get_child(7), 2)
	_m(ppl.get_child(0), 3)
	return [a, c, [
		[1, [["h", "Hut"], ["d", "Settlement cell"], ["d", "Beds for 6."]]],
		[2, [["h", "Residents 6 / 6"], ["d", "Free beds draw newcomers: the more are free, the sooner they come."]]],
		[3, [["h", "Lom"], ["d", "Click: select them."]]],
	]]


func _t_storage() -> Array:
	var goods := [["wood", 10], ["stone", 8], ["mud", 4], ["tools", 7], ["bows", 1]]
	var a := _panel("Storage")
	_m(_title, 1)
	_m(_row("Materials", "30 / 30").get_child(0), 2)
	_goods_grid(goods, 2, true)
	_m(_last().get_child(0), 3)
	_warn("Full: more is left lying loose.")
	var chip := _chip("30 / 30", P.XP)
	var c := _panel("Storage", chip)
	_m(_title, 1)
	_m(chip, 2)
	var slots: Array = []
	for it: Array in goods:
		slots.append(_vb([_slot(it[0], true, 18), _label(str(it[1]), "GoldLabel")], 0))
	_hb(slots, 4)
	_m(slots[0], 3)
	_hb([_bar(30, 30, "XPBar")])
	return [a, c, [
		[1, [["h", "Storage"], ["d", "Settlement cell"], ["d", "Everything but food: that goes to the Pantry."]]],
		[2, [["h", "Materials 30 / 30"], ["r", "Full: more is left lying loose."], ["d", "Its carriers bring it in once there is room."]]],
		[3, [["h", "Wood: 10 here"], ["kv", "In all stores", "54"], ["d", "For building, spears, bows and boats."]]],
	]]


func _t_old_tower() -> Array:
	var helpers := ["Nils", "Garrick", "Ulf", "Vesna", "Silke", "Ora", "Wenna", "Wido", "Rurik", "Eskel", "Sigge", "Fenna", "Odo",
		"Tobin", "Edda", "Maren", "Tilda", "Pell", "Ysolde", "Lom", "Brit", "Bram", "Ilse", "Yrsa", "Dagny"]
	var res := ["Arn", "Corin", "Jory", "Nils", "Garrick", "Ulf", "Vesna", "Silke"]
	var a := _panel("Old Tower")
	_m(_title, 1)
	_m(_row("Helpers", "25").get_child(0), 2)
	_names(helpers.slice(0, 7), 18)
	_m(_row("Residents", "8 / 8").get_child(0), 3)
	_names(res.slice(0, 5), 3)
	_wide("Call the people")
	_m(_last().get_child(0), 4)
	var c := _panel("Old Tower")
	_m(_title, 1)
	var h := _hb([_slot("villagers"), _label("25", "GoldLabel"), _label("helpers", "DimLabel"), _fill(),
		_slot("villagers"), _label("8 / 8", "GoldLabel"), _label("beds", "DimLabel")], 3)
	_m(h.get_child(0), 2)
	_m(h.get_child(4), 3)
	_wide("Call the people")
	_m(_last().get_child(0), 4)
	return [a, c, [
		[1, [["h", "Old Tower"], ["d", "Wilderness cell"], ["d", "The clan's hall."]]],
		[2, [["h", "Helpers 25"], ["d", "They fell what stands in a site's way and fetch its materials."], ["names", helpers]]],
		[3, [["h", "Residents 8 / 8"], ["names", res]]],
		[4, [["h", "Call the people"], ["d", "Everyone walks down to the old stones for the night. Nobody is safe on the way."]]],
	]]


func _master_tip(who: String, craft: String) -> Array:
	return [["h", who], ["g", "Master " + craft], ["d", "Teaches one apprentice at a time."], ["d", "Click: select them."]]


func _app_tip(who: String, done: int, days: int) -> Array:
	return [["h", who], ["g", "Apprentice: %d of %d days" % [done, days]],
		["d", "Past halfway they keep it going alone while the master is away."]]


func _t_carpenter() -> Array:
	var a := _panel("Carpenter")
	_m(_title, 1)
	_seats_a("Nils", "Vesna", "· 1 / 2 days")
	_m(_last(2).get_child(0), 2)
	_m(_last().get_child(0), 3)
	_m(_choice("Makes", [["Build", false], ["Bows", true], ["Shields", false]]).get_child(2), 4)
	_warn("Nobody builds meanwhile.")
	_m(_row("Bows", "10 / 10", "bows").get_child(1), 5)
	var chip := _chip("Resting", P.TEXT_DIM)
	var c := _panel("Carpenter", chip)
	_m(_title, 1)
	_m(chip, 5)
	_seats_c("Nils", "Vesna", 0.5)
	_m(_last().get_child(0), 2)
	_m(_last().get_child(3), 3)
	_m(_hb([_label("Makes"), _fill(), _slot_btn("planks"), _slot_btn("bows", true), _slot_btn("shields")], 2).get_child(3), 4)
	_hb([_icon("bows"), _bar(10, 10), _label("10 / 10", "GoldLabel")])
	_warn("Nobody builds.")
	return [a, c, [
		[1, [["h", "Carpenter"], ["d", "Settlement cell"], ["d", "The carpenter builds what is ordered. Switched to bows or shields, they build nothing."]]],
		[2, _master_tip("Nils", "carpenter")],
		[3, _app_tip("Vesna", 1, 2)],
		[4, [["h", "Make bows"], ["d", "For archers, 3 wood each. The carpenter builds nothing meanwhile."]]],
		[5, [["h", "Bows in store 10 / 10"], ["g", "Enough in store: the carpenter rests."]]],
	]]


func _t_forge() -> Array:
	var a := _panel("Forge")
	_m(_title, 1)
	_seats_a("Brit", "Runa", "· 1 / 3 days")
	_m(_last(2).get_child(0), 2)
	_m(_last().get_child(0), 3)
	_m(_choice("Makes", [["Tools", false], ["Battle-axes", true]]).get_child(2), 4)
	_m(_row("Battle-axes", "3 / 10", "battle_axes").get_child(1), 5)
	_m(_hb([_label("Making one", "DimLabel"), _bar(80)]).get_child(0), 6)
	var chip := _chip("Making", P.HP)
	var c := _panel("Forge", chip)
	_m(_title, 1)
	_seats_c("Brit", "Runa", 0.33)
	_m(_last().get_child(0), 2)
	_m(_last().get_child(3), 3)
	_m(_hb([_label("Makes"), _fill(), _slot_btn("tools"), _slot_btn("battle_axes", true)], 2).get_child(3), 4)
	_m(_hb([_icon("battle_axes"), _bar(3, 10), _label("3 / 10", "GoldLabel")]).get_child(0), 5)
	_m(_hb([_label("anvil", "DimLabel"), _bar(80, 100, "", 4)]).get_child(0), 6)
	return [a, c, [
		[1, [["h", "Forge"], ["d", "Settlement cell"], ["d", "The smith makes tools of bog ore and wood; where there are axemen, battle-axes instead."]]],
		[2, _master_tip("Brit", "smith")],
		[3, _app_tip("Runa", 1, 3)],
		[4, [["h", "Make battle-axes"], ["d", "For axemen; no tools meanwhile."], ["cost", "One takes", {"ore": 2, "wood": 2}]]],
		[5, [["h", "Battle-axes in store 3 / 10"], ["g", "+2 at the anvil"], ["d", "Carried to the store 3 at a time."], ["kv", "Made here", "5"]]],
		[6, [["h", "Making a battle-axe"], ["kv", "Done", "80%"]]],
	]]


func _t_boatyard() -> Array:
	var boat := ProductionQueue.boat_icon()
	var a := _panel("Boatyard")
	_m(_title, 1)
	_seats_a("Harl", "Silke", "· 1 / 3 days")
	_m(_last(2).get_child(0), 2)
	_m(_row("Moored", "2 small").get_child(0), 3)
	var small := _btn("+ Small")
	var big := _btn("+ Big")
	var q := _hb([_queue(boat, 1, 0.3), _fill(), _vb([small, _cost({"wood": 2, "reed": 5})]), _vb([big, _cost({"wood": 4, "reed": 9})])], 4)
	_m(q.get_child(0), 4)
	_m(small, 5)
	_m(big, 6)
	var c := _panel("Boatyard", _chip("Building", P.HP))
	_m(_title, 1)
	_seats_c("Harl", "Silke", 0.33)
	_m(_last().get_child(0), 2)
	var boats := _hb([_slot(boat), _slot(boat), _slot(boat, false), _fill(), _queue(boat, 1, 0.3)], 2)
	_m(boats.get_child(0), 3)
	_m(boats.get_child(4), 4)
	var bs := _hb([_slot_btn(boat), _vb([_label("small", "DimLabel"), _cost({"wood": 2, "reed": 5})], 0), _fill(),
		_slot_btn(boat), _vb([_label("big", "DimLabel"), _cost({"wood": 4, "reed": 9})], 0)], 3)
	_m(bs.get_child(0), 5)
	_m(bs.get_child(3), 6)
	return [a, c, [
		[1, [["h", "Boatyard"], ["d", "Shore cell"], ["d", "The boatwright builds the boats queued here, one after the other."]]],
		[2, [["h", "Harl"], ["g", "Master boatwright"], ["d", "Teaching Silke: 1 of 3 days."], ["d", "Click: select them."]]],
		[3, [["h", "Moored here"], ["kv", "Small boats", "2"], ["kv", "Big boats", "0"]]],
		[4, [["h", "Building a big boat"], ["kv", "Queued", "1"], ["d", "Right-click: take the last one off."]]],
		[5, [["h", "Queue a small boat"], ["d", "Fishers row it out onto the open lake, reedcutters to the reed beds: far more each trip than from the bank."],
			["cost", "Cost", {"wood": 2, "reed": 5}]]],
		[6, [["h", "Queue a big boat"], ["d", "A captain steers it where you send it: stock across the water, and spearmen to where they must fight."],
			["cost", "Cost", {"wood": 4, "reed": 9}]]],
	]]


func _t_training() -> Array:
	var arms := [
		[ZoneRing.spears_icon(), "Spearmen", 0, 2, {"wood": 2}, [], true],
		[ZoneRing.shield_icon(), "Shield-bearers", 0, 0, {"shields": 1}, ["shields"], false],
		[ZoneRing.axe_icon(), "Axemen", 0, 0, {"battle_axes": 1}, [], true],
		[ZoneRing.bow_icon(), "Archers", 0, 0, {"bows": 1}, [], true],
	]
	var a := _panel("Training Camp")
	_m(_title, 1)
	_m(_warn("No veteran spearman here."), 2)
	var rows: Array = []
	for arm: Array in arms:
		var row := _hb([_icon(arm[0]), _label(arm[1]), _fill(), _label(str(arm[2]), "GoldLabel"), _btn("+", true, arm[6])])
		rows.append(row)
		if arm[3] > 0:
			_hb([_label("  training", "DimLabel"), _label("Rurik", "", NAME_COLOR), _label("Yrsa", "", NAME_COLOR)], 4)
	_m(rows[0].get_child(1), 3)
	_m(rows[2].get_child(4), 4)
	_m(rows[1].get_child(1), 5)
	_m(rows[3].get_child(1), 6)
	var c := _panel("Training Camp", _chip("Waiting", P.GOLD))
	_m(_title, 1)
	_m(_warn("No veteran spearman"), 2)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 3)
	g.add_theme_constant_override("v_separation", 3)
	var cards: Array = []
	for arm: Array in arms:
		var card := PanelContainer.new()
		card.theme_type_variation = "InsetPanel"
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var inner := HBoxContainer.new()
		inner.add_theme_constant_override("separation", 3)
		inner.add_child(_queue(arm[0], arm[3], 0.3) if arm[3] > 0 else _slot(arm[0], true, 24))
		var plus := _plus_row(arm)
		inner.add_child(_vb([_done_row(arm[2]), plus], 1))
		card.add_child(inner)
		g.add_child(card)
		cards.append([inner.get_child(0), plus.get_child(0)])
	_cur.add_child(g)
	_m(cards[0][0], 3)
	_m(cards[2][1], 4, -1)
	_m(cards[1][0], 5, 1)
	_m(cards[3][0], 6, 1)
	return [a, c, [
		[1, [["h", "Training Camp"], ["d", "Settlement cell"], ["d", "Free villagers train here and join your men."]]],
		[2, [["h", "No veteran spearman here"], ["d", "Veterans fought on 3 nights. Select one and right-click the camp."]]],
		[3, [["h", "Spearmen"], ["kv", "Trained here", "0"], ["kv", "In training", "2"], ["names", ["Rurik", "Yrsa"]],
			["r", "Waiting for a veteran spearman at the camp."], ["d", "Reach farther than the others hand to hand."]]],
		[4, [["h", "Train an axeman"], ["d", "A free villager fetches a battle-axe, drills here under a spearman and joins the axemen."],
			["d", "Fast. Hits everyone round him, shield-bearers half as hard again."], ["cost", "Cost", {"battle_axes": 1}]]],
		[5, [["h", "Shield-bearers"], ["r", "Not enough: 1 more shields."], ["d", "A carpenter makes shields."],
			["d", "Very slow. Arrows do him little harm, and he catches those flying past him at others."]]],
		[6, [["h", "Archers"], ["d", "A free villager fetches a bow, learns here from a veteran archer and joins the archers."],
			["d", "Hits hard from afar, is easily hurt hand to hand, less by other archers."], ["cost", "Cost", {"bows": 1}]]],
	]]


func _t_site() -> Array:
	var a := _panel("Hut")
	_m(_title, 1)
	var r := _row("Building", "0 / 10", null, _btn("First"))
	_m(r.get_child(0), 2)
	_m(r.get_child(2), 3)
	_hb([_bar(0, 10)])
	_m(_warn("No builder: the carpenter makes arms."), 4)
	_m(_hb([_label("Needs", "DimLabel"), _fill(), _cost({"reed": 6, "mud": 2, "wood": 2})]).get_child(0), 5)
	var first := _btn("First")
	var c := _panel("Hut", first)
	_m(_title, 1)
	_m(first, 3)
	var parts: Array = []
	for rr: Array in [["grain", "0/6"], ["mud", "0/2"], ["wood", "0/2"]]:
		parts.append(_vb([_slot(rr[0], true, 18), _label(rr[1], "GoldLabel")], 0))
	parts.append(_fill())
	_hb(parts, 4)
	_m(parts[0], 5)
	_m(_hb([_bar(0, 10), _label("0 / 10", "GoldLabel")]).get_child(0), 2)
	_m(_warn("No builder"), 4)
	return [a, c, [
		[1, [["h", "Hut: building site"], ["d", "Settlement cell"], ["d", "Beds for 6 once it stands."]]],
		[2, [["h", "Built 0 / 10"], ["d", "Carpenters build it; the helpers bring what it needs."], ["kv", "Brought, not built", "0"]]],
		[3, [["h", "Build first"], ["d", "Its builders work here before any other new building, until it stands."]]],
		[4, [["h", "No builder"], ["d", "The carpenter is making arms. Switch a workshop back to building."]]],
		[5, [["h", "Needs"], ["kv", "Reed", "0 / 6"], ["kv", "Mud", "0 / 2"], ["kv", "Wood", "0 / 2"],
			["d", "The helpers carry it from the stores, one unit a trip."]]],
	]]


func _t_broken() -> Array:
	var a := _panel("Hut")
	_m(_warn("Badly damaged: nobody sleeps here."), 1)
	var r := _row("To mend", "0 / 2", "grain", _btn("First"))
	_m(r.get_child(1), 2)
	_m(r.get_child(3), 3)
	_hb([_bar(0, 2)])
	_note("Waiting for free hands.")
	var chip := _chip("Broken", P.XP)
	var c := _panel("Hut", chip)
	_m(chip, 1)
	var wait := _label("0 / 2  waiting for hands", "DimLabel")
	var h := _hb([_slot("grain", true, 18), _vb([_bar(0, 2), wait], 0), _btn("First")], 3)
	_m(h.get_child(0), 2)
	_m(h.get_child(2), 3)
	_m(_people(0, 6, ""), 4)
	return [a, c, [
		[1, [["h", "Badly damaged"], ["d", "Beasts broke it. Nobody sleeps here until it is mended."]]],
		[2, [["h", "To mend: 2 reed"], ["kv", "Mended", "0 / 2"], ["d", "The helpers see to it by day."]]],
		[3, [["h", "Mend first"], ["d", "The helpers mend it before any other repair, until it is whole."]]],
		[4, [["h", "Beds 0 / 6"], ["d", "Nobody sleeps here until it is mended."]]],
	]]


func _t_ox() -> Array:
	var a := _panel("Ox Carriers")
	_m(_title, 1)
	var r := _row("Ox drivers", "1 / 1", null, _btn("Stop"))
	_m(r.get_child(0), 2)
	_m(r.get_child(2), 3)
	_names(["Jory"])
	var t := _row("No trips set.", "", null, _btn("Trips"))
	(t.get_child(0) as Label).theme_type_variation = "DimLabel"
	_m(t.get_child(0), 5)
	_m(t.get_child(1), 4)
	var stop := _btn("Stop")
	var c := _panel("Ox Carriers", stop)
	_m(_title, 1)
	_m(stop, 3)
	var h := _hb([_slot("villagers"), _label("Jory", "", NAME_COLOR), _fill(), _btn("Trips")], 3)
	_m(h.get_child(0), 2)
	_m(h.get_child(3), 4)
	_m(_hb([_label("Refuge", "DimLabel"), _fill(), _label("-", "DimLabel")]).get_child(0), 5)
	_hb([_label("Quarry", "DimLabel"), _fill(), _label("-", "DimLabel")])
	return [a, c, [
		[1, [["h", "Ox Carriers"], ["d", "Settlement cell"], ["d", "An ox and its cart bring goods to your other places."]]],
		[2, _crew_tip("Ox drivers", 1, 1, ["Jory"])],
		[3, STOP_TIP],
		[4, [["h", "Trips"], ["d", "Which goods go where."], ["d", "Up to 12 at once, the places in turn, by day."]]],
		[5, [["h", "No trips set"], ["d", "The cart waits at the station until you pick goods for a place under Trips."]]],
	]]


# --- basics (mode "basics") --------------------------------------------------
# Per window: the panel now | only the basics (title, key numbers, buttons,
# red warnings) | short tooltips holding the lines the panel shows today and
# the basics no longer do - no new text.

const TIP_MAX := 168.0


func _basic_sheets() -> Dictionary:
	return {
		"1_workplaces": [["Gatherers Hut", "also Woodcamp, Fishers Hut, Reedcamp", "gatherers", _b_gatherers],
			["Bog Pit", "", "digpit", _b_digpit], ["Farm", "", "farm", _b_farm]],
		"2_homes_stores": [["Hut", "", "hut", _b_hut], ["Storage", "also Pantry", "storage", _b_storage],
			["Old Tower", "the clan hall", "clan_hall", _b_old_tower]],
		"3_crafts": [["Carpenter", "also Quarry: seats only", "carpenter", _b_carpenter], ["Forge", "", "forge", _b_forge],
			["Boatyard", "", "boatyard", _b_boatyard]],
		"4_training_camp": [["Training Camp", "", "training_camp", _b_training]],
		"5_site_damage_carts": [["Building site", "", "site", _b_site], ["Badly damaged", "", "broken", _b_broken],
			["Ox Carriers", "Trips pop-out unchanged", "ox_station", _b_ox]],
	}


func _basic_sheet(sheet_name: String, windows: Array) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1500, 1400)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = BG
	bg.size = Vector2(vp.size)
	vp.add_child(bg)
	var sheet := VBoxContainer.new()
	sheet.theme = theme
	sheet.position = Vector2(10, 8)
	sheet.add_theme_constant_override("separation", 6)
	vp.add_child(sheet)
	var marks: Array = []
	for w: Array in windows:
		var cap := HBoxContainer.new()
		cap.add_theme_constant_override("separation", 8)
		cap.add_child(_label(w[0], "HeaderLabel"))
		if w[1] != "":
			var sub := _label(w[1], "DimLabel")
			sub.size_flags_vertical = Control.SIZE_SHRINK_END
			cap.add_child(sub)
		sheet.add_child(cap)
		_marks = []
		var parts: Array = (w[3] as Callable).call()
		marks.append_array(_marks)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 30)
		sheet.add_child(row)
		var heads := ["Now", "Basics", "Tooltips"]
		var cols: Array = [_now(String(w[2])), parts[0]]
		for i in 2:
			var col := VBoxContainer.new()
			col.add_theme_constant_override("separation", 2)
			col.add_child(_label(heads[i], "GoldLabel" if i > 0 else "DimLabel"))
			var c: Control = cols[i]
			c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			col.add_child(c)
			row.add_child(col)
		var tcol := VBoxContainer.new()
		tcol.add_theme_constant_override("separation", 2)
		tcol.add_child(_label(heads[2], "GoldLabel"))
		var flow := HFlowContainer.new()
		flow.custom_minimum_size.x = 2 * (TIP_MAX + 12 + 14) + 6
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 5)
		for t: Array in parts[1]:
			var item := HBoxContainer.new()
			item.add_theme_constant_override("separation", 2)
			item.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			var holder := Control.new()
			holder.custom_minimum_size = Vector2(12, 14)
			holder.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			holder.add_child(Badge.new(t[0]))
			item.add_child(holder)
			var tip := _tt(t[1])
			tip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			item.add_child(tip)
			flow.add_child(item)
		tcol.add_child(flow)
		row.add_child(tcol)
		var gap := Control.new()
		gap.custom_minimum_size.y = 8
		sheet.add_child(gap)
	for i in 4:
		await process_frame
	var taken: Array = []
	for mk: Array in marks:
		var c: Control = mk[0]
		var hr := c.get_global_rect()
		var o := Outline.new()
		o.position = hr.position.floor()
		o.size = hr.size.ceil()
		vp.add_child(o)
		var pnl: Control = c
		while not pnl.has_meta("panel"):
			pnl = pnl.get_parent()
		var pr := pnl.get_global_rect()
		var b := Badge.new(mk[1])
		var side: int = mk[2]
		var left := side < 0 or (side == 0 and hr.get_center().x < pr.get_center().x + 20.0)
		var at := Vector2(pr.position.x - b.size.x - 2 if left else pr.end.x + 2, roundf(hr.get_center().y - b.size.y / 2.0))
		while taken.any(func(t: Rect2) -> bool: return t.intersects(Rect2(at, b.size))):
			at.x += -(b.size.x + 1) if left else b.size.x + 1
		taken.append(Rect2(at, b.size))
		b.position = at
		vp.add_child(b)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var r := Rect2i(Vector2i.ZERO, Vector2i(sheet.get_combined_minimum_size()) + Vector2i(20, 12))
	r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var part := img.get_region(r)
	part.resize(r.size.x * 2, r.size.y * 2, Image.INTERPOLATE_NEAREST)
	var path := out_dir.path_join(sheet_name + ".png")
	part.save_png(path)
	print("MOCKUP ", path, " ", part.get_size())
	vp.queue_free()


## A short tooltip, as wide as its text (wrapped past TIP_MAX). Lines: a
## String (plain), ["r", text] red, ["kv", label, value], ["names", [...]],
## ["cost", label, {res: n}].
func _tt(lines: Array) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "TooltipPanel"
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	var font := theme.get_font("font", "Label")
	var fs := theme.get_font_size("font_size", "Label")
	if fs <= 0:
		fs = 13
	for ln: Variant in lines:
		if ln is String or (ln is Array and String(ln[0]) == "r"):
			var text: String = ln if ln is String else String(ln[1])
			var l := _label(text, "", P.TEXT if ln is String else P.XP)
			if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > TIP_MAX:
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.custom_minimum_size.x = TIP_MAX
				l.add_theme_constant_override("line_spacing", SPACING)
			v.add_child(l)
			continue
		match String(ln[0]):
			"kv":
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 8)
				var k := _label(ln[1])
				k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(k)
				row.add_child(_label(ln[2], "GoldLabel"))
				v.add_child(row)
			"cost":
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 8)
				var k := _label(ln[1])
				k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(k)
				row.add_child(_cost(ln[2]))
				v.add_child(row)
			"names":
				var flow := HFlowContainer.new()
				flow.add_theme_constant_override("h_separation", 5)
				flow.add_theme_constant_override("v_separation", 0)
				var w := 0.0
				for n: String in ln[1]:
					flow.add_child(_label(n, "", NAME_COLOR))
					w += font.get_string_size(n + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				flow.custom_minimum_size.x = minf(w, TIP_MAX)
				v.add_child(flow)
	return p


const PLACES2 := "2 places open - newcomers will take them"


func _b_gatherers() -> Array:
	var p := _panel("Gatherers Hut")
	_m(_title, 1)
	_m(_row("Gatherers", "0 / 2", null, _btn("Stop")).get_child(0), 2)
	return [p, [
		[1, ["Settlement", "A few mushrooms near."]],
		[2, [PLACES2]],
	]]


func _b_digpit() -> Array:
	var p := _panel("Bog Pit")
	_m(_title, 1)
	_m(_row("Diggers", "0 / 2", null, _btn("Stop")).get_child(0), 2)
	_m(_choice("Digs", [["Mud", false], ["Bog ore", true]]).get_child(2), 3)
	return [p, [
		[1, ["Settlement"]],
		[2, [PLACES2]],
		[3, ["Bog ore for the smith's tools."]],
	]]


func _b_farm() -> Array:
	var p := _panel("Farm")
	_m(_title, 1)
	_m(_row("Farmers", "2 / 3").get_child(0), 2)
	_m(_row("Fields", "9 / 9", "food").get_child(1), 3)
	_m(_hb([_bar(75)]), 4, 1)
	return [p, [
		[1, ["Agriculture"]],
		[2, [["names", ["Nils", "Ilse"]], "One farmer per field.", "1 place open - newcomers will take it"]],
		[3, ["Fresh soil: double crops for 8 more harvests.", ["kv", "Fence", "36 / 36"]]],
		[4, ["Ploughing a new field."]],
	]]


func _b_hut() -> Array:
	var p := _panel("Hut")
	_m(_title, 1)
	_m(_row("Residents", "6 / 6").get_child(0), 2)
	return [p, [
		[1, ["Settlement"]],
		[2, [["names", ["Lom", "Brit", "Tobin", "Arn", "Ulf", "Runa"]]]],
	]]


func _b_storage() -> Array:
	var p := _panel("Storage")
	_m(_title, 1)
	_m(_row("Building materials", "30 / 30", null, null, P.XP).get_child(0), 2)
	var goods: Array = []
	for it: Array in [["wood", 10], ["stone", 8], ["mud", 4], ["tools", 7], ["bows", 1]]:
		var g := HBoxContainer.new()
		g.add_theme_constant_override("separation", 2)
		g.add_child(_icon(it[0]))
		g.add_child(_label(str(it[1]), "GoldLabel"))
		goods.append(g)
	_hb(goods, 9)
	return [p, [
		[1, ["Fields"]],
		[2, ["Full - more is left lying loose."]],
	]]


func _b_old_tower() -> Array:
	var p := _panel("Old Tower")
	_m(_title, 1)
	_m(_row("Helpers", "25").get_child(0), 2)
	_m(_row("Residents", "8 / 8").get_child(0), 3)
	_wide("Call the people")
	return [p, [
		[1, ["Wilderness"]],
		[2, [["names", ["Nils", "Garrick", "Ulf", "Vesna", "Silke", "Ora", "Wenna", "Wido", "Rurik", "Eskel", "Sigge", "Fenna",
			"Odo", "Tobin", "Edda", "Maren", "Tilda", "Pell", "Ysolde", "Lom", "Brit", "Bram", "Ilse", "Yrsa", "Dagny"]]]],
		[3, [["names", ["Arn", "Corin", "Jory", "Nils", "Garrick", "Ulf", "Vesna", "Silke"]]]],
	]]


func _b_carpenter() -> Array:
	var p := _panel("Carpenter")
	_m(_title, 1)
	_m(_row("Master: Nils").get_child(0), 2)
	_choice("Makes", [["Build", false], ["Bows", true], ["Shields", false]])
	_warn("Nobody builds meanwhile")
	_m(_row("Bows in store", "10 / 10", "bows").get_child(1), 3)
	return [p, [
		[1, ["Settlement"]],
		[2, ["Apprentice: Vesna · 1 of 2 days"]],
		[3, ["Enough bows in store: the carpenter rests."]],
	]]


func _b_forge() -> Array:
	var p := _panel("Forge")
	_m(_title, 1)
	_m(_row("Master: Brit").get_child(0), 2)
	_m(_choice("Makes", [["Tools", false], ["Battle-axes", true]]).get_child(2), 3)
	_m(_row("Battle-axes in store", "3 / 10", "battle_axes").get_child(1), 4)
	_m(_hb([_bar(80)]), 5, 1)
	return [p, [
		[1, ["Settlement"]],
		[2, ["Apprentice: Runa · 1 of 3 days"]],
		[3, ["A battle-axe takes 2 bog ore and 2 wood."]],
		[4, ["2 made, by the anvil: carried to the store 3 at a time.", ["kv", "Made here", "5"]]],
		[5, ["Making a battle-axe."]],
	]]


func _b_boatyard() -> Array:
	var boat := ProductionQueue.boat_icon()
	var p := _panel("Boatyard")
	_m(_title, 1)
	_m(_row("Master: Harl").get_child(0), 2)
	_m(_row("Boats on the water", "2").get_child(0), 3)
	var small := _btn("Small", true, true, true)
	var big := _btn("Big")
	var q := _hb([_queue(boat, 1, 0.3), _fill(), small, big, _btn("Queue")], 3)
	_m(q.get_child(0), 4)
	_m(q.get_child(4), 5)
	return [p, [
		[1, ["Shore"]],
		[2, ["Apprentice: Silke · 1 of 3 days"]],
		[3, ["Moored here: 2 small boats."]],
		[4, ["Building: big boat (1 queued)."]],
		[5, ["Queue small boat", ["cost", "Cost", {"wood": 2, "reed": 5}]]],
	]]


func _b_training() -> Array:
	var p := _panel("Training Camp")
	_m(_title, 1)
	_m(_warn("No veteran spearman here"), 2)
	var arms := [[ZoneRing.spears_icon(), "Spearmen", "2 recruits", true], [ZoneRing.shield_icon(), "Shield-bearers", "", false],
		[ZoneRing.axe_icon(), "Axemen", "", true], [ZoneRing.bow_icon(), "Archers", "", true]]
	var rows: Array = []
	for a: Array in arms:
		var name := _label(a[1])
		var parts: Array = [_icon(a[0]), name]
		if a[2] != "":
			parts.append(_label(a[2], "DimLabel"))
		parts.append_array([_fill(), _label("0", "GoldLabel"), _btn("+", true, a[3])])
		rows.append(_hb(parts))
	_m(rows[0].get_child(1), 3)
	_m(rows[0].get_child(5), 4)
	_m(rows[1].get_child(1), 5)
	_m(rows[2].get_child(1), 6)
	_m(rows[3].get_child(1), 7)
	return [p, [
		[1, ["Settlement"]],
		[2, ["Veterans fought on 3 nights.", "Select one and right-click the camp."]],
		[3, [["kv", "Spearmen trained", "0"], ["kv", "Recruits", "2"], ["names", ["Rurik", "Yrsa"]],
			"Waiting for a veteran spearman at the camp."]],
		[4, ["Train spearman", ["cost", "Cost", {"wood": 2}]]],
		[5, ["Shields: a carpenter makes them.", ["cost", "Cost", {"shields": 1}]]],
		[6, ["Battle-axes: a smith.", ["cost", "Cost", {"battle_axes": 1}]]],
		[7, [["kv", "Archers trained", "0"], "Bows: a carpenter makes them.", ["cost", "Cost", {"bows": 1}]]],
	]]


func _b_site() -> Array:
	var p := _panel("Hut")
	_m(_title, 1)
	_m(_row("Building", "0 / 10", null, _btn("First")).get_child(0), 2)
	_hb([_bar(0, 10)])
	_m(_warn("Nobody builds"), 3)
	return [p, [
		[1, ["Settlement"]],
		[2, ["Under construction", ["cost", "Needs", {"reed": 6, "mud": 2, "wood": 2}]]],
		[3, ["The carpenter is making arms. Switch a workshop back to building."]],
	]]


func _b_broken() -> Array:
	var p := _panel("Hut")
	_m(_title, 1)
	_m(_warn("Badly damaged"), 2)
	_m(_row("To mend it", "2", "grain", _btn("First")).get_child(1), 3)
	_hb([_bar(0, 2)])
	return [p, [
		[1, ["Settlement"]],
		[2, ["Nobody sleeps here until it is mended."]],
		[3, ["Waiting for free hands."]],
	]]


func _b_ox() -> Array:
	var p := _panel("Ox Carriers")
	_m(_title, 1)
	_m(_row("Ox drivers", "1 / 1", null, _btn("Stop")).get_child(0), 2)
	var t := _row("No trips set.", "", null, _btn("Trips"))
	(t.get_child(0) as Label).theme_type_variation = "DimLabel"
	return [p, [
		[1, ["Settlement"]],
		[2, [["names", ["Jory"]]]],
	]]


# --- v2 (mode "v2"): the user's notes on the basics, 2026-12-22 -------------
# Stop as an icon toggle top right; crews and residents as foldouts; a yield
# line; choices as icons ("Dig for:") with their names on hover; "Nils
# (Master)" rows; status lines instead of bars; an even storage grid;
# queue and buttons merged (layouts for the boatyard and training camp).

const POWER := [
	"....#....",
	".#..#..#.",
	"#...#...#",
	"#.......#",
	"#.......#",
	".#.....#.",
	"..#####..",
]
const ARROW_CLOSED := ["#..", "##.", "###", "##.", "#.."]
const ARROW_OPEN := ["#####", ".###.", "..#.."]
## A placeholder big boat: the small one with a sail.
const BIG_BOAT := [
	"......D.....",
	"......DD....",
	"......DSD...",
	"......DSSD..",
	"......DSSSD.",
	"......DDDDD.",
	"DDDDDDDDDDDD",
	"DLLLLLLLLLLD",
	".DWWWWWWWWD.",
	"..DWWWWWWD..",
	"...DDDDDD...",
	"............",
]


func _pix(rows: Array, colors: Dictionary) -> ImageTexture:
	var w: int = (rows[0] as String).length()
	var img := Image.create(w, rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in w:
			var ch: String = (rows[y] as String)[x]
			if colors.has(ch):
				img.set_pixel(x, y, colors[ch])
	return ImageTexture.create_from_image(img)


func _big_boat() -> Texture2D:
	return _pix(BIG_BOAT, {"D": P.INK, "L": Color("c08a52"), "W": Color("7a4c2c"), "S": Color("e8dcc0")})


## Stop as an icon toggle: a power sign, green while they work, red and
## held down while stopped.
func _power(on := true) -> Button:
	var b := Button.new()
	b.theme_type_variation = "HudButton"
	b.icon = _pix(POWER, {"#": P.HP if on else P.XP})
	b.toggle_mode = true
	b.button_pressed = not on
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


## A foldout row: arrow, label ...... value; open, the names under it.
func _fold(label: String, value: String, names: Array, open: bool, icon: Variant = null) -> HBoxContainer:
	var arrow := TextureRect.new()
	arrow.texture = _pix(ARROW_OPEN if open else ARROW_CLOSED, {"#": P.GOLD if not names.is_empty() else P.TEXT_DIM})
	arrow.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	arrow.custom_minimum_size = Vector2(6, 0)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var parts: Array = [arrow]
	if icon != null:
		parts.append(_icon(icon))
	var l := _label(label)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parts.append(l)
	parts.append(_label(value, "GoldLabel"))
	var row := _hb(parts)
	if open and not names.is_empty():
		var pad := _names(names).get_parent() as MarginContainer
		pad.add_theme_constant_override("margin_left", 9)
	return row


## Three pips, `n` lit.
func _pips(n: int) -> TextureRect:
	var rows: Array = []
	for y in 4:
		var s := ""
		for i in 3:
			s += ("####" if i < n else "oooo") + ("." if i < 2 else "")
		rows.append(s)
	var t := TextureRect.new()
	t.texture = _pix(rows, {"#": P.GOLD, "o": Color("4a3c30")})
	t.stretch_mode = TextureRect.STRETCH_KEEP
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return t


## "Nils (Master)".
func _seat(who: String, role: String) -> HBoxContainer:
	return _hb([_label(who, "", NAME_COLOR), _label("(%s)" % role, "DimLabel")], 4)


## What they are at now, in a line.
func _status(text: String) -> Label:
	var l := _note(text, P.TEXT)
	return l


## "Dig for:" and the picks as icon slots; returns the slots.
func _icon_pick(label: String, items: Array) -> Array:
	var parts: Array = [_label(label), _fill()]
	var out: Array = []
	for it: Array in items:
		var b := _slot_btn(it[0], bool(it[1]), it.size() < 3 or bool(it[2]))
		parts.append(b)
		out.append(b)
	_hb(parts, 2)
	return out


func _v2_sheets() -> Dictionary:
	return {
		"1_workplaces": [["Gatherers Hut", "also Woodcamp, Fishers Hut, Reedcamp", "gatherers", _v_gatherers],
			["Bog Pit", "", "digpit", _v_digpit], ["Farm", "", "farm", _v_farm]],
		"2_homes_stores": [["Hut", "", "hut", _v_hut], ["Storage", "also Pantry", "storage", _v_storage],
			["Old Tower", "the clan hall", "clan_hall", _v_old_tower]],
		"3_crafts": [["Carpenter", "also Quarry: seats only", "carpenter", _v_carpenter], ["Forge", "", "forge", _v_forge]],
		"4_queues": [["Boatyard", "queue and buttons merged: three layouts", "boatyard", _v_boatyard],
			["Training Camp", "the same three layouts", "training_camp", _v_training]],
		"5_site_damage_carts": [["Building site", "", "site", _v_site], ["Badly damaged", "damaged: the same, without Prioritize", "broken", _v_broken],
			["Ox Carriers", "Trips pop-out unchanged", "ox_station", _v_ox]],
	}


## Per window: Now, then its panels ([[heading, panel], ...]), then the
## tooltips if any.
func _v2_sheet(sheet_name: String, windows: Array) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(2000, 1800)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = BG
	bg.size = Vector2(vp.size)
	vp.add_child(bg)
	var sheet := VBoxContainer.new()
	sheet.theme = theme
	sheet.position = Vector2(10, 8)
	sheet.add_theme_constant_override("separation", 6)
	vp.add_child(sheet)
	var marks: Array = []
	var hovers: Array = []
	var afters: Array = []
	for w: Array in windows:
		var cap := HBoxContainer.new()
		cap.add_theme_constant_override("separation", 8)
		cap.add_child(_label(w[0], "HeaderLabel"))
		if w[1] != "":
			var sub := _label(w[1], "DimLabel")
			sub.size_flags_vertical = Control.SIZE_SHRINK_END
			cap.add_child(sub)
		sheet.add_child(cap)
		_marks = []
		_hovers = []
		var res: Dictionary = (w[3] as Callable).call()
		hovers.append_array(_hovers)
		if res.has("after"):
			afters.append(res.after)
		marks.append_array(_marks)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 30)
		sheet.add_child(row)
		var cols: Array = [] if String(w[2]) == "" else [["Now", _now(String(w[2]))]]
		cols.append_array(res.panels)
		for i in cols.size():
			var col := VBoxContainer.new()
			col.add_theme_constant_override("separation", 2)
			col.add_child(_label(cols[i][0], "DimLabel" if String(cols[i][0]) == "Now" else "GoldLabel"))
			var c: Control = cols[i][1]
			c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			col.add_child(c)
			row.add_child(col)
		var tips: Array = res.get("tips", [])
		if not tips.is_empty():
			var tcol := VBoxContainer.new()
			tcol.add_theme_constant_override("separation", 2)
			tcol.add_child(_label("Tooltips", "GoldLabel"))
			var flow := HFlowContainer.new()
			flow.custom_minimum_size.x = 2 * (TIP_MAX + 12 + 14) + 6
			flow.add_theme_constant_override("h_separation", 6)
			flow.add_theme_constant_override("v_separation", 5)
			for t: Array in tips:
				var item := HBoxContainer.new()
				item.add_theme_constant_override("separation", 2)
				var holder := Control.new()
				holder.custom_minimum_size = Vector2(12, 14)
				holder.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
				holder.add_child(Badge.new(t[0]))
				item.add_child(holder)
				var tip := _tt(t[1])
				tip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
				item.add_child(tip)
				flow.add_child(item)
			tcol.add_child(flow)
			row.add_child(tcol)
		var gap := Control.new()
		gap.custom_minimum_size.y = 8
		sheet.add_child(gap)
	for i in 4:
		await process_frame
	for f: Callable in afters:
		f.call(vp)
	for hv: Array in hovers:
		var hr0 := (hv[0] as Control).get_global_rect()
		var o0 := Outline.new()
		o0.position = hr0.position.floor()
		o0.size = hr0.size.ceil()
		vp.add_child(o0)
		if hv[1]:
			var cur := TextureRect.new()
			cur.texture = _cursor()
			cur.position = (hr0.position + Vector2(minf(hr0.size.x * 0.6, 40.0), hr0.size.y * 0.5)).floor()
			vp.add_child(cur)
	var taken: Array = []
	for mk: Array in marks:
		var c: Control = mk[0]
		var hr := c.get_global_rect()
		var o := Outline.new()
		o.position = hr.position.floor()
		o.size = hr.size.ceil()
		vp.add_child(o)
		var pnl: Control = c
		while not pnl.has_meta("panel"):
			pnl = pnl.get_parent()
		var pr := pnl.get_global_rect()
		var b := Badge.new(mk[1])
		var side: int = mk[2]
		var left := side < 0 or (side == 0 and hr.get_center().x < pr.get_center().x + 20.0)
		var at := Vector2(pr.position.x - b.size.x - 2 if left else pr.end.x + 2, roundf(hr.get_center().y - b.size.y / 2.0))
		while taken.any(func(t: Rect2) -> bool: return t.intersects(Rect2(at, b.size))):
			at.x += -(b.size.x + 1) if left else b.size.x + 1
		taken.append(Rect2(at, b.size))
		b.position = at
		vp.add_child(b)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var r := Rect2i(Vector2i.ZERO, Vector2i(sheet.get_combined_minimum_size()) + Vector2i(20, 12))
	r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var part := img.get_region(r)
	part.resize(r.size.x * 2, r.size.y * 2, Image.INTERPOLATE_NEAREST)
	var path := out_dir.path_join(sheet_name + ".png")
	part.save_png(path)
	print("MOCKUP ", path, " ", part.get_size())
	vp.queue_free()


func _v_gatherers() -> Dictionary:
	var a := _panel("Gatherers Hut", _power(true))
	_fold("Gatherers", "2 / 2", ["Odo", "Tilda"], true)
	_hb([_label("Yield"), _fill(), _pips(2), _label("a few mushrooms", "DimLabel")], 4)
	var b := _panel("Gatherers Hut", _power(false))
	_fold("Gatherers", "0 / 2", [], false)
	_hb([_label("Yield"), _fill(), _pips(2), _label("a few mushrooms", "DimLabel")], 4)
	return {"panels": [["Working, names open", a], ["Stopped, folded", b]]}


func _v_digpit() -> Dictionary:
	var a := _panel("Bog Pit", _power(true))
	_fold("Diggers", "2 / 2", ["Bram", "Edda"], true)
	var picks := _icon_pick("Dig for:", [["mud", false], ["ore", true]])
	_m(picks[0], 1, 1)
	_m(picks[1], 2, 1)
	return {"panels": [["Basics", a]], "tips": [[1, ["Mud"]], [2, ["Bog ore"]]]}


func _v_farm() -> Dictionary:
	var a := _panel("Farm")
	_fold("Farmers", "2 / 3", ["Nils", "Ilse"], true)
	_row("Fields", "9 / 9", "fields")
	_status("Ploughing a new field.")
	_note("Fresh soil: double crops, 8 more harvests.")
	return {"panels": [["Basics", a]]}


func _v_hut() -> Dictionary:
	var a := _panel("Hut")
	_fold("Residents", "6 / 6", ["Lom", "Brit", "Tobin", "Arn", "Ulf", "Runa"], true)
	return {"panels": [["Basics", a]]}


func _v_storage() -> Dictionary:
	var a := _panel("Storage")
	_m(_row("Building materials", "30 / 30", null, null, P.XP).get_child(0), 1)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	for it: Array in [["wood", 10], ["stone", 8], ["mud", 4], ["tools", 7], ["bows", 1]]:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 3)
		cell.custom_minimum_size = Vector2(40, 14)
		cell.add_child(_icon(it[0]))
		cell.add_child(_label(str(it[1]), "GoldLabel"))
		g.add_child(cell)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 2)
	pad.add_child(g)
	_cur.add_child(pad)
	return {"panels": [["Basics", a]], "tips": [[1, ["Full - more is left lying loose."]]]}


func _v_old_tower() -> Dictionary:
	var a := _panel("Old Tower")
	_fold("Residents", "8 / 8", ["Arn", "Corin", "Jory", "Nils", "Garrick", "Ulf", "Vesna", "Silke"], true)
	_wide("Call the people")
	return {"panels": [["Basics", a]]}


func _v_carpenter() -> Dictionary:
	var a := _panel("Carpenter")
	_seat("Nils", "Master")
	_m(_seat("Vesna", "Apprentice"), 1)
	var picks := _icon_pick("Makes:", [["planks", false], ["bows", true], ["shields", false]])
	_m(picks[0], 2, 1)
	_m(picks[1], 3, 1)
	_m(picks[2], 4, 1)
	_warn("Nobody builds meanwhile")
	_row("Bows in store", "10 / 10", "bows")
	_status("Enough bows in store: the carpenter rests.")
	return {"panels": [["Basics", a]], "tips": [[1, ["1 of 2 days"]], [2, ["Build"]], [3, ["Bows"]], [4, ["Shields"]]]}


func _v_forge() -> Dictionary:
	var a := _panel("Forge")
	_seat("Brit", "Master")
	_m(_seat("Runa", "Apprentice"), 1)
	var picks := _icon_pick("Makes:", [["tools", false], ["battle_axes", true]])
	_m(picks[0], 2, 1)
	_m(picks[1], 3, 1)
	_row("Battle-axes in store", "3 / 10", "battle_axes")
	_status("Making a battle-axe.")
	return {"panels": [["Basics", a]], "tips": [[1, ["1 of 3 days"]], [2, ["Tools"]],
		[3, ["Battle-axes", ["cost", "One takes", {"ore": 2, "wood": 2}]]]]}


# Queue layouts. A kind: [icon, name, cost, queued, progress, can pay].

## A queue card, 24 px like the game's: the queue (stacked cards, ring,
## count) while anything is queued, else a slot button with the icon.
func _qcard(icon: Texture2D, count: int, progress: float, enabled := true, behind := 3) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(24, 24) + Vector2(2, 2) * behind
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if count > 0:
		var q := _queue(icon, count, progress)
		q.max_behind = behind
		box.add_child(q)
	else:
		var b := Button.new()
		b.theme_type_variation = "SlotButton"
		b.focus_mode = Control.FOCUS_NONE
		b.icon = icon
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.size = Vector2(24, 24)
		b.position = Vector2(0, 2 * behind)
		b.disabled = not enabled
		if not enabled:
			b.modulate = Color(1, 1, 1, 0.5)
		box.add_child(b)
	return box


## L1: each kind's card is its button and its queue: click +1, right-click
## -1; the stack and the ring sit on the card, the cost under it.
func _q_cards(kinds: Array) -> void:
	var parts: Array = []
	for k: Array in kinds:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 1)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card := _qcard(k[0], int(k[3]), float(k[4]), bool(k[5]))
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(card)
		var cost := _cost(k[2], [] if bool(k[5]) else k[2].keys())
		cost.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_child(cost)
		parts.append(col)
	_hb(parts, 2)


## L2: a row per kind, its queue card in front: card, name ... cost, +.
func _q_rows(kinds: Array) -> void:
	for k: Array in kinds:
		_hb([_qcard(k[0], int(k[3]), float(k[4]), bool(k[5]), 1), _label(k[1]), _fill(),
			_cost(k[2], [] if bool(k[5]) else k[2].keys()), _btn("+", true, bool(k[5]))], 3)


## L3: pick a kind with the small icons; the one queue card adds the picked
## kind (click +1, right-click -1) and shows the queue in order.
func _q_pick(kinds: Array, picked: int, queue_icon: Texture2D, queued: int, progress: float) -> void:
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 2)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var picks := HBoxContainer.new()
	picks.add_theme_constant_override("separation", 2)
	for i in kinds.size():
		picks.add_child(_slot_btn(kinds[i][0], i == picked, bool(kinds[i][5])))
	left.add_child(picks)
	var what := HBoxContainer.new()
	what.add_theme_constant_override("separation", 4)
	what.add_child(_label(kinds[picked][1], "DimLabel"))
	what.add_child(_cost(kinds[picked][2]))
	left.add_child(what)
	_hb([left, _qcard(queue_icon, queued, progress)], 4)


func _yard_top() -> void:
	_seat("Harl", "Master")
	_seat("Silke", "Apprentice")
	_row("Boats on the water", "2")


func _v_boatyard() -> Dictionary:
	var boat := ProductionQueue.boat_icon()
	var big := _big_boat()
	var kinds := [[boat, "Small boat", {"wood": 2, "reed": 5}, 0, 0.0, true], [big, "Big boat", {"wood": 4, "reed": 9}, 1, 0.3, true]]
	var a := _panel("Boatyard")
	_yard_top()
	_q_cards(kinds)
	var b := _panel("Boatyard")
	_yard_top()
	_q_rows(kinds)
	var c := _panel("Boatyard")
	_yard_top()
	_q_pick(kinds, 0, big, 1, 0.3)
	return {"panels": [["1  Cards", a], ["2  Rows", b], ["3  Pick + queue", c]]}


func _v_training() -> Dictionary:
	var kinds := [
		[ZoneRing.spears_icon(), "Spearmen", {"wood": 2}, 2, 0.0, true],
		[ZoneRing.shield_icon(), "Shield-bearers", {"shields": 1}, 0, 0.0, false],
		[ZoneRing.axe_icon(), "Axemen", {"battle_axes": 1}, 0, 0.0, true],
		[ZoneRing.bow_icon(), "Archers", {"bows": 1}, 0, 0.0, true],
	]
	var a := _panel("Training Camp")
	_warn("No veteran spearman here")
	_q_cards(kinds)
	var b := _panel("Training Camp")
	_warn("No veteran spearman here")
	_q_rows(kinds)
	var c := _panel("Training Camp")
	_warn("No veteran spearman here")
	_q_pick(kinds, 0, ZoneRing.spears_icon(), 2, 0.0)
	return {"panels": [["1  Cards", a], ["2  Rows", b], ["3  Pick + queue", c]]}


func _v_site() -> Dictionary:
	var a := _panel("Hut")
	_row("Building", "0 / 10", null, _btn("Prioritize"))
	_hb([_label("Needs"), _fill(), _cost({"reed": 6, "mud": 2, "wood": 2})])
	_warn("Nobody builds: the carpenter makes arms.")
	return {"panels": [["Basics", a]]}


func _v_broken() -> Dictionary:
	var a := _panel("Hut")
	_warn("Badly damaged: nobody sleeps here.")
	_hb([_label("Needs"), _cost({"reed": 2}), _fill(), _btn("Prioritize")])
	_note("Waiting for free hands.")
	return {"panels": [["Basics", a]]}


func _v_ox() -> Dictionary:
	var a := _panel("Ox Carriers", _power(true))
	_fold("Ox drivers", "1 / 1", ["Jory"], true)
	_status("On the way to the Quarry.")
	_hb([_label("On the cart"), _fill(), _cost({"wood": 8, "food": 4})])
	_row("Trips", "", null, _btn("Edit"))
	for t: Array in [["Refuge", ["wood", "food"]], ["Quarry", ["tools"]]]:
		var parts: Array = [_label("  " + String(t[0]), "DimLabel"), _fill()]
		for r: String in t[1]:
			parts.append(_icon(r))
		_hb(parts, 2)
	var b := _panel("Ox Carriers", _power(true))
	_fold("Ox drivers", "1 / 1", ["Jory"], false)
	_status("No trips set.")
	_row("Trips", "", null, _btn("Edit"))
	return {"panels": [["Trips set, names open", a], ["No trips yet", b]]}


# --- v3 (mode "v3"): the user's notes on v2, 2026-12-22 ---------------------
# A fantasy on/off toggle on a square slot (three candidates); "Dig for:"
# flowing left with wider gaps and a bog-ore icon that is not mud's twin;
# storage's tooltip on the count; the carpenter without resting or a store
# row; queue rows whose cards are the buttons.

const TORCH_LIT := [
	".....F......",
	"....FF.F....",
	"....FYFF....",
	"...FYYYF....",
	"...FYwYF....",
	"....FYF.....",
	"...DCCCD....",
	"...DcCcD....",
	"....DLD.....",
	"....DLD.....",
	"....DLD.....",
	"....DDD.....",
]
const TORCH_OUT := [
	".....s......",
	"....s.......",
	".....s......",
	"....s.......",
	"............",
	"....ded.....",
	"...DdddD....",
	"...DcCcD....",
	"....DLD.....",
	"....DLD.....",
	"....DLD.....",
	"....DDD.....",
]
const DOOR_OPEN := [
	"...DDDDD....",
	"..DkkkkkD.D.",
	".DkkkkkkkDLD",
	".DkkkkkkkDWD",
	".DkkkkkkkDLD",
	".DkkkkkkkDWD",
	".DkkkkkkkDMD",
	".DkkkkkkkDLD",
	".DkkyyykkDWD",
	".DkyYYYykDLD",
	".DyYYYYYyDD.",
	".DDDDDDDDD..",
]
const DOOR_SHUT := [
	"...DDDDD....",
	"..DLWLWLD...",
	".DLWLWLWLD..",
	".DLWLWLWLD..",
	".DLWLWLWLD..",
	".DLWLWLMLD..",
	".DLWLWLMLD..",
	".DLWLWLWLD..",
	".DLWLWLWLD..",
	".DLWLWLWLD..",
	".DLWLWLWLD..",
	".DDDDDDDDD..",
]
## Bog ore as rusty nodules with an iron glint: three lumps, not mud's one.
const BOG_ORE := [
	"............",
	"............",
	"......DDD...",
	".....DRrRD..",
	"..DDDDRRgRD.",
	".DRrRDDRRRD.",
	"DRRRgRDDDD..",
	"DRrRRRD.DDD.",
	".DRRRD.DRrRD",
	"..DDD..DRRgD",
	".......DRRD.",
	"........DD..",
]
const TOGGLE_COLORS := {"D": Color("1e1418"), "L": Color("c08a52"), "W": Color("7a4c2c"), "C": Color("a07850"),
	"c": Color("6e5034"), "F": Color("f08a24"), "Y": Color("ffe27a"), "y": Color("c89a3a"), "s": Color("9a9098"),
	"d": Color("3a3034"), "M": Color("9a9aa4"), "k": Color("120c10"), "w": Color("fff4c0"), "e": Color("a04a20")}


func _bog_ore() -> Texture2D:
	return _pix(BOG_ORE, {"D": Color("1e1418"), "R": Color("b0502a"), "r": Color("7a3018"), "g": Color("d8d0c8")})


## A texture, greyed and darkened (the tools icon while stopped).
func _greyed(path: String) -> Texture2D:
	var img := (load(path) as Texture2D).get_image()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var v := (c.r + c.g + c.b) / 3.0 * 0.55
			img.set_pixel(x, y, Color(v, v, v, c.a))
	return ImageTexture.create_from_image(img)


## The on/off toggle, top right, on a square slot like the choices: held
## (gold rim) while they work. `kind`: tools, torch or door.
func _toggle(kind: String, on: bool) -> Button:
	var tex: Texture2D
	match kind:
		"tools":
			tex = load(ICON % "tools") if on else _greyed(ICON % "tools")
		"torch":
			tex = _pix(TORCH_LIT if on else TORCH_OUT, TOGGLE_COLORS)
		"door":
			tex = _pix(DOOR_OPEN if on else DOOR_SHUT, TOGGLE_COLORS)
	var b := _slot_btn(tex, on)
	return b


## Choices as icons, flowing left from the label, gaps wide enough to tell
## them apart.
func _icon_pick_left(label: String, items: Array) -> Array:
	var parts: Array = [_label(label)]
	var gap := Control.new()
	gap.custom_minimum_size.x = 2
	parts.append(gap)
	var out: Array = []
	for it: Array in items:
		var b := _slot_btn(it[0], bool(it[1]), it.size() < 3 or bool(it[2]))
		parts.append(b)
		out.append(b)
	parts.append(_fill())
	_hb(parts, 6)
	return out


func _v3_sheets() -> Dictionary:
	return {
		"1_toggle": [["On/off toggle", "the torch: lit and held while they work, burnt out when stopped", "", _v3_toggles]],
		"2_panels": [["Bog Pit", "", "digpit", _v3_digpit], ["Storage", "gold tint: has a tooltip", "storage", _v3_storage],
			["Carpenter", "no resting: makes until toggled off", "carpenter", _v3_carpenter],
			["Forge", "the same as the carpenter?", "forge", _v3_forge]],
		"3_queues": [["Boatyard", "rows, the queue card is the button: click +1, right-click -1", "boatyard", _v3_boatyard],
			["Training Camp", "the same", "training_camp", _v3_training]],
	}


func _gatherers_with(kind: String, on: bool) -> PanelContainer:
	var p := _panel("Gatherers Hut", _toggle(kind, on))
	_fold("Gatherers", "2 / 2" if on else "0 / 2", ["Odo", "Tilda"] if on else [], on)
	_hb([_label("Yield"), _fill(), _pips(2), _label("a few mushrooms", "DimLabel")], 4)
	return p


func _v3_toggles() -> Dictionary:
	var panels: Array = []
	for k: Array in [["torch", "Torch"]]:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		col.add_child(_gatherers_with(k[0], true))
		col.add_child(_gatherers_with(k[0], false))
		panels.append(["%s: working, stopped" % k[1], col])
	return {"panels": panels}


func _v3_digpit() -> Dictionary:
	var a := _panel("Bog Pit", _toggle("torch", true))
	_fold("Diggers", "2 / 2", ["Bram", "Edda"], true)
	var picks := _icon_pick_left("Dig for:", [["mud", false], [_bog_ore(), true]])
	_m(picks[0], 1, 1)
	_m(picks[1], 2, 1)
	return {"panels": [["Basics", a]], "tips": [[1, ["Mud"]], [2, ["Bog ore"]]]}


func _v3_storage() -> Dictionary:
	var a := _panel("Storage")
	_m(_row("Building materials", "30 / 30", null, null, P.XP).get_child(1), 1, 1)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	for it: Array in [["wood", 10], ["stone", 8], ["mud", 4], ["tools", 7], ["bows", 1]]:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 3)
		cell.custom_minimum_size = Vector2(40, 14)
		cell.add_child(_icon(it[0]))
		cell.add_child(_label(str(it[1]), "GoldLabel"))
		g.add_child(cell)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 2)
	pad.add_child(g)
	_cur.add_child(pad)
	return {"panels": [["Basics", a]], "tips": [[1, ["Full - more is left lying loose."]]]}


func _v3_carpenter() -> Dictionary:
	var a := _panel("Carpenter", _toggle("torch", true))
	_seat("Nils", "Master")
	_m(_seat("Vesna", "Apprentice"), 1)
	var picks := _icon_pick_left("Makes:", [["planks", false], ["bows", true], ["shields", false]])
	_m(picks[0], 2, 1)
	_m(picks[1], 3, 1)
	_m(picks[2], 4, 1)
	_warn("Nobody builds meanwhile")
	_status("Making a bow.")
	return {"panels": [["Basics", a]], "tips": [[1, ["1 of 2 days"]], [2, ["Build"]], [3, ["Bows"]], [4, ["Shields"]]]}


func _v3_forge() -> Dictionary:
	var a := _panel("Forge", _toggle("torch", true))
	_seat("Brit", "Master")
	_m(_seat("Runa", "Apprentice"), 1)
	var picks := _icon_pick_left("Makes:", [["tools", false], ["battle_axes", true]])
	_m(picks[0], 2, 1)
	_m(picks[1], 3, 1)
	_status("Making a battle-axe.")
	return {"panels": [["Basics", a]], "tips": [[1, ["1 of 3 days"]], [2, ["Tools"]],
		[3, ["Battle-axes", ["cost", "One takes", {"ore": 2, "wood": 2}]]]]}


## Rows, the queue card in front is the button (click +1, right-click -1):
## card, name ... cost.
func _q_rows_click(kinds: Array) -> void:
	for k: Array in kinds:
		_hb([_qcard(k[0], int(k[3]), float(k[4]), bool(k[5]), 1), _label(k[1], "" if bool(k[5]) else "DimLabel"), _fill(),
			_cost(k[2], [] if bool(k[5]) else k[2].keys())], 4)


func _v3_boatyard() -> Dictionary:
	var kinds := [[ProductionQueue.boat_icon(), "Small boat", {"wood": 2, "reed": 5}, 0, 0.0, true],
		[_big_boat(), "Big boat", {"wood": 4, "reed": 9}, 1, 0.3, true]]
	var a := _panel("Boatyard")
	_yard_top()
	_q_rows_click(kinds)
	return {"panels": [["Rows, cards clickable", a]]}


func _v3_training() -> Dictionary:
	var kinds := [
		[ZoneRing.spears_icon(), "Spearmen", {"wood": 2}, 2, 0.0, true],
		[ZoneRing.shield_icon(), "Shield-bearers", {"shields": 1}, 0, 0.0, false],
		[ZoneRing.axe_icon(), "Axemen", {"battle_axes": 1}, 0, 0.0, true],
		[ZoneRing.bow_icon(), "Archers", {"bows": 1}, 0, 0.0, true],
	]
	var a := _panel("Training Camp")
	_warn("No veteran spearman here")
	_q_rows_click(kinds)
	return {"panels": [["Rows, cards clickable", a]]}


# --- ideas (mode "ideas"): what could come next, 2026-12-22 ----------------
# Each of the twelve suggestions drawn: the shared pieces, icons to draw,
# small bugs, links to the world (on a real game frame), fewer clicks, polish.

var _hovers: Array = []

const FRAME := "C:/Users/Luci/AppData/Local/Temp/claude/s/437685863992/scratchpad/ui7/farm_full.png"
const CURSOR := [
	"D.........",
	"DD........",
	"DWD.......",
	"DWWD......",
	"DWWWD.....",
	"DWWWWD....",
	"DWWWWWD...",
	"DWWWWWWD..",
	"DWWWWDDDD.",
	"DWDWWD....",
	"DD.DWWD...",
	"D...DWWD..",
	".....DD...",
]
const GO_TO := ["..#..", "...#.", "#####", "...#.", "..#.."]
const LOCATE := [
	"....#....",
	"..#####..",
	".#..#..#.",
	".#.....#.",
	"###.#.###",
	".#.....#.",
	".#..#..#.",
	"..#####..",
	"....#....",
]
## The farm's fenced field on the frame, and a farmer's feet.
const FIELD_A := [Vector2(136, 128), Vector2(230, 118), Vector2(330, 124), Vector2(320, 153), Vector2(293, 220), Vector2(270, 298),
	Vector2(248, 321), Vector2(175, 334), Vector2(120, 318), Vector2(92, 287), Vector2(92, 240), Vector2(98, 186)]
const FARMER_AT := Vector2(462, 333)
const MAP_CROP := Rect2(0, 20, 620, 520)


func _cursor() -> Texture2D:
	return _pix(CURSOR, {"D": Color("120c10"), "W": Color("f4ecd8")})


## Hovered: a faint tint, the mouse on it if `cursor`.
func _hov(c: Control, cursor := true) -> Control:
	_hovers.append([c, cursor])
	return c


## A red mark on a queue card: something blocks it.
class Alert extends Control:
	func _init() -> void:
		size = Vector2(7, 9)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("120c10"))
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), Color("d84a3a"))
		draw_rect(Rect2(3, 2, 1, 3), Color("fff4e0"))
		draw_rect(Rect2(3, 6, 1, 1), Color("fff4e0"))


## On the game frame: fields outlined, villagers ringed.
class MapMarks extends Control:
	var polys: Array = []
	var rings: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var gold := Color("eab53e")
		for pts: PackedVector2Array in polys:
			draw_colored_polygon(pts, Color(gold, 0.22))
			var closed := pts.duplicate()
			closed.append(pts[0])
			draw_polyline(closed, gold, 1.0)
		for r: Array in rings:
			draw_set_transform(r[0], 0.0, Vector2(1.0, 0.45))
			draw_arc(Vector2.ZERO, r[1], 0.0, TAU, 32, gold, 2.0)
			draw_set_transform(Vector2.ZERO)


## A cut of the game frame, `panel` at its foot on the left as in the game.
## Returns [view, layer]; the layer is frame-sized, for marks.
func _frame_view(crop: Rect2, panel: Control) -> Array:
	var view := Control.new()
	view.custom_minimum_size = crop.size
	view.clip_contents = true
	var layer := Control.new()
	layer.position = -crop.position
	layer.size = Vector2(960, 540)
	view.add_child(layer)
	var t := TextureRect.new()
	t.texture = ImageTexture.create_from_image(Image.load_from_file(FRAME))
	layer.add_child(t)
	if panel:
		layer.add_child(panel)
		panel.anchor_left = 0.0
		panel.anchor_right = 0.0
		panel.anchor_top = 1.0
		panel.anchor_bottom = 1.0
		panel.offset_left = 6
		panel.offset_right = 6 + W
		panel.offset_top = -5
		panel.offset_bottom = -5
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	return [view, layer]


func _idea_sheets() -> Dictionary:
	return {
		"1_kit_icons_bugs": [
			["1  Shared pieces", "built once; every panel is made of them", "", _i_kit],
			["2  Icons to draw for real", "the game's icons, then my placeholders; 4x and 1x", "", _i_icons],
			["3  Small bugs", "", "", _i_bugs]],
		"2_world_links": [
			["4  Warnings you can click", "the warning selects what fixes it", "", _i_warn_click],
			["5  Hover links to the map", "on a real frame: hover a row, the world shows what it means", "", _i_map],
			["6  The title shows the building", "hover: a crosshair; click: the camera centres on it", "", _i_title]],
		"3_fewer_clicks": [
			["7  Workplaces overview", "every workplace in one list, opened from the villager count", "", _i_workplaces],
			["8  Foldouts remembered", "", "", _i_fold_memory],
			["9  Steady height", "the panel sits on the screen's foot, like in the game; the mouse stays put", "", _i_steady]],
		"4_polish": [
			["10  Yield for every camp", "the gatherers' three pips; the other words are placeholders", "", _i_yields],
			["11  The building site fills up", "", "", _i_site_fill],
			["12  Blockers on the queue cards", "a red mark instead of a warning line", "", _i_blockers]],
	}


## A strip of panel holding one piece.
func _piece(build: Callable) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(W, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	p.add_child(box)
	var keep := _cur
	_cur = box
	build.call()
	_cur = keep
	return p


func _i_kit() -> Dictionary:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 4)
	var items := [
		["Torch toggle", func() -> void: _hb([_toggle("torch", true), _label("working", "DimLabel"), _fill(), _toggle("torch", false), _label("stopped", "DimLabel")], 4),
			"every workplace, the ox carts"],
		["Foldout row", func() -> void: _fold("Residents", "6 / 6", ["Lom", "Brit", "Tobin", "Arn", "Ulf", "Runa"], true),
			"huts, Old Tower, every crew"],
		["Icon pick", func() -> void: _icon_pick_left("Dig for:", [["mud", false], [_bog_ore(), true]]), "Bog Pit, Carpenter, Forge"],
		["Seat row", func() -> void: _seat("Nils", "Master"), "Carpenter, Forge, Boatyard"],
		["Status line", func() -> void: _status("Making a bow."), "Farm, Carpenter, Forge, ox carts"],
		["Warning line", func() -> void: _warn("Nobody builds meanwhile"), "Carpenter, sites, damage, Training Camp"],
		["Value row", func() -> void: _row("Boats on the water", "2"), "Storage, Farm, Boatyard"],
		["Yield line", func() -> void: _hb([_label("Yield"), _fill(), _pips(2), _label("a few mushrooms", "DimLabel")], 4), "the four camps"],
		["Queue row", func() -> void: _q_rows_click([[ProductionQueue.boat_icon(), "Small boat", {"wood": 2, "reed": 5}, 0, 0.0, true]]),
			"Boatyard, Training Camp"],
		["Needs line", func() -> void: _hb([_label("Needs"), _fill(), _cost({"reed": 6, "mud": 2, "wood": 2})]), "building sites, damage"],
	]
	for it: Array in items:
		var n := _label(it[0], "GoldLabel")
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(n)
		grid.add_child(_piece(it[1]))
		var u := _label(it[2], "DimLabel")
		u.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(u)
	return {"panels": [["Piece, how it looks, where it's used", grid]]}


func _big_icon(tex: Texture2D, name: String, scale := 4) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	var big := TextureRect.new()
	big.texture = tex
	big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	big.stretch_mode = TextureRect.STRETCH_SCALE
	big.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	big.custom_minimum_size = tex.get_size() * scale
	big.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(big)
	var small := _icon(tex)
	small.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(small)
	var l := _label(name, "DimLabel")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return v


func _i_icons() -> Dictionary:
	var game := HBoxContainer.new()
	game.add_theme_constant_override("separation", 14)
	for it: Array in [[load(ICON % "tools"), "tools"], [load(ICON % "mud"), "mud"], [load(ICON % "ore"), "ore today"],
			[ProductionQueue.boat_icon(), "small boat"]]:
		game.add_child(_big_icon(it[0], it[1]))
	var mine := HBoxContainer.new()
	mine.add_theme_constant_override("separation", 14)
	for it: Array in [[_pix(TORCH_LIT, TOGGLE_COLORS), "torch, lit"], [_pix(TORCH_OUT, TOGGLE_COLORS), "torch, out"],
			[_bog_ore(), "bog ore"], [_big_boat(), "big boat"]]:
		mine.add_child(_big_icon(it[0], it[1]))
	return {"panels": [["The game's", game], ["Mine, to draw for real", mine]]}


func _i_bugs() -> Dictionary:
	var a := _panel("Farm")
	_row("Field slots", "9 / 9", "fields")
	_status("Ploughing a new field.")
	var b := _panel("Farm")
	_row("Fields", "8 / 9", "fields")
	_status("Ploughing a new field.")
	var c := _panel("Boatyard")
	_note("Moored here: 2 small boat.")
	var d := _panel("Boatyard")
	_note("Moored here: 2 small boats.")
	var e := _panel("Ox Carriers")
	_fold("Ox Drivers", "1 / 1", [], false)
	var f := _panel("Ox Carriers")
	_fold("Ox drivers", "1 / 1", [], false)
	return {"panels": [["Now", a], ["Count it once ploughed?", b], ["Now", c], ["Plural (if the line stays)", d],
		["Now", e], ["Lower case (Reed Cutters too)", f]]}


## A warning you can click: red, a small arrow after it.
func _warn_link(text: String) -> HBoxContainer:
	var arrow := TextureRect.new()
	arrow.texture = _pix(GO_TO, {"#": P.XP})
	arrow.stretch_mode = TextureRect.STRETCH_KEEP
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return _hb([_label(text, "", P.XP), arrow, _fill()], 3)


func _i_warn_click() -> Dictionary:
	var a := _panel("Hut")
	_row("Building", "0 / 10", null, _btn("Prioritize"))
	_hb([_label("Needs"), _fill(), _cost({"reed": 6, "mud": 2, "wood": 2})])
	_hov(_warn_link("Nobody builds: carpenter"))
	var b := _panel("Carpenter", _toggle("torch", true))
	_seat("Nils", "Master")
	_seat("Vesna", "Apprentice")
	_icon_pick_left("Makes:", [["planks", false], ["bows", true], ["shields", false]])
	_warn("Nobody builds meanwhile")
	_status("Making a bow.")
	var c := _panel("Training Camp")
	_hov(_warn_link("No veteran spearman here"))
	_q_rows_click([[ZoneRing.spears_icon(), "Spearmen", {"wood": 2}, 2, 0.0, true]])
	return {"panels": [["Hover the warning", a], ["Click: the carpenter is selected", b],
		["Same here: selects the nearest veteran", c]]}


## The farm as decided: [panel, first name, fields row].
func _farm_new() -> Array:
	var p := _panel("Farm")
	_fold("Farmers", "2 / 3", ["Nils", "Ilse"], true)
	var names := (_last() as MarginContainer).get_child(0) as HFlowContainer
	var fields := _row("Fields", "9 / 9", "fields")
	_status("Ploughing a new field.")
	return [p, names.get_child(0), fields]


func _i_map() -> Dictionary:
	var fa := _farm_new()
	_hov(fa[2])
	var va: Array = _frame_view(MAP_CROP, fa[0])
	var ma := MapMarks.new()
	ma.polys = [PackedVector2Array(FIELD_A)]
	va[1].add_child(ma)
	va[1].move_child(ma, 1)
	var fb := _farm_new()
	_hov(fb[1])
	var vb: Array = _frame_view(MAP_CROP, fb[0])
	var mb := MapMarks.new()
	mb.rings = [[FARMER_AT, 9.0]]
	vb[1].add_child(mb)
	vb[1].move_child(mb, 1)
	return {"panels": [["Hover \"Fields\": its fields light up", va[0]], ["Hover a name: that farmer is ringed", vb[0]]]}


func _i_title() -> Dictionary:
	var a := _panel("Bog Pit", _toggle("torch", true))
	_fold("Diggers", "2 / 2", ["Bram", "Edda"], false)
	_icon_pick_left("Dig for:", [["mud", false], [_bog_ore(), true]])
	var head := _title.get_parent() as HBoxContainer
	_title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var loc := TextureRect.new()
	loc.texture = _pix(LOCATE, {"#": P.GOLD})
	loc.stretch_mode = TextureRect.STRETCH_KEEP
	loc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(loc)
	head.move_child(loc, 1)
	var f := _fill()
	head.add_child(f)
	head.move_child(f, 2)
	_hov(_title)
	return {"panels": [["Hover the title", a]]}


func _i_workplaces() -> Dictionary:
	var bar: Array = _frame_view(Rect2(560, 0, 400, 22), null)
	var count := Control.new()
	count.position = Vector2(632, 2)
	count.size = Vector2(46, 18)
	bar[1].add_child(count)
	_hov(count)
	var p := _panel("Workplaces")
	for r: Array in [["food", "Gatherers Hut", "2 / 2", true], ["wood", "Woodcamp", "2 / 2", true], ["fish", "Fishers Hut", "1 / 2", true],
			["grain", "Reedcamp", "0 / 2", false], ["mud", "Bog Pit", "2 / 2", true], ["stone", "Quarry", "1 / 2", true],
			["fields", "Farm", "2 / 3", true], ["planks", "Carpenter", "2 / 2", true], ["tools", "Forge", "2 / 2", true]]:
		var on: bool = r[3]
		_hb([_icon(r[0], not on), _label(r[1], "" if on else "DimLabel"), _fill(), _label(r[2], "GoldLabel" if on else "DimLabel"),
			_toggle("torch", on)], 4)
	_row("Helpers", "4")
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 2)
	wrap.add_child(bar[0])
	var under := HBoxContainer.new()
	var sp := Control.new()
	sp.custom_minimum_size.x = 632 - 560 - 20
	under.add_child(sp)
	under.add_child(p)
	wrap.add_child(under)
	return {"panels": [["Click the villager count in the top bar", wrap]]}


func _i_fold_memory() -> Dictionary:
	var a := _panel("Hut")
	_hov(_fold("Residents", "6 / 6", ["Lom", "Brit", "Tobin", "Arn", "Ulf", "Runa"], true))
	var b := _panel("Hut")
	_fold("Residents", "4 / 6", ["Odo", "Tilda", "Bram", "Edda"], true)
	var c := _panel("Gatherers Hut", _toggle("torch", true))
	_fold("Gatherers", "2 / 2", ["Odo", "Tilda"], false)
	_hb([_label("Yield"), _fill(), _pips(2), _label("a few mushrooms", "DimLabel")], 4)
	return {"panels": [["Open the residents once", a], ["The next hut opens that way too", b], ["Crews remember their own", c]]}


## The carpenter at the screen's foot: [stage, picks]. `keep`: the
## warning's line is kept, empty, when there is no warning.
func _carp_stage(pick: int, warn: bool, keep: bool) -> Array:
	var p := _panel("Carpenter", _toggle("torch", true))
	_seat("Nils", "Master")
	_seat("Vesna", "Apprentice")
	var picks := _icon_pick_left("Makes:", [["planks", pick == 0], ["bows", pick == 1], ["shields", pick == 2]])
	if warn or keep:
		var l := _warn("Nobody builds meanwhile")
		if not warn:
			l.modulate.a = 0.0
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(W + 6, 112)
	stage.add_child(p)
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_left = 0
	p.offset_right = W
	p.offset_top = 0
	p.offset_bottom = 0
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	return [stage, picks]


func _i_steady() -> Dictionary:
	var n1 := _carp_stage(0, false, false)
	var n2 := _carp_stage(1, true, false)
	var s1 := _carp_stage(0, false, true)
	var s2 := _carp_stage(1, true, true)
	var after := func(vp: SubViewport) -> void:
		for pair: Array in [[n1, n2], [s1, s2]]:
			var y := (pair[0][1][1] as Control).get_global_rect().get_center().y
			for st: Array in pair:
				var bx := (st[1][1] as Control).get_global_rect()
				var cur := TextureRect.new()
				cur.texture = _cursor()
				cur.position = Vector2(bx.get_center().x - 1.0, y).floor()
				vp.add_child(cur)
	return {"panels": [["Now: you click Bows", n1[0]], ["the warning comes: Bows jumps away", n2[0]],
		["Steady: the line is kept", s1[0]], ["the warning comes: nothing moves", s2[0]]], "after": after}


func _camp(title: String, crew: String, n: int, words: String) -> PanelContainer:
	var p := _panel(title, _toggle("torch", true))
	_fold(crew, "2 / 2", [], false)
	_hb([_label("Yield"), _fill(), _pips(n), _label(words, "DimLabel")], 4)
	return p


func _i_yields() -> Dictionary:
	return {"panels": [["Gatherers, today's words", _camp("Gatherers Hut", "Gatherers", 2, "a few mushrooms")],
		["Woodcamp: trees in reach", _camp("Woodcamp", "Woodcutters", 3, "thick woods")],
		["Fishers: water in reach", _camp("Fishers Hut", "Fishers", 2, "some fish")],
		["Reedcamp: reed in reach", _camp("Reedcamp", "Reed cutters", 1, "thin reed")]]}


## "2/6 [reed]": come of needed; dim while none, green once all there.
func _needs(have: Dictionary, need: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	for r: String in need:
		var h := int(have.get(r, 0))
		var n := int(need[r])
		row.add_child(_label("%d/%d" % [h, n], "GoldLabel" if h > 0 else "DimLabel", P.HP if h >= n else Color(0, 0, 0, 0)))
		row.add_child(_icon({"reed": "grain"}.get(r, r)))
		var g := Control.new()
		g.custom_minimum_size.x = 4
		row.add_child(g)
	return row


func _site_state(have: Dictionary, done: String) -> PanelContainer:
	var p := _panel("Hut")
	_row("Building", done, null, _btn("Prioritize"))
	_hb([_label("Needs"), _fill(), _needs(have, {"reed": 6, "mud": 2, "wood": 2})])
	return p


func _i_site_fill() -> Dictionary:
	var a := _panel("Hut")
	_row("Building", "0 / 10", null, _btn("Prioritize"))
	_hb([_label("Needs"), _fill(), _cost({"reed": 6, "mud": 2, "wood": 2})])
	return {"panels": [["As decided", a], ["Nothing here yet", _site_state({}, "0 / 10")],
		["Filling up", _site_state({"reed": 4, "mud": 2, "wood": 1}, "2 / 10")], ["All here", _site_state({"reed": 6, "mud": 2, "wood": 2}, "6 / 10")]]}


func _i_blockers() -> Dictionary:
	var kinds := [
		[ZoneRing.spears_icon(), "Spearmen", {"wood": 2}, 2, 0.0, true],
		[ZoneRing.shield_icon(), "Shield-bearers", {"shields": 1}, 0, 0.0, false],
		[ZoneRing.axe_icon(), "Axemen", {"battle_axes": 1}, 0, 0.0, true],
		[ZoneRing.bow_icon(), "Archers", {"bows": 1}, 0, 0.0, true],
	]
	var a := _panel("Training Camp")
	_warn("No veteran spearman here")
	_q_rows_click(kinds)
	var b := _panel("Training Camp")
	_q_rows_click(kinds)
	var card := (_cur.get_child(0) as HBoxContainer).get_child(0) as Control
	var al := Alert.new()
	al.position = Vector2(card.custom_minimum_size.x - 6, 0)
	card.add_child(al)
	_m(al, 1, -1)
	return {"panels": [["As decided", a], ["The mark on the card", b]], "tips": [[1, ["No veteran spearman here"]]]}
