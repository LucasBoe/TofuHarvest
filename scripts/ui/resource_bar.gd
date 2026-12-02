class_name ResourceBar
extends PanelContainer
## Top HUD bar: one icon + amount per settlement resource (WorldEconomy.START,
## in that order), then population. Follows WorldEconomy.changed; amounts
## flash on change.
## Anything else in the stock (intermediate goods like planks) is not shown.

const ICON_DIR := "res://sprites/icons/icon_%s.png"
## Resources whose icon file has a different name.
const ICON_FILE := {"reed": "grain"}
const ICON_SIZE := 24 # 12 px icons at 2x
const FLASH_TIME := 0.6

var economy: WorldEconomy
var _row: HBoxContainer
var _right: HBoxContainer
var _entries := {} # resource -> {label, tween}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme_type_variation = "HudBar"
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 12)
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
		_on_changed(r, economy.amount(r), 0)
	economy.changed.connect(_on_changed)


func _on_changed(resource: String, amount: int, delta: int) -> void:
	var e: Dictionary = _entries.get(resource, {})
	if e.is_empty():
		return
	(e.label as Label).text = str(amount)
	if delta != 0:
		_flash(e, delta)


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
	(e.box as Control).tooltip_text = "Population: %d villagers, %d beds" % [count, beds]
	e.base = UIPalette.XP if count >= beds else UIPalette.TEXT
	label.add_theme_color_override("font_color", e.base)
	if count != e.count:
		_flash(e, count - e.count)
		e.count = count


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
	label.custom_minimum_size.x = 36
	box.add_child(label)
	_row.add_child(box)
	return {"label": label, "tween": null, "box": box}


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
