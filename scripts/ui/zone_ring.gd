class_name ZoneRing
extends Control
## Ring of building buttons around a cell's center (the lord's building
## order, see WorldZones). Follows its world point while the camera moves.
## Buildings the terrain rules out stay visible but locked; hovering one names
## it and why it is locked. Closes on a pick, Esc, or a click elsewhere.
##
## Readability on busy terrain: the buttons sit on a dark framed band (theme
## palette), and an info panel (theme PanelContainer) below the ring always
## names the cell, or the hovered building and why it is locked.
##
## Sizes are in UI pixels (the theme's native 1x; the project's stretch
## scales the whole view to the window).

## Building id (Buildings.PLACEABLE), "" = cancel the plan / nothing hovered.
signal picked(building: String)
signal hovered(building: String)
signal closed

## Smallest ring radius; it grows so the buttons never overlap.
const MIN_RADIUS := 31.0
const BUTTON := 26.0
const BUTTON_GAP := 4.0
## Backdrop band around the buttons.
const DISC_PAD := 5.0
const ICON_DIR := "res://sprites/icons/icon_%s.png"
## Resource -> icon file, where they differ (cost row).
const RESOURCE_ICON := {"reed": "grain"}
const COST_ICON := 12
## Building -> icon file of what it yields (hut, storage, training camp and cancel are drawn
## below).
const ICONS := {
	"reedcamp": "grain",
	"farm": "fields",
	"gatherers": "food",
	"food_storage": "food",
	"fishers": "water",
	"woodcamp": "wood",
	"digpit": "mud",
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
const PIXEL_COLORS := {
	"k": Color("120c10"), "r": Color("c9a45a"), "R": Color("e6cf9c"),
	"w": Color("8a6a44"), "d": Color("3a2418"), "x": Color("d24a40"),
	"m": Color("d6dae0"),
}

## Where the ring sits: a world point, projected each frame by `camera`.
var world_point := Vector3.ZERO
var camera: Camera3D
## Stock the cost row is checked against (set by Main; null: no check).
var economy: WorldEconomy
var _disc: Control
var _panel: PanelContainer
var _title: Label
## The hovered building's cost: amount + resource icon per resource.
var _cost: HBoxContainer
var _detail: Label
var _buttons: Array[Button] = []
## Shown while no button is hovered (the cell's terrain).
var _cell_title := ""
## Ring radius for the current number of buttons.
var _radius := MIN_RADIUS

var _drawn: Dictionary = {}
## The band behind the buttons, per [outer, inner] radius (_disc_texture).
var _discs := {}
var _disc_tex: Texture2D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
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


## Opens around `point` with WorldZones.options() entries; `title` names the
## cell (its terrain) in the info panel.
func open(point: Vector3, options: Array, title := "") -> void:
	world_point = point
	_cell_title = title
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	var n := options.size()
	_radius = ceilf(maxf(MIN_RADIUS, n * (BUTTON + BUTTON_GAP) / TAU))
	for i in n:
		var o: Dictionary = options[i]
		var b := _make_button(o)
		add_child(b)
		# Start at the top, clockwise; a single option sits on top.
		var a := -PI * 0.5 + TAU * i / maxf(n, 1)
		b.set_meta("offset", Vector2(cos(a), sin(a)) * _radius - Vector2(BUTTON, BUTTON) * 0.5)
		_buttons.append(b)
	_disc_tex = _disc_texture(int(_disc_radius()), int(_inner_radius()))
	_disc.queue_redraw()
	_show_info()
	visible = true
	_follow()


## Info panel text: the hovered building (`name`, empty: the cell itself) and
## why it is locked (`reason`, empty: available). Available buildings show how
## many fit when the cell has fewer slots than usual (e.g. a river).
## `building` (Buildings.PLACEABLE id) adds its cost row.
func _show_info(name_text := "", reason := "", ok := true, slots := 0, max_slots := 0, building := "") -> void:
	_show_cost(building)
	if name_text == "":
		_title.text = _cell_title if _cell_title != "" else "Build here"
		_detail.text = "Choose a building" if _buttons.any(func(b: Button) -> bool: return not b.disabled) \
			else "Nothing fits here"
		_detail.theme_type_variation = "DimLabel"
		_detail.remove_theme_color_override("font_color")
	else:
		_title.text = name_text
		_detail.text = "Click to plan" if ok else reason
		if ok and max_slots > 1:
			_detail.text = "%d of %d slots free - click to plan" % [slots, max_slots]
		_detail.theme_type_variation = ""
		_detail.add_theme_color_override("font_color", UIPalette.HP if ok else UIPalette.XP)


## Fills the cost row (amount + icon per resource); hidden for no building.
## Amounts the stock can't cover right now are red (sites already planned
## don't reserve stock, so they aren't counted).
func _show_cost(building: String) -> void:
	for c in _cost.get_children():
		_cost.remove_child(c)
		c.queue_free()
	var cost: Dictionary = Buildings.PLACEABLE.get(building, {}).get("cost", {})
	_cost.visible = not cost.is_empty()
	for r: String in cost:
		# Amount and icon sit tight together; the pairs further apart.
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 1)
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cost.add_child(pair)
		var v := Label.new()
		v.text = str(cost[r])
		v.theme_type_variation = "GoldLabel"
		if economy and economy.amount(r) < int(cost[r]):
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


## Simulates hovering the i-th button (dev screenshots).
func debug_hover(i: int) -> void:
	if i >= 0 and i < _buttons.size():
		_buttons[i].mouse_entered.emit()


## Index of the first available / locked button (-1: none).
func first_button(available: bool) -> int:
	for i in _buttons.size():
		if _buttons[i].disabled != available:
			return i
	return -1


func close() -> void:
	if not visible:
		return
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
	var name_text := "Cancel plan" if t == "" else Buildings.building_name(t)
	b.mouse_entered.connect(func() -> void:
		_show_info(name_text, o.reason, o.ok, o.get("slots", 0), o.get("max_slots", 0), t)
		hovered.emit(t if o.ok else ""))
	b.mouse_exited.connect(func() -> void:
		_show_info()
		hovered.emit(""))
	b.pressed.connect(func() -> void:
		picked.emit(t)
		close())
	return b


func _process(_delta: float) -> void:
	if visible:
		_follow()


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
	var key := "cross" if t == "" else (t if t in ["storage", "training_camp"] else "hut")
	if not _drawn.has(key):
		_drawn[key] = _draw_icon({"cross": CROSS, "storage": STORE, "hut": HUT, "training_camp": SPEARS}[key])
	return _drawn[key]


## The training camp's crossed spears (also the spearman queue's icon).
static func spears_icon() -> Texture2D:
	return _draw_icon(SPEARS)


static func _draw_icon(rows: Array) -> Texture2D:
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if PIXEL_COLORS.has(ch):
				img.set_pixel(x, y, PIXEL_COLORS[ch])
	return ImageTexture.create_from_image(img)
