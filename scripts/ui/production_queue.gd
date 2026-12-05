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
## pending cards show behind the active one.
@export var card := Vector2(48, 48)
@export var offset := Vector2(4, -4)
@export var max_behind := 3
@export var icon: Texture2D
@export var reduced_motion := false
## Seconds of the slide-forward and slide-in animations.
const ANIM := 0.16
const RING_WIDTH := 3.0

## {"count": int, "progress": float} - polled every frame.
var source: Callable
## Right click: take the last object off the queue (set by the owner).
var remove_last: Callable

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
	tooltip_text = "" if _count == 0 else "%d in production queue\nRight-click: take the last one off" % _count
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and _count > 0 and remove_last.is_valid():
		remove_last.call()
		accept_event()


func _draw() -> void:
	if _count <= 0:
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
		_card(Rect2(pos, card), i == 0, a)
	if _count > max_behind + 1:
		_badge(str(_count))


func _card(r: Rect2, active: bool, alpha: float) -> void:
	var fill := UIPalette.SLOT if active else UIPalette.BG_LIGHT
	var rim := UIPalette.FRAME if active else UIPalette.FRAME_DARK
	draw_rect(r, Color(fill, alpha))
	draw_rect(r.grow(-0.5), Color(rim, alpha), false, 1.0)
	if not active:
		return # pending: just the card edge peeking out
	var c := r.get_center()
	if icon:
		var isz := Vector2(icon.get_size()) * floorf(minf(r.size.x, r.size.y) * 0.5 / icon.get_size().x)
		draw_texture_rect(icon, Rect2((c - isz * 0.5).round(), isz), false, Color(1, 1, 1, alpha))
	var rad := minf(r.size.x, r.size.y) * 0.5 - RING_WIDTH - 2.0
	draw_arc(c, rad, 0.0, TAU, 48, Color(UIPalette.SLOT_RIM, alpha), RING_WIDTH)
	if _progress > 0.0:
		# Clockwise from the top.
		draw_arc(c, rad, -PI * 0.5, -PI * 0.5 + TAU * clampf(_progress, 0.0, 1.0), 48,
			Color(UIPalette.GOLD, alpha), RING_WIDTH)


## The total count in the footprint's top-left corner (free of cards).
func _badge(text: String) -> void:
	var font := get_theme_default_font()
	var fs := get_theme_default_font_size()
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var r := Rect2(Vector2.ZERO, Vector2(maxf(ts.x + 6.0, 14.0), ts.y + 2.0))
	draw_rect(r, UIPalette.INK)
	draw_rect(r.grow(-0.5), UIPalette.FRAME, false, 1.0)
	draw_string(font, Vector2(r.position.x + (r.size.x - ts.x) * 0.5, r.position.y + font.get_ascent(fs) + 1.0),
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
