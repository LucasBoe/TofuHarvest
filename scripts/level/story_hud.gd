class_name StoryHud
extends CanvasLayer
## A scenario's words on screen, over the level and its UI:
##   objective(text)     the current goal, top left ("" hides it)
##   hint(text)          a how-to line at the bottom ("" hides it)
##   note(text, secs)    a short line in the middle (a find, a score)
##   await fade(black, secs)        to black and back
##   await card(title, sub, secs)   a title over black (fades in and out)
##   await bars(on, secs)           cutscene bars in (or out) at top and
##                                  bottom; objective and hint step aside
## In the theme's native 1x, like the level's UI.

const FADE_TIME := 1.0
const NOTE_TIME := 2.2
## The cutscene bars' height: this much of the view, top and bottom.
const BAR_FRAC := 0.1
const BAR_TIME := 0.6

var _objective: Label
var _objective_box: PanelContainer
var _hint: Label
var _hint_box: PanelContainer
var _note: Label
var _black: ColorRect
var _title: Label
var _sub: Label
var _note_tween: Tween
var _bar_top: ColorRect
var _bar_bottom: ColorRect
## The bars are in (or coming): objective and hint stay hidden.
var _cinema := false
## Where the bars are going (in: true), as last asked.
var _bars_on := false


func _init() -> void:
	name = "StoryHud"
	layer = 8 # over the level's UI (6), under the pause menu (20)
	_objective_box = _box(Control.PRESET_TOP_LEFT)
	_objective_box.position = Vector2(8, 8)
	_objective = _label(_objective_box)
	_hint_box = _box(Control.PRESET_CENTER_BOTTOM)
	_hint = _label(_hint_box)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note = Label.new()
	_note.theme_type_variation = "TitleLabel"
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_note.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_note.grow_vertical = Control.GROW_DIRECTION_BOTH
	_note.position.y -= 70
	_note.modulate.a = 0.0
	add_child(_note)
	_bar_top = _bar(Control.PRESET_TOP_WIDE)
	_bar_bottom = _bar(Control.PRESET_BOTTOM_WIDE)
	_black = ColorRect.new()
	_black.color = Color(0.02, 0.015, 0.02)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.modulate.a = 0.0
	add_child(_black)
	var center := VBoxContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_theme_constant_override("separation", 6)
	_black.add_child(center)
	_title = Label.new()
	_title.theme_type_variation = "TitleLabel"
	# Twice the title font's native 16 px: still whole pixels.
	_title.add_theme_font_size_override("font_size", 32)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_title)
	_sub = Label.new()
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.modulate = Color(1, 1, 1, 0.75)
	center.add_child(_sub)
	objective("")
	hint("")


func _bar(preset: Control.LayoutPreset) -> ColorRect:
	var b := ColorRect.new()
	b.color = Color(0.0, 0.0, 0.0)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.set_anchors_and_offsets_preset(preset)
	b.visible = false
	add_child(b)
	return b


func _box(preset: Control.LayoutPreset) -> PanelContainer:
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(preset)
	add_child(box)
	return box


func _label(box: PanelContainer) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(l)
	return l


func objective(text: String) -> void:
	_objective.text = text
	_objective_box.visible = text != "" and not _cinema


func hint(text: String) -> void:
	_hint.text = text
	_hint_box.visible = text != "" and not _cinema
	# Bottom middle, a little up (the box sizes to its text).
	_hint_box.reset_size()
	_hint_box.position = Vector2((_viewport_size().x - _hint_box.size.x) * 0.5, _viewport_size().y - _hint_box.size.y - 12)


func note(text: String, secs := NOTE_TIME) -> void:
	_note.text = text
	_note.reset_size()
	_note.position = Vector2((_viewport_size().x - _note.size.x) * 0.5, _viewport_size().y * 0.28)
	if _note_tween:
		_note_tween.kill()
	_note_tween = create_tween()
	_note_tween.tween_property(_note, "modulate:a", 1.0, 0.15)
	_note_tween.tween_interval(secs)
	_note_tween.tween_property(_note, "modulate:a", 0.0, 0.5)


## To black (`black`) or back, over `secs`.
func fade(black: bool, secs := FADE_TIME) -> void:
	_title.text = ""
	_sub.text = ""
	var t := create_tween()
	t.tween_property(_black, "modulate:a", 1.0 if black else 0.0, secs)
	await t.finished


## Cutscene bars: black bands slide in over the top and bottom of the view
## (`on`) or back out, over `secs`. From the moment they come until they are
## gone again, the objective and the hint are hidden (set meanwhile, they
## show once the bars are out). Asked for where they already are (or are
## going), nothing changes; asked to turn back halfway, they turn from where
## they are.
func bars(on: bool, secs := BAR_TIME) -> void:
	if on == _bars_on:
		return
	_bars_on = on
	var h := roundf(_viewport_size().y * BAR_FRAC)
	var vh := _viewport_size().y
	if on:
		_cinema = true
		_objective_box.visible = false
		_hint_box.visible = false
		if not _bar_top.visible:
			_bar_top.position.y = -h
			_bar_bottom.position.y = vh
	for b: ColorRect in [_bar_top, _bar_bottom]:
		b.visible = true
		b.size.y = h
	# (A later call's tween runs after this one, so it wins.)
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	t.tween_property(_bar_top, "position:y", 0.0 if on else -h, secs)
	t.tween_property(_bar_bottom, "position:y", vh - h if on else vh, secs)
	await t.finished
	if not on and not _bars_on:
		_cinema = false
		for b: ColorRect in [_bar_top, _bar_bottom]:
			b.visible = false
		objective(_objective.text)
		hint(_hint.text)


## A title over black: in, held `secs`, and (`clear`) back out to the level.
func card(title: String, sub: String, secs := 3.0, clear := true) -> void:
	var t := create_tween()
	t.tween_property(_black, "modulate:a", 1.0, 0.4 if _black.modulate.a < 1.0 else 0.0)
	await t.finished
	_title.text = title
	_sub.text = sub
	for l: Label in [_title, _sub]:
		l.modulate.a = 0.0
	var tin := create_tween().set_parallel()
	tin.tween_property(_title, "modulate:a", 1.0, 0.8)
	tin.tween_property(_sub, "modulate:a", 0.75, 0.8).set_delay(0.5)
	await get_tree().create_timer(secs + 1.3).timeout
	if not clear:
		return
	var tout := create_tween()
	tout.tween_property(_title, "modulate:a", 0.0, 0.5)
	tout.parallel().tween_property(_sub, "modulate:a", 0.0, 0.5)
	tout.tween_property(_black, "modulate:a", 0.0, FADE_TIME)
	await tout.finished
	_title.text = ""
	_sub.text = ""


## The part of the view the scene shows: between the cutscene bars (as far
## as they have come); empty while it is black (a fade, a card).
func view_band() -> Rect2:
	var s := _viewport_size()
	if _black.modulate.a > 0.05:
		return Rect2()
	var top := 0.0
	var bottom := s.y
	if _bar_top.visible:
		top = clampf(_bar_top.position.y + _bar_top.size.y, 0.0, s.y)
		bottom = clampf(_bar_bottom.position.y, top, s.y)
	return Rect2(0.0, top, s.x, bottom - top)


func _viewport_size() -> Vector2:
	return get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(960, 540)
