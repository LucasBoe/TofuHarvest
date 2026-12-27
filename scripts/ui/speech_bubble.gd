class_name SpeechBubble
extends Control
## A speech bubble: what someone says, typed out letter by letter, and/or
## answers to pick from - the marked one with an arrow reaching in from the
## bubble's left edge (hover with the mouse, click or Enter picks it; a click
## while typing shows the whole line at once). Over a speaker's head (tail
## down), or with `tail_up` under someone's feet; `fill` tints it (the other
## person vs the player).
## Its shape - box, corners, tail, arrow - is pixel art: with `ui` (talks)
## in the UI's own pixels, on the UI layer like the other panels, the text in
## Grape Soda at its native 16 px. Otherwise in the world's pixels: `unit`
## screen pixels each, on the world's own grid (`grid`), so it sits on the
## same pixels as the world under it; the text in screen pixels at the
## font's native 16 px (`font`: Boiled Pasta, or Grape Soda = UI_FONT) - or,
## with `pixel_text`, in the world's pixels too.
## A bit bouncy: it pops open out of its tail, fading in (and bounces a
## little for every new line); close() shrinks it back into its tail as it
## fades; each letter hops into place as it is typed, words
## between tildes (~like this~) wave and stand out, and the arrow nudges.
## A line that only goes on (`say` with `cont`) shows a little arrow pointing
## down at its end once typed (it drops in), bobbing: a click on the bubble, Enter - or
## whatever its owner hands to press() - goes on (`went_on`).
## And chatty: it plops open, the speaker mumbles while a line is typed (in
## their `voice`), marking an answer or skipping the typing clicks, and a
## pick plops.

## An answer was picked, or an item row (show_items) clicked.
signal picked(index: int)
## The player went on from a line said with `cont`.
signal went_on

## Dialogue (what someone says), and interface bubbles (what a storage
## holds, and the like): both 16 px pixel fonts.
const FONT := preload("res://fonts/BoiledPasta.ttf")
const UI_FONT := preload("res://fonts/GrapeSoda.ttf")
const FONT_SIZE := 16
## Least room around the text (screen pixels; the font's line box adds a
## little above and below). The box rounds up to whole world pixels.
const PAD := Vector2i(8, 5)
## Extra room between lines (screen pixels).
const LEADING := 2
## Longest text line before it wraps (screen pixels, about 34 letters).
const MAX_W := 306
## Gap between what is said and the answers (screen pixels).
const GAP := 6
## In world pixels: rows of the stepped tail (each one 2 narrower), and how
## far each row from the top (and bottom) is cut in for the rounded corners.
const TAIL := 2
const CORNER := [1]
## The same with `ui`, in UI pixels (the world's sizes would be tiny there).
const UI_TAIL := 4
const UI_CORNER := [2, 1]
## The arrow left of the marked answer, in world pixels: ARROW_H rows tall
## (odd; (ARROW_H + 1) / 2 wide), its tip ARROW_IN columns into the bubble
## (one more as it nudges), drawn over it; the answers move right if needed
## to keep ARROW_ROOM (screen pixels) clear of its tip.
const ARROW_H := 5
const ARROW_IN := 1
const ARROW_ROOM := 2
## With `ui`, the arrow (and how far it reaches in and nudges) is this many
## times as big, in UI pixels: still one pixel per step.
const UI_ARROW := 3
## The go-on arrow (`cont`), in world pixels (UI pixels with `ui`): a stem
## CONT_STEM (wide, tall) over a head CONT_HEAD rows tall (2 * CONT_HEAD - 1
## wide), right-aligned with the text on the last line, standing on its
## baseline; it bobs CONT_BOB down at the nudge's pace, CONT_GAP (screen
## pixels) clear of the words before it.
const CONT_HEAD := 5
const CONT_STEM := Vector2i(3, 3)
const CONT_BOB := 2
const CONT_GAP := 6
## Half the font's x-height: the arrow centers on the answer's small letters.
const X_MID := 4
## Item rows (show_items): icons at 1x like the resource bar's (with
## pixel_text one icon pixel per world pixel), and the room between icon,
## count and name (screen pixels).
const ICON_SCALE := 1
const ITEM_GAP := 4
## With pixel_text, in world pixels: room around the text, between lines,
## between what is said and the rest / the item columns, and the longest line.
const PIXEL_PAD := Vector2i(3, 2)
const PIXEL_LEADING := 2
const PIXEL_GAP := 2
const PIXEL_MAX_W := 60
## The speaker's portrait (`portrait`; screen pixels): on a tab of the
## bubble rising over the box's top, PORTRAIT_IN in from its left end (its
## right with `portrait_right`) - the art 1:1 on a lighter inset
## PORTRAIT_PX square (bigger art: its own size), TAB_PAD of the fill round
## it, the inset dipping TAB_DIP into the box.
const PORTRAIT_PX := 24
const PORTRAIT_IN := 4
const TAB_PAD := 3
const TAB_DIP := 3
## The inset: the bubble's fill this much lighter (the art's dark outline
## stands out on it).
const PORTRAIT_LIGHT := 0.25
## A tab on the tail's side (tail_up: the lord's bubble under his feet)
## keeps this far from the box's middle, clear of the figure the tail
## points at: the box widens if need be.
const TAB_CLEAR := 22
## A typed letter hops this high; waving words go this far up and down
## (screen pixels).
const HOP := 3.0
const WAVE := 2.0

## Least room to the view's edges, and to its top (under the resource bar).
const MARGIN := 8.0
const TOP_MARGIN := 28.0
const TYPE_SPEED := 25.0 # letters per second
## Dark, like the UI panels (UIPalette): plum (someone else) or night blue
## (the player), no rim, cream text.
const FILL := UIPalette.BG
const FILL_PLAYER := Color("1c2838")
const TEXT := UIPalette.TEXT
const TEXT_DIM := UIPalette.TEXT_DIM
const ARROW := UIPalette.GOLD
## Waving words (~like this~).
const WAVE_TEXT := UIPalette.GOLD
## Opening grows from OPEN_SCALE, a new line bounces from NEXT_SCALE; both
## overshoot a little and settle within POP_TIME.
const POP_TIME := 0.3
const OPEN_SCALE := 0.3
const NEXT_SCALE := 0.9
const OVERSHOOT := 2.0
## Opening fades in over FADE_IN; closing (close()) shrinks it to
## CLOSE_SCALE into its tail - a little swell first - as it fades out, over
## CLOSE_TIME.
const FADE_IN := 0.12
const CLOSE_TIME := 0.16
const CLOSE_SCALE := 0.3
## The go-on arrow drops in from CONT_DROP pixels up over CONT_IN.
const CONT_DROP := 4
const CONT_IN := 0.15
## A line just complete (typed out, or shown at once by a click) can't be
## clicked away, nor its answers picked, for this long (s, real time): a
## double click, or one meant to fill it in, took it away unread (the user's
## playtest, 2026-12-27). The arrow is down when it is over.
const GO_GUARD := 0.4
const HOP_TIME := 0.12
const WAVE_SPEED := 7.0
const WAVE_STEP := 0.8
## The arrow nudges toward the answer (a world pixel) this often per second.
const NUDGE := 3.0
## The mumble: random clips one after another (never the same twice in a
## row) while a line is typed, faded out over TALK_FADE once it is.
const TALK: Array[AudioStream] = [
	preload("res://audio/talk1.wav"), preload("res://audio/talk2.wav"),
	preload("res://audio/talk3.wav"), preload("res://audio/talk4.wav"),
	preload("res://audio/talk5.wav"), preload("res://audio/talk6.wav"),
]
const TALK_DB := -4.0
const TALK_FADE := 0.1
## A speaker's own clip (voice_clip) starts mid-sound: faded in this fast.
const TALK_IN := 0.04
## The UI's own hover tick and click plop (as AudioManager plays them).
const CLICK := preload("res://audio/hover.wav")
const CLICK_DB := -20.0
const PLOP := preload("res://audio/plop_high.wav")
const PLOP_DB := -8.0

## Screen pixels per world pixel (the shape's pixel size), and the screen
## point of a world pixel's corner (the shape snaps to that grid). Set them
## before the anchor; 1 and (0, 0): plain screen pixels.
var unit := 1:
	set(u):
		u = maxi(u, 1)
		if u != unit:
			unit = u
			_layout()
## In the UI's pixels (unit 1, no world grid, UI_TAIL and UI_CORNER), the
## text in Grape Soda: for a bubble on the UI layer (talks, what a storage
## holds).
var ui := false:
	set(v):
		ui = v
		if v:
			unit = 1
			grid = Vector2.ZERO
			pixel_text = false
			font = UI_FONT
		_tail_rows = UI_TAIL if v else TAIL
		_corners = UI_CORNER if v else CORNER
		_layout()
var world_pixel_geometry := true
var grid := Vector2.ZERO
## Optional screen-resolution typography for dialogue previews and HUD bubbles.
var font_size := FONT_SIZE:
	set(value):
		font_size = maxi(value, 1)
		_layout()
var max_width := MAX_W:
	set(value):
		max_width = maxi(value, 1)
		_layout()
## The text's font: FONT (dialogue) or UI_FONT (interface bubbles).
var font: Font = FONT:
	set(f):
		if f != font:
			font = f
			_layout()
## Text and icons in the world's pixels instead (TinyFont, one letter or
## icon pixel per world pixel, on the shape's grid): they grow and shrink
## with the world like the shape (interface bubbles, e.g. what a storage holds).
var pixel_text := false:
	set(v):
		if v != pixel_text:
			pixel_text = v
			_layout()
## With pixel_text, the longest line (world pixels; set before `say`):
## PIXEL_MAX_W, or wider for people talking.
var pixel_max_w := PIXEL_MAX_W
## Screen point the tip of the tail touches (over a head, or under the feet
## with tail_up).
var anchor := Vector2.ZERO:
	set(p):
		anchor = p
		_place()
## Hangs under the anchor, tail on top.
var tail_up := false
var fill := FILL
## Another bubble's rect to keep clear of (pushed away past it, on the side
## of its tail); empty: none.
var avoid := Rect2()
var marked := 0
## The line only goes on (say's `cont`): the go-on arrow once it is typed.
var go_on := false
## The line goes away by itself (a shout); a click once it is complete closes
## it early. No arrow, and no key does it (the game goes on under it).
var closes := false
## Pitch of the speaker's mumble (lower: a deeper voice); 0: silent.
var voice := 1.0
## The speaker's own mumble (the Emperor's), played instead of the TALK
## clips: from a random point in it while a line is typed, at its own pitch
## (`voice` then only silences, at 0). Null: the TALK clips.
var voice_clip: AudioStream = null
## Who speaks, as a small picture on a tab over the box (null: none; not
## with pixel_text). Drawn 1:1 - a cut from a sprite comes already scaled up.
var portrait: Texture2D = null:
	set(t):
		if t != portrait:
			portrait = t
			_layout()
## The portrait's tab at the box's right, the art mirrored to face left
## toward the text (the lord's).
var portrait_right := false:
	set(v):
		if v != portrait_right:
			portrait_right = v
			_layout()

## What is said without the tildes, and per letter whether it waves.
var _text := ""
var _wavy := PackedByteArray()
## Lines as (start in _text, length).
var _lines: Array[Vector2i] = []
var _answers: PackedStringArray = []
## Item rows [icon, count, name] (show_items); their height, the icon and
## count columns' widths and the rows' top (screen pixels).
var _items: Array = []
var _item_h := 0
var _icon_w := 0
var _count_w := 0
var _items_top := 0
## The item row under the mouse (-1: none): its name lights up.
var _item_hover := -1
## Letters typed so far (runs on a little past the end: the last hops land).
var _shown := 0.0
var _total := 0
## The box in world pixels, and in screen pixels.
var _cells := Vector2i.ONE
var _box := Vector2i.ONE
## The text's top left in the box, the answers' top (screen pixels).
var _text_at := Vector2i.ZERO
var _answers_top := 0
## The portrait's tab over the box and its inset on it, in the box's pixels
## (the tab's top above it: negative), and the rows the tab adds over the
## box (whole world pixels; 0: no portrait).
var _tab_at := Vector2i.ZERO
var _tab_sz := Vector2i.ZERO
var _portrait_at := Vector2i.ZERO
var _portrait_sz := Vector2i.ZERO
var _tab_h := 0
## How far the answers sit right of the text, to clear the arrow's tip.
var _indent := 0
var _line_h := 16
## The text's measures (screen pixels; whole world pixels with pixel_text):
## ascent, leading, room around it, gap after what is said, item column gap.
var _asc := 12
var _lead := LEADING
var _pad := PAD
var _gap := GAP
var _igap := ITEM_GAP
## The column (world pixels from the box's left) the tail comes out of.
var _tail_x := 0
## The tail's rows and the corners' cut-ins in use (TAIL, CORNER or the UI's).
var _tail_rows := TAIL
var _corners: Array = CORNER
## The shape's offset from the control's whole-pixel position: on the world's
## grid, which need not fall on whole screen pixels (the text does).
var _snap := Vector2.ZERO
var _pop := 1.0
var _pop_from := 1.0
## The pop opens it (fading in), not only bounces it.
var _fading_in := false
## The closing (close()) while it runs.
var _close: Tween
## When the line was all typed out (_time; -1: not yet).
var _done_at := -1.0
var _time := 0.0
## The clock at the last frame (real time: _real_delta).
var _last_tick := 0
var _talk: AudioStreamPlayer
var _talk_last := -1
var _click: AudioStreamPlayer
var _plop: AudioStreamPlayer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_talk = _player(null, TALK_DB)
	_click = _player(CLICK, CLICK_DB)
	_plop = _player(PLOP, PLOP_DB)


func _player(stream: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	return p


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _item_hover >= 0:
		_item_hover = -1
		queue_redraw()
	if what == NOTIFICATION_VISIBILITY_CHANGED and _talk != null:
		if visible:
			_sound(_plop)
		else:
			_talk.stop()


func _sound(p: AudioStreamPlayer) -> void:
	p.pitch_scale = randf_range(0.95, 1.05)
	p.play()


## Starts a new line (typed out from the first letter - or with `typed`
## false all there at once, no bounce) with its answers (either may be
## empty); ~tildes~ mark waving words. `cont`: a line that only goes on (no
## answers), with the go-on arrow.
func say(text: String, answers: PackedStringArray, typed := true, cont := false) -> void:
	go_on = cont and answers.is_empty()
	var shut := _shut()
	if shut:
		_to_front()
	if typed:
		_pop_from = OPEN_SCALE if shut else NEXT_SCALE
		_fading_in = shut
		_pop = 0.0
	_done_at = -1.0
	_answers = answers
	_items = []
	marked = 0
	_shown = 0.0
	_text = ""
	_wavy = PackedByteArray()
	var wave := false
	for c in text:
		if c == "~":
			wave = not wave
			continue
		_text += c
		_wavy.append(1 if wave else 0)
	_lines = _wrap()
	_total = 0
	for l in _lines:
		_total += l.y
	_layout()
	if typed:
		_scale_pop()
	else:
		_finish()


## Shows rows of things instead of a line - [[icon (Texture2D or null),
## count, name], ...]: the icon, the count (right-aligned) and the name next
## to it. Shown at once (nothing typed); showing new rows bounces it a little.
## A row lights up under the mouse; clicking it emits `picked` with its index.
func show_items(rows: Array) -> void:
	var shut := _shut()
	if shut:
		_to_front()
	_pop_from = OPEN_SCALE if shut else NEXT_SCALE
	_fading_in = shut
	_pop = 0.0
	_items = rows
	go_on = false
	if _item_hover >= rows.size():
		_item_hover = -1
	_answers = PackedStringArray()
	marked = 0
	_text = ""
	_wavy = PackedByteArray()
	_lines = []
	_total = 0
	_shown = 0.0
	_layout()
	_scale_pop()


## The box around the text, in whole world pixels (the text centered in it).
func _layout() -> void:
	_lines = _wrap()
	if pixel_text:
		_asc = TinyFont.HEIGHT * unit
		_lead = PIXEL_LEADING * unit
		_line_h = _asc + _lead
		_pad = PIXEL_PAD * unit
		_gap = PIXEL_GAP * unit
		_igap = PIXEL_GAP * unit
	else:
		_asc = floori(font.get_ascent(font_size))
		_lead = LEADING
		_line_h = ceili(font.get_height(font_size)) + LEADING
		_pad = PAD
		_gap = GAP
		_igap = ITEM_GAP
	var w := 0
	for l in _lines:
		w = maxi(w, _text_w(_text.substr(l.x, l.y)))
	if go_on and not _lines.is_empty():
		var last := _lines[-1]
		w = maxi(w, _text_w(_text.substr(last.x, last.y)) + CONT_GAP + (CONT_HEAD * 2 - 1) * unit)
	_indent = maxi((ARROW_IN + 1) * _arrow_k() * unit + ARROW_ROOM - _pad.x, 0)
	if pixel_text:
		_indent = ceili(float(_indent) / unit) * unit
	for a in _answers:
		w = maxi(w, _indent + _text_w(a))
	_icon_w = 0
	_count_w = 0
	_item_h = _line_h
	var name_w := 0
	for it: Array in _items:
		var icon: Texture2D = it[0]
		if icon:
			_icon_w = maxi(_icon_w, icon.get_width() * _icon_scale())
			_item_h = maxi(_item_h, icon.get_height() * _icon_scale())
		_count_w = maxi(_count_w, _text_w(it[1]))
		name_w = maxi(name_w, _text_w(it[2]))
	if not _items.is_empty():
		w = maxi(w, _icon_w + _igap + _count_w + _igap + name_w)
	var both := not _lines.is_empty() and not (_answers.is_empty() and _items.is_empty())
	var said_h := _lines.size() * _line_h + (_gap if both else 0)
	var items_h := _items.size() * _item_h
	# The last line's leading is not needed under it (item rows have none).
	var last_line := not _answers.is_empty() or (_items.is_empty() and not _lines.is_empty())
	var h := maxi(said_h + items_h + _answers.size() * _line_h - (_lead if last_line else 0), 0)
	# The portrait's tab: the box wide enough for it - on the tail's side,
	# with the tab clear of the tail's middle (TAB_CLEAR).
	_portrait_sz = Vector2i.ZERO
	_tab_sz = Vector2i.ZERO
	_tab_h = 0
	var least_w := 0
	if portrait and not pixel_text:
		_portrait_sz = Vector2i(maxi(PORTRAIT_PX, portrait.get_width()), maxi(PORTRAIT_PX, portrait.get_height()))
		_tab_sz = Vector2i(_portrait_sz.x + TAB_PAD * 2, _portrait_sz.y + TAB_PAD - TAB_DIP)
		_tab_h = ceili(float(_tab_sz.y) / unit) * unit
		least_w = 2 * (PORTRAIT_IN + _tab_sz.x + TAB_CLEAR) if tail_up else _tab_sz.x + PORTRAIT_IN * 2
	_cells = Vector2i(ceili(float(maxi(w + _pad.x * 2, least_w)) / unit), ceili(float(h + _pad.y * 2) / unit))
	_box = _cells * unit
	if pixel_text: # centered in whole world pixels
		_text_at = (_cells - Vector2i(w, h) / unit) / 2 * unit
	else:
		_text_at = (_box - Vector2i(w, h)) / 2
	if _tab_h > 0:
		_tab_at = Vector2i(_box.x - PORTRAIT_IN - _tab_sz.x if portrait_right else PORTRAIT_IN, -_tab_sz.y)
		_portrait_at = _tab_at + Vector2i.ONE * TAB_PAD
	_items_top = _text_at.y + said_h
	_answers_top = _items_top + items_h
	size = Vector2(_box.x, _box_top() + _box.y + (0 if tail_up else _tail_rows * unit))
	_place()
	queue_redraw()


## Screen pixels per icon pixel: a world pixel with pixel_text.
func _icon_scale() -> int:
	return unit if pixel_text else ICON_SCALE


func typing() -> bool:
	return _shown < _total


## Closes: shrinks back into its tail as it fades out, then hides - await it
## to go on once it is gone. A new line (say, show_items) meanwhile opens it
## again from where it got to. Nothing if it is hidden.
func close() -> void:
	if not visible:
		return
	if _close == null:
		_pop = 1.0 # (no pop runs on into it)
		_fading_in = false
		_close = create_tween().set_parallel().set_ignore_time_scale(true)
		_close.tween_property(self, "scale", Vector2.ONE * CLOSE_SCALE, CLOSE_TIME) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		_close.tween_property(self, "modulate:a", 0.0, CLOSE_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_close.finished.connect(_closed)
	var t := _close
	while _close == t and is_inside_tree():
		await get_tree().process_frame


## Whether it is closing (close()).
func closing() -> bool:
	return _close != null


func _closed() -> void:
	_close = null
	visible = false
	scale = Vector2.ONE
	modulate.a = 1.0


## Opening: over the other interface on its layer (a panel added later -
## a building's details, bottom left - would take its clicks).
func _to_front() -> void:
	if get_parent() != null:
		move_to_front()


## Hidden or closing: true (a closing stops - it opens again from there).
func _shut() -> bool:
	var shut := not visible or _close != null
	if _close:
		_close.kill()
		_close = null
		scale = Vector2.ONE
		modulate.a = 1.0
	return shut


## The whole line at once (no hops).
func _finish() -> void:
	_shown = _total + HOP_TIME * TYPE_SPEED
	queue_redraw()


## Someone's words (a talk's, not a storage's list): while the game is paused
## the line stands still - no typing, nothing goes on (playtest 2026-12-27).
var stops_in_pause := false


func _held() -> bool:
	return stops_in_pause and Engine.time_scale <= 0.0


func _process(scaled_delta: float) -> void:
	if not visible:
		_last_tick = 0
		return
	var delta := _real_delta(scaled_delta)
	_time += delta
	if not _held():
		_shown = minf(_shown + delta * TYPE_SPEED, _total + HOP_TIME * TYPE_SPEED)
	if _done_at < 0.0 and not typing():
		_done_at = _time
	if typing() and voice > 0.0 and not _held():
		if not _talk.playing:
			_mumble()
		elif _talk.volume_linear < db_to_linear(TALK_DB):
			# Fading in (or back in: a new line while the last faded out).
			_talk.volume_linear = minf(_talk.volume_linear + db_to_linear(TALK_DB) * delta / TALK_IN, db_to_linear(TALK_DB))
	elif _talk.playing:
		var v := _talk.volume_linear - db_to_linear(TALK_DB) * delta / TALK_FADE
		if v > 0.0:
			_talk.volume_linear = v
		else:
			_talk.stop()
	if _pop < 1.0:
		_pop = minf(_pop + delta / POP_TIME, 1.0)
		_scale_pop()
	queue_redraw()


## This frame's real time (s): a bubble types, pops and closes at its own
## pace whatever the game's speed - paused (no engine delta: the clock) or
## at 8x. (A paused game once froze them half open. Now they open all the way;
## only the words wait: stops_in_pause.)
func _real_delta(scaled_delta: float) -> float:
	var now := Time.get_ticks_usec()
	var dt := 0.016
	if Engine.time_scale > 0.0:
		dt = scaled_delta / Engine.time_scale
	elif _last_tick > 0:
		dt = (now - _last_tick) / 1e6
	_last_tick = now
	return clampf(dt, 0.0, 0.1)


## The next mumble clip, in the speaker's voice.
func _mumble() -> void:
	if voice_clip:
		_talk.stream = voice_clip
		_talk.pitch_scale = randf_range(0.98, 1.02)
		_talk.volume_linear = 0.0 # (faded in: _process)
		_talk.play(randf() * maxf(voice_clip.get_length() - 2.0, 0.0))
		return
	var i := randi() % TALK.size()
	if _talk_last >= 0: # any but the last one
		i = (_talk_last + 1 + randi() % (TALK.size() - 1)) % TALK.size()
	_talk_last = i
	_talk.stream = TALK[i]
	_talk.pitch_scale = voice * randf_range(0.95, 1.05)
	_talk.volume_db = TALK_DB
	_talk.play()


func _scale_pop() -> void:
	var t := _pop - 1.0
	var k := 1.0 + (OVERSHOOT + 1.0) * t * t * t + OVERSHOOT * t * t
	scale = Vector2.ONE * lerpf(_pop_from, 1.0, k)
	modulate.a = minf(_pop * POP_TIME / FADE_IN, 1.0) if _fading_in else 1.0


## Hovering marks an answer or lights up an item row, a click finishes the
## typing or picks the answer / item row under it.
func _gui_input(event: InputEvent) -> void:
	accept_event()
	if _close or _held():
		return
	if event is InputEventMouseMotion:
		var i := _answer_at(event.position)
		if i >= 0 and i != marked:
			marked = i
			_sound(_click)
			queue_redraw()
		var j := _item_at(event.position)
		if j != _item_hover:
			_item_hover = j
			if j >= 0:
				_sound(_click)
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if not press():
				var i := _answer_at(mb.position)
				if i < 0:
					i = _item_at(mb.position)
				if i >= 0:
					_pick(i)


## Enter finishes the typing, goes on or picks the marked answer (not while
## the dev console is open: its Enter runs the command).
func _input(event: InputEvent) -> void:
	if not visible or _close or closes or not (event is InputEventKey) or not event.pressed or event.echo or DevConsole.is_open() or _held():
		return
	var k := (event as InputEventKey).keycode
	if k != KEY_ENTER and k != KEY_KP_ENTER:
		return
	if not press():
		if _answers.is_empty():
			return
		_pick(marked)
	get_viewport().set_input_as_handled()


## What a click on it does, short of picking: finishes the typing, or goes
## on from a `cont` line, or closes one that `closes`. False if none applies. (Too soon after the line
## is complete - GO_GUARD - it is used up and does nothing.)
func press() -> bool:
	if not visible or _close or _held():
		return false
	if typing():
		_skip()
	elif _guarded():
		pass
	elif go_on:
		_go()
	elif closes:
		_sound(_click)
		close()
	else:
		return false
	return true


## Complete only just now (GO_GUARD): not to be clicked away or answered yet.
func _guarded() -> bool:
	return (go_on or closes or not _answers.is_empty()) and (_done_at < 0.0 or _time - _done_at < GO_GUARD)


func _skip() -> void:
	_sound(_click)
	_finish()


func _pick(i: int) -> void:
	_sound(_plop)
	picked.emit(i)


func _go() -> void:
	_sound(_click)
	went_on.emit()


## How many times as big the answer arrow is: UI_ARROW with `ui`.
func _arrow_k() -> int:
	return UI_ARROW if ui else 1


## The go-on arrow: pointing down, right-aligned with the text on the last
## line and standing on its baseline, bobbing (`box_top`: the box's top).
func _draw_go_on(box_top: int) -> void:
	var wide := CONT_HEAD * 2 - 1
	var right := floori(float(_box.x - _text_at.x) / unit)
	var base := box_top + _text_at.y + (_lines.size() - 1) * _line_h + _asc
	var bob := (int(_time * NUDGE) % 2) * CONT_BOB
	# Dropping in, down once a click goes on (GO_GUARD).
	var k := clampf((_time - _done_at - GO_GUARD + CONT_IN) / CONT_IN, 0.0, 1.0) if _done_at >= 0.0 else 0.0
	bob -= roundi((1.0 - k) * (1.0 - k) * CONT_DROP)
	var col := Color(ARROW, k)
	var x := right - wide
	var y := floori((base - _snap.y) / unit) - CONT_STEM.y - CONT_HEAD + bob
	_cell(x + (wide - CONT_STEM.x) / 2, y, CONT_STEM.x, CONT_STEM.y, col)
	for r in CONT_HEAD:
		_cell(x + r, y + CONT_STEM.y + r, wide - r * 2, 1, col)


## The portrait: its tab in the fill (running on down into the box, its
## lower corners hidden there), the lighter inset on it with its corners cut
## a pixel, and the art standing on the inset's bottom, centered across (at
## the right, mirrored to face the text). `b`: the box's top.
func _draw_portrait(b: int) -> void:
	var o := _snap + Vector2(0, b)
	var tab := Rect2(o + Vector2(_tab_at), Vector2(_tab_sz))
	var inset := Rect2(o + Vector2(_portrait_at), Vector2(_portrait_sz))
	_rounded(Rect2(tab.position, tab.size + Vector2(0, 4)), fill, 2)
	_rounded(inset, fill.lightened(PORTRAIT_LIGHT), 1)
	var t := Vector2(portrait.get_size())
	var p := inset.position + Vector2(floorf((inset.size.x - t.x) * 0.5), inset.size.y - t.y)
	if portrait_right:
		draw_set_transform(p + Vector2(t.x, 0.0), 0.0, Vector2(-1.0, 1.0))
		draw_texture(portrait, Vector2.ZERO)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	else:
		draw_texture(portrait, p)


## A rect with its corners cut: `cut` rows at top and bottom, each a pixel
## less cut in than the one before (2: as the box's corners).
func _rounded(r: Rect2, col: Color, cut: int) -> void:
	for i in cut:
		var k := cut - i
		draw_rect(Rect2(r.position + Vector2(k, i), Vector2(r.size.x - k * 2, 1)), col)
		draw_rect(Rect2(r.position + Vector2(k, r.size.y - 1 - i), Vector2(r.size.x - k * 2, 1)), col)
	draw_rect(Rect2(r.position + Vector2(0, cut), Vector2(r.size.x, r.size.y - cut * 2)), col)


## The box's top (in the control, screen pixels): under the portrait's
## tab, and under the tail if tail_up.
func _box_top() -> int:
	return maxi(_tab_h, _tail_rows * unit if tail_up else 0)


## Answer row under a local point (-1: none, or still typing).
func _answer_at(p: Vector2) -> int:
	if typing() or _answers.is_empty():
		return -1
	var y := int(p.y) - _box_top() - _answers_top
	if y < 0 or p.x < 0 or p.x > _box.x:
		return -1
	var i := y / _line_h
	return i if i < _answers.size() else -1


## Item row under a local point (-1: none, or still typing).
## Item row i on screen (its canvas' pixels; empty while typing, hidden or
## no such row) - for ClickGuide's frame round it.
func item_rect(i: int) -> Rect2:
	if not is_visible_in_tree() or typing() or i < 0 or i >= _items.size():
		return Rect2()
	var top := _box_top() + _items_top + i * _item_h
	var r := Rect2(_text_at.x - 2, top, _box.x - _text_at.x * 2 + 4, _item_h)
	return get_global_transform_with_canvas() * r


func _item_at(p: Vector2) -> int:
	if typing() or _items.is_empty():
		return -1
	var y := int(p.y) - _box_top() - _items_top
	if y < 0 or p.x < 0 or p.x > _box.x:
		return -1
	var i := y / _item_h
	return i if i < _items.size() else -1


## Tail tip on the anchor - but kept in view, under the top bar and clear of
## `avoid` (then the tail slides along the edge to stay at the speaker;
## pushed off, it may cover them a little) - and on the world's grid.
func _place() -> void:
	var u := float(unit)
	var tail_h := _tail_rows * u
	# The tail's tip in the control.
	var top := float(_box_top())
	var tip := top - tail_h if tail_up else top + _box.y + tail_h
	var p := anchor - Vector2(_box.x * 0.5, tip)
	if is_inside_tree():
		p = _on_screen(p)
		if avoid.has_area() and Rect2(p, size).intersects(avoid):
			p.y = avoid.end.y + MARGIN if tail_up else avoid.position.y - size.y - MARGIN
			p = _on_screen(p)
	p = grid + ((p - grid) / u).round() * u
	position = p.round()
	_snap = p - position
	# The tail's widest row stays clear of the rounded corners.
	var edge: int = _tail_rows - 1 + int(_corners[0])
	var tail := clampi(floori((anchor.x - p.x) / u), edge, maxi(edge, _cells.x - 1 - edge))
	if tail != _tail_x:
		_tail_x = tail
		queue_redraw()
	pivot_offset = _snap + Vector2((_tail_x + 0.5) * u, tip)


func _on_screen(p: Vector2) -> Vector2:
	var view := get_viewport_rect().size
	# Room on the left for the part of the arrow outside the bubble.
	var arrow_w := ((ARROW_H * _arrow_k() + 1) / 2 - ARROW_IN * _arrow_k()) * unit
	var left := MARGIN + (float(arrow_w) if not _answers.is_empty() else 0.0)
	p.x = clampf(p.x, left, maxf(left, view.x - MARGIN - size.x))
	p.y = clampf(p.y, TOP_MARGIN, maxf(TOP_MARGIN, view.y - MARGIN - size.y))
	return p


## Width as drawn: letter by letter (at small sizes the whole string's
## measure drifts from the letters' advances).
func _text_w(s: String) -> int:
	if pixel_text:
		return TinyFont.width(s) * unit
	var w := 0.0
	for c in s:
		w += font.get_char_size(c.unicode_at(0), font_size).x
	return ceili(w)


## Lines of _text as (start, length), broken at spaces before max_w.
func _wrap() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var line := Vector2i(-1, 0)
	var n := _text.length()
	var i := 0
	while i < n:
		if _text[i] == " ":
			i += 1
			continue
		var j := i
		while j < n and _text[j] != " ":
			j += 1
		if line.x < 0:
			line = Vector2i(i, j - i)
		elif _text_w(_text.substr(line.x, j - line.x)) > (pixel_max_w * unit if pixel_text else max_width):
			out.append(line)
			line = Vector2i(i, j - i)
		else:
			line.y = j - line.x
		i = j
	if line.x >= 0:
		out.append(line)
	return out


## Text letter by letter from (x, baseline), as _text_w measures it.
func _draw_text(s: String, x: float, base: float, col: Color) -> void:
	for c in s:
		x += _put(c, x, base, col)


## One letter at (x, baseline); returns its advance. With pixel_text on the
## shape's grid (x and the baseline are whole world pixels in the box).
func _put(c: String, x: float, base: float, col: Color) -> float:
	if pixel_text:
		return TinyFont.draw_char(self, _snap + Vector2(x, base - _asc), c, unit, col)
	draw_char(font, Vector2(x, base), c, font_size, col)
	return font.get_char_size(c.unicode_at(0), font_size).x


## A block of world pixels (in world pixels from the shape's origin).
func _cell(x: int, y: int, w: int, h: int, col: Color) -> void:
	draw_rect(Rect2(_snap + Vector2(x, y) * unit, Vector2(w, h) * unit), col)


func _draw() -> void:
	var cw := _cells.x
	var ch := _cells.y
	var tr := _tail_rows
	var top := _box_top() / unit
	# Rounded box, no outline: the corner rows cut in, the middle full width.
	for r in _corners.size():
		var cut: int = _corners[r]
		_cell(cut, top + r, cw - cut * 2, 1, fill)
		_cell(cut, top + ch - 1 - r, cw - cut * 2, 1, fill)
	_cell(0, top + _corners.size(), cw, ch - _corners.size() * 2, fill)
	# The tail: a stepped triangle, pointing down from the box (or up).
	for r in tr:
		var half := tr - 1 - r
		_cell(_tail_x - half, top - 1 - r if tail_up else top + ch + r, half * 2 + 1, 1, fill)
	var b := _box_top()
	if _tab_h > 0:
		_draw_portrait(b)
	# What is said, typed out so far: fresh letters hop, ~words~ wave.
	var asc := _asc
	var shown := int(_shown)
	var k := 0
	for i in _lines.size():
		var l := _lines[i]
		var x := float(_text_at.x)
		var y := float(b + _text_at.y + i * _line_h + asc)
		for j in l.y:
			if k >= shown:
				break
			var c := _text[l.x + j]
			var dy := 0.0
			var age := (_shown - k) / TYPE_SPEED
			if age < HOP_TIME:
				dy -= roundf(sin(age / HOP_TIME * PI) * HOP)
			var wavy := _wavy[l.x + j] == 1
			if wavy:
				dy += roundf(sin(_time * WAVE_SPEED - k * WAVE_STEP) * WAVE)
			if pixel_text: # hops and waves by whole world pixels
				dy = roundf(dy / HOP) * unit
			x += _put(c, x, y + dy, WAVE_TEXT if wavy else TEXT)
			k += 1
	if typing():
		return
	if go_on and not _lines.is_empty():
		_draw_go_on(b)
	# The item rows: icon, count (right-aligned, bright), name (dim), each
	# centered on its row.
	var font_h := _line_h - _lead
	for i in _items.size():
		var it: Array = _items[i]
		var row_top := b + _items_top + i * _item_h
		var icon: Texture2D = it[0]
		if icon:
			var sz := Vector2i(icon.get_size()) * _icon_scale()
			var off := Vector2i(_icon_w - sz.x, _item_h - sz.y) / 2
			var at := Vector2(_text_at.x, row_top)
			if pixel_text: # on the shape's grid
				at += _snap + Vector2(off / unit * unit)
			else:
				at += Vector2(off)
			draw_texture_rect(icon, Rect2(at, Vector2(sz)), false)
		var mid := (_item_h - font_h) / 2
		if pixel_text:
			mid = mid / unit * unit
		var base := row_top + mid + asc
		var cx := _text_at.x + _icon_w + _igap
		_draw_text(it[1], cx + _count_w - _text_w(it[1]), base, TEXT)
		_draw_text(it[2], cx + _count_w + _igap, base, TEXT if i == _item_hover else TEXT_DIM)
	# The answers; the marked one bright, with the arrow reaching into the bubble
	# from the left (on the grid, level with the answer's small letters),
	# nudging toward it.
	for i in _answers.size():
		var base := b + _answers_top + i * _line_h + asc
		var on := i == marked
		if on:
			var big := _arrow_k()
			var h := ARROW_H * big
			var cols := (h + 1) / 2
			var ax := (ARROW_IN + int(_time * NUDGE) % 2) * big - cols
			# Centered on the small letters (TinyFont's capitals with pixel_text).
			var mid := TinyFont.HEIGHT * 0.5 * unit if pixel_text else float(X_MID)
			var ay := roundi((base - mid - _snap.y) / unit - h * 0.5)
			for c in cols:
				_cell(ax + c, ay + c, 1, h - c * 2, ARROW)
		_draw_text(_answers[i], _text_at.x + _indent, base, TEXT if on else TEXT_DIM)
