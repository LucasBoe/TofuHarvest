class_name ResourceBar
extends PanelContainer
## Top HUD bar: one icon + amount per settlement resource (Economy.START,
## in that order), then population. Follows Economy.changed; amounts
## flash on change. Beside each amount its net change per in-game day, in
## brackets: production minus running consumption averaged over the last day.
## The tooltip lists daily production and upkeep by activity, then net.
## With many goods on show the bar closes up to stay on the screen (_fit).
## Anything else in the stock (intermediate goods like planks) is not shown.
## Beside the population a people strip: first the helpers (a bare-headed
## figure: free villagers who fetch what the builders need), then per craft
## (Buildings.CRAFTS) a little figure in the clan's tunic and the craft's
## hat, its masters and "+n" apprentices - a 0 in red while a workplace of
## that craft stands without a master. Who they all are: WorkplacesPanel.

const ICON_DIR := "res://sprites/icons/icon_%s.png"
## Resources whose icon file has a different name.
const ICON_FILE := {"reed": "grain"}
const ICON_SIZE := 12
const FLASH_TIME := 0.6
## Production / consumption are averaged over this many in-game days...
const FLOW_WINDOW := 1.0
## ...and over at least this much: a whole day, so over the first one the
## rates are what came in so far - work happens by day only, and a part of a
## day's deliveries spread over less than a day read up to 2-4x too high.
const FLOW_MIN_SPAN := 1.0
## Rates of wear (Economy.wear_rates) under this many a day count as none.
const WORN_MIN := 0.01
## Real milliseconds between updates of the rates.
const FLOW_REFRESH_MS := 250
## The people strip's figure (a craft's specialist from the chest up,
## turned a little to the right as on the map): a head over FIGURE_BODY,
## bare (this) or in the craft's hat (FIGURE_HATS). k ink, H hair, S skin,
## t tunic, T its lit top; the hats' colours in FIGURE_HAT_COLORS.
const FIGURE := [
	"...kkk...",
	"..kHHHk..",
	"..kSSSk..",
	"..kSSSk..",
	"..kkSkk..",
]
## The heads in the crafts' hats (craft -> rows, as FIGURE's): the
## carpenter's felt cap, brim forward; the boatwright's knit cap, its tip
## falling back; the mason's leather cap, its flap down the back.
const FIGURE_HATS := {
	"carpenter": [
		"...kkk...",
		"..kFEFk..",
		".kffffffk",
		".kHSSSk..",
		".kHSSSk..",
		"..kkSkk..",
	],
	"boatwright": [
		"...kkk...",
		"..kKYKk..",
		".kKKKKKk.",
		"kqkqqqk..",
		"kqkSSSk..",
		".kkSSSk..",
		"..kkSkk..",
	],
	"mason": [
		"...kkk...",
		"..kPQPk..",
		".kpPPPPk.",
		".kpSSSk..",
		".kpSSSk..",
		".kpkSkk..",
	],
	"charburner": [
		"...kkk...",
		"..kNMNk..",
		".knnnnGGk",
		".kHSSSk..",
		".kHSSSk..",
		"..kkSkk..",
	],
	"ropemaker": [
		"...kkk...",
		"..kUVUk..",
		".kUUUUk..",
		"kukuSSk..",
		"kukSSSk..",
		".kkkSkk..",
	],
	"healer": [
		"...kkk...",
		"..kWZWk..",
		".kWWWWWk.",
		".kwWSSk..",
		".kwWSSk..",
		".kwWWWk..",
	],
	"smith": [
		"...kkk...",
		"..kGJGk..",
		"..kGGGk..",
		"..kSSSk..",
		"..kSSSk..",
		"..kkSkk..",
	],
}
## The figure's chest, under the head (FIGURE, FIGURE_HATS).
const FIGURE_BODY := [
	".kTTTTTk.",
	".ktttttk.",
	".ktttttk.",
	".ktttttk.",
	".kkkkkkk.",
]
## The figure's hair and skin; the tunic is the clan's (Villagers.CLAN_TUNIC).
const FIGURE_HAIR := Color("5a3b26")
const FIGURE_SKIN := Color("e0b088")
## The hats' cloth and leather, light and shade, as on the map's
## specialists (Villagers.CRAFT_SHEET): green felt, mustard knit, leather.
const FIGURE_HAT_COLORS := {
	"F": Color8(64, 92, 58), "f": Color8(40, 62, 38), "E": Color8(88, 120, 78),
	"K": Color8(178, 128, 36), "q": Color8(124, 84, 24), "Y": Color8(212, 164, 64),
	"P": Color8(120, 84, 52), "p": Color8(84, 58, 36), "Q": Color8(152, 110, 70),
	"G": Color8(74, 70, 70), "J": Color8(104, 100, 98),
	"W": Color8(138, 122, 98), "w": Color8(108, 94, 76), "Z": Color8(162, 146, 118),
	"U": Color8(63, 127, 134), "u": Color8(44, 90, 102), "V": Color8(98, 168, 166),
	"N": Color8(150, 62, 38), "n": Color8(150, 62, 38), "M": Color8(190, 92, 52),
}

## Native tooltips are plain text; the bar's entries supply a compact rich
## label: BBCode, with {name} for an icon (ICON_DIR; {} an empty one, so rows
## line up) and {@craft} for a craft's figure ({@}: a helper's).
class TooltipEntry extends HBoxContainer:
	var bar: ResourceBar

	func _make_custom_tooltip(for_text: String) -> Object:
		var label := RichTextLabel.new()
		label.bbcode_enabled = true
		label.fit_content = true
		label.scroll_active = false
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.custom_minimum_size.x = 90
		label.add_theme_font_override("normal_font", get_theme_font("font", "TooltipLabel"))
		label.add_theme_font_size_override("normal_font_size", get_theme_font_size("font_size", "TooltipLabel"))
		label.add_theme_color_override("default_color", UIPalette.TEXT)
		var at := 0
		for m in _icon_mark().search_all(for_text):
			label.append_text(for_text.substr(at, m.get_start() - at))
			label.add_image(bar.picture(m.get_string(1)), 0, 0, Color.WHITE, INLINE_ALIGNMENT_CENTER)
			label.append_text(" ")
			at = m.get_end()
		label.append_text(for_text.substr(at))
		return label # (the engine frames it: TooltipPanel)


	static func _icon_mark() -> RegEx:
		return RegEx.create_from_string("\\{(@?\\w*)\\}")


## The villager count or the people strip clicked (`at`: people_rect) - the
## people panel stays open below it (WorkplacesPanel, which opens as the
## mouse rests there).
signal population_pressed(at: Rect2)

var economy: Economy
## The game clock the rates go by (set by Main; without it they stand still).
var clock: DayNightCycle
## What goes on with a good now, for its tooltip: (res) -> [[text, kind
## ("info", "warn", "bad"), icon], ...] (Villagers.shortage_notes: wood kept for
## building, torches out, hunger; set by Main). Unset: none.
var notes: Callable
## What running out of a good does, [icon, words] (the tooltip says it while
## the good is low or gone; the user, 2026-12-15). Goods not listed: OUT_OTHER.
const OUT := {
	"food": ["heart", "all lose health"],
	"wood": ["charcoal", "the fire burns down"],
	"tools": ["tools", "work at half speed"],
	"ore": ["tools", "no new tools"],
	"turf": ["tools", "the forge goes cold"],
	"coal": ["battle_axes", "no new battle-axes"],
	"rope": ["big_boat", "no new big boats"],
	"nets": ["big_boat", "no new small boats"],
	"bows": ["bows", "no new archers"],
	"shields": ["shields", "no new shield-bearers"],
	"battle_axes": ["battle_axes", "no new axemen"],
}
const OUT_OTHER := ["planks", "building waits"]
## The tooltips' icons for what is no workplace (those: WorkplacesPanel.PRODUCT).
const ACTIVITY_ICON := {
	"Meals": "bread", "Torches": "torch_lit", "Fire": "charcoal", "Boatbuilding": "big_boat",
	"Building": "planks", "Clearing sites": "trees", "Clan Hall": "villagers",
	"Bows": "bows", "Shields": "shields", Economy.SAWN: "planks",
}
## How the bar fits the view (_fit): every good with room for its longest
## numbers; closer together, no spare room; the daily rates left out too
## (the tooltips have them).
enum Room { FULL, TIGHT, NO_RATES }
const ROW_GAP := [7, 5, 5]
## Pixels to spare before the bar takes a roomier step again (no flicker).
const FIT_SPARE := 16.0
## The specialists for the people strip: returns craft id -> {masters,
## apprentices, empty, names} (Villagers.craft_counts; set by Main). Unset:
## no strip.
var crafts: Callable
## The helpers' names for the people strip (Villagers.helper_names; set by
## Main). Unset: no helpers figure.
var helpers: Callable
## The people strip once built: {box, shown: the counts it shows, per craft
## id: [masters Label, apprentices Label]}.
var _strip := {}
## Figure textures per craft (_figure).
var _figures := {}
## The step the bar is at (Room).
var _room := Room.FULL
## Tooltip icons by name (_tip_image), and activity -> icon (_activity_icon).
var _tip_images := {}
static var _place_icons := {}
var _row: HBoxContainer
var _right: HBoxContainer
## resource -> {label, tween, box; resources also: net (label), flows:
## [[game day, delta, activity, construction], ...] within FLOW_WINDOW,
## since: game day of the reset, producers}
var _entries := {}
## What each economy shown so far has made and used: economy -> {resource ->
## {flows, since}} (show_economy: each settlement keeps its own history).
var _books := {}
var _name: Label
## In-game days passed (the clock's time of day, accumulated).
var _days := 0.0
var _last_tod := -1.0
var _next_refresh := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme_type_variation = "HudBar"
	# The resources centred in the room the right end leaves them.
	var split := HBoxContainer.new()
	split.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(split)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 7)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name = Label.new()
	_name.theme_type_variation = "GoldLabel"
	_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_name.visible = false
	split.add_child(_name)
	split.add_child(_row)
	_right = HBoxContainer.new()
	_right.alignment = BoxContainer.ALIGNMENT_END
	_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	split.add_child(_right)


## Puts a control at the right end of the bar (resources stay centred).
func add_right(c: Control) -> void:
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_right.add_child(c)


func setup(p_economy: Economy) -> void:
	economy = p_economy
	for r: String in Economy.START:
		var entry := _add_entry(r)
		_entries[r] = entry
		_add_flows(entry)
		entry.producers = Villagers.resource_producers(r)
	show_economy(economy)


## Shows settlement stock `e` from now on, its place called `place` ("": no
## name - there is only one).
func show_economy(e: Economy, place := "") -> void:
	economy = e
	_name.text = place
	_name.visible = place != ""
	if not _books.has(e):
		var book := {}
		for r: String in Economy.START:
			book[r] = {"flows": [], "since": _days}
		_books[e] = book
		e.changed.connect(_on_changed.bind(e))
		e.flowed.connect(_on_flowed.bind(e))
		e.goods_changed.connect(_show_goods)
	for r: String in Economy.START:
		var entry: Dictionary = _entries[r]
		entry.flows = _books[e][r].flows
		entry.since = _books[e][r].since
		entry.day_use = 0.0
		var tween: Tween = entry.get("tween")
		if tween:
			tween.kill()
		(entry.label as Label).text = str(e.amount(r))
		entry.erase("base")
		_tint(entry, _level(r, e.amount(r), 0.0))
	if _entries.has("population"):
		_entries.population.erase("count") # (no flash: other people)
	_show_goods()
	_update_flows()


## Each good's entry only while the bar shows it (Economy.shown: left out
## of a map, or not had yet - bog ore once the first is dug).
func _show_goods() -> void:
	for r: String in Economy.START:
		var e: Dictionary = _entries.get(r, {})
		if not e.is_empty():
			(e.box as Control).visible = economy.shown(r)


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
		_update_crafts()


func _on_changed(resource: String, amount: int, delta: int, whose: Economy) -> void:
	var book: Dictionary = _books[whose].get(resource, {})
	if book.is_empty():
		return
	if delta == 0:
		# Set anew (the start, Economy.reset): no history.
		(book.flows as Array).clear()
		book.since = _days
	if whose != economy:
		return
	var e: Dictionary = _entries[resource]
	e.since = book.since
	(e.label as Label).text = str(amount)
	# Low or none left (_level): amber or red at once; a flash fades back
	# to it.
	_tint(e, _level(resource, amount, float(e.get("day_use", 0.0))))
	if delta != 0:
		_flash(e, delta)


func _on_flowed(resource: String, delta: int, activity: String, construction: bool, whose: Economy) -> void:
	var e: Dictionary = _books[whose].get(resource, {})
	# (Goods put in with no activity named - a dev spawn, a gift - are
	# neither production nor upkeep: left out of the rates.)
	if not e.is_empty() and delta != 0 and not activity.is_empty():
		e.flows.append([_days, delta, activity, construction])


## Per in-game day of each resource: production (deliveries) and running
## consumption (what workshops take in), and the net of the two.
func _update_flows() -> void:
	for r: String in Economy.START:
		var e: Dictionary = _entries.get(r, {})
		if e.is_empty():
			continue
		var flows: Array = e.flows
		while not flows.is_empty() and float(flows[0][0]) < _days - FLOW_WINDOW:
			flows.pop_front()
		var made := 0
		var used := 0
		var producers := {}
		var consumers := {}
		for f: Array in flows:
			var delta: int = f[1]
			var activity: String = f[2]
			if f[3]:
				continue # Building costs are separate from operating rates.
			elif delta > 0:
				made += delta
				producers[activity] = int(producers.get(activity, 0)) + delta
			else:
				used -= delta
				consumers[activity] = int(consumers.get(activity, 0)) - delta
		var span := clampf(_days - float(e.since), FLOW_MIN_SPAN, FLOW_WINDOW)
		# Worn away bit by bit (Economy.wear_rates: tools): each activity's
		# share per day, in place of the few whole units taken.
		var worn := {}
		var rates: Variant = economy.wear_rates.get(r)
		if rates is Callable and (rates as Callable).is_valid():
			worn = (rates as Callable).call()
			used -= int(consumers.get(Economy.WORN, 0))
			consumers.erase(Economy.WORN)
		var worn_total := 0.0
		for a: String in worn:
			worn_total += float(worn[a])
		var per_made := roundi(made / span)
		var per_used := roundi(used / span + worn_total)
		var net := per_made - per_used
		# (Worn bit by bit: the net per day, rounded down - "-" while under one.)
		var net_f := (made - used) / span - worn_total
		var net_l: Label = e.net
		if worn.is_empty():
			net_l.text = "(%s%d)" % ["+" if net > 0 else "", net]
			e.has_net = net != 0
			net_l.add_theme_color_override("font_color", UIPalette.HP if net > 0 else UIPalette.XP)
		else:
			net_l.text = "(%s)" % _rounded_down(net_f)
			e.has_net = absf(net_f) >= WORN_MIN
			net_l.add_theme_color_override("font_color", UIPalette.HP if net_f > 0.0 else UIPalette.XP)
		e.day_use = used / span + worn_total
		var lvl := _level(r, economy.amount(r), float(e.day_use))
		var tween: Tween = e.get("tween")
		if tween == null or not tween.is_running():
			_tint(e, lvl)
		var rows := _activity_lines(producers, span, UIPalette.HP, "+")
		rows += _activity_lines(consumers, span, UIPalette.XP, "-")
		var by_most: Array = worn.keys()
		by_most.sort_custom(func(x: String, y: String) -> bool: return float(worn[x]) > float(worn[y]))
		for a: String in by_most:
			if float(worn[a]) >= WORN_MIN:
				rows += "\n{%s}%s %s" % [_activity_icon(a), a, _colored(_rounded_down(-float(worn[a])), UIPalette.XP)]
		var tip := "{%s}%s: %d" % [ICON_FILE.get(r, r), GoodTip.title(r), economy.amount(r)]
		if producers.is_empty() and GoodTip.source(r) != "": # (else the rows say it)
			tip += "\n" + _colored(GoodTip.source(r), UIPalette.TEXT_DIM)
		if rows != "":
			var net_text := _rounded_down(net_f) if not worn.is_empty() else "%s%d" % ["+" if net > 0 else "", net]
			var way := net_f if not worn.is_empty() else float(net)
			var net_color := UIPalette.TEXT_DIM if absf(way) < WORN_MIN else (UIPalette.HP if way > 0.0 else UIPalette.XP)
			tip += rows + "\n" + _colored("____________", UIPalette.TEXT_DIM)
			tip += "\nPer day: " + _colored(net_text, net_color)
		# What goes on now (wood kept for building, torches out, hunger),
		# and while low or gone what running out does.
		var now: Array = notes.call(r) if notes.is_valid() else []
		for n: Array in now:
			tip += "\n{%s}" % n[2] + _colored(String(n[0]), {"info": UIPalette.TEXT_DIM, "warn": UIPalette.GOLD}.get(n[1], UIPalette.XP))
		var bad := now.any(func(n: Array) -> bool: return n[1] == "bad")
		_alarm(e, bad)
		var out: Array = OUT.get(r, OUT_OTHER)
		if lvl == 1:
			tip += "\n{%s}" % out[0] + _colored("At 0: " + String(out[1]), UIPalette.GOLD)
		elif lvl == 2 and not (bad and r == "food"): # (hunger's note says it already)
			var words: String = out[1]
			tip += "\n{%s}" % out[0] + _colored(words[0].to_upper() + words.substr(1), UIPalette.XP)
		var box: Control = e.box
		if box.tooltip_text != tip:
			box.tooltip_text = tip
	_fit()


## The widest step (Room) at which the bar fits the view: with every good on
## show it would push the speed buttons off the screen.
func _fit() -> void:
	var wide := get_viewport_rect().size.x
	var rest := get_combined_minimum_size().x - _goods_width(_room, true)
	var step := Room.NO_RATES
	for s: int in [Room.FULL, Room.TIGHT]:
		if rest + _goods_width(s) + (FIT_SPARE if s < _room else 0.0) <= wide:
			step = s as Room
			break
	_room = step
	_row.add_theme_constant_override("separation", ROW_GAP[step])
	for r: String in Economy.START:
		var e: Dictionary = _entries.get(r, {})
		if not e.is_empty():
			(e.net as Label).visible = step != Room.NO_RATES and bool(e.get("has_net", false))
			(e.net as Label).get_parent().custom_minimum_size.x = e.width if step == Room.FULL else 0.0


## How wide the goods' numbers and the gaps are at `step` (Room), as things
## stand (worked out, not tried on the bar: it is asked several times a
## second); `on_bar`: with just the rates it shows this moment.
func _goods_width(step: Room, on_bar := false) -> float:
	var sum := 0.0
	var shown := 0
	for c in _row.get_children():
		shown += int((c as Control).visible)
	for r: String in Economy.START:
		var e: Dictionary = _entries.get(r, {})
		if e.is_empty() or not (e.box as Control).visible:
			continue
		var w := (e.label as Label).get_minimum_size().x
		var rate: bool = (e.net as Label).visible if on_bar else step != Room.NO_RATES and bool(e.get("has_net", false))
		if rate:
			w += 2.0 + (e.net as Label).get_minimum_size().x
		sum += maxf(w, e.width) if step == Room.FULL else w
	return sum + ROW_GAP[step] * maxi(shown - 1, 0)


## The icon for activity or workplace `what` in a tooltip ("": none).
static func _activity_icon(what: String) -> String:
	if _place_icons.is_empty():
		for id: String in WorkplacesPanel.PRODUCT:
			_place_icons[Buildings.building_name(id)] = WorkplacesPanel.PRODUCT[id]
		for id: String in Buildings.UPGRADES: # (an upgraded one goes by its own name)
			if WorkplacesPanel.PRODUCT.has(id):
				_place_icons[String(Buildings.UPGRADES[id].name)] = WorkplacesPanel.PRODUCT[id]
		_place_icons.merge(ACTIVITY_ICON, true)
	return _place_icons.get(what, "")


## The picture for a tooltip's {mark} (TooltipEntry; the people panel's rows).
func picture(mark: String) -> Texture2D:
	if not _tip_images.has(mark):
		var tex: Texture2D = null
		if mark.begins_with("@"): # (as wide as the icons, so the rows line up)
			var fig := _figure(mark.substr(1)).get_image()
			var img := Image.create_empty(ICON_SIZE, fig.get_height(), false, Image.FORMAT_RGBA8)
			img.blit_rect(fig, Rect2i(Vector2i.ZERO, fig.get_size()), Vector2i((ICON_SIZE - fig.get_width()) / 2, 0))
			tex = ImageTexture.create_from_image(img)
		elif mark != "":
			tex = UIPalette.icon(ICON_DIR % mark, ICON_SIZE)
		if tex == null:
			tex = ImageTexture.create_from_image(Image.create_empty(ICON_SIZE, ICON_SIZE, false, Image.FORMAT_RGBA8))
		_tip_images[mark] = tex
	return _tip_images[mark]


## A small red "!" blinking after the good while something bad goes on with
## it (a "bad" note: hunger, torches out - the user, 2026-12-21: hunger
## needs hints).
func _alarm(e: Dictionary, on: bool) -> void:
	var mark: Label = e.get("alarm")
	if mark == null:
		if not on:
			return
		mark = Label.new()
		mark.text = "!"
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.add_theme_color_override("font_color", UIPalette.XP)
		var box: Control = e.box
		box.add_child(mark)
		box.move_child(mark, 1) # (right after the icon, before the amount)
		var blink := mark.create_tween().set_loops().set_ignore_time_scale(true)
		blink.tween_interval(0.6)
		blink.tween_property(mark, "modulate:a", 0.0, 0.1)
		blink.tween_interval(0.3)
		blink.tween_property(mark, "modulate:a", 1.0, 0.1)
		e.alarm = mark
	mark.visible = on


## How short good `r` is: 0 enough, 1 low (under a day's use left - tools:
## ToolWear.LOW), 2 none left. A good nothing uses up (no use a day, not
## food or wood) is never short.
static func _level(r: String, have: int, day_use: float) -> int:
	if r == ToolWear.RES:
		return 2 if have <= 0 else (1 if have <= ToolWear.LOW else 0)
	if day_use < 0.5 and r != "food" and r != "wood":
		return 0
	if have <= 0:
		return 2
	return 1 if float(have) < maxf(day_use, 1.0) else 0


## The amount's colour for shortness `lvl` (_level): as usual, amber, red.
func _tint(e: Dictionary, lvl: int) -> void:
	var c: Color = [UIPalette.TEXT, UIPalette.GOLD, UIPalette.XP][lvl]
	if e.get("base", UIPalette.TEXT) == c and e.has("base"):
		return
	e.base = c
	(e.label as Label).add_theme_color_override("font_color", c)


## A daily rate of something worn bit by bit (Economy.wear_rates), whole
## units rounded down (toward 0): "-1" for -1.7; under one a plain "-" (or
## "+"); "0" for none.
static func _rounded_down(v: float) -> String:
	if absf(v) < WORN_MIN:
		return "0"
	var k := int(absf(v))
	return ("+" if v > 0.0 else "-") + (str(k) if k > 0 else "")


static func _colored(text: String, color: Color) -> String:
	return "[color=#%s]%s[/color]" % [color.to_html(false), text]


## Compact activity rows; values are daily rates, matching the HUD net.
## Rows that come to 0 a day are left out (nothing to tell).
static func _activity_lines(activities: Dictionary, span := 0.0, color := UIPalette.TEXT, sign := "") -> String:
	var text := ""
	for activity: String in activities:
		var units: int = activities[activity]
		var per := roundi(units / span) if span > 0.0 else units
		if per == 0:
			continue
		var amount := "%s%d" % [sign if units > 0 else "", per]
		text += "\n{%s}%s %s" % [_activity_icon(activity), activity, _colored(amount, color if units > 0 else UIPalette.TEXT_DIM)]
	return text


## Population as "people/beds" after the resources: `count` villagers and the
## `beds` there are (red when none is free). Soldiers are not in it.
func set_population(count: int, beds: int) -> void:
	if not _entries.has("population"):
		var sep := VSeparator.new()
		_row.add_child(sep)
		_entries["population"] = _add_entry("population", "villagers")
		_opens_people(_entries["population"].box)
		_entries["population"].count = count
	var e: Dictionary = _entries["population"]
	var label: Label = e.label
	label.text = "%d/%d" % [count, beds]
	e.base = UIPalette.XP if count >= beds else UIPalette.TEXT
	label.add_theme_color_override("font_color", e.base)
	if not e.has("count"):
		e.count = count
	if count != e.count:
		_flash(e, count - e.count)
		e.count = count
	_update_crafts()


## `box` belongs to the people panel: no tooltip, a click pins the panel.
func _opens_people(box: Control) -> void:
	box.tooltip_text = ""
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	box.gui_input.connect(func(ev: InputEvent) -> void:
		var mb := ev as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			box.accept_event()
			population_pressed.emit(people_rect()))


## Where the villager count and the people strip are on screen (one stretch).
func people_rect() -> Rect2:
	if not _entries.has("population"):
		return Rect2()
	var at := (_entries.population.box as Control).get_global_rect()
	return at if _strip.is_empty() else at.merge((_strip.box as Control).get_global_rect())


## The people strip (crafts): built right after the population on the first
## call, then its counts whenever they changed.
func _update_crafts() -> void:
	if not crafts.is_valid():
		return
	if _strip.is_empty():
		_build_strip()
	var counts: Dictionary = crafts.call()
	var helper_names: Array = helpers.call() if helpers.is_valid() else []
	counts["_helpers"] = helper_names
	if _strip.shown is Dictionary and counts == _strip.shown:
		return
	_strip.shown = counts.duplicate(true)
	if _strip.has("_helpers"):
		var h: Label = _strip["_helpers"]
		h.text = str(helper_names.size())
		h.add_theme_color_override("font_color", UIPalette.TEXT if not helper_names.is_empty() else UIPalette.TEXT_DIM)
	for c: String in Buildings.CRAFTS:
		var k: Dictionary = counts.get(c, {})
		var masters := int(k.get("masters", 0))
		var learning := int(k.get("apprentices", 0))
		var empty := int(k.get("empty", 0))
		var lost := masters == 0 and empty > 0
		var labels: Array = _strip[c]
		var n: Label = labels[0]
		n.text = str(masters)
		n.add_theme_color_override("font_color", UIPalette.XP if lost else (UIPalette.TEXT if masters > 0 else UIPalette.TEXT_DIM))
		var plus: Label = labels[1]
		plus.text = "+%d" % learning
		plus.visible = learning > 0
		# (No charburner on a map without coal, no healer on one without herbs,
		# no ropemaker on one without rope.)
		(labels[2] as Control).visible = c not in ["charburner", "healer", "ropemaker"] or bool(k.get("play", true)) or masters + learning > 0


## The people strip's controls, after the population (else at the end): a
## figure, the masters and the apprentices per craft.
func _build_strip() -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	_opens_people(box)
	_row.add_child(box)
	var pop: Dictionary = _entries.get("population", {})
	if not pop.is_empty():
		_row.move_child(box, (pop.box as Control).get_index() + 1)
	_strip = {"box": box, "shown": null}
	if helpers.is_valid():
		var one := HBoxContainer.new()
		one.add_theme_constant_override("separation", 1)
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(one)
		var fig := TextureRect.new()
		fig.texture = _figure("")
		fig.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		fig.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fig.mouse_filter = Control.MOUSE_FILTER_IGNORE
		one.add_child(fig)
		var n := Label.new()
		n.text = "0"
		one.add_child(n)
		_strip["_helpers"] = n
	for c: String in Buildings.CRAFTS:
		var one := HBoxContainer.new()
		one.add_theme_constant_override("separation", 1)
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(one)
		var fig := TextureRect.new()
		fig.texture = _figure(c)
		fig.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		fig.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fig.mouse_filter = Control.MOUSE_FILTER_IGNORE
		one.add_child(fig)
		var n := Label.new()
		n.text = "0"
		one.add_child(n)
		var plus := Label.new()
		plus.theme_type_variation = "DimLabel"
		plus.visible = false
		one.add_child(plus)
		_strip[c] = [n, plus, one]


## The strip's figure of `craft`: in the clan's tunic and the craft's hat
## (FIGURE_HATS; bare-headed without one), standing on the bottom of a
## frame as tall as the tallest hat's, so the strip's figures line up.
## Cached.
func _figure(craft: String) -> Texture2D:
	if not _figures.has(craft):
		var tunic := Villagers.CLAN_TUNIC
		var colors := {"k": UIPalette.INK, "H": FIGURE_HAIR, "S": FIGURE_SKIN, "t": tunic,
			"T": tunic.lightened(0.25)}
		colors.merge(FIGURE_HAT_COLORS)
		var rows: Array = FIGURE_HATS.get(craft, FIGURE) + FIGURE_BODY
		var tall := FIGURE.size()
		for head: Array in FIGURE_HATS.values():
			tall = maxi(tall, head.size())
		tall += FIGURE_BODY.size()
		var img := Image.create_empty(FIGURE_BODY[0].length(), tall, false, Image.FORMAT_RGBA8)
		var top := tall - rows.size()
		for y in rows.size():
			var row: String = rows[y]
			for x in row.length():
				if colors.has(row[x]):
					img.set_pixel(x, top + y, colors[row[x]])
		_figures[craft] = ImageTexture.create_from_image(img)
	return _figures[craft]


func _add_entry(resource: String, icon_name := "") -> Dictionary:
	# [icon in a tight slot] amount
	var box := TooltipEntry.new()
	box.bar = self
	box.add_theme_constant_override("separation", 3)
	box.tooltip_text = "{%s}%s" % [ICON_FILE.get(resource, resource) if icon_name == "" else icon_name, Economy.good_name(resource).capitalize()]
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	var h := PanelContainer.new()
	h.theme_type_variation = "IconSlot"
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(h)
	if icon_name == "":
		icon_name = ICON_FILE.get(resource, resource)
	var path := ICON_DIR % icon_name
	if ResourceLoader.exists(path):
		var icon := TextureRect.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture = UIPalette.icon(path, ICON_SIZE)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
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
	vals.add_theme_constant_override("separation", 2)
	vals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(e.box as HBoxContainer).add_child(vals)
	amount.get_parent().remove_child(amount)
	vals.add_child(amount)
	var l := Label.new()
	vals.add_child(l)
	e.width = amount.custom_minimum_size.x + 2 + _text_width(l, "(+00)")
	vals.custom_minimum_size.x = e.width
	amount.custom_minimum_size.x = 0
	e.net = l
	e.flows = []
	e.since = _days


## Width of `text` in `label`'s font (it must be in the tree, for the theme).
static func _text_width(label: Label, text: String) -> float:
	return label.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		label.get_theme_font_size("font_size")).x


## Goods missing for what the player looks at (the build bar): each blinks
## red, icon and amount, MISSING_BLINKS times.
const MISSING_BLINKS := 3
const MISSING_TINT := Color(1.0, 0.3, 0.25)


func flash_missing(goods: Array) -> void:
	for r: String in goods:
		var e: Dictionary = _entries.get(r, {})
		if e.is_empty():
			continue
		var box: Control = e.box
		if e.get("missing"):
			(e.missing as Tween).kill()
		box.modulate = Color.WHITE
		var t := box.create_tween().set_loops(MISSING_BLINKS).set_ignore_time_scale(true)
		t.tween_property(box, "modulate", MISSING_TINT, 0.12)
		t.tween_interval(0.15)
		t.tween_property(box, "modulate", Color.WHITE, 0.18)
		e.missing = t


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
