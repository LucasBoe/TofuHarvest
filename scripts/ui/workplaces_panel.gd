class_name WorkplacesPanel
extends PanelContainer
## Every workplace of the settlement the top bar shows, in one list (opened
## from the villager count in the top bar): what it makes, its name - click:
## selects it - its crew of the places it has, and the torch that stops it
## and starts it again (lit: they work), for those that can be stopped. At
## the bottom the helpers, free for whatever needs doing. Checked a few
## times a second while open; rebuilt only when that changed.

const ICON_DIR := "res://sprites/icons/icon_%s.png"
## What each workplace makes, as its icon.
const PRODUCT := {
	"woodcamp": "wood", "farm": "fields", "gatherers": "food", "fishers": "fish",
	"reedcamp": "grain", "digpit": "mud", "sawmill": "planks", "well": "water",
	"carpenter": "planks", "boatyard": "big_boat", "quarry": "stone", "forge": "tools",
	"ox_station": "coin",
}
const REFRESH := 0.25

var map: Land
## The settlement listed (the top bar's).
var town: Settlement

var _rows: VBoxContainer
var _timer := 0.0
var _shown: Array = []
var _icons := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(150, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	add_child(box)
	var title := Label.new()
	title.text = "Workplaces"
	title.theme_type_variation = "TitleLabel"
	box.add_child(title)
	box.add_child(HSeparator.new())
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 1)
	box.add_child(_rows)
	visible = false


## Opens (below `at`, the villager count on screen) or shuts the list.
func toggle(at: Rect2) -> void:
	visible = not visible
	if visible:
		move_to_front() # (over the hints at the top)
		position = Vector2(at.position.x, at.end.y + 4.0).floor()
		_shown = []
		_refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	_timer -= delta
	if _timer <= 0.0:
		_refresh()


## Each listed workplace: [building, name, crew, places, torch ("", "on",
## "off")], then the helpers' count.
func _spec() -> Array:
	var out: Array = []
	if town == null:
		return out
	var v := town.villagers
	var places: Array = v.village.buildings.filter(func(b: PlacedBuilding) -> bool:
		return Villagers.STAFF.has(b.def_id) and is_instance_valid(b.node))
	places.sort_custom(func(a: PlacedBuilding, b: PlacedBuilding) -> bool:
		return a.display_name() < b.display_name())
	for b: PlacedBuilding in places:
		var info := v.building_info(b)
		var torch := ""
		if v.can_stop(b):
			torch = "off" if v.stopped.has(b) else "on"
		out.append([b, b.display_name(), int(info.workers), int(info.max_workers), torch])
	out.append(v.helper_names().size())
	return out


func _refresh() -> void:
	_timer = REFRESH
	var spec := _spec()
	if spec == _shown:
		return
	_shown = spec
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	if spec.size() <= 1:
		var none := Label.new()
		none.text = "No workplaces yet."
		none.theme_type_variation = "DimLabel"
		_rows.add_child(none)
	for i in spec.size() - 1:
		_add_place(spec[i])
	_rows.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var t := _icon_rect("villagers")
	if t:
		row.add_child(t)
	var l := Label.new()
	l.text = "Helpers"
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var n := Label.new()
	n.text = str(spec[-1])
	n.theme_type_variation = "GoldLabel"
	row.add_child(n)
	_rows.add_child(row)
	reset_size()


func _add_place(p: Array) -> void:
	var b: PlacedBuilding = p[0]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var t := _icon_rect(PRODUCT.get(b.def_id, "tools"))
	if t:
		row.add_child(t)
	var link := LinkButton.new()
	link.text = p[1]
	link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	link.focus_mode = Control.FOCUS_NONE
	link.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	link.add_theme_color_override("font_color", BuildingDetails.NAME_COLOR)
	link.add_theme_color_override("font_hover_color", BuildingDetails.NAME_HOVER)
	link.pressed.connect(func() -> void: map.set_selected_building(b))
	row.add_child(link)
	var crew := Label.new()
	crew.text = "%d / %d" % [p[2], p[3]] if int(p[3]) > 0 else str(p[2])
	crew.theme_type_variation = "GoldLabel" if p[4] != "off" else "DimLabel"
	crew.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(crew)
	# (A slot of the torch's size for those without one: the counts line up.)
	var torch := Button.new()
	torch.custom_minimum_size = Vector2(16, 16)
	torch.focus_mode = Control.FOCUS_NONE
	torch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if p[4] == "":
		torch.flat = true
		torch.disabled = true
		torch.modulate.a = 0.0
	else:
		torch.theme_type_variation = "SlotButton"
		torch.icon = _icon("torch_lit" if p[4] == "on" else "torch_out")
		torch.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		torch.toggle_mode = true
		torch.set_pressed_no_signal(p[4] == "on")
		torch.tooltip_text = "Stop work" if p[4] == "on" else "Resume work"
		torch.pressed.connect(func() -> void:
			town.villagers.set_stopped(b, p[4] == "on")
			_timer = 0.0)
	row.add_child(torch)
	_rows.add_child(row)


func _icon(id: String) -> Texture2D:
	if not _icons.has(id):
		_icons[id] = UIPalette.icon(ICON_DIR % id)
	return _icons[id]


func _icon_rect(id: String) -> TextureRect:
	var tex := _icon(id)
	if tex == null:
		return null
	var t := TextureRect.new()
	t.texture = tex
	t.stretch_mode = TextureRect.STRETCH_KEEP
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return t
