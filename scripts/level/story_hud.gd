class_name StoryHud
extends CanvasLayer
## A scenario's words on screen, over the level and its UI:
##   objective(text)     the current goal, top left ("" hides it): a gold
##                       diamond, the words, a rule drawn out under them
##   hint(text)          a how-to line at the bottom ("" hides it), on a
##                       soft dark band; [LMB] [RMB] [MMB] [WHEEL] [KEY:W]
##                       [SEP] in it show the mouse / a key cap / a dot
##   note(text, secs)    a short line in the middle (a find, a score)
##   await fade(black, secs)        to black and back
##   await card(title, sub, secs)   a title over black (fades in and out)
##   await bars(on, secs)           cutscene bars in (or out) at top and
##                                  bottom; objective and hint step aside
## In the theme's native 1x, like the level's UI; no panels (HudGlyphs).

const FADE_TIME := 1.0
const NOTE_TIME := 2.2
## The cutscene bars' height: this much of the view, top and bottom.
const BAR_FRAC := 0.1
const BAR_TIME := 0.6
## The hint's band: its height, how far it fades out at the ends, and the
## room from its ends to the words.
const HINT_H := 21
const HINT_FADE := 26
const HINT_PAD := 22
## The objective: where it sits, how far its rule runs past the words.
const OBJECTIVE_AT := Vector2(10, 9)
const RULE_FADE := 28

var _objective: Label
var _objective_box: Control
var _objective_mark: TextureRect
var _objective_rule: NinePatchRect
## How far the objective has come in (0..1: it slides in, its rule draws out).
var _objective_in := 1.0
var _hint_text := ""
var _hint_box: Control
var _hint_back: NinePatchRect
var _hint_row: HBoxContainer
## The hint rises this many px as it comes.
var _hint_rise := 0.0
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
	_objective_box = _holder()
	_objective_rule = NinePatchRect.new()
	_objective_rule.texture = HudGlyphs.rule(RULE_FADE)
	_objective_rule.patch_margin_left = 1
	_objective_rule.patch_margin_right = RULE_FADE
	_objective_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_box.add_child(_objective_rule)
	_objective_mark = TextureRect.new()
	_objective_mark.texture = HudGlyphs.diamond()
	_objective_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_box.add_child(_objective_mark)
	_objective = _text_label(&"HeaderLabel") # (its own face: not a hint)
	_objective_box.add_child(_objective)
	_hint_box = _holder()
	_hint_back = NinePatchRect.new()
	_hint_back.texture = HudGlyphs.backdrop(HINT_H, HINT_FADE)
	_hint_back.patch_margin_left = HINT_FADE
	_hint_back.patch_margin_right = HINT_FADE
	_hint_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_box.add_child(_hint_back)
	_hint_row = HBoxContainer.new()
	_hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_row.add_theme_constant_override("separation", 3)
	_hint_box.add_child(_hint_row)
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


func _holder() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _text_label(style := &"") -> Label:
	return HudGlyphs.text_label("", style)


func objective(text: String) -> void:
	if text != _objective.text and text != "":
		# A new goal slides in from the left, its rule drawing out.
		_objective_in = 0.0
		create_tween().tween_property(self, "_objective_in", 1.0, 0.45) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_objective.text = text
	_objective_box.visible = text != "" and not _cinema
	_layout()


func hint(text: String) -> void:
	if text != _hint_text:
		_hint_text = text
		_build_hint(text)
		if text != "":
			_hint_rise = 4.0
			_hint_box.modulate.a = 0.0
			var t := create_tween().set_parallel()
			t.tween_property(self, "_hint_rise", 0.0, 0.25).set_ease(Tween.EASE_OUT)
			t.tween_property(_hint_box, "modulate:a", 1.0, 0.2)
	_hint_box.visible = text != "" and not _cinema
	_layout()


## The hint as last set ("" none).
func hint_text() -> String:
	return _hint_text


## The hint's row: words, and the mouse / key caps / dots its tokens name.
func _build_hint(text: String) -> void:
	HudGlyphs.fill_line(_hint_row, text)


func _process(_delta: float) -> void:
	_layout()


## The objective top left, the hint bottom middle (on whole pixels).
func _layout() -> void:
	var vs := _viewport_size()
	if _objective_box.visible:
		var ls := _objective.get_combined_minimum_size()
		_objective.size = ls
		var k := _objective_in
		_objective_box.position = (OBJECTIVE_AT - Vector2(10.0 * (1.0 - k), 0.0)).round()
		_objective_box.modulate.a = k
		_objective_mark.position = Vector2(0, roundf((ls.y - 9.0) * 0.5) - 1.0)
		_objective.position = Vector2(13, 0)
		_objective_rule.position = Vector2(4, ls.y - 1.0)
		_objective_rule.size = Vector2(roundf((ls.x + 10.0 + RULE_FADE) * k), 2)
	if _hint_box.visible:
		var row := _hint_row.get_combined_minimum_size()
		_hint_row.size = row
		var w := row.x + HINT_PAD * 2.0
		_hint_back.size = Vector2(w, HINT_H)
		_hint_row.position = Vector2(HINT_PAD, floorf((HINT_H - row.y) * 0.5))
		_hint_box.position = Vector2(roundf((vs.x - w) * 0.5), vs.y - HINT_H - 10.0 + roundf(_hint_rise))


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
## On a Level: the bars follow its cutscenes (Level.cutscene).
func _ready() -> void:
	var lvl := get_parent() as Level
	if lvl == null:
		return
	lvl.cutscene_changed.connect(func(on: bool) -> void: bars(on))
	if lvl.in_cutscene:
		bars(true, 0.0)


## Whether the bars are on (or on their way): a cutscene.
func cinema() -> bool:
	return _bars_on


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
		hint(_hint_text)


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


## Room for things pinned to the edge of the view (FocusMarker): the band,
## less the objective's strip at the top and the hint's at the bottom while
## they show.
func edge_room() -> Rect2:
	var b := view_band()
	if b.size.y <= 0.0:
		return b
	var top := b.position.y
	var bottom := b.end.y
	if _objective_box.visible:
		top = maxf(top, OBJECTIVE_AT.y + 24.0)
	if _hint_box.visible:
		bottom = minf(bottom, _viewport_size().y - HINT_H - 12.0)
	return Rect2(b.position.x, top, b.size.x, maxf(bottom - top, 0.0))


func _viewport_size() -> Vector2:
	return get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(960, 540)
