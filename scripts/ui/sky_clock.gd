class_name SkyClock
extends Control
## The time of day: a small window on the sky hanging from the middle of the
## top bar (the user's pick, 2026-12-27; testers could not tell the time).
## The sun crosses it from left to right and sets as it gets dark, then the
## moon does the same; the sky takes the hour's colour; below, "Day 3" or
## "Night 3". It glows gold when the bells ring the night in (glow()).
## Shown with the top bar only: on a story's road the clock stands still.
##
## Drawn pixel by pixel into a small image (UI pixels, never smoothed), anew
## only when something in it changed.

const WIDE := 79
const TALL := 33
## The sky's part of it, inside the frame.
const SKY := Rect2i(2, 0, 75, 18)
## The sun is up between these (DayNightCycle.time_of_day): the light's own
## first and last glimmer.
const DAWN := 0.26
const DUSK := 0.74
## The sky through the day: [time of day, colour].
const HOURS := [
	[0.0, Color("1a1e3e")], [0.215, Color("1a1e3e")], [0.25, Color("78505a")],
	[0.275, Color("dea86e")], [0.34, Color("76a0b0")], [0.60, Color("76a0b0")],
	[0.675, Color("e2a054")], [0.735, Color("be5438")], [0.765, Color("3a305c")],
	[0.80, Color("1a1e3e")], [1.0, Color("1a1e3e")],
]
const HILLS := Color("1b1a18")
## The hills' height over the sky's lower edge at points along it.
const HILL_LINE := [[0, 1], [12, 4], [25, 1], [41, 3], [57, 0], [74, 3]]
const STARS := [Vector2i(7, 3), Vector2i(19, 9), Vector2i(30, 2), Vector2i(46, 6), Vector2i(58, 3), Vector2i(68, 9)]
const STAR := Color("c8d2ff")
const SUN := ["..kkkkk..", ".kyyyyyk.", "kyywwyyyk", "kywwwyyyk", "kywwyyyyk", "kyyyyyyyk", "kyyyyyyyk", ".kyyyyyk.", "..kkkkk.."]
const MOON := ["...mm....", "..mm.....", ".mmm.....", ".mmm.....", ".mmmm....", "..mmmm.mm", "...mmmmm.", ".....m..."]
const INKS := {"k": UIPalette.INK, "y": Color("ffd86a"), "w": Color("fff0b4"), "m": Color("dfe6ff")}
## The glow: so many pulses, each so many real seconds (the bells ring 9.5 s).
const PULSES := 6
const PULSE := 1.5

var clock: DayNightCycle
var bar: Control
## The day it is, from 1: one more at each dawn while the clock is shown.
var day := 1:
	set(v):
		day = v
		_name()

var _last := -1.0
var _night := false
var _label: Label
var _image := Image.create_empty(WIDE, TALL, false, Image.FORMAT_RGBA8)
var _frame: Image
var _texture: ImageTexture
var _glow: ImageTexture
var _shine := 0.0
var _pulsing: Tween
## What the image shows (_paint).
var _drawn := []


func _ready() -> void:
	size = Vector2(WIDE, TALL)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tooltip_text = "Night falls when the sun sets on the right."
	_frame = _make_frame()
	_texture = ImageTexture.create_from_image(_image)
	_glow = ImageTexture.create_from_image(_make_glow())
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.position = Vector2(0, SKY.end.y - 1)
	_label.size = Vector2(WIDE, TALL - SKY.end.y - 1)
	add_child(_label)
	_name()


## Pulses gold a few times: the bells ring the night in.
func glow() -> void:
	if _pulsing:
		_pulsing.kill()
	_pulsing = create_tween().set_loops(PULSES).set_ignore_time_scale(true)
	_pulsing.tween_method(_set_shine, 0.0, 1.0, PULSE * 0.35).set_trans(Tween.TRANS_SINE)
	_pulsing.tween_method(_set_shine, 1.0, 0.0, PULSE * 0.65).set_trans(Tween.TRANS_SINE)


func _set_shine(v: float) -> void:
	_shine = v
	queue_redraw()


func _process(_delta: float) -> void:
	visible = clock != null and bar != null and bar.visible
	if not visible:
		_last = -1.0
		return
	position = Vector2(roundf((get_viewport_rect().size.x - WIDE) * 0.5), roundf(bar.position.y + bar.size.y) - 1.0)
	var t := clock.time_of_day
	# (The clock set back by hand is no new day.)
	var passed := fposmod(t - _last, 1.0)
	if _last >= 0.0 and passed < 0.5 and _last != DAWN and fposmod(DAWN - _last, 1.0) <= passed:
		day += 1
	_last = t
	var night := t < DAWN or t >= DUSK
	if night != _night:
		_night = night
		_name()
	_paint(t)


## (After midnight it is still that day's night: `day` counts at dawn.)
func _name() -> void:
	if _label:
		_label.text = "%s %d" % ["Night" if _night else "Day", day]


func _paint(t: float) -> void:
	var across := fposmod(t - DUSK, 1.0) / (1.0 - DUSK + DAWN) if _night else (t - DAWN) / (DUSK - DAWN)
	var at := Vector2i(SKY.position.x + 5 + roundi((SKY.size.x - 10) * across), 14 - roundi(sin(PI * across) * 8.0))
	var sky := _sky(t)
	var now := [at, sky.to_rgba32(), _night]
	if now == _drawn:
		return
	_drawn = now
	_image.fill_rect(SKY, sky)
	# Paler towards the ground by day, a little bluer at night.
	var low := Color("323864") if t > 0.77 or t < 0.23 else Color("f0be82")
	for k in 6:
		_image.fill_rect(Rect2i(SKY.position.x, SKY.end.y - 1 - k, SKY.size.x, 1), sky.lerp(low, 0.45 - 0.07 * k))
	if t > 0.785 or t < 0.225:
		for s: Vector2i in STARS:
			_image.set_pixelv(SKY.position + s, STAR)
	var rows: Array = MOON if _night else SUN
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var p := at + Vector2i(x - 4, y - 4)
			if row[x] != "." and SKY.has_point(p):
				_image.set_pixelv(p, INKS[row[x]])
	for x in SKY.size.x:
		var h := _hill(x)
		_image.fill_rect(Rect2i(SKY.position.x + x, SKY.end.y - h, 1, h), HILLS)
	_image.blend_rect(_frame, Rect2i(0, 0, WIDE, TALL), Vector2i.ZERO)
	_texture.update(_image)
	queue_redraw()


func _draw() -> void:
	draw_texture(_texture, Vector2.ZERO)
	if _shine > 0.0:
		draw_texture(_glow, Vector2(-4, 0), Color(1, 1, 1, _shine))


static func _sky(t: float) -> Color:
	for i in range(1, HOURS.size()):
		if t <= HOURS[i][0]:
			var a: float = HOURS[i - 1][0]
			return (HOURS[i - 1][1] as Color).lerp(HOURS[i][1], (t - a) / (float(HOURS[i][0]) - a))
	return HOURS[0][1]


static func _hill(x: int) -> int:
	for i in range(1, HILL_LINE.size()):
		if x <= HILL_LINE[i][0]:
			var a: int = HILL_LINE[i - 1][0]
			return roundi(lerpf(HILL_LINE[i - 1][1], HILL_LINE[i][1], float(x - a) / (HILL_LINE[i][0] - a)))
	return 0


## How far in from the window's edge pixel (x, y) lies, its lower corners cut
## off (negative: outside).
static func _inside(x: int, y: int) -> int:
	var side := mini(x, WIDE - 1 - x)
	return mini(mini(side, TALL - 1 - y), side + TALL - 1 - y - 7)


## Ink round a tan line, the name's plum panel; the sky left clear.
static func _make_frame() -> Image:
	var img := Image.create_empty(WIDE, TALL, false, Image.FORMAT_RGBA8)
	for y in TALL:
		for x in WIDE:
			var d := _inside(x, y)
			if d == 0:
				img.set_pixel(x, y, UIPalette.INK)
			elif d == 1:
				img.set_pixel(x, y, UIPalette.FRAME)
			elif d > 1 and y >= SKY.end.y:
				img.set_pixel(x, y, UIPalette.FRAME_DARK if y == SKY.end.y else UIPalette.BG)
	return img


## The frame in gold with a soft rim of light round it, 4 pixels wide.
static func _make_glow() -> Image:
	var img := Image.create_empty(WIDE + 8, TALL + 4, false, Image.FORMAT_RGBA8)
	for y in TALL + 4:
		for x in WIDE + 8:
			var d := _inside(x - 4, y)
			if d == 0 or d == 1:
				img.set_pixel(x, y, UIPalette.GOLD)
			elif d < 0 and d >= -4:
				img.set_pixel(x, y, Color(UIPalette.GOLD, 0.6 + 0.13 * d))
	return img
