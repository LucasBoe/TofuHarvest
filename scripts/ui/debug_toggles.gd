class_name DebugToggles
extends PanelContainer
## Small panel of on/off checkboxes for tuning (e.g. each fog / cloud layer).
## add_toggle("Swamp fog", true, func(on): ...) adds one row.

var _rows: VBoxContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 0)
	add_child(_rows)


func add_toggle(label: String, on: bool, apply: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = label
	c.button_pressed = on
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(func(v: bool) -> void: apply.call(v))
	_rows.add_child(c)
	return c
