class_name WorkplacesPanel
extends PanelContainer
## Everyone of the settlement the top bar shows, in one list: per workplace
## who works there, the helpers, then the soldiers living here. Opens as the
## mouse rests on the villager count or the figures beside it in the top bar
## and stays while the mouse is on it; a click there pins it. Names are links
## as on the building panels: hovered, they are outlined in the world, a click
## selects them (a workplace: its panel). Pinned, a torch per workplace stops
## it and starts it again (lit: they work), for those that can be stopped.
## Checked a few times a second while open; rebuilt only when that changed.

## What each workplace makes, as its icon.
const PRODUCT := {
	"woodcamp": "wood", "farm": "fields", "gatherers": "food", "fishers": "fish",
	"reedcamp": "grain", "digpit": "mud", "sawmill": "planks", "well": "water",
	"carpenter": "planks", "boatyard": "big_boat", "quarry": "stone", "forge": "tools",
	"charcoal": "coal", "healer": "herbs", "ropewalk": "rope",
	"ox_station": "coin",
}
const REFRESH_MS := 250
## The soldiers' icons by arm.
const ARM_ICON := {"spear": "spear", "shield": "shields", "axe": "battle_axes", "bow": "bows"}
## Real milliseconds the mouse rests on the bar's people before the list opens,
## and is away from both before it shuts (time to cross over to the names).
const OPEN_MS := 250
const SHUT_MS := 350
## Names go on to a new line past this many letters.
const NAMES_WIDE := 27

var map: Land
## The settlement listed (the top bar's).
var town: Settlement
var bar: ResourceBar
var pixel_view: PixelView

var _rows: VBoxContainer
var _next := 0 # (real ms: the list lives while the game is paused too)
var _shown: Array = []
var _pinned := false
## The mouse as last heard of (view pixels), and since when (real ms) it has
## been where it would open or shut the list (-1: it is not).
var _mouse := Vector2.INF
var _since := -1
## The person outlined in the world for the name under the mouse.
var _linked := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme_type_variation = "TooltipPanel"
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 1)
	add_child(_rows)
	visible = false


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse = (event as InputEventMouse).position


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_mouse = Vector2.INF


## Pins the list open below `at` (ResourceBar.people_rect), or shuts it.
func toggle(at: Rect2) -> void:
	_pinned = not _pinned
	if _pinned:
		_open(at)
	else:
		_shut()


func _open(at: Rect2) -> void:
	visible = true
	move_to_front() # (over the hints at the top)
	_shown = []
	_refresh()
	var wide := get_viewport_rect().size.x
	position = Vector2(clampf(at.position.x, 2.0, maxf(wide - size.x - 2.0, 2.0)), at.end.y + 2.0).floor()


func _shut() -> void:
	visible = false
	_since = -1
	_unlink()


func _process(_delta: float) -> void:
	if bar == null or not bar.is_visible_in_tree():
		if visible:
			_pinned = false
			_shut()
		return
	if not _pinned:
		_hover()
	if visible:
		if Time.get_ticks_msec() >= _next:
			_refresh()


## Opens and shuts the list by where the mouse is.
func _hover() -> void:
	var at := bar.people_rect()
	var on := at.has_point(_mouse)
	if visible: # (the gap between the bar and the list counts as on it)
		on = on or get_global_rect().grow(4.0).has_point(_mouse)
	if on == visible:
		_since = -1
		return
	var now := Time.get_ticks_msec()
	if _since < 0:
		_since = now
	elif now - _since >= (SHUT_MS if visible else OPEN_MS):
		_since = -1
		if visible:
			_shut()
		else:
			_open(at)


## What the list says: [header, rows of workplaces, rows of soldiers]. A row:
## {icon, what, building, who: [[who, name, note]], none: [words, bad], torch}.
func _spec() -> Array:
	if town == null:
		return []
	var v := town.villagers
	var work: Array = []
	var last: Array = []
	var staffed := {}
	for r: Dictionary in v.roster():
		var b: PlacedBuilding = r.building
		if b != null:
			staffed[b] = r.who
		elif r.title == "Helper":
			last.append(_row("@", "Helpers" if r.who.size() > 1 else "Helper", null, r.who))
		else:
			last.push_front(_row("@" + r.craft, r.title, null, r.who, ["no workplace", false] if r.craft != "" else []))
	var places: Array = Array(town.buildings()).filter(func(b: PlacedBuilding) -> bool:
		return is_instance_valid(b.node) and (Villagers.STAFF.has(b.def_id) or staffed.has(b)))
	places.sort_custom(func(a: PlacedBuilding, b: PlacedBuilding) -> bool:
		var ca := Buildings.craft_of(a.def_id) != ""
		var cb := Buildings.craft_of(b.def_id) != ""
		return ca if ca != cb else a.display_name() < b.display_name())
	for b: PlacedBuilding in places:
		var craft := Buildings.craft_of(b.def_id)
		var who: Array = staffed.get(b, [])
		var none := []
		if craft != "" and not who.any(func(p: Array) -> bool: return not p[2]):
			none = ["no " + Buildings.craft_name(craft).to_lower(), true]
		elif who.is_empty():
			none = ["stopped" if v.stopped.has(b) else "nobody", false]
		var row := _row("@" + craft if craft != "" else PRODUCT.get(b.def_id, "tools"), b.display_name(), b, who, none)
		if _pinned and v.can_stop(b):
			row.torch = "off" if v.stopped.has(b) else "on"
		work.append(row)
	var arms: Array = []
	for r: Dictionary in v.soldier_roster():
		var title: String = r.title
		if r.who.size() > 1:
			title = title.trim_suffix("man") + "men" if title.ends_with("man") else title + "s"
		arms.append(_row(ARM_ICON[r.arm], title, null, r.who))
	return [[v.population(), v.housing()], work + last, arms]


static func _row(icon: String, what: String, b: PlacedBuilding, who: Array, none := []) -> Dictionary:
	return {"icon": icon, "what": what, "building": b, "who": who, "none": none, "torch": ""}


func _refresh() -> void:
	_next = Time.get_ticks_msec() + REFRESH_MS
	var spec := _spec()
	if spec == _shown:
		return
	_shown = spec
	_unlink()
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	if spec.is_empty():
		return
	var head := _line("villagers")
	head.add_child(_label("%d villagers," % spec[0][0]))
	# Who has no bed, in red - else how many beds are left (none: red, as the
	# count in the bar; the user, 2026-12-23).
	var spare: int = int(spec[0][1]) - int(spec[0][0])
	if spare < 0:
		head.add_child(_label("%d homeless" % -spare, UIPalette.XP))
	elif spare == 0:
		head.add_child(_label("no beds free", UIPalette.XP))
	else:
		head.add_child(_label("%d %s free" % [spare, "bed" if spare == 1 else "beds"]))
	_rows.add_child(head)
	# The names line up behind the longest workplace.
	var wide := 0.0
	for r: Dictionary in spec[1] + spec[2]:
		wide = maxf(wide, ResourceBar._text_width(head.get_child(1) as Label, r.what))
	for part: Array in [spec[1], spec[2]]:
		if not part.is_empty():
			_rows.add_child(HSeparator.new())
		for r: Dictionary in part:
			_add_row(r, ceilf(wide) + 2.0)
	reset_size()


## A row: its icon, the workplace (a link) and the names, over several lines
## if there are many.
func _add_row(r: Dictionary, wide: float) -> void:
	var line := _line(r.icon)
	var b: PlacedBuilding = r.building
	var what: Control
	if b != null:
		what = _link(r.what, UIPalette.TEXT)
		(what as LinkButton).pressed.connect(func() -> void: map.set_selected_building(b))
	else:
		what = _label(r.what)
	what.custom_minimum_size.x = wide
	line.add_child(what)
	_rows.add_child(line)
	var first := line
	var letters := 0
	var who: Array = r.who
	for i in who.size():
		var p: Array = who[i]
		var n: String = p[1]
		if letters > 0 and letters + n.length() > NAMES_WIDE:
			line = _line("")
			var gap := Control.new()
			gap.custom_minimum_size.x = wide
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_child(gap)
			_rows.add_child(line)
			letters = 0
		letters += n.length() + 2
		var noted: bool = p[2] if p[2] is bool else int(p[2]) > 0
		line.add_child(_name_link(p[0], n + ("," if i < who.size() - 1 and not noted else "")))
		if p[2] is bool and p[2]:
			line.add_child(_label("apprentice", UIPalette.TEXT_DIM))
			letters += 11
		elif p[2] is int and p[2] > 0:
			var badge := TextureRect.new()
			badge.texture = Spearmen.badge_texture(p[2])
			badge.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_child(badge)
			letters += 4
	if not (r.none as Array).is_empty():
		line.add_child(_label(r.none[0], UIPalette.XP if r.none[1] else UIPalette.TEXT_DIM))
	if r.torch != "":
		var push := Control.new()
		push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		push.mouse_filter = Control.MOUSE_FILTER_IGNORE
		first.add_child(push)
		first.add_child(_torch(b, r.torch == "on"))


func _line(icon: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := TextureRect.new()
	t.texture = bar.picture(icon)
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(t)
	return h


func _label(text: String, color := UIPalette.TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = "TooltipLabel"
	l.add_theme_color_override("font_color", color)
	return l


func _link(text: String, color: Color) -> LinkButton:
	var b := LinkButton.new()
	b.text = text
	b.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", BuildingDetails.NAME_HOVER)
	b.add_theme_color_override("font_pressed_color", BuildingDetails.NAME_HOVER)
	return b


## A name to click: `who` a villager's index or a Spearmen.Spearman.
func _name_link(who: Variant, text: String) -> LinkButton:
	var b := _link(text, BuildingDetails.NAME_COLOR)
	b.pressed.connect(func() -> void:
		_unlink()
		map.set_selected_building(null)
		if who is int:
			town.villagers.select_worker(who)
		else:
			var sp := map.spearmen()
			sp.select(sp.index_of(who)))
	b.mouse_entered.connect(func() -> void:
		var sprite: Sprite3D = null
		if who is int:
			var w := town.villagers.worker(who)
			sprite = w.sprite if w else null
		else:
			sprite = (who as Spearmen.Spearman).sprite
		_unlink()
		if pixel_view and is_instance_valid(sprite) and sprite.is_visible_in_tree():
			pixel_view.set_link_outlines([], [sprite])
			_linked = true)
	b.mouse_exited.connect(_unlink)
	return b


func _unlink() -> void:
	if _linked and pixel_view:
		pixel_view.set_link_outlines([], [])
	_linked = false


func _torch(b: PlacedBuilding, lit: bool) -> Button:
	var torch := Button.new()
	torch.custom_minimum_size = Vector2(16, 14)
	torch.focus_mode = Control.FOCUS_NONE
	torch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	torch.flat = true
	torch.icon = bar.picture("torch_lit" if lit else "torch_out")
	torch.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for box: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		torch.add_theme_stylebox_override(box, StyleBoxEmpty.new())
	torch.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	torch.tooltip_text = "Stop work" if lit else "Resume work"
	torch.pressed.connect(func() -> void:
		town.villagers.set_stopped(b, lit)
		_next = 0)
	return torch
