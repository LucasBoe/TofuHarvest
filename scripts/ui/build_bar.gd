class_name BuildBar
extends Control
## The build menu, opened from a person (the user, 2026-12-27: "Only from a
## person"): whoever is selected (MapControls.builder_picked) has a "Build"
## button in their panel (attach); it, or B, opens the bar beside the panel
## with what they can put up (Buildings.BUILT_BY): a carpenter the basics and
## the carpenter's, a helper the basics, soldiers their own
## (Buildings.SOLDIERS_BUILD). What can't be built now is greyed, the reason
## while hovered ("Needs a boatwright"). Whoever is selected, the buildings of
## a craft with nobody here (a mason's, a smith's) stand greyed at the end,
## that craft's little figure on each (the user, 2026-12-27, of four
## versions). Nobody selected: B says so.
##
## A click picks a building to place (picked; MapControls: its pegs show, a
## click on one orders it), a click on the picked one puts it back. The top
## line tells its name, cost and what to do - or why it can't go where the
## cursor is (tell).
##
## A craft's building opening up (Zones.unlocked: a smith joined - the
## forge) gets a short note on screen (announce_unlock; held while the
## settlement's HUD is away) and a pulsing gold frame; so do the buildings a
## story wants (highlight) - and the Build button of whoever can build one,
## while the bar is shut.
##
## Sizes are in UI pixels (the theme's native 1x; the project's stretch
## scales the whole view to the window).

## Building id (Buildings.PLACEABLE, Zones.PALISADE), "" = put back.
signal picked(building: String)
## A building looked at that the stock can't pay for: the goods short.
signal short_of(goods: Array)

const BUTTON := 26.0
const GROUP_GAP := 10
## Room kept over the screen's lower edge, and left of the bar for the
## selected person's panel (BuildingDetails.WIDTH and its margin).
const EDGE := 6.0
## Room the line always has for its words (few buildings: a narrow bar).
const DETAIL := 190.0
const LEFT_ROOM := 197.0
## Seconds between looks at what can be built.
const REFRESH := 0.25
## A wanted building's frame (highlight): this many px out from its button,
## pulsing at GLOW_PULSE rad/s.
const GLOW := 1.0
const GLOW_PULSE := 5.0
## The unlock note's name for a building, where "the <its name>" won't do.
const NEWS_NAMES := {"carpenter": "carpenter's workshop"}
## The unlock note: seconds shown (fading in and out round it), and how far
## under the story's notes (StoryHud.note, at NOTE_AT of the view down) it
## sits, so both can show at once.
const NEWS_TIME := 3.2
const NEWS_AT := 0.28
const NEWS_BELOW := 24.0
## The groups, in order: who builds (Buildings.builder_of) -> title.
const GROUPS := [[Buildings.ANYONE, "Anyone"], ["carpenter", "Carpenter"], ["mason", "Mason"],
	["smith", "Smith"], ["charburner", "Charburner"],
	["healer", "Healer"], ["ropemaker", "Ropemaker"]]
## B with nobody to build it selected.
const NOBODY := "Select who should build first"
## The group of what a missing craft would build.
const MISSING := "Nobody here yet"
## A missing craft's figure sits this far over its button's upper right corner.
const BADGE_OUT := Vector2(3, 4)
const ICON_DIR := "res://sprites/icons/icon_%s.png"
## Resource -> icon file, where they differ (cost row).
const RESOURCE_ICON := {"reed": "grain"}
const COST_ICON := 12
## Building -> icon file of what it yields (the others are drawn below).
const ICONS := {
	"reedcamp": "grain",
	"quarry": "stone",
	"farm": "fields",
	"food_storage": "food",
	"fishers": "water",
	"woodcamp": "wood",
	"sawmill": "planks",
	"digpit": "mud",
	"forge": "tools",
	"charcoal": "coal",
	"healer": "herbs",
	"ropewalk": "rope",
}
const HUT := [
	"............",
	".....kk.....",
	"....krrk....",
	"...krrrrk...",
	"..krrRRrrk..",
	".krrrrrrrrk.",
	"kkkkkkkkkkkk",
	".kwwwwwwwwk.",
	".kwwwkkwwwk.",
	".kwwwkdkwwk.",
	".kwwwkdkwwk.",
	".kkkkkkkkkk.",
]
## Storage: goods stacked on a plank platform.
const STORE := [
	"............",
	"....kkkk....",
	"....kRRk....",
	"....krrk....",
	"..kkkkkkkk..",
	"..kRRkkRRk..",
	"..krrkkrrk..",
	"kkkkkkkkkkkk",
	"kwwwwwwwwwwk",
	"kkkkkkkkkkkk",
	".kd......dk.",
	".kk......kk.",
]
## Training camp: two crossed spears.
const SPEARS := [
	"mmk......kmm",
	"mmk......kmm",
	".kwk....kwk.",
	"..kwk..kwk..",
	"...kwkkwk...",
	"....kwwk....",
	"....kwwk....",
	"...kwkkwk...",
	"..kwk..kwk..",
	".kwk....kwk.",
	"kwk......kwk",
	"kk........kk",
]
## Gatherers: a red mushroom.
const MUSHROOM := [
	"............",
	"....kkkk....",
	"..kkxxxxkk..",
	".kxxmmxxxxk.",
	".kxxmmxxmxk.",
	"kxxxxxxxxxxk",
	"kxmxxxmmxxxk",
	"kkkkkkkkkkkk",
	"...kRRRrk...",
	"...kRRRrk...",
	"...kRRRrk...",
	"....kkkk....",
]
## Carpenter: a hammer.
const HAMMER := [
	"............",
	"..kkkkkkkk..",
	".kmmmmmmmmk.",
	".kmmmmmmmmk.",
	"..kkkwwkkk..",
	"....kwwk....",
	"....kwwk....",
	"....kwwk....",
	"....kwwk....",
	"....kwwk....",
	"....kddk....",
	"....kkkk....",
]
## The ox carriers: an ox's head.
const OX := [
	"............",
	"k..........k",
	"mk........km",
	"mmkkkkkkkkmm",
	".kmmrrrrmmk.",
	"..krrrrrrk..",
	".kwkwrrwkwk.",
	"..kwwrrwwk..",
	"...kwwwwk...",
	"...kRRRRk...",
	"...kRkkRk...",
	"....kkkk....",
]
## Campfire: a flame over crossed branches on stones.
const FIRE := [
	"............",
	".....k......",
	"....kxk.....",
	"....kxxk....",
	"...kxyxk....",
	"...kxyyxk...",
	"..kxxyyxk...",
	"..kwkxxkwk..",
	"...kwkkwk...",
	"..kwkwwkwk..",
	".kmmkmmkmmk.",
	"..kk.kk.kk..",
]
## Palisade: three sharpened stakes, lashed.
const PALISADE := [
	"..kk....kk..",
	".kwwk..kwwk.",
	".kwwkkkkwwk.",
	".kwwkwwkwwk.",
	".kwwkwwkwwk.",
	".krrkrrkrrk.",
	".kwwkwwkwwk.",
	".kwwkwwkwwk.",
	".kwwkwwkwwk.",
	".krrkrrkrrk.",
	".kwwkwwkwwk.",
	"kkkkkkkkkkkk",
]
## The stone wall: rough stones in courses.
const WALL := [
	"............",
	"............",
	".kkk.kkkk.k.",
	"kmmmkmmmmkmk",
	"kmmmkmmmmkmk",
	"kkkkkkkkkkkk",
	"kmkmmmmkmmmk",
	"kmkmmmmkmmmk",
	"kkkkkkkkkkkk",
	"kmmmmkmmkmmk",
	"kmmmmkmmkmmk",
	"kkkkkkkkkkkk",
]
## The lookout: a reed roof over a platform on crossed stilts.
const LOOKOUT := [
	".....kk.....",
	"...kkRRkk...",
	"..krrrrrrk..",
	".kkkkkkkkkk.",
	"...k....k...",
	"..kwkwwkwk..",
	"..kkkkkkkk..",
	"...kwkkwk...",
	"...kkwwkk...",
	"...kwkkwk...",
	"..kwk..kwk..",
	"..kk....kk..",
]
## The stone tower: a slate roof over a gallery on a pale shaft.
const TOWER := [
	"....kkkk....",
	"...kddddk...",
	"..kddddddk..",
	".kkkkkkkkkk.",
	".kwkwkwkwkk.",
	".kkkkkkkkkk.",
	"..kmmmmmmk..",
	"..kmmkmmmk..",
	"..kmmmmmmk..",
	"..kmmkkmmk..",
	"..kmkddkmk..",
	"..kkkkkkkk..",
]
const PIXEL_COLORS := {
	"k": Color("120c10"), "r": Color("c9a45a"), "R": Color("e6cf9c"),
	"w": Color("8a6a44"), "d": Color("3a2418"), "x": Color("d24a40"),
	"m": Color("d6dae0"), "y": Color("f2c14e"),
}

## What it builds from: the map's buildings (set by Main), and who is
## selected to build: Callable() -> {key: who (another: another list),
## soldiers: bool, trades: what they build (Buildings.builder_of), town: the
## Settlement whose people and stock count}, {} for nobody.
var zones: Zones
var person: Callable
## May the bar show at all (MapControls: building is on, no cutscene)?
var allowed: Callable
## The building picked to place ("" none; MapControls sets it).
var chosen := "":
	set(v):
		if v != chosen:
			chosen = v
			_told = ""
			_built = ""
			_refresh()
## The player's soldiers would put it up (Zones.soldiers).
var soldiers := false
## Buildings a story wants now (e.g. a quest's list): their buttons get a
## pulsing gold frame (_glows).
var highlight := PackedStringArray()

var _open := false
## The panels' rows with the Build button (attach): [row, button, glow].
var _tabs: Array = []
## Who is selected (person's answer), and what they can build (Zones.menu's).
var _who: Dictionary = {}
var _menu: Array = []
## What the crafts nobody here has would build (as _menu's).
var _missing: Array = []
var _panel: PanelContainer
var _title: Label
var _cost: HBoxContainer
var _detail: Label
var _groups: HBoxContainer
var _buttons := {} # id -> Button
var _glows := {} # id -> Control
var _reasons := {} # id -> why it can't be placed ("": it can)
var _hovered := ""
## The building short_of was last told of.
var _blinked := ""
## What the picked one's line says (tell), and whether it is a refusal.
var _told := ""
var _told_bad := false
## The line and the buttons as last built (_refresh rebuilds on a change).
var _built := ""
var _listed := ""
var _timer := 0.0
## Buildings newly open to order (announce_unlock), framed like `highlight`
## until the bar was open with them once.
var _fresh := {}
## The unlock note (icon + words) and the buildings waiting for it.
var _news: HBoxContainer
var _news_icon: TextureRect
var _news_text: Label
var _news_queue: Array[String] = []
var _news_tween: Tween
var _drawn: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group(Zones.BAR_GROUP) # (announce_unlock)
	_build_news()
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)
	_title = Label.new()
	_title.theme_type_variation = "HeaderLabel"
	line.add_child(_title)
	_cost = HBoxContainer.new()
	_cost.add_theme_constant_override("separation", 6)
	_cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(_cost)
	_detail = Label.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.clip_text = true # (the bar keeps its width)
	_detail.custom_minimum_size.x = DETAIL
	line.add_child(_detail)
	var shut := Button.new()
	shut.theme_type_variation = "HudButton"
	shut.text = "x"
	shut.tooltip_text = "Close [B]"
	shut.focus_mode = Control.FOCUS_NONE
	shut.pressed.connect(close)
	line.add_child(shut)
	box.add_child(HSeparator.new())
	_groups = HBoxContainer.new()
	_groups.add_theme_constant_override("separation", GROUP_GAP)
	_groups.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_groups)
	_show()


func is_open() -> bool:
	return _open and _panel.is_visible_in_tree()


## The bar for whoever is selected; with nobody who can build, a word on
## screen instead.
func open() -> void:
	_look()
	if _menu.is_empty():
		if not allowed.is_valid() or bool(allowed.call()):
			_flash(null, NOBODY)
		return
	_open = true
	_timer = 0.0
	_show()


## Puts the Build button at the foot of a person's panel (NpcDetails).
func attach(panel: NpcDetails) -> void:
	var row := HBoxContainer.new()
	row.name = "Build"
	row.visible = false
	var l := Label.new()
	l.text = "Can build"
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b := Button.new()
	b.text = "Build [B]"
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(toggle)
	row.add_child(b)
	var g := _glow()
	b.add_child(g)
	panel.add_row(row)
	_tabs.append([row, b, g])


## The Build button on screen (Rect2() if none shows): a lesson's frame.
func tab_rect() -> Rect2:
	for t: Array in _tabs:
		if (t[1] as Button).is_visible_in_tree():
			return (t[1] as Button).get_global_rect()
	return Rect2()


## Whether whoever is selected can build `id` (offered, locked or not).
func offers(id: String) -> bool:
	return _menu.any(func(o: Dictionary) -> bool: return o.id == id)


## Shut again: the picked building is put back.
func close() -> void:
	if not _open:
		return
	_open = false
	_fresh.clear()
	_hovered = ""
	if chosen != "":
		picked.emit("")
	_show()


func toggle() -> void:
	if _open:
		close()
	else:
		open()


## What the line says of the picked building: where to click, or (`bad`) why
## it can't go there.
func tell(text: String, bad := false) -> void:
	if text != _told or bad != _told_bad:
		_told = text
		_told_bad = bad
		_line()


## Why `id` can't be placed now ("": it can).
func reason_of(id: String) -> String:
	return _reasons.get(id, "Not on this map")


## How far up from the screen's lower edge the bar reaches (0: shut).
func foot() -> float:
	if _panel.is_visible_in_tree():
		return _panel.size.y + EDGE
	return 0.0


## The button of `id` on screen (Rect2() if not shown): a lesson's frame.
func button_rect(id: String) -> Rect2:
	var b: Button = _buttons.get(id)
	return b.get_global_rect() if b and b.is_visible_in_tree() else Rect2()


func _show() -> void:
	var may := not allowed.is_valid() or bool(allowed.call())
	_panel.visible = _open and may
	for t: Array in _tabs:
		(t[0] as Control).visible = may and not _menu.is_empty()
		(t[1] as Button).set_pressed_no_signal(_open)
	if _panel.visible:
		_refresh()


## Who is selected now, and what they can build. Someone else: the picked
## building is put back; nobody who can build: the bar shuts.
func _look() -> void:
	var who: Dictionary = person.call() if person.is_valid() and zones != null and zones.gen != null else {}
	var other: bool = who.get("key") != _who.get("key")
	_who = who
	_menu = []
	_missing = []
	if not who.is_empty():
		var folk: Villagers = who.town.villagers
		for o: Dictionary in zones.menu(who.town):
			if Buildings.SOLDIERS_BUILD.has(o.id) if who.soldiers else (who.trades as Array).has(o.by):
				_menu.append(o)
			elif o.reason != "" and not o.by in [Buildings.ANYONE, "carpenter"] and not folk.has_master(o.by):
				_missing.append(o)
	if other and chosen != "":
		picked.emit("")
	if _menu.is_empty():
		close()


func _process(delta: float) -> void:
	_show_news_due()
	_timer -= delta
	if person.is_valid() and (person.call() as Dictionary).get("key") != _who.get("key"):
		_timer = 0.0 # (someone else: at once)
	if _timer <= 0.0:
		_timer = REFRESH
		_look()
		_show()
	var k := lerpf(0.35, 1.0, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * GLOW_PULSE))
	for id: String in _glows:
		var g: Control = _glows[id]
		g.visible = id == chosen or ((highlight.has(id) or _fresh.has(id)) and _reasons.get(id, "") == "" and chosen == "")
		g.modulate.a = 1.0 if id == chosen else k
	var wanted := not _open and _menu.any(func(o: Dictionary) -> bool:
		return o.reason == "" and (highlight.has(o.id) or _fresh.has(o.id)))
	for t: Array in _tabs:
		(t[2] as Control).visible = wanted
		(t[2] as Control).modulate.a = k
	_place()


## Beside the selected person's panel, at the bottom.
func _place() -> void:
	var vs := get_viewport_rect().size
	if _panel.visible:
		_panel.reset_size()
		var x := minf(LEFT_ROOM, vs.x - _panel.size.x - EDGE)
		_panel.position = Vector2(x, vs.y - _panel.size.y - EDGE).floor()


## The buttons again if what can be built changed; the line too.
func _refresh() -> void:
	if zones == null or _groups == null:
		return
	var key := "%s %s %s" % [_who.get("soldiers", false), _menu, _missing]
	if key != _listed:
		_listed = key
		_list(_menu)
	_line()


func _list(menu: Array) -> void:
	for c in _groups.get_children():
		_groups.remove_child(c)
		c.queue_free()
	_buttons.clear()
	_glows.clear()
	_reasons.clear()
	var ours: bool = _who.get("soldiers", false) # (all in one group)
	# The carpenter's workshop first of theirs; while none stands nothing else
	# of theirs can be built, and their group leads (the user, 2026-12-30).
	menu = menu.filter(func(o: Dictionary) -> bool: return o.id == "carpenter") \
			+ menu.filter(func(o: Dictionary) -> bool: return o.id != "carpenter")
	var groups := GROUPS.duplicate()
	if menu.any(func(o: Dictionary) -> bool: return o.reason == Zones.NO_SHOP):
		groups.push_front(groups.pop_at(1))
	for g: Array in ([["", "Soldiers"]] if ours else groups):
		_add_group(g[1], menu.filter(func(o: Dictionary) -> bool: return ours or o.by == g[0]))
	_add_group(MISSING, _missing, true)


## A group of buttons under its `title`; `missing`: each with the figure of
## who is missing.
func _add_group(title: String, mine: Array, missing := false) -> void:
	if mine.is_empty():
		return
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = title
	l.theme_type_variation = "GoldLabel" if mine.any(func(o: Dictionary) -> bool: return o.reason == "") else "DimLabel"
	box.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	for o: Dictionary in mine:
		var b := _make_button(o.id, o.reason)
		row.add_child(b)
		if missing:
			_badge(b, o.by)
	_groups.add_child(box)


## `craft`'s little figure (the top bar's) on button `b`.
func _badge(b: Button, craft: String) -> void:
	var top := get_parent().get_node_or_null("ResourceBar") as ResourceBar
	var pic := top.picture("@" + craft) if top else null
	if pic == null:
		return
	var t := TextureRect.new()
	t.texture = pic
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(t)
	t.position = Vector2(BUTTON - pic.get_width() + BADGE_OUT.x, -BADGE_OUT.y)


func _make_button(id: String, reason: String) -> Button:
	var b := Button.new()
	b.name = id
	b.custom_minimum_size = Vector2(BUTTON, BUTTON)
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = reason != ""
	b.icon = _icon(id)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Locked: the theme's locked style plus a faded icon (still recognizable).
	b.add_theme_color_override("icon_disabled_color", Color(1.0, 0.95, 0.9, 0.7))
	b.mouse_entered.connect(func() -> void:
		_hovered = id
		_line())
	b.mouse_exited.connect(func() -> void:
		if _hovered == id:
			_hovered = ""
			# (Not at once: it takes the cost row's pieces away, and the
			# pointer may be landing on one of them this very moment - Godot
			# then keeps a freed one as hovered and crashes on the next move.)
			_line.call_deferred())
	b.pressed.connect(func() -> void: picked.emit("" if id == chosen else id))
	_buttons[id] = b
	_reasons[id] = reason
	var g := _glow()
	b.add_child(g)
	_glows[id] = g
	return b


## A gold frame round its parent, GLOW px out.
func _glow() -> Control:
	var glow := Control.new()
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.visible = false
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)
	glow.offset_left = -GLOW - 1.0
	glow.offset_top = -GLOW - 1.0
	glow.offset_right = GLOW + 1.0
	glow.offset_bottom = GLOW + 1.0
	glow.draw.connect(func() -> void:
		var sz := glow.size
		var lines: Array[Rect2] = [Rect2(0, 0, sz.x, 1), Rect2(0, sz.y - 1, sz.x, 1), Rect2(0, 0, 1, sz.y), Rect2(sz.x - 1, 0, 1, sz.y)]
		for r in lines:
			glow.draw_rect(r.grow(1.0), UIPalette.INK)
		for r in lines:
			glow.draw_rect(r, UIPalette.GOLD))
	return glow


## The top line: the hovered building, else the picked one - its cost, and
## why it is locked, or where it goes.
func _line() -> void:
	var id := _hovered if _hovered != "" and _buttons.has(_hovered) else chosen
	var t: Settlement = _who.get("town")
	var economy := t.economy if t else null
	var key := "%s|%s|%s|%s|%s|%s" % [id, _told, _told_bad, soldiers, _reasons.get(id, ""), _stock_key(id, economy)]
	if key == _built:
		return
	_built = key
	_detail.remove_theme_color_override("font_color")
	_detail.theme_type_variation = "DimLabel"
	if id == "":
		_blinked = ""
		_title.text = "Build"
		_show_cost("", null)
		_detail.text = "Pick a building"
		return
	_title.text = Zones.option_name(id)
	_show_cost(id, economy)
	# (Once as it is looked at, not again with each word of the line.)
	if economy and id != _blinked and not _gathered(id):
		var cost := _cost_of(id)
		var short := cost.keys().filter(func(r: String) -> bool: return economy.amount(r) < int(cost[r]))
		if not short.is_empty():
			short_of.emit(short)
	_blinked = id
	var reason: String = _reasons.get(id, "")
	if reason != "":
		_detail.text = reason
		_detail.add_theme_color_override("font_color", UIPalette.XP)
		return
	if id == chosen and _told != "":
		_detail.text = _told
		if _told_bad:
			_detail.add_theme_color_override("font_color", UIPalette.XP)
		return
	_detail.text = _short_hint(id, economy)
	if _detail.text == "" and _crewed(id):
		_detail.text = "Your soldiers build it"


## The selected soldiers build `id` themselves.
func _crewed(id: String) -> bool:
	return soldiers and Buildings.SOLDIERS_BUILD.has(id)


## Its materials are gathered on the spot, not taken from the stock: a
## campfire by soldiers, or a story's crew.
func _gathered(id: String) -> bool:
	return Buildings.is_wild(id) and (_crewed(id) or zones.story_building == id)


## The stock `building`'s cost row is checked against, as a key.
func _stock_key(building: String, economy: Economy) -> String:
	var key := ""
	if economy != null:
		for r: String in _cost_of(building):
			key += "%s%d," % [r, economy.amount(r)]
	return key


static func _cost_of(building: String) -> Dictionary:
	return Buildings.cost(building) if Buildings.PLACEABLE.has(building) else (
		{Zones.PALISADE: {"wood": 0}, Zones.STONE_WALL: {"stone": 0}}.get(building, {}))


## Fills the cost row (amount + icon per resource); hidden for no building.
## Amounts the stock can't cover right now are red (sites already planned
## don't reserve stock, so they aren't counted). A palisade's goes by its
## length: the icon alone (told over the cell).
func _show_cost(building: String, economy: Economy) -> void:
	for c in _cost.get_children():
		_cost.remove_child(c)
		c.queue_free()
	var cost := _cost_of(building)
	_cost.visible = not cost.is_empty()
	for r: String in cost:
		# Amount and icon sit tight together; the pairs further apart.
		var pair := GoodTip.pair(r)
		_cost.add_child(pair)
		var v := Label.new()
		v.text = str(cost[r]) if int(cost[r]) > 0 else ""
		v.theme_type_variation = "GoldLabel"
		if economy and not _gathered(building) and economy.amount(r) < int(cost[r]):
			v.add_theme_color_override("font_color", UIPalette.XP)
		pair.add_child(v)
		var path := ICON_DIR % RESOURCE_ICON.get(r, r)
		if ResourceLoader.exists(path):
			var t := TextureRect.new()
			t.texture = UIPalette.icon(path, COST_ICON)
			t.stretch_mode = TextureRect.STRETCH_KEEP
			t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pair.add_child(t)
		else:
			v.text += " " + r


## Where a good the stock is short of for `building` comes from ("Short of
## mud: a Bog Pit digs it"), for the first one short; "" if none is (or
## nothing makes it).
func _short_hint(building: String, economy: Economy) -> String:
	if economy == null or _gathered(building):
		return ""
	var cost := _cost_of(building)
	for r: String in cost:
		if economy.amount(r) >= int(cost[r]):
			continue
		if r == "wood" and Construction.HAND_BUILT.has(building) and zones.town() != null \
				and Construction.is_first_of(building, zones.village.buildings, zones.town().id):
			return "Short of wood: cut by hand" # (Construction.by_hand)
		var from := Villagers.resource_producers(r)
		if from.is_empty():
			continue
		var an := "an" if from[0].left(1).to_lower() in ["a", "e", "i", "o", "u"] else "a"
		if r in ["mud", "ore"]:
			return "Short of %s: %s %s digs it" % [r, an, from[0]]
		return "Short of %s: from %s %s" % [r, an, from[0]]
	return ""


# ---------------------------------------------------------------------------
# New buildings: the note and the pulse
# ---------------------------------------------------------------------------

## A craft's building can be ordered for the first time (Zones.unlocked,
## through Zones.BAR_GROUP): "Your smith can build the forge now" on screen, and a pulsing
## frame round it till the bar is closed again.
func announce_unlock(building: String) -> void:
	_fresh[building] = true
	if not _news_queue.has(building):
		_news_queue.append(building)


## The note's words while it shows ("" none) - for checks.
func news_text() -> String:
	if _news_tween and _news_tween.is_running():
		return _news_text.text
	return ""


## Whether `building` still waits for its first pulse in the open bar.
func is_fresh(building: String) -> bool:
	return _fresh.has(building)


func _show_news_due() -> void:
	if not _news_queue.is_empty() and not (_news_tween and _news_tween.is_running()) and not _settlement_away():
		_show_news(_news_queue.pop_front())


func _build_news() -> void:
	_news = HBoxContainer.new()
	_news.name = "UnlockNote"
	_news.add_theme_constant_override("separation", 4)
	_news.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_news.modulate.a = 0.0
	_news_icon = TextureRect.new()
	_news_icon.stretch_mode = TextureRect.STRETCH_KEEP
	_news_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_news_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_news.add_child(_news_icon)
	_news_text = Label.new()
	_news_text.theme_type_variation = "GoldLabel"
	_news_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_news.add_child(_news_text)
	# Beside the bar, not in it.
	if get_parent():
		get_parent().add_child.call_deferred(_news)
	else:
		add_child(_news)


func _show_news(building: String) -> void:
	_flash(_icon(building), "Your %s can build the %s now" % [Buildings.craft_name(Buildings.builder_of(building)).to_lower(),
		NEWS_NAMES.get(building, Buildings.building_name(building).to_lower())])


## A short note on screen, with an icon or without.
## A line of news that is not about a building (CraftVillages).
func say(text: String) -> void:
	_flash(null, text)


func _flash(icon: Texture2D, text: String) -> void:
	_news_icon.texture = icon
	_news_icon.visible = icon != null
	_news_text.text = text
	_news.reset_size()
	var vs := get_viewport().get_visible_rect().size
	_news.position = Vector2(roundf((vs.x - _news.size.x) * 0.5), roundf(vs.y * NEWS_AT + NEWS_BELOW))
	if _news_tween:
		_news_tween.kill()
	_news_tween = create_tween()
	_news_tween.tween_property(_news, "modulate:a", 1.0, 0.2)
	_news_tween.tween_interval(NEWS_TIME)
	_news_tween.tween_property(_news, "modulate:a", 0.0, 0.6)


## The settlement's HUD is away (Chapter I's road: the resource bar hidden):
## the note waits for home.
func _settlement_away() -> bool:
	if get_parent() == null:
		return false
	var bar := get_parent().get_node_or_null("ResourceBar") as Control
	return bar != null and not bar.is_visible_in_tree()


func _icon(t: String) -> Texture2D:
	if ICONS.has(t):
		var path: String = ICON_DIR % ICONS[t]
		if ResourceLoader.exists(path):
			return load(path)
	var drawn := {"storage": STORE, "hut": HUT, "training_camp": SPEARS, "carpenter": HAMMER,
		"gatherers": MUSHROOM,
		"campfire": FIRE, "ox_station": OX, "stone_tower": TOWER, Zones.PALISADE: PALISADE,
		Zones.STONE_WALL: WALL, "lookout": LOOKOUT}
	var key := t if drawn.has(t) or t == "boatyard" else "hut"
	if not _drawn.has(key):
		# (The boatyard: the boat its queue builds, ProductionQueue.)
		_drawn[key] = ProductionQueue.boat_icon() if key == "boatyard" else _draw_icon(drawn[key])
	return _drawn[key]


## The training camp's crossed spears (also the spearman queue's icon).
static func spears_icon() -> Texture2D:
	return _draw_icon(SPEARS)


## The shield-bearer queue's icon.
static func shield_icon() -> Texture2D:
	return load(ICON_DIR % "shields")


## The axeman queue's icon.
static func axe_icon() -> Texture2D:
	return load(ICON_DIR % "battle_axes")


## The archer queue's icon: a bow.
static func bow_icon() -> Texture2D:
	return load(ICON_DIR % "bows")


static func _draw_icon(rows: Array) -> Texture2D:
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if PIXEL_COLORS.has(ch):
				img.set_pixel(x, y, PIXEL_COLORS[ch])
	return ImageTexture.create_from_image(img)
