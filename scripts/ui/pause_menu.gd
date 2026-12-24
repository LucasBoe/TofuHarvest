class_name PauseMenu
extends CanvasLayer
## Esc pause menu: pauses the game (the whole tree; this menu keeps running)
## behind a dimmed screen, with Resume, Settings, Chronicle (the campaign's
## book: Campaign) and Quit. Settings lists
## level sliders (add_slider) and on/off options (add_toggle), which are saved
## in user://settings.cfg and applied again on the next start. Esc goes back from Settings, then
## resumes.

const SAVE_PATH := "user://settings.cfg"
const SECTION := "display"
const DIM := Color(0.02, 0.015, 0.015, 0.6)

var _main_page: VBoxContainer
var _settings_page: VBoxContainer
var _toggles: VBoxContainer
var _dim: ColorRect
var _title: Label
var _config := ConfigFile.new()
## Off: the game runs on behind it (others are playing too).
var pauses := true


func _init() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_config.load(SAVE_PATH) # a missing file just leaves the defaults
	_dim = ColorRect.new()
	_dim.color = DIM
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE # (beside the panel: the dimmed screen takes the clicks)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(120, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	_title = Label.new()
	_title.theme_type_variation = "TitleLabel"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	box.add_child(HSeparator.new())
	_main_page = VBoxContainer.new()
	_main_page.add_theme_constant_override("separation", 3)
	box.add_child(_main_page)
	_add_button(_main_page, "Resume", close)
	_add_button(_main_page, "Settings", _show_settings.bind(true))
	_add_button(_main_page, "Chronicle", Campaign.open_book)
	_add_button(_main_page, "Quit", func() -> void: get_tree().quit())
	_settings_page = VBoxContainer.new()
	_settings_page.add_theme_constant_override("separation", 3)
	box.add_child(_settings_page)
	_toggles = VBoxContainer.new()
	_toggles.add_theme_constant_override("separation", 0)
	_settings_page.add_child(_toggles)
	_settings_page.add_child(HSeparator.new())
	_add_button(_settings_page, "Back", _show_settings.bind(false))
	_show_settings(false)


func is_open() -> bool:
	return visible


func open() -> void:
	_show_settings(false)
	visible = true
	get_tree().paused = pauses
	# (Paused, the controls don't set the cursor: hidden in a cutscene, it
	# comes back here; they hide it again once play goes on.)
	PixelCursor.show(&"pointer")


func close() -> void:
	visible = false
	get_tree().paused = false


## A setting: a 0..1 level under `key` in `section`, shown as a slider with
## its percentage; `default` until changed. `apply` runs now with the saved
## (or default) value, and again whenever it is moved. `text` (value -> words)
## shows instead of the percentage, with room for `widest`. `live`: moving it
## clears the dimmed screen, to see what it does. Words need room: then the
## slider gets a line of its own, as wide as the menu. Returns its row.
func add_slider(section: String, key: String, label: String, default: float, apply: Callable,
		text := _percent, widest := "100%", live := false) -> Control:
	var v: float = _config.get_value(section, key, default)
	apply.call(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var name_label := Label.new()
	name_label.text = label
	row.add_child(name_label)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.value = v
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	var own_line := text != _percent
	if own_line:
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		row.add_child(s)
	var pct := Label.new()
	# Room for the widest (the slider doesn't shift as the number changes).
	pct.custom_minimum_size.x = ceilf(pct.get_theme_font("font").get_string_size(widest,
		HORIZONTAL_ALIGNMENT_LEFT, -1, pct.get_theme_font_size("font_size")).x)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct.text = text.call(v)
	row.add_child(pct)
	s.value_changed.connect(func(nv: float) -> void:
		apply.call(nv)
		pct.text = text.call(nv)
		if live:
			_dim.color.a = 0.0
		_config.set_value(section, key, nv)
		_config.save(SAVE_PATH))
	if not own_line:
		_toggles.add_child(row)
		return row
	var both := VBoxContainer.new()
	both.add_theme_constant_override("separation", 0)
	both.custom_minimum_size.x = 148
	both.add_child(row)
	s.custom_minimum_size.y = 12
	both.add_child(s)
	_toggles.add_child(both)
	return both


static func _percent(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


## A setting: one of `options` ([saved as, shown as] each) under `key` in
## `section`, `default` until changed; `apply` gets what it is saved as.
func add_choice(section: String, key: String, label: String, options: Array, default: String,
		apply: Callable, live := false) -> void:
	var now: String = _config.get_value(section, key, default)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var name_label := Label.new()
	name_label.text = label
	row.add_child(name_label)
	var pick := OptionButton.new()
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.focus_mode = Control.FOCUS_NONE
	var at := 0
	for i in options.size():
		pick.add_item(options[i][1])
		if options[i][0] == now:
			at = i
	pick.select(at)
	apply.call(options[at][0])
	row.add_child(pick)
	pick.item_selected.connect(func(i: int) -> void:
		apply.call(options[i][0])
		if live:
			_dim.color.a = 0.0
		_config.set_value(section, key, options[i][0])
		_config.save(SAVE_PATH))
	_toggles.add_child(row)


## A divider line between groups of settings.
func add_separator() -> void:
	_toggles.add_child(HSeparator.new())


## A setting: on/off under `key`, `default` until changed. `apply` runs now
## with the saved (or default) value, and again whenever it is switched.
func add_toggle(key: String, label: String, default: bool, apply: Callable) -> void:
	var on: bool = _config.get_value(SECTION, key, default)
	apply.call(on)
	var c := CheckBox.new()
	c.text = label
	c.button_pressed = on
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(func(v: bool) -> void:
		apply.call(v)
		_config.set_value(SECTION, key, v)
		_config.save(SAVE_PATH))
	_toggles.add_child(c)


## The game running on behind it, its controls would get the keys first: Esc
## would never close the menu, the others would order people about.
func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if not visible or pauses or k == null or DevConsole.is_open() or DevConsole.is_toggle_key(k):
		return
	_unhandled_input(k)
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_ESCAPE:
		if _settings_page.visible:
			_show_settings(false)
		else:
			close()
		get_viewport().set_input_as_handled()


func _show_settings(on: bool) -> void:
	_settings_page.visible = on
	_dim.color = DIM
	_main_page.visible = not on
	_title.text = "Settings" if on else ("Paused" if pauses else "Menu")


func _add_button(page: Control, text: String, pressed: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(pressed)
	page.add_child(b)
