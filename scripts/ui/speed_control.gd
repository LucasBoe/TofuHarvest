class_name SpeedControl
extends HBoxContainer
## Pause / 1x / 2x / 4x / 8x toggle buttons (HudButton style). Clicking calls
## `set_speed`; `show_speed` keeps the buttons in sync with keyboard changes.

const SPEEDS := [0.0, 1.0, 2.0, 4.0, 8.0]
const LABELS := ["II", "1x", "2x", "4x", "8x"]
const KEYS := ["P", "1", "2", "3", "4"]

## Called with the chosen speed (0 = paused).
var set_speed: Callable
var _buttons: Array[Button] = []


func _ready() -> void:
	add_theme_constant_override("separation", 1)
	var group := ButtonGroup.new()
	for i in SPEEDS.size():
		var b := Button.new()
		b.theme_type_variation = "HudButton"
		b.text = LABELS[i]
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = ("Pause" if i == 0 else "Speed " + LABELS[i]) + " [" + KEYS[i] + "]"
		b.pressed.connect(func() -> void:
			if set_speed.is_valid():
				set_speed.call(SPEEDS[i]))
		add_child(b)
		_buttons.append(b)
	show_speed(Engine.time_scale)


func show_speed(s: float) -> void:
	_shown = s
	var i := SPEEDS.find(s)
	if i >= 0:
		# (Without a signal the ButtonGroup does not let the others go.)
		for k in _buttons.size():
			_buttons[k].set_pressed_no_signal(k == i)


## The speed as last shown: a change from elsewhere (a talk holds the game
## at 1x: LevelTalk.hold_speed) shows too.
var _shown := -1.0


func _process(_delta: float) -> void:
	if Engine.time_scale != _shown:
		show_speed(Engine.time_scale)
