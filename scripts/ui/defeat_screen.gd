extends CanvasLayer
## The end of a free game: nobody of the player's is left (Defeat). The view
## goes dark but for a glimpse of what still stands, with a line and what to do
## now: a new map, the Chronicle, or to stay and look round. The game runs on
## behind it.

const DARK := Color(0.02, 0.015, 0.02, 0.86)
const FADE := 1.6

signal new_map
signal chronicle

var _all: Control
var _sub: Label
var _buttons: HBoxContainer
var _fade: Tween


func _init() -> void:
	layer = 9 # (over the level's UI and prompts, under the pause menu: 20)
	visible = false
	_all = Control.new()
	_all.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_all)
	var dark := ColorRect.new()
	dark.color = DARK
	dark.mouse_filter = Control.MOUSE_FILTER_STOP # (no clicks into the world)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_all.add_child(dark)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_all.add_child(box)
	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.add_theme_font_size_override("font_size", 32) # (twice its native 16 px)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text = "Nobody is left"
	box.add_child(title)
	_sub = Label.new()
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.modulate = Color(1, 1, 1, 0.75)
	box.add_child(_sub)
	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(gap)
	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 6)
	box.add_child(_buttons)
	_button("New map", func() -> void: new_map.emit())
	_button("Chronicle", func() -> void: chronicle.emit())
	_button("Look around", close)


## Comes up slowly; `days`: how long the village stood.
func open(days: int) -> void:
	_sub.text = "Your village stood for %s." % ("a single day" if days <= 1 else "%d days" % days)
	visible = true
	_all.modulate.a = 0.0
	if _fade:
		_fade.kill()
	_fade = create_tween().set_ignore_time_scale()
	_fade.tween_property(_all, "modulate:a", 1.0, FADE)


func close() -> void:
	visible = false


func _button(text: String, pressed: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.x = 72
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(pressed)
	_buttons.add_child(b)
