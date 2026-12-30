class_name PauseMenu
extends CanvasLayer
## Esc pause menu: pauses the game (the whole tree; this menu keeps running)
## behind a dimmed screen, with Resume, Settings, Chronicle (the campaign's
## book: Campaign) and Quit. Settings lists
## level sliders (add_slider) and on/off options (add_toggle), which are saved
## in user://settings.cfg and applied again on the next start. Esc goes back from Settings, then
## resumes.
##
## What would throw the running game away (Chronicle, Quit, the levels' key for
## a new map) asks first, with what is lost (`loses`, ask) - unless the game was
## just saved on the way out (free play: save_page, SaveGame), which adds Save
## and Load to the menu too.

const SAVE_PATH := "user://settings.cfg"
const SECTION := "display"
const DIM := Color(0.02, 0.015, 0.015, 0.6)

## What leaving now throws away, in a few words (-> String; "" or unset:
## nothing, no question). The level sets it (Level.leaving_loses).
var loses: Callable

## The question's page (ask), its words, its yes and what that does; asked
## from play, not from the menu: a no goes back there.
var _ask_page: VBoxContainer
var _ask_text: Label
var _ask_yes: Button
var _on_yes: Callable
var _from_play := false
## The clock while the tree stood paused behind the menu (play_time): s in
## all, and since when now (-1: it runs).
static var _stood := 0.0
static var _stopped_at := -1.0

## Free play: saves the game as he leaves (-> bool: it is safe), SaveKeeper.leave.
var _keep: Callable
var _level: Level
var _save_button: Button
var _slots_page: VBoxContainer
var _slot_rows: VBoxContainer
var _saving := false
var _stay_button: Button

var _main_page: VBoxContainer
var _settings_page: VBoxContainer
var _toggles: VBoxContainer
var _dim: ColorRect
var _title: Label
var _config := ConfigFile.new()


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
	_add_button(_main_page, "Chronicle", _leave.bind("Chronicle", "Leave", Campaign.open_book))
	_add_button(_main_page, "Quit", _leave.bind("Quit", "Quit", func() -> void: get_tree().quit()))
	_ask_page = VBoxContainer.new()
	_ask_page.add_theme_constant_override("separation", 3)
	box.add_child(_ask_page)
	_ask_text = Label.new()
	_ask_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ask_page.add_child(_ask_text)
	_ask_yes = _add_button(_ask_page, "", func() -> void: _on_yes.call())
	_stay_button = _add_button(_ask_page, "Stay", _stay)
	_slots_page = VBoxContainer.new()
	_slots_page.add_theme_constant_override("separation", 3)
	box.add_child(_slots_page)
	_slot_rows = VBoxContainer.new()
	_slot_rows.add_theme_constant_override("separation", 3)
	_slots_page.add_child(_slot_rows)
	_add_button(_slots_page, "Back", _show_settings.bind(false))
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
	get_tree().paused = true
	# (Paused, the controls don't set the cursor: hidden in a cutscene, it
	# comes back here; they hide it again once play goes on.)
	PixelCursor.show(&"pointer")
	if get_tree().paused and _stopped_at < 0.0:
		_stopped_at = _real_time()


func close() -> void:
	visible = false
	get_tree().paused = false
	_clock_on()


## Asks before `yes` is done, with what it throws away (`loses`; nothing:
## done at once). `title` heads the page, `yes_text` is the button that does
## it; the other stays: back to the menu, or to play if it was asked there.
func ask(title: String, yes_text: String, yes: Callable) -> void:
	var text: String = loses.call() if loses.is_valid() else ""
	if text == "":
		yes.call()
		return
	_from_play = not visible
	if _from_play:
		open()
	_question(title, text, yes_text, yes)


func _question(title: String, text: String, yes_text: String, yes: Callable) -> void:
	_stay_button.visible = true
	_ask_text.text = text
	_ask_yes.text = yes_text
	_on_yes = yes
	_main_page.visible = false
	_slots_page.visible = false
	_ask_page.visible = true
	_title.text = title


## Something to know, with one button to go on.
func tell(title: String, text: String) -> void:
	_from_play = true
	open()
	_question(title, text, "Go on", close)
	_stay_button.visible = false


## Leaves the game for good, saved first where it can be: then nothing is lost
## and nothing asked.
func _leave(title: String, yes_text: String, yes: Callable) -> void:
	if _keep.is_valid() and _keep.call():
		yes.call()
	else:
		ask(title, yes_text, yes)


# --- Save and Load (free play) -------------------------------------------------

## The menu gets Save and Load for `level`; `keep` saves it as he leaves.
func save_page(level: Level, keep: Callable) -> void:
	_level = level
	_keep = keep
	_save_button = _add_button(_main_page, "Save", _show_slots.bind(true))
	var load_button := _add_button(_main_page, "Load", _show_slots.bind(false))
	_main_page.move_child(_save_button, 1)
	_main_page.move_child(load_button, 2)


func _show_slots(saving: bool) -> void:
	_saving = saving
	_main_page.visible = false
	_ask_page.visible = false
	_slots_page.visible = true
	_title.text = "Save" if saving else "Load"
	for c in _slot_rows.get_children():
		_slot_rows.remove_child(c)
		c.queue_free()
	for slot in ([] if saving else [SaveGame.AUTO, SaveGame.AUTO_OLD]) + SaveGame.SLOTS:
		var h := SaveGame.head_of(slot)
		if h.is_empty() and not saving:
			continue
		var b := _add_button(_slot_rows, SaveGame.words(slot, h), _pick_slot.bind(slot, h))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if _slot_rows.get_child_count() == 0:
		var none := Label.new()
		none.text = "Nothing saved yet."
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_slot_rows.add_child(none)


func _pick_slot(slot: String, h: Dictionary) -> void:
	_from_play = false
	if not _saving:
		_question("Load", "What isn't saved will be lost.", "Load", _load_slot.bind(slot))
	elif h.is_empty():
		_save_to(slot)
	else:
		_question("Save", "Replace the game saved there?", "Replace", _save_to.bind(slot))


func _save_to(slot: String) -> void:
	var wrong := SaveGame.save(_level, slot)
	_show_slots(true)
	if wrong != "":
		_title.text = wrong


func _load_slot(slot: String) -> void:
	if not SaveGame.open(slot):
		_show_slots(false)
		_title.text = "Could not read it"


func _stay() -> void:
	if _from_play:
		close()
	else:
		_show_settings(false)


## Seconds on the real clock (whatever the game's speed), less those the
## game stood still behind this menu: what a story times by it doesn't run
## on while it is open.
static func play_time() -> float:
	return (_stopped_at if _stopped_at >= 0.0 else _real_time()) - _stood


static func _real_time() -> float:
	return Time.get_ticks_msec() / 1000.0


static func _clock_on() -> void:
	if _stopped_at >= 0.0:
		_stood += _real_time() - _stopped_at
		_stopped_at = -1.0


## (Left with the menu open: another scene follows.)
func _exit_tree() -> void:
	_clock_on()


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


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_ESCAPE:
		if _ask_page.visible:
			_stay()
		elif _settings_page.visible or _slots_page.visible:
			_show_settings(false)
		else:
			close()
		get_viewport().set_input_as_handled()


func _show_settings(on: bool) -> void:
	_ask_page.visible = false
	_slots_page.visible = false
	if _save_button and not on:
		var no := SaveGame.why_not(_level)
		_save_button.disabled = no != ""
		_save_button.tooltip_text = no
	_settings_page.visible = on
	_dim.color = DIM
	_main_page.visible = not on
	_title.text = "Settings" if on else "Paused"


func _add_button(page: Control, text: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(pressed)
	page.add_child(b)
	return b
