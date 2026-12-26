extends PanelContainer
## The trips of an ox carriers' station (OxCarts), popped out beside its panel:
## a row per place it can drive to, a button per good. Lit, the good goes
## there. The place's name switches the whole row (none picked: stone).
## Over them, what lies in the station's own stores. The panel's "Trips"
## button opens and closes it; a station without any trips opens it by itself.

const OX_CARTS := preload("res://scripts/core/village/ox_carts.gd")
const REFRESH := 0.25
const CELL := Vector2(19, 18)
const OFF := Color(0.42, 0.4, 0.38, 0.75)
const LIT := Color("f2c14e")
const NAME_COLOR := Color("e8cf9a")
const NAME_OFF := Color("9a8f80")

var map: Land
## The station's panel: it stands beside it.
var beside: Control
var _cart: OX_CARTS.Cart
var _grid: GridContainer
var _shown: Array = []
var _timer := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := Label.new()
	title.text = "Trips"
	title.theme_type_variation = "TitleLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Button.new()
	close.text = "x"
	close.theme_type_variation = "HudButton"
	close.focus_mode = Control.FOCUS_NONE
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(open.bind(null))
	head.add_child(close)
	box.add_child(HSeparator.new())
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 1)
	_grid.add_theme_constant_override("v_separation", 2)
	box.add_child(_grid)
	var note := Label.new()
	note.text = "Up to %d at once, the places in turn, by day.\n[RMB] a place's building: on or off." % OX_CARTS.CAP
	note.theme_type_variation = "DimLabel"
	box.add_child(note)
	visible = false


## The building picked (Land.selected_building_changed): a station nobody told
## where to drive opens it, anything else closes it.
func show_building(b: PlacedBuilding) -> void:
	var c: OX_CARTS.Cart = map.ox_carts.cart_at(b) if b != null and map.ox_carts != null else null
	open(c if c != null and (c.trips.is_empty() or visible) else null)


func toggle(b: PlacedBuilding) -> void:
	open(null if visible else map.ox_carts.cart_at(b))


func open(c: OX_CARTS.Cart) -> void:
	_cart = c
	_shown = []
	visible = c != null
	_refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	_timer -= delta
	if _timer <= 0.0:
		_refresh()
	if beside:
		position = Vector2(beside.position.x + beside.size.x + 3.0, beside.position.y + beside.size.y - size.y)


func _refresh() -> void:
	_timer = REFRESH
	if _cart == null or not is_instance_valid(_cart) or map.ox_carts == null:
		visible = false
		return
	var carts: OX_CARTS = map.ox_carts
	var goods: Array = carts.goods_for(_cart)
	var home: Settlement = map.settlements[_cart.town]
	var spec := [goods, goods.map(func(r: String) -> int: return home.economy.amount(r)), _cart.trips.duplicate(true),
		carts.places(_cart).map(func(t: Settlement) -> int: return t.id)]
	if spec == _shown:
		return
	_shown = spec
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_grid.columns = goods.size() + 1
	var here := Label.new()
	here.text = "In store"
	here.theme_type_variation = "DimLabel"
	_grid.add_child(here)
	for r: String in goods:
		var n := Label.new()
		n.text = str(home.economy.amount(r))
		n.theme_type_variation = "DimLabel"
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_grid.add_child(n)
	for t: Settlement in carts.places(_cart):
		var place := Button.new()
		place.text = t.title
		place.flat = true
		place.alignment = HORIZONTAL_ALIGNMENT_LEFT
		place.focus_mode = Control.FOCUS_NONE
		place.add_theme_color_override("font_color", NAME_COLOR if carts.serves(_cart, t.id) else NAME_OFF)
		place.tooltip_text = "Drive to %s, or no more" % t.title
		place.pressed.connect(_place.bind(t.id))
		_grid.add_child(place)
		for r: String in goods:
			_grid.add_child(_good(t, r, carts.serves(_cart, t.id, r)))
	reset_size()


func _good(t: Settlement, res: String, on: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = CELL
	b.theme_type_variation = "HudButton"
	b.toggle_mode = true
	b.button_pressed = on
	b.focus_mode = Control.FOCUS_NONE
	b.icon = UIPalette.icon(BuildingDetails.ICON_DIR % BuildingDetails.ICON_FILE.get(res, res))
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(state, Color.WHITE if on or "hover" in state else OFF)
	if on:
		var mark := StyleBoxFlat.new()
		mark.bg_color = Color(LIT, 0.16)
		mark.border_color = LIT
		mark.set_border_width_all(1)
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(state, mark)
	b.tooltip_text = "%s to %s%s" % [Economy.good_name(res).capitalize().replace("_", " "), t.title, ": on" if on else ""]
	b.set_meta("trip", [t.id, res])
	b.pressed.connect(_pick.bind(t.id, res))
	return b


func _pick(town: int, res: String) -> void:
	map.ox_carts.toggle(_cart, town, res)
	_again()


func _place(town: int) -> void:
	map.ox_carts.toggle_place(_cart, town)
	_again()


## (Not while its button is still being pressed.)
func _again() -> void:
	_timer = 0.0

