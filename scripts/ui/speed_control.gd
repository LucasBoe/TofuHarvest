class_name SpeedControl
extends HBoxContainer
## Pause / 1x / 2x / 4x / 8x toggle buttons (HudButton style). Clicking calls
## `set_speed`; `show_speed` keeps the buttons in sync with keyboard changes.

const SPEEDS := [0.0, 1.0, 2.0, 4.0, 8.0]
const LABELS := ["II", "1x", "2x", "4x", "8x"]
const KEYS := ["Space", "1", "2", "3", "4"]

## Called with the chosen speed (0 = paused).
var set_speed: Callable
var _buttons: Array[Button] = []


func _ready() -> void:
	add_theme_constant_override("separation", 2)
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
	var i := SPEEDS.find(s)
	if i >= 0:
		_buttons[i].set_pressed_no_signal(true)
