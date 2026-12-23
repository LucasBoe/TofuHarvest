class_name ProductionQueue
extends Control
## A compact production queue: the object in production as a card with a
## radial progress ring around its icon, pending objects as cards stacked
## behind it (up to MAX_BEHIND), and the total count in a small badge once
## there are more than fit. Always takes the full stack footprint, whatever
## the queue length (no layout shifts); empty, it draws nothing.
##
## Reads its state every frame from `source` (a Callable returning
## {"count": unfinished objects, "progress": 0..1 of the front one}), so the
## ring follows the actual production. When the count drops (the front one
## is done) the stack slides forward; a card that becomes visible slides in
## at the back. `reduced_motion` skips the animations.

## Card size, the offset of each card behind the one in front, and how many
## pending cards show behind the active one (art pixels: the UI's native 1x).
@export var card := Vector2(24, 24)
@export var offset := Vector2(2, -2)
@export var max_behind := 3
@export var icon: Texture2D
@export var reduced_motion := false
## Seconds of the slide-forward and slide-in animations.
const ANIM := 0.16
## The progress ring: this many pixels thick, its outer edge this far in from
## the card's edge.
const RING_WIDTH := 2.0
const RING_INSET := 1.5

## Card side -> the ring's pixels, [offset from the card's corner, angle
## clockwise from the top (0..1)], in angle order.
static var _rings := {}

## {"count": int, "progress": float} - polled every frame.
var source: Callable
## Right click: take the last object off the queue (set by the owner).
var remove_last: Callable
## Left click: queue one more (set by the owner; unset: the queue is only
## shown). The card is then the button: empty, it still shows (`idle`),
## dimmed while one more can't be had (`enabled`).
var add_one: Callable
var idle := false
var enabled := true
## The owner's tooltip, the queue's count after it.
var tip := ""
## The panel its tooltip stands beside (SideTip; null: at the mouse).
var tip_beside: Control
## What one costs, as icons under the tooltip (SideTip.make).
var tip_costs: Array = []

var _count := 0
var _progress := 0.0
## 1 -> 0 while the stack slides forward after a completion.
var _advance := 0.0
## 0 -> 1 while a newly visible back card slides in.
var _appear := 1.0


func _ready() -> void:
	var span := Vector2(absf(offset.x), absf(offset.y)) * max_behind
	custom_minimum_size = card + span
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ProjectSettings.has_setting("accessibility/reduced_motion"):
		reduced_motion = reduced_motion or bool(ProjectSettings.get_setting("accessibility/reduced_motion"))


func _process(delta: float) -> void:
	var count := _count
	var progress := _progress
	if source.is_valid():
		var s: Dictionary = source.call()
		count = int(s.get("count", 0))
		progress = float(s.get("progress", 0.0))
	if count < _count and _count > 0:
		_advance = 0.0 if reduced_motion else 1.0 # the front one is done
	elif count > _count and count <= max_behind + 1:
		_appear = 1.0 if reduced_motion else 0.0 # a new card at the back
	_count = count
	_progress = progress
	var step := delta / ANIM
	_advance = maxf(_advance - step, 0.0)
	_appear = minf(_appear + step, 1.0)
	var line := "" if _count == 0 else "%d queued. Right-click: one less" % _count
	tooltip_text = tip + ("\n" if tip != "" and line != "" else "") + line
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if add_one.is_valid() and enabled else Control.CURSOR_ARROW
	queue_redraw()


func _make_custom_tooltip(for_text: String) -> Object:
	return SideTip.make(for_text, tip_beside, tip_costs) if tip_beside else null


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT and _count > 0 and remove_last.is_valid():
		remove_last.call()
		accept_event()
	elif mb.button_index == MOUSE_BUTTON_LEFT and add_one.is_valid() and enabled:
		add_one.call()
		accept_event()


func _draw() -> void:
	if _count <= 0:
		if idle: # (the card as a button: nothing queued yet)
			_card(Rect2(Vector2(0, size.y - card.y), card), true, 1.0 if enabled else 0.45, false)
		return
	var visible_n := mini(_count, max_behind + 1)
	# The front card's corner: bottom-left of the footprint (cards behind sit
	# up and to the right).
	var front := Vector2(0, size.y - card.y)
	# Back to front, so the active card is drawn last (on top).
	for i in range(visible_n - 1, -1, -1):
		var slot := float(i) + _advance # sliding forward from one slot back
		var pos := front + offset * slot
		var a := 1.0
		if i == visible_n - 1 and _appear < 1.0 and i > 0:
			pos += offset * (1.0 - _appear)
			a = _appear
		_card(Rect2(pos.round(), card), i == 0, a) # (whole pixels while sliding)
	if _count > max_behind + 1:
		_badge(str(_count))


func _card(r: Rect2, active: bool, alpha: float, ring := true) -> void:
	var fill := UIPalette.SLOT if active else UIPalette.BG_LIGHT
	var rim := UIPalette.FRAME if active else UIPalette.FRAME_DARK
	draw_rect(r, Color(fill, alpha))
	draw_rect(r.grow(-0.5), Color(rim, alpha), false, 1.0)
	if not active:
		return # pending: just the card edge peeking out
	var c := r.get_center()
	if icon:
		var isz := Vector2(icon.get_size()) * maxf(floorf(minf(r.size.x, r.size.y) * 0.5 / icon.get_size().x), 1.0)
		draw_texture_rect(icon, Rect2((c - isz * 0.5).round(), isz), false, Color(1, 1, 1, alpha))
	if not ring:
		return
	# The ring pixel by pixel (a drawn arc would be smoother than the pixels),
	# gold clockwise from the top as far as the progress.
	var done := clampf(_progress, 0.0, 1.0)
	var gold := Color(UIPalette.GOLD, alpha)
	var rim_c := Color(UIPalette.SLOT_RIM, alpha)
	for p: Array in _ring(int(minf(r.size.x, r.size.y))):
		draw_rect(Rect2(r.position + (p[0] as Vector2), Vector2.ONE), gold if float(p[1]) < done else rim_c)


## The ring's pixels for a card `side` pixels square (see _rings).
static func _ring(side: int) -> Array:
	if not _rings.has(side):
		var px := []
		var ro := side * 0.5 - RING_INSET
		var ri := ro - RING_WIDTH
		var c := Vector2(side, side) * 0.5
		for y in side:
			for x in side:
				var d := Vector2(x + 0.5, y + 0.5) - c
				if d.length() >= ri and d.length() < ro:
					px.append([Vector2(x, y), fposmod(atan2(d.x, -d.y), TAU) / TAU])
		px.sort_custom(func(p: Array, q: Array) -> bool: return p[1] < q[1])
		_rings[side] = px
	return _rings[side]


## The total count in the footprint's top-left corner (free of cards).
func _badge(text: String) -> void:
	var font := get_theme_default_font()
	var fs := get_theme_default_font_size()
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).ceil()
	var r := Rect2(Vector2.ZERO, Vector2(maxf(ts.x + 4.0, 7.0), ts.y))
	draw_rect(r, UIPalette.INK)
	draw_rect(r.grow(-0.5), UIPalette.FRAME, false, 1.0)
	draw_string(font, Vector2(floorf((r.size.x - ts.x) * 0.5), roundf(font.get_ascent(fs))),
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIPalette.TEXT)


## A 12 px boat icon (outlined, like the resource icons).
static func boat_icon() -> Texture2D:
	var rows := [
		"............",
		"............",
		"............",
		"........DD..",
		".......DLD..",
		"......DLD...",
		"DDDDDDDDDDDD",
		"DLLLLLLLLLLD",
		".DWWWWWWWWD.",
		"..DWWWWWWD..",
		"...DDDDDD...",
		"............",
	]
	var colors := {"D": UIPalette.INK, "L": Color("c08a52"), "W": Color("7a4c2c")}
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in 12:
			var ch: String = rows[y][x]
			if colors.has(ch):
				img.set_pixel(x, y, colors[ch])
	return ImageTexture.create_from_image(img)
