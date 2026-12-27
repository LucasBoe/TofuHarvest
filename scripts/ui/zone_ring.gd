class_name ZoneRing
extends Control
## Ring of building buttons around a cell's center (the lord's building
## order, see Zones). Follows its world point while the camera moves.
## The buildings that can be planned here are shown, and, locked (greyed,
## the reason on hover: "Needs a smith"), a craft's building only its master
## is missing for (Zones.options' `needs_people`). Ones the terrain rules out,
## or all while there is no carpenter, are left out; with none left, the
## info panel says why (no carpenter) or that nothing can be built here.
## Closes on a pick, Esc, or a click elsewhere.
##
## A craft's building opening up (Zones.unlocked: a smith joined - the
## forge) gets a short note on screen (announce_unlock; held while the
## settlement's HUD is away) and a pulsing gold frame the first time the
## ring offers it.
##
## Readability on busy terrain: the buttons sit on a dark framed band (theme
## palette), and an info panel (theme PanelContainer) below the ring always
## names the cell, or the hovered building and why it is locked.
##
## Sizes are in UI pixels (the theme's native 1x; the project's stretch
## scales the whole view to the window).

## Building id (Buildings.PLACEABLE), "" = cancel the plan / nothing hovered.
signal picked(building: String)
## A building looked at that the stock can't pay for: the goods short.
signal short_of(goods: Array)
signal hovered(building: String)
signal closed

## Smallest ring radius; it grows so the buttons never overlap.
const MIN_RADIUS := 31.0
const BUTTON := 26.0
## Cancelling the plans here (option ""): a smaller button of its own in
## the ring's middle, apart from the buildings round it.
const CANCEL_BUTTON := 18.0
const BUTTON_GAP := 4.0
## Backdrop band around the buttons.
const DISC_PAD := 5.0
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
const ICON_DIR := "res://sprites/icons/icon_%s.png"
## Resource -> icon file, where they differ (cost row).
const RESOURCE_ICON := {"reed": "grain"}
const COST_ICON := 12
## Building -> icon file of what it yields (hut, storage, training camp,
## carpenter, campfire, boatyard and cancel are drawn below).
const ICONS := {
	"reedcamp": "grain",
	"quarry": "stone",
	"farm": "fields",
	"gatherers": "food",
	"food_storage": "food",
	"fishers": "water",
	"woodcamp": "wood",
	"digpit": "mud",
	"forge": "tools",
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
const CROSS := [
	"............",
	".kk......kk.",
	"kxxk....kxxk",
	"kxxxk..kxxxk",
	".kxxxkkxxxk.",
	"..kxxxxxxk..",
	"..kxxxxxxk..",
	".kxxxkkxxxk.",
	"kxxxk..kxxxk",
	"kxxk....kxxk",
	".kk......kk.",
	"............",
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
## Palisade: three sharpened stakes, lashed (PALISADE_OFF: crossed out).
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

## Where the ring sits: a world point, projected each frame by `camera`.
var world_point := Vector3.ZERO
var camera: Camera3D
## What the options shown cost where it depends on the place (a palisade's
## wood): option id -> {resource: amount}; the others: Buildings.PLACEABLE.
var _costs := {}
## Stock the cost row is checked against (set by Main; null: no check).
var economy: Economy
var _disc: Control
var _panel: PanelContainer
var _title: Label
## The hovered building's cost: amount + resource icon per resource.
var _cost: HBoxContainer
var _detail: Label
var _buttons: Array[Button] = []
## Shown while no button is hovered (the cell's terrain).
var _cell_title := ""
## A line more under a building's name while hovered (building id -> text;
## set before open: the gatherers' forage, Villagers.forage_note).
var notes := {}
## The buildings whose wood is cut by hand with none in store (set before
## open): Construction.HAND_BUILT the settlement building here has none of yet.
var hand_built := []
## Why every building is locked, shown while none is hovered: the reason
## they all share when it is about people (no carpenter), else "".
var _all_locked := ""
## Ring radius for the current number of buttons.
var _radius := MIN_RADIUS
## The info panel as last shown (_show_info's arguments) and the stock its
## cost row was checked against: shown again once the stock changes while
## the ring is open.
var _info_args: Array = []
var _info_stock := ""

## Buildings a story wants now (e.g. a quest's list): their buttons get a
## pulsing gold frame (_glows) - set before the ring opens.
var highlight := PackedStringArray()
var _glows: Array[Control] = []
## Buildings newly open to order (announce_unlock), framed like `highlight`
## until a ring has offered them once; those this one offers.
var _fresh := {}
var _fresh_shown: Array[String] = []
## The unlock note (icon + words) and the buildings waiting for it.
var _news: HBoxContainer
var _news_icon: TextureRect
var _news_text: Label
var _news_queue: Array[String] = []
var _news_tween: Tween
var _drawn: Dictionary = {}
## The band behind the buttons, per [outer, inner] radius (_disc_texture).
var _discs := {}
var _disc_tex: Texture2D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	add_to_group(Zones.RING_GROUP) # (announce_unlock)
	_build_news()
	_disc = Control.new()
	_disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_disc.draw.connect(_draw_disc)
	add_child(_disc)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)
	_title = Label.new()
	_title.theme_type_variation = "HeaderLabel"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	_cost = HBoxContainer.new()
	_cost.alignment = BoxContainer.ALIGNMENT_CENTER
	_cost.add_theme_constant_override("separation", 6)
	_cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_cost)
	_detail = Label.new()
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_detail)


func is_open() -> bool:
	return visible


## Opens around `point` with Zones.options() entries, showing the available
## ones and those only people are missing for (greyed); `title` names the
## cell (its terrain) in the info panel.
func open(point: Vector3, options: Array, title := "") -> void:
	world_point = point
	_cell_title = title
	_costs.clear()
	for o: Dictionary in options:
		if o.has("cost"):
			_costs[o.id] = o.cost
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	_glows.clear()
	_forget_fresh()
	# (Locked but shown: a craft's building only its master is missing for,
	# one only too far from a carpenter's workshop - Zones' `far` - and one
	# the ground would take but the cell is full or has no room: `full`; the
	# carpenter's workshop on a swamp: `soft`.)
	var shown := options.filter(func(o: Dictionary) -> bool:
		return o.id != "" and (o.ok or o.get("needs_people", false) or o.get("far", false) or o.get("full", false) or o.get("soft", false)))
	var n := shown.size()
	_radius = ceilf(maxf(MIN_RADIUS, n * (BUTTON + BUTTON_GAP) / TAU))
	for i in n:
		var o: Dictionary = shown[i]
		var b := _make_button(o)
		add_child(b)
		# Start at the top, clockwise; a single option sits on top.
		var a := -PI * 0.5 + TAU * i / maxf(n, 1)
		b.set_meta("offset", Vector2(cos(a), sin(a)) * _radius - Vector2(BUTTON, BUTTON) * 0.5)
		_buttons.append(b)
	# Cancelling the plans here: in the middle, on its own.
	for o: Dictionary in options:
		if o.id == "":
			var x := _make_button(o)
			x.custom_minimum_size = Vector2(CANCEL_BUTTON, CANCEL_BUTTON)
			x.size = x.custom_minimum_size
			x.set_meta("offset", -x.size * 0.5)
			x.set_meta("cancel", true)
			add_child(x)
			_buttons.append(x)
	_disc_tex = _disc_texture(int(_disc_radius()), int(_inner_radius()))
	_disc.visible = n > 0
	_disc.queue_redraw()
	_all_locked = ""
	if n == 0 and not options.is_empty() \
			and options.all(func(o: Dictionary) -> bool: return o.reason == Zones.NO_BUILDER):
		_all_locked = "No carpenter: nothing can be built"
	_show_info()
	visible = true
	_follow()


## Info panel text: the hovered building (`name`, empty: the cell itself) and
## why it is locked (`reason`, empty: available). Available buildings show how
## many fit when the cell has fewer slots than usual (e.g. a river).
## `building` (Buildings.PLACEABLE id) adds its cost row.
func _show_info(name_text := "", reason := "", ok := true, slots := 0, max_slots := 0, building := "") -> void:
	_info_args = [name_text, reason, ok, slots, max_slots, building]
	_info_stock = _stock_key(building)
	_show_cost(building)
	var buildings := _buttons.filter(func(b: Button) -> bool: return not b.get_meta("cancel", false))
	if name_text == "":
		_title.text = _cell_title if _cell_title != "" else "Build here"
		_detail.text = "Choose a building" if buildings.any(func(b: Button) -> bool: return not b.disabled) \
			else ("Nothing can be built yet" if not buildings.is_empty() else "Nothing can be built here")
		_detail.theme_type_variation = "DimLabel"
		_detail.remove_theme_color_override("font_color")
		if _all_locked != "":
			_detail.text = _all_locked
			_detail.add_theme_color_override("font_color", UIPalette.XP)
	else:
		_title.text = name_text
		_detail.text = "Click to plan" if ok else reason
		if ok and max_slots > 1:
			_detail.text = "%d of %d slots free - click to plan" % [slots, max_slots]
		var short := _short_hint(building) if ok else ""
		if short != "":
			_detail.text += "\n" + short
		if ok and notes.get(building, "") != "":
			_detail.text += "\n" + String(notes[building])
		_detail.theme_type_variation = ""
		_detail.add_theme_color_override("font_color", UIPalette.HP if ok else UIPalette.XP)
		if building == "":
			_detail.text = "Removes the plans in this cell"
			_detail.add_theme_color_override("font_color", UIPalette.XP)


## The stock `building`'s cost row is checked against, as a key ("" for
## none): it changed once the key does.
func _stock_key(building: String) -> String:
	if economy == null or building == "":
		return ""
	var key := ""
	for r: String in _cost_of(building):
		key += "%s%d," % [r, economy.amount(r)]
	return key


func _cost_of(building: String) -> Dictionary:
	return _costs.get(building, Buildings.PLACEABLE.get(building, {}).get("cost", {}))


## Fills the cost row (amount + icon per resource); hidden for no building.
## Amounts the stock can't cover right now are red (sites already planned
## don't reserve stock, so they aren't counted; a camp in the wild is built
## from what its crew gathers).
func _show_cost(building: String) -> void:
	for c in _cost.get_children():
		_cost.remove_child(c)
		c.queue_free()
	var cost := _cost_of(building)
	_cost.visible = not cost.is_empty()
	if economy and not Buildings.is_wild(building):
		var short := cost.keys().filter(func(r: String) -> bool: return economy.amount(r) < int(cost[r]))
		if not short.is_empty():
			short_of.emit(short)
	for r: String in cost:
		# Amount and icon sit tight together; the pairs further apart.
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 1)
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cost.add_child(pair)
		var v := Label.new()
		v.text = str(cost[r])
		v.theme_type_variation = "GoldLabel"
		if economy and not Buildings.is_wild(building) and economy.amount(r) < int(cost[r]):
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
		# Named here: the ring closes its info as the mouse leaves a button,
		# so the icons can't be hovered.
		var n := Label.new()
		n.text = GoodTip.title(r)
		n.theme_type_variation = "DimLabel"
		pair.add_theme_constant_override("separation", 2)
		pair.add_child(n)


## Where a good the stock is short of for `building` comes from ("Short of
## mud: a Bog Pit digs it"), for the first one short; "" if none is (or
## nothing makes it).
func _short_hint(building: String) -> String:
	if economy == null or Buildings.is_wild(building):
		return ""
	var cost := _cost_of(building)
	for r: String in cost:
		if economy.amount(r) >= int(cost[r]):
			continue
		if r == "wood" and hand_built.has(building):
			return "Short of wood: cut by hand" # (Construction.by_hand)
		var from := Villagers.resource_producers(r)
		if from.is_empty():
			continue
		var an := "an" if from[0].left(1).to_lower() in ["a", "e", "i", "o", "u"] else "a"
		if r in ["mud", "ore"]:
			return "Short of %s: %s %s digs it" % [r, an, from[0]]
		return "Short of %s: from %s %s" % [r, an, from[0]]
	return ""


## Simulates hovering the i-th button (dev screenshots).
func debug_hover(i: int) -> void:
	if i >= 0 and i < _buttons.size():
		_buttons[i].mouse_entered.emit()


## Index of the first available / locked button (-1: none; of the locked
## ones only those people are missing for show).
func first_button(available: bool) -> int:
	for i in _buttons.size():
		if _buttons[i].disabled != available:
			return i
	return -1


func close() -> void:
	if not visible:
		return
	_forget_fresh()
	visible = false
	hovered.emit("")
	closed.emit()


func _make_button(o: Dictionary) -> Button:
	var t: String = o.id
	var b := Button.new()
	b.custom_minimum_size = Vector2(BUTTON, BUTTON)
	b.size = Vector2(BUTTON, BUTTON)
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not o.ok
	b.icon = _icon(t)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Locked: the theme's locked style plus a faded icon (still recognizable).
	b.add_theme_color_override("icon_disabled_color", Color(1.0, 0.95, 0.9, 0.7))
	var name_text := "Cancel plan" if t == "" else Zones.option_name(t)
	b.mouse_entered.connect(func() -> void:
		_show_info(name_text, o.reason, o.ok, o.get("slots", 0), o.get("max_slots", 0), t)
		hovered.emit(t if o.ok else ""))
	b.mouse_exited.connect(func() -> void:
		_show_info()
		hovered.emit(""))
	b.pressed.connect(func() -> void:
		picked.emit(t)
		close())
	var fresh: bool = o.ok and _fresh.has(t)
	if fresh:
		_fresh_shown.append(t)
	if t != "" and (highlight.has(t) or fresh):
		# Wanted now (or new): a gold frame round it, GLOW px out, pulsing (_process).
		var glow := Control.new()
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.position = Vector2(-GLOW - 1, -GLOW - 1)
		glow.size = Vector2(BUTTON, BUTTON) + Vector2(GLOW + 1, GLOW + 1) * 2.0
		glow.draw.connect(func() -> void:
			var sz := glow.size
			for r: Rect2 in [Rect2(0, 0, sz.x, 1), Rect2(0, sz.y - 1, sz.x, 1), Rect2(0, 0, 1, sz.y), Rect2(sz.x - 1, 0, 1, sz.y)]:
				glow.draw_rect(r.grow(1.0), UIPalette.INK)
			for r: Rect2 in [Rect2(0, 0, sz.x, 1), Rect2(0, sz.y - 1, sz.x, 1), Rect2(0, 0, 1, sz.y), Rect2(sz.x - 1, 0, 1, sz.y)]:
				glow.draw_rect(r, UIPalette.GOLD))
		b.add_child(glow)
		_glows.append(glow)
	return b


func _process(_delta: float) -> void:
	if visible:
		_follow()
		var k := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * GLOW_PULSE)
		for g in _glows:
			g.modulate.a = lerpf(0.35, 1.0, k)
		# The stock changed meanwhile (goods came in, a site took some): the
		# cost row again.
		if _info_args.size() == 6 and _stock_key(_info_args[5]) != _info_stock:
			callv("_show_info", _info_args)
	if not _news_queue.is_empty() and not (_news_tween and _news_tween.is_running()) and not _settlement_away():
		_show_news(_news_queue.pop_front())


# ---------------------------------------------------------------------------
# New buildings: the note and the pulse
# ---------------------------------------------------------------------------

## A craft's building can be ordered for the first time (Zones.unlocked,
## through Zones.RING_GROUP): "The forge can be built now" on screen, and a pulsing
## frame round it the first time a ring offers it.
func announce_unlock(building: String) -> void:
	_fresh[building] = true
	if not _news_queue.has(building):
		_news_queue.append(building)


## The note's words while it shows ("" none) - for checks.
func news_text() -> String:
	if _news_tween and _news_tween.is_running():
		return _news_text.text
	return ""


## Whether `building` still waits for its first pulse in a ring.
func is_fresh(building: String) -> bool:
	return _fresh.has(building)


## The fresh buildings this ring offered have had their pulse.
func _forget_fresh() -> void:
	for t in _fresh_shown:
		_fresh.erase(t)
	_fresh_shown.clear()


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
	# Beside the ring, not in it: the ring hides while closed.
	if get_parent():
		get_parent().add_child.call_deferred(_news)
	else:
		add_child(_news)


func _show_news(building: String) -> void:
	_news_icon.texture = _icon(building)
	_news_text.text = "The %s can be built now" % NEWS_NAMES.get(building, Buildings.building_name(building).to_lower())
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


func _follow() -> void:
	if camera == null:
		return
	if camera.is_position_behind(world_point):
		close()
		return
	var c := camera.unproject_position(world_point)
	c = c.round()
	for b in _buttons:
		b.position = (c + (b.get_meta("offset") as Vector2)).round()
	var r := _disc_radius()
	_disc.position = c - Vector2(r, r)
	_disc.size = Vector2(r, r) * 2.0
	_panel.reset_size()
	var ps := _panel.get_combined_minimum_size()
	ps.x = maxf(ps.x, 90.0)
	_panel.size = ps
	_panel.position = (c + Vector2(-ps.x * 0.5, r + 3.0)).floor()


func _disc_radius() -> float:
	return _radius + BUTTON * 0.5 + DISC_PAD


func _inner_radius() -> float:
	return maxf(_radius - BUTTON * 0.5 - DISC_PAD, 4.0)


## Dark band with the theme's frame lines behind the buttons. The middle
## stays open, so the cell and its preview band show through.
func _draw_disc() -> void:
	if _disc_tex:
		_disc.draw_texture(_disc_tex, Vector2.ZERO)


## The band as pixel art (a drawn arc would be smoother than the UI's
## pixels): `ro` and `ri` its outer and inner radius; along the outer edge
## an ink line, then a frame line, along the inner one a frame line, then
## ink inside the hole.
func _disc_texture(ro: int, ri: int) -> Texture2D:
	var key := Vector2i(ro, ri)
	if not _discs.has(key):
		var img := Image.create_empty(ro * 2, ro * 2, false, Image.FORMAT_RGBA8)
		var band := Color(UIPalette.BG, 0.92)
		for y in ro * 2:
			for x in ro * 2:
				var d := Vector2(x + 0.5 - ro, y + 0.5 - ro).length()
				if d >= ro or d < ri - 1:
					continue
				var col := band
				if d >= ro - 1 or d < ri:
					col = UIPalette.INK
				elif d >= ro - 2 or d < ri + 1:
					col = UIPalette.FRAME
				img.set_pixel(x, y, col)
		_discs[key] = ImageTexture.create_from_image(img)
	return _discs[key]


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and (event as InputEventKey).pressed \
			and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


func _icon(t: String) -> Texture2D:
	if ICONS.has(t):
		var path: String = ICON_DIR % ICONS[t]
		if ResourceLoader.exists(path):
			return load(path)
	var key := "cross" if t == "" else (t if t in ["storage", "training_camp", "carpenter", "campfire", "boatyard", "ox_station", "stone_tower",
		Zones.PALISADE, Zones.PALISADE_OFF] else "hut")
	if not _drawn.has(key):
		# The boatyard: the boat its queue builds (ProductionQueue).
		if key == "boatyard":
			_drawn[key] = ProductionQueue.boat_icon()
		elif key == Zones.PALISADE_OFF:
			_drawn[key] = _draw_icon(_overlay(PALISADE, CROSS))
		else:
			_drawn[key] = _draw_icon({"cross": CROSS, "storage": STORE, "hut": HUT, "training_camp": SPEARS,
				"carpenter": HAMMER, "campfire": FIRE, "ox_station": OX, "stone_tower": TOWER, Zones.PALISADE: PALISADE}[key])
	return _drawn[key]


## Icon rows `top` drawn over `under` (its blank pixels let `under` through).
static func _overlay(under: Array, top: Array) -> Array:
	var out: Array = []
	for y in under.size():
		var row := ""
		for x in String(under[y]).length():
			var ch := String(top[y])[x]
			row += String(under[y])[x] if ch == "." else ch
		out.append(row)
	return out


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
