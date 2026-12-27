class_name StoryHud
extends CanvasLayer
## A scenario's words on screen, over the level and its UI:
##   objective(text)     the current goal, top left ("" hides it): a gold
##                       diamond, the words, a rule drawn out under them
##   urgent(text)        a goal for a while (the night's: Chapter1), in
##                       red, at the bottom of the goals (the story's goal,
##                       its tasks and the quests' goals stay over it); ""
##                       takes it away.
##                       objective_text() is the story's own throughout
##   goal(key, text, lines)  a quest's own goal beside the story's (one
##                       running alongside; `key` names it), stacked under
##                       the story's goal and its tasks - a new one at the
##                       bottom, sliding in - with its own tasks under it
##                       ([text, done] each: its steps - counts, "Or ..."
##                       and "(optional)" are in the words); "" takes it away
##                       Every goal shows on screen. One with tasks folds: a
##                       click on its line hides its tasks (a fold mark and
##                       "done/all" beside it), another shows them again.
##                       auto_fold (Splintered Bog; the user, 2026-12-22:
##                       "Can we do something about the too many goals we
##                       have?"): only the goal in `focus` and red ones stand
##                       open, and ticked tasks go - unless he clicked it.
##                       A task ticked plays a soft tick, its line glows.
##   goal_done(key)      a quest's goal reached: its line flashes gold, its
##                       diamond turns to a tick, a chime - then it slides
##                       out. (A goal taken away ("") with every task ticked
##                       goes the same way; else it just goes.)
##   hint(text, owner)   a how-to line at the bottom ("" takes the owner's
##                       away), on a soft dark band; [LMB] [RMB] [MMB]
##                       [WHEEL] [KEY:W] [SEP] in it show the mouse / a key
##                       cap / a dot. Each owner (a quest, a lesson; the
##                       story's own: "story") has its own: the newest shows,
##                       the one under it comes back once it goes - an owner
##                       only ever takes away its own. `rank` puts one over
##                       the newer (a hint about the place the player is
##                       at: 1; others 0).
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
## The urgent goal's line (urgent()): its colour, and the room to it from
## the story's goal (and its tasks) over it.
const URGENT := Color("e2674a")
const URGENT_GAP := 5.0
## The room between one goal (and its tasks) and the next in the stack.
const GOAL_GAP := 5.0
## A goal's fold mark: this far after its words; "done/all" this far after
## the mark (folded); a goal's line a little brighter under the mouse.
const FOLD_GAP := 4.0
const COUNT_GAP := 3.0
const HOVER := Color(1.25, 1.2, 1.1)
## A goal reached (goal_done): its line's flash, how long it stays up
## (ticked, gold) before it slides out, and the slide.
const DONE_FLASH := Color(2.0, 1.75, 1.1)
const DONE_HOLD := 1.1
const DONE_OUT := 0.4
## Its chime and a task's tick (synthesized: _chime_stream, _tick_stream).
const CHIME_DB := -11.0
const TICK_DB := -15.0

var _objective: Label
## The story's goal, as last set (objective()), and the urgent one under it
## meanwhile (urgent(): "" none).
var _goal := ""
var _urgent := ""
var _objective_box: Control
## The urgent goal's line (under the story's): a red diamond, its words, a
## red rule; how far it has come in (0..1).
var _urgent_row: Control
var _urgent_label: Label
var _urgent_rule: NinePatchRect
var _urgent_in := 1.0
## A bar along the top of the screen (a level's own: Chapter I's resources):
## while it shows, the objective sits under it.
var top_bar: Control
var _objective_mark: TextureRect
var _objective_rule: NinePatchRect
## How far the objective has come in (0..1: it slides in, its rule draws out).
var _objective_in := 1.0
## The goal's tasks under it (tasks()): a ticked box and a line each.
var _tasks: VBoxContainer
var _task_lines: Array = []
## Quests' goals beside the story's (goal()), in the order they came (a new
## one at the bottom): each {key, text, lines, row, label, mark, rule, tasks,
## in (how far it has come in, 0..1)}.
var _side: Array[Dictionary] = []
## How tall the quests' goals are on screen (px), and the whole stack.
var _side_h := 0.0
var _stack_h := 0.0
## Goals folded shut (their tasks hidden): the story's by its words
## ("story:" + goal), a quest's by its key.
var _folded := {}
## See goal() in the header. `focus`: the goal (its key) that stands open.
var auto_fold := false
var focus := "":
	set(v):
		if v != focus:
			focus = v
			_show_goal()
## A ticked task stays this long before it goes (auto_fold).
const TICKED_HOLD := 3.0
## The story goal's fold: its click area, mark and "done/all".
var _story_fold: Dictionary
## The hints by owner, in the order they came ([owner, text]): the last
## shows.
var _hints: Array = []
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
var _chime: AudioStreamPlayer
var _tick: AudioStreamPlayer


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
	_tasks = VBoxContainer.new()
	_tasks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tasks.add_theme_constant_override("separation", 1)
	_tasks.visible = false
	_objective_box.add_child(_tasks)
	_story_fold = _fold_parts(_objective_box, _objective, func() -> String: return "story:" + _goal)
	_urgent_row = Control.new()
	_urgent_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_urgent_row.visible = false
	_objective_box.add_child(_urgent_row)
	_urgent_rule = NinePatchRect.new()
	_urgent_rule.texture = HudGlyphs.rule(RULE_FADE)
	_urgent_rule.patch_margin_left = 1
	_urgent_rule.patch_margin_right = RULE_FADE
	_urgent_rule.modulate = URGENT
	_urgent_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_urgent_row.add_child(_urgent_rule)
	var mark := TextureRect.new()
	mark.name = "Mark"
	mark.texture = HudGlyphs.diamond()
	mark.modulate = URGENT.lightened(0.2)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_urgent_row.add_child(mark)
	_urgent_label = _text_label(&"HeaderLabel")
	_urgent_label.add_theme_color_override("font_color", URGENT)
	_urgent_row.add_child(_urgent_label)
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
	if text != _goal and not _task_lines.is_empty():
		tasks([]) # (a goal's tasks go with it)
	if text != _goal:
		objective_urgent(false) # (the red goes with the goal)
	_goal = text
	_show_goal()


## The story's goal in the urgent red (until the next objective()), or plain.
func objective_urgent(on := true) -> void:
	if on:
		_objective.add_theme_color_override("font_color", URGENT)
		_objective_mark.modulate = URGENT.lightened(0.2)
		_objective_rule.modulate = URGENT
	else:
		_objective.remove_theme_color_override("font_color")
		_objective_mark.modulate = Color.WHITE
		_objective_rule.modulate = Color.WHITE


## A goal under the story's (and its tasks), in red, until called with ""
## (the story's stays as it is). objective_text() keeps giving the story's.
func urgent(text: String) -> void:
	if text == _urgent:
		return
	_urgent = text
	if text != "":
		_urgent_label.text = text
		_urgent_in = 0.0
		create_tween().tween_property(self, "_urgent_in", 1.0, 0.45) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_show_goal()


## A quest's goal beside the story's (see the header): `key` names it; new
## text for a key changes it in its place (sliding in again), "" takes it
## away; `lines` are its tasks, as tasks().
func goal(key: String, text: String, lines: Array = []) -> void:
	var i := _side_index(key)
	if text == "":
		if i >= 0:
			if _all_ticked(_side[i].lines):
				_finish(_side[i])
			else:
				(_side[i].row as Control).queue_free()
				_side.remove_at(i)
				_show_goal()
		return
	var g: Dictionary = _side[i] if i >= 0 else _goal_row(key)
	if i < 0:
		_side.append(g)
		# (The user, 2026-12-22: "make sure all new quests are always folded out" -
		# open till a click folds it.)
		_folded[key] = false
	if g.text != text:
		g.text = text
		(g.label as Label).text = text
		g.in = 0.0
		create_tween().tween_method(func(v: float) -> void: g.in = v, 0.0, 1.0, 0.45) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if lines != g.lines:
		var flips := _ticked(g.lines, lines) if i >= 0 else []
		g.lines = lines.duplicate(true)
		_fill_tasks(g.tasks, g.lines, flips)
	_show_goal()


## Quest `key`'s goal shown in the urgent red (the night's "Survive the
## night", with its steps under it), or back to the plain look.
func goal_urgent(key: String, on := true) -> void:
	var i := _side_index(key)
	if i < 0 or _side[i].leaving:
		return
	var g: Dictionary = _side[i]
	if bool(g.get("urgent", false)) != on:
		g["urgent"] = on
		_show_goal.call_deferred()
	if on:
		(g.label as Label).add_theme_color_override("font_color", URGENT)
		(g.mark as Control).modulate = URGENT.lightened(0.2)
		(g.rule as Control).modulate = URGENT
	else:
		(g.label as Label).remove_theme_color_override("font_color")
		(g.mark as Control).modulate = Color.WHITE
		(g.rule as Control).modulate = Color.WHITE


## Quest `key`'s goal reached (see the header): it flashes, is ticked, a
## chime, and it slides out. Nothing if it isn't up.
func goal_done(key: String) -> void:
	var i := _side_index(key)
	if i >= 0:
		_finish(_side[i])


## The index of quest `key`'s goal in the stack (not one on its way out);
## -1 none.
func _side_index(key: String) -> int:
	for k in _side.size():
		if _side[k].key == key and not _side[k].leaving:
			return k
	return -1


## Tasks that are all ticked (and some).
static func _all_ticked(lines: Array) -> bool:
	if lines.is_empty():
		return false
	for l: Array in lines:
		if not l[1]:
			return false
	return true


## The tasks (by place) ticked from `before` to `after`.
static func _ticked(before: Array, after: Array) -> Array:
	var out := []
	for k in mini(before.size(), after.size()):
		if not bool(before[k][1]) and bool(after[k][1]):
			out.append(k)
	return out


## A goal reached: gold words, the diamond a tick, every task ticked, a
## flash and the chime; it holds DONE_HOLD s, then slides out and goes.
## (Real time: the game's speed doesn't hurry it or hold it.)
func _finish(g: Dictionary) -> void:
	g.leaving = true
	var label: Label = g.label
	label.add_theme_color_override("font_color", UIPalette.GOLD)
	(g.mark as TextureRect).texture = HudGlyphs.tick_box(true)
	var lines: Array = []
	for l: Array in g.lines:
		lines.append([l[0], true])
	g.lines = lines
	_fill_tasks(g.tasks, lines)
	_play(_chime)
	var row: Control = g.row
	var t := create_tween().set_ignore_time_scale(true)
	t.tween_property(label, "modulate", DONE_FLASH, 0.06)
	t.tween_property(label, "modulate", Color.WHITE, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_interval(maxf(DONE_HOLD - 0.56, 0.0))
	t.tween_method(func(v: float) -> void: g.in = v, 1.0, 0.0, DONE_OUT) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		_side.erase(g)
		if is_instance_valid(row):
			row.queue_free()
		_show_goal())
	_show_goal()


func _play(p: AudioStreamPlayer) -> void:
	if p and p.is_inside_tree():
		p.pitch_scale = randf_range(0.98, 1.02)
		p.play()


## A quest's goal as last set (goal(); "" none - or on its way out).
func goal_text(key: String) -> String:
	var i := _side_index(key)
	return _side[i].text if i >= 0 else ""


## A quest goal's row, as the story's: a gold diamond, the words, a rule
## drawn out under them, its tasks under that.
func _goal_row(key: String) -> Dictionary:
	var row := Control.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_box.add_child(row)
	var rule := NinePatchRect.new()
	rule.texture = HudGlyphs.rule(RULE_FADE)
	rule.patch_margin_left = 1
	rule.patch_margin_right = RULE_FADE
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(rule)
	var mark := TextureRect.new()
	mark.texture = HudGlyphs.diamond()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mark)
	var label := _text_label(&"HeaderLabel")
	row.add_child(label)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 1)
	box.visible = false
	row.add_child(box)
	return {"key": key, "text": "", "lines": [], "row": row, "label": label, "mark": mark, "rule": rule,
		"tasks": box, "in": 1.0, "leaving": false, "fold": _fold_parts(row, label, func() -> String: return key)}


## A goal's fold (on `parent`, beside `label`): a click area over its line
## (a click folds or unfolds it: _folded[key.call()]), the fold mark and the
## "done/all" shown while folded. {hit, mark, count, key}.
func _fold_parts(parent: Control, label: Label, key: Callable) -> Dictionary:
	var hit := Control.new()
	hit.mouse_filter = Control.MOUSE_FILTER_STOP
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.visible = false
	parent.add_child(hit)
	var mark := TextureRect.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.visible = false
	parent.add_child(mark)
	var count := _text_label()
	count.add_theme_color_override("font_color", UIPalette.TEXT_DIM)
	count.visible = false
	parent.add_child(count)
	hit.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var k: String = key.call()
			_folded[k] = not folded(k)
			hit.accept_event()
			_show_goal())
	hit.mouse_entered.connect(func() -> void: label.modulate = HOVER)
	hit.mouse_exited.connect(func() -> void: label.modulate = Color.WHITE)
	return {"hit": hit, "mark": mark, "count": count, "key": key}


## A goal's fold laid out beside its words (at `at`, the words `ls` big):
## shown only for a goal with tasks; folded, "done/all" of `lines` after
## the mark. How far the line runs (px from the words' start).
func _place_fold(f: Dictionary, at: Vector2, ls: Vector2, lines: Array, shown: bool) -> float:
	var hit: Control = f.hit
	var mark: TextureRect = f.mark
	var count: Label = f.count
	var can := shown and not lines.is_empty()
	hit.visible = can
	mark.visible = can
	var shut := can and folded(f.key.call())
	count.visible = shut
	if not can:
		return ls.x
	mark.texture = HudGlyphs.fold(not shut)
	var ms := mark.texture.get_size()
	mark.size = ms
	mark.position = at + Vector2(ls.x + FOLD_GAP, roundf((ls.y - ms.y) * 0.5))
	var w := ls.x + FOLD_GAP + ms.x
	if shut:
		var done := 0
		for l: Array in lines:
			if l[1]:
				done += 1
		count.text = "%d/%d" % [done, lines.size()]
		var cs := count.get_combined_minimum_size()
		count.size = cs
		count.position = at + Vector2(w + COUNT_GAP, 0.0)
		w += COUNT_GAP + cs.x
	# (Over the diamond and the words, the mark and the count.)
	hit.position = at + Vector2(-13.0, -1.0)
	hit.size = Vector2(w + 13.0 + 2.0, ls.y + 2.0)
	return w


## Goal `key`'s tasks are folded away (a quest's key; the story's: "story:"
## and its words).
func folded(key: String) -> bool:
	if _folded.has(key) or not auto_fold or key.begins_with("story:"):
		return bool(_folded.get(key, false))
	var i := _side_index(key)
	return key != focus and not (i >= 0 and bool(_side[i].get("urgent", false)))


## What shows: the story's goal and its tasks, the quests' goals, then the
## urgent goal (if any) at the bottom.
func _show_goal() -> void:
	if _goal != _objective.text and _goal != "":
		# A new goal slides in from the left, its rule drawing out.
		_objective_in = 0.0
		create_tween().tween_property(self, "_objective_in", 1.0, 0.45) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_objective.text = _goal
	for c: Control in [_objective, _objective_mark, _objective_rule]:
		c.visible = _goal != ""
	_urgent_row.visible = _urgent != ""
	_objective_box.visible = (_goal != "" or _urgent != "" or not _side.is_empty()) and not _cinema
	_tasks.visible = not _task_lines.is_empty() and _goal != "" and not folded("story:" + _goal)
	_layout()


## `owner`'s hint: `text`, or "" to take it away (see the header). An owner
## that changes its words keeps its place among the others.
func hint(text: String, owner := "story", rank := 0) -> void:
	var i := -1
	for k in _hints.size():
		if _hints[k][0] == owner:
			i = k
	if text == "":
		if i >= 0:
			_hints.remove_at(i)
	elif i >= 0:
		_hints[i][1] = text
		_hints[i][2] = rank
	else:
		_hints.append([owner, text, rank])
	_show_hint()


## `owner`'s hint as it set it ("" none).
func hint_of(owner: String) -> String:
	for h: Array in _hints:
		if h[0] == owner:
			return h[1]
	return ""


## The newest hint of the highest rank on the band (none: hidden).
func _show_hint() -> void:
	var text := ""
	var top := -1
	for h: Array in _hints:
		if int(h[2]) >= top:
			top = int(h[2])
			text = h[1]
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


## The goal's tasks, under it: [text, done] each, done ones ticked and
## dimmed; [] none. Rebuilt only when they change.
func tasks(lines: Array) -> void:
	if lines == _task_lines:
		return
	var flips := _ticked(_task_lines, lines)
	_task_lines = lines.duplicate(true)
	_fill_tasks(_tasks, lines, flips)
	_tasks.visible = not lines.is_empty() and _goal != "" and not folded("story:" + _goal)
	_layout()


## `box`'s task rows: a ticked box and a line each ([text, done]; done ones
## ticked and dimmed). `ticked`: rows just ticked (by place) - they glow
## gold a moment, and a soft tick plays.
func _fill_tasks(into: VBoxContainer, lines: Array, ticked: Array = []) -> void:
	for c in into.get_children():
		c.queue_free()
	if not ticked.is_empty():
		_play(_tick)
	for n in lines.size():
		var l: Array = lines[n]
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 4)
		var box := TextureRect.new()
		box.texture = HudGlyphs.tick_box(l[1])
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(box)
		var t := _text_label()
		t.text = l[0]
		if l[1]:
			t.add_theme_color_override("font_color", UIPalette.TEXT_DIM)
		row.add_child(t)
		into.add_child(row)
		if auto_fold and l[1] and not _all_ticked(lines):
			row.visible = ticked.has(n)
			if row.visible:
				var gone := create_tween().set_ignore_time_scale(true).bind_node(row)
				gone.tween_interval(TICKED_HOLD)
				gone.tween_callback(func() -> void:
					row.visible = false
					_layout())
		if ticked.has(n):
			row.modulate = DONE_FLASH
			create_tween().set_ignore_time_scale(true).tween_property(row, "modulate", Color.WHITE, 0.7) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## The objective as last set ("" none): the story's, whatever stands in for
## it on screen.
func objective_text() -> String:
	return _goal


## The urgent goal over the story's on screen ("" none).
func urgent_text() -> String:
	return _urgent


## The hint on the band ("" none): the newest owner's (of the highest
## rank).
func hint_text() -> String:
	return _hint_text


## The hint's row: words, and the mouse / key caps / dots its tokens name.
func _build_hint(text: String) -> void:
	HudGlyphs.fill_line(_hint_row, text)


func _process(_delta: float) -> void:
	_layout()


## How far right the goals step so an open panel at the left edge (a
## building's, a boat's, a person's) that reaches up into them does not lie
## on them (the user's screenshot, 2026-12-22: a training camp's). 0: clear.
const PANEL_GAP := 10.0


func _past_panel(at: Vector2) -> float:
	var lvl := get_parent() as Level
	if lvl == null or lvl.ui == null:
		return 0.0
	for c in lvl.ui.get_children():
		if not (c is BuildingDetails or c is NpcDetails or c is BoatDetails) or not (c as Control).is_visible_in_tree():
			continue
		var r := (c as Control).get_global_rect()
		if r.position.x < at.x + 40.0 and r.position.y < at.y + _stack_h and r.end.y > at.y:
			return maxf(r.end.x + PANEL_GAP - at.x, 0.0)
	return 0.0


## The objective top left, the hint bottom middle (on whole pixels).
func _layout() -> void:
	var vs := _viewport_size()
	if _objective_box.visible:
		var ls := _objective.get_combined_minimum_size()
		_objective.size = ls
		var k := _objective_in
		var at := OBJECTIVE_AT
		if top_bar and is_instance_valid(top_bar) and top_bar.is_visible_in_tree():
			at.y += top_bar.get_global_rect().end.y
		at.x += _past_panel(at)
		_objective_box.position = at.round()
		# The story's goal and its tasks on top, then the quests' goals (each
		# its own slide), the urgent goal's line at the bottom (its own slide).
		var y := 0.0
		var x := roundf(-10.0 * (1.0 - k))
		for c: CanvasItem in [_objective, _objective_mark, _objective_rule, _tasks]:
			c.modulate.a = k
		var fw := _place_fold(_story_fold, Vector2(x + 13, y), ls, _task_lines, _goal != "")
		if _goal != "":
			_objective_mark.position = Vector2(x, y + roundf((ls.y - 9.0) * 0.5) - 1.0)
			_objective.position = Vector2(x + 13, y)
			_objective_rule.position = Vector2(x + 4, y + ls.y - 1.0)
			_objective_rule.size = Vector2(roundf((fw + 10.0 + RULE_FADE) * k), 2)
			y += ls.y
			if _tasks.visible:
				_tasks.size = _tasks.get_combined_minimum_size()
				_tasks.position = Vector2(x + 13, y + 4.0)
				y = _tasks.position.y + _tasks.size.y
			y += GOAL_GAP
		var y0 := y
		for g in _side:
			y = _place_goal(g, y)
		_side_h = y - y0
		if _urgent_row.visible:
			if _goal == "" and _side.is_empty():
				y = 0.0
			elif _side.is_empty():
				y += URGENT_GAP - GOAL_GAP
			var us := _urgent_label.get_combined_minimum_size()
			_urgent_label.size = us
			var ku := _urgent_in
			_urgent_row.position = Vector2(roundf(-10.0 * (1.0 - ku)), y)
			_urgent_row.modulate.a = ku
			(_urgent_row.get_node("Mark") as Control).position = Vector2(0, roundf((us.y - 9.0) * 0.5) - 1.0)
			_urgent_label.position = Vector2(13, 0)
			_urgent_rule.position = Vector2(4, us.y - 1.0)
			_urgent_rule.size = Vector2(roundf((us.x + 10.0 + RULE_FADE) * ku), 2)
			y += us.y
		_stack_h = y
	if _hint_box.visible:
		var row := _hint_row.get_combined_minimum_size()
		_hint_row.size = row
		var w := row.x + HINT_PAD * 2.0
		_hint_back.size = Vector2(w, HINT_H)
		_hint_row.position = Vector2(HINT_PAD, floorf((HINT_H - row.y) * 0.5))
		_hint_box.position = Vector2(roundf((vs.x - w) * 0.5), vs.y - HINT_H - maxf(10.0, _foot() + 4.0) + roundf(_hint_rise))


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
	_chime = _player(_chime_stream(), CHIME_DB)
	_tick = _player(_tick_stream(), TICK_DB)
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
		_show_goal()
		_hint_box.visible = _hint_text != ""
		_layout()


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
	await get_tree().create_timer(secs + 1.3, false).timeout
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


## A quest's goal (goal()) at height `y` of the stack; where the next one
## goes.
func _place_goal(g: Dictionary, y: float) -> float:
	var label: Label = g.label
	var ls := label.get_combined_minimum_size()
	label.size = ls
	var k: float = g.in
	var row: Control = g.row
	row.position = Vector2(roundf(-10.0 * (1.0 - k)), y)
	row.modulate.a = k
	(g.mark as Control).position = Vector2(0, roundf((ls.y - 9.0) * 0.5) - 1.0)
	label.position = Vector2(13, 0)
	var fw := _place_fold(g.fold, Vector2(13, 0), ls, g.lines, true)
	(g.rule as Control).position = Vector2(4, ls.y - 1.0)
	(g.rule as Control).size = Vector2(roundf((fw + 10.0 + RULE_FADE) * k), 2)
	var h := ls.y
	var box: VBoxContainer = g.tasks
	box.visible = not (g.lines as Array).is_empty() and not folded(g.key)
	if box.visible:
		box.size = box.get_combined_minimum_size()
		box.position = Vector2(13, ls.y + 4.0)
		h = box.position.y + box.size.y
	return y + h + GOAL_GAP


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
		top = maxf(top, _objective_box.position.y + _stack_h + 4.0)
	if _hint_box.visible:
		bottom = minf(bottom, _viewport_size().y - HINT_H - maxf(12.0, _foot() + 6.0))
	return Rect2(b.position.x, top, b.size.x, maxf(bottom - top, 0.0))


func _viewport_size() -> Vector2:
	return get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(960, 540)


func _player(stream: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	return p


## A goal reached: two soft bell strokes a fifth apart (G5, then D6), each
## a few inharmonic partials dying away.
static func _chime_stream() -> AudioStreamWAV:
	if _chime_cache == null:
		_chime_cache = _synth(1.3, func(t: float) -> float:
			return _bell(t, 784.0) * 0.55 + _bell(t - 0.12, 1174.7) * 0.6)
	return _chime_cache


## A task ticked: a short wooden tock.
static func _tick_stream() -> AudioStreamWAV:
	if _tick_cache == null:
		_tick_cache = _synth(0.09, func(t: float) -> float:
			return (sin(TAU * 1850.0 * t) * exp(-t / 0.012) * 0.5
				+ sin(TAU * 720.0 * t) * exp(-t / 0.022) * 0.5) * minf(t / 0.0015, 1.0))
	return _tick_cache


static var _chime_cache: AudioStreamWAV
static var _tick_cache: AudioStreamWAV


## One bell stroke at `f` Hz, `t` s after it is struck (0 before).
static func _bell(t: float, f: float) -> float:
	if t < 0.0:
		return 0.0
	var attack := minf(t / 0.004, 1.0)
	var v := sin(TAU * f * t) * exp(-t / 0.42)
	v += sin(TAU * f * 2.0 * t) * exp(-t / 0.2) * 0.3
	v += sin(TAU * f * 2.76 * t) * exp(-t / 0.12) * 0.18
	v += sin(TAU * f * 5.4 * t) * exp(-t / 0.05) * 0.1
	return v * attack


## A mono 16-bit sound `secs` long from `wave` (t -> -1..1), at 44.1 kHz.
static func _synth(secs: float, wave: Callable) -> AudioStreamWAV:
	var rate := 44100
	var n := int(secs * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		# The last 20 ms fade to nothing (no click at the end).
		var tail := clampf((secs - t) / 0.02, 0.0, 1.0)
		data.encode_s16(i * 2, int(clampf(float(wave.call(t)) * tail, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w


## How much of the screen's foot the build bar or its button takes (px): the
## hint sits above it (0 without one: the Prologue).
func _foot() -> float:
	if not is_inside_tree():
		return 0.0
	var bar := get_tree().get_first_node_in_group(Zones.BAR_GROUP) as BuildBar
	return bar.foot() if bar else 0.0
