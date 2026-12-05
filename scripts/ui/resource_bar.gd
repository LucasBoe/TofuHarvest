class_name ResourceBar
extends PanelContainer
## Top HUD bar: one icon + amount per settlement resource (WorldEconomy.START,
## in that order), then population. Follows WorldEconomy.changed; amounts
## flash on change. Beside each amount its net change per in-game day, in
## brackets: production minus running consumption (WorldEconomy.flowed - not
## building costs), averaged over the last day; only while not zero (hover:
## details).
## Anything else in the stock (intermediate goods like planks) is not shown.

const ICON_DIR := "res://sprites/icons/icon_%s.png"
## Resources whose icon file has a different name.
const ICON_FILE := {"reed": "grain"}
const ICON_SIZE := 24 # 12 px icons at 2x
const FLASH_TIME := 0.6
## Production / consumption are averaged over this many in-game days...
const FLOW_WINDOW := 1.0
## ...and over at least this much (a fresh start doesn't extrapolate the
## first delivery to a whole day).
const FLOW_MIN_SPAN := 0.25
## Real milliseconds between updates of the rates.
const FLOW_REFRESH_MS := 250

var economy: WorldEconomy
## The game clock the rates go by (set by Main; without it they stand still).
var clock: DayNightCycle
## Who works where, for the population tooltip: returns rows [place, job
## title, [names]] (WorldVillagers.roster; set by Main).
var roster: Callable
var _row: HBoxContainer
var _right: HBoxContainer
## resource -> {label, tween, box; resources also: net (label), flows:
## [[game day, delta], ...] within FLOW_WINDOW, since: game day of the reset}
var _entries := {}
## In-game days passed (the clock's time of day, accumulated).
var _days := 0.0
var _last_tod := -1.0
var _next_refresh := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme_type_variation = "HudBar"
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 14)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_right = HBoxContainer.new()
	_right.alignment = BoxContainer.ALIGNMENT_END
	_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_right)


## Puts a control at the right end of the bar (resources stay centred).
func add_right(c: Control) -> void:
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_right.add_child(c)


func setup(p_economy: WorldEconomy) -> void:
	economy = p_economy
	for r: String in WorldEconomy.START:
		_entries[r] = _add_entry(r)
		_add_flows(_entries[r])
		_on_changed(r, economy.amount(r), 0)
	economy.changed.connect(_on_changed)
	economy.flowed.connect(_on_flowed)
	_update_flows()


func _process(_delta: float) -> void:
	if clock:
		# (A jump of the clock - set by hand - is not time passing.)
		var d := fposmod(clock.time_of_day - _last_tod, 1.0)
		if _last_tod >= 0.0 and d < 0.5:
			_days += d
		_last_tod = clock.time_of_day
	if Time.get_ticks_msec() >= _next_refresh:
		_next_refresh = Time.get_ticks_msec() + FLOW_REFRESH_MS
		_update_flows()
		_update_population_tip()


func _on_changed(resource: String, amount: int, delta: int) -> void:
	var e: Dictionary = _entries.get(resource, {})
	if e.is_empty():
		return
	(e.label as Label).text = str(amount)
	if delta != 0:
		_flash(e, delta)
	else:
		# Set anew (the start, WorldEconomy.reset): no history.
		e.flows.clear()
		e.since = _days


func _on_flowed(resource: String, delta: int) -> void:
	var e: Dictionary = _entries.get(resource, {})
	if not e.is_empty():
		e.flows.append([_days, delta])


## Per in-game day of each resource: production (deliveries) and running
## consumption (what workshops take in), and the net of the two.
func _update_flows() -> void:
	for r: String in WorldEconomy.START:
		var e: Dictionary = _entries.get(r, {})
		if e.is_empty():
			continue
		var flows: Array = e.flows
		while not flows.is_empty() and float(flows[0][0]) < _days - FLOW_WINDOW:
			flows.pop_front()
		var made := 0
		var used := 0
		for f: Array in flows:
			if int(f[1]) > 0:
				made += int(f[1])
			else:
				used -= int(f[1])
		var span := clampf(_days - float(e.since), FLOW_MIN_SPAN, FLOW_WINDOW)
		var per_made := roundi(made / span)
		var per_used := roundi(used / span)
		var net := per_made - per_used
		var net_l: Label = e.net
		net_l.text = "(%s%d)" % ["+" if net > 0 else "", net]
		net_l.visible = net != 0
		net_l.add_theme_color_override("font_color", UIPalette.HP if net > 0 else UIPalette.XP)
		(e.box as Control).tooltip_text = "%s: %d\nProduced: %d per day\nUsed: %d per day\nNet: %s%d per day\n(average over the last day, not counting building)" % [
			r.capitalize(), economy.amount(r), per_made, per_used, "+" if net > 0 else "", net]


## Population as "villagers/beds" after the resources (red when no bed is free).
func set_population(count: int, beds: int) -> void:
	if not _entries.has("population"):
		var sep := VSeparator.new()
		_row.add_child(sep)
		_entries["population"] = _add_entry("population", "villagers")
		_entries["population"].count = count
	var e: Dictionary = _entries["population"]
	var label: Label = e.label
	label.text = "%d/%d" % [count, beds]
	e.beds = beds
	e.base = UIPalette.XP if count >= beds else UIPalette.TEXT
	label.add_theme_color_override("font_color", e.base)
	if count != e.count:
		_flash(e, count - e.count)
		e.count = count
	_update_population_tip()


## Population tooltip: villagers and beds, then who works where - one line
## per workplace: "Woodcamp (Woodcutters): Per, Corin".
func _update_population_tip() -> void:
	var e: Dictionary = _entries.get("population", {})
	if e.is_empty():
		return
	var text := "Population: %d villagers, %d beds" % [e.count, e.get("beds", 0)]
	if roster.is_valid():
		var rows: Array = roster.call()
		if not rows.is_empty():
			text += "\n"
		for row: Array in rows:
			var names: Array = row[2]
			text += "\n%s (%s%s): %s" % [row[0], row[1], "s" if names.size() > 1 else "", ", ".join(names)]
	var box: Control = e.box
	if box.tooltip_text != text:
		box.tooltip_text = text


func _add_entry(resource: String, icon_name := "") -> Dictionary:
	# [icon in a tight slot] amount
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.tooltip_text = resource.capitalize()
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	var h := PanelContainer.new()
	h.theme_type_variation = "IconSlot"
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(h)
	if icon_name == "":
		icon_name = ICON_FILE.get(resource, resource)
	var path := ICON_DIR % icon_name
	if ResourceLoader.exists(path):
		var icon := TextureRect.new()
		icon.texture = load(path)
		icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		h.add_child(icon)
	else:
		var tag := Label.new()
		tag.text = resource.substr(0, 2).to_upper()
		tag.theme_type_variation = "DimLabel"
		h.add_child(tag)
	var label := Label.new()
	box.add_child(label)
	label.custom_minimum_size.x = _text_width(label, "000")
	_row.add_child(box)
	return {"label": label, "tween": null, "box": box}


## The net change label right after a resource's amount: "68 (+12)" (per
## day). The room for "000 (+00)" (so the bar doesn't shift as the numbers
## change) trails after both.
func _add_flows(e: Dictionary) -> void:
	var amount: Label = e.label
	var vals := HBoxContainer.new()
	vals.add_theme_constant_override("separation", 4)
	vals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(e.box as HBoxContainer).add_child(vals)
	amount.get_parent().remove_child(amount)
	vals.add_child(amount)
	var l := Label.new()
	vals.add_child(l)
	vals.custom_minimum_size.x = amount.custom_minimum_size.x + 4 + _text_width(l, "(+00)")
	amount.custom_minimum_size.x = 0
	e.net = l
	e.flows = []
	e.since = _days


## Width of `text` in `label`'s font (it must be in the tree, for the theme).
static func _text_width(label: Label, text: String) -> float:
	return label.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		label.get_theme_font_size("font_size")).x


func _flash(e: Dictionary, delta: int) -> void:
	var label: Label = e.label
	var hit: Color = UIPalette.HP if delta > 0 else UIPalette.XP
	if e.tween:
		(e.tween as Tween).kill()
	var t := label.create_tween().set_ignore_time_scale(true)
	label.add_theme_color_override("font_color", hit)
	t.tween_interval(FLASH_TIME * 0.4)
	t.tween_method(func(c: Color) -> void: label.add_theme_color_override("font_color", c),
		hit, e.get("base", UIPalette.TEXT), FLASH_TIME * 0.6)
	e.tween = t
