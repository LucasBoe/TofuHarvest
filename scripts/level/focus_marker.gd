class_name FocusMarker
extends CanvasLayer
## Where the player went once the camera has lost him: soon after he leaves
## the view (panned away by hand), a round pin with his portrait sits on the
## edge of the screen, its tip pointing at him, with the key that brings the
## camera back - [SPACE] "back to you" the first times, the key alone once it
## has been used LEARNED_AFTER times (counted over the session). Clicking the
## pin does the same as Space. Drawn in the UI's native 1x, no panels: the
## pin and key are built pixel by pixel, the words outlined over the scene.
##   var m := FocusMarker.new()
##   m.setup(level, portrait, hud.view_band)   # band: optional, -> Rect2
##   level.add_child(m)

## The pin: a ring of this radius round the portrait, and its tip reaching
## this much further out toward him.
const RADIUS := 13.0
const TIP := 7.0
## The pin's centre keeps this far in from the edge of the view.
const INSET := 24.0
## Seconds he must be out of view before it shows; fade in and out.
const SHOW_AFTER := 0.5
const FADE_RATE := 6.0
## The tip turns in this many steps (a pin image each, made when needed).
const TURNS := 48
## Once Space (or C, or a click on the pin) has brought him back this often,
## the words go and the key stays.
const LEARNED_AFTER := 2
const KEY := "SPACE"
const WORDS := "back to you"
## Point aimed at: this high on him (m).
const AIM_UP := 0.6

static var _uses := 0

var level: Level
var portrait: Texture2D
## Where the scene shows (screen space, e.g. between cutscene bars); empty
## while it is hidden (a fade to black). Unset: the whole view.
var band: Callable

var _canvas: Control
var _hit: Control
var _pins := {}
var _key_tex: ImageTexture
var _portrait_img: Image
var _off := 0.0
var _alpha := 0.0
var _at := Vector2.ZERO
var _turn := 0
var _words_right := true


func setup(p_level: Level, p_portrait: Texture2D, p_band := Callable()) -> void:
	level = p_level
	portrait = p_portrait
	band = p_band


func _init() -> void:
	name = "FocusMarker"
	layer = 7 # over the level's UI (6), under the story's bars and fades (8)
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_paint)
	add_child(_canvas)
	_hit = Control.new()
	_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	_hit.visible = false
	_hit.gui_input.connect(_on_hit_input)
	add_child(_hit)


func _ready() -> void:
	if portrait:
		_portrait_img = portrait.get_image()
		if _portrait_img.is_compressed():
			_portrait_img.decompress()
		_portrait_img.convert(Image.FORMAT_RGBA8)


## Back onto the player: what Space does (in play it selects him too).
func refocus() -> void:
	if not is_instance_valid(level):
		return
	level.rig.unframe()
	level.rig.follow(level.player)
	if level.controls.enabled:
		level.controls.select_player()


func _input(event: InputEvent) -> void:
	if _alpha < 0.5 or not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if k.pressed and not k.echo and (k.physical_keycode == KEY_SPACE or k.physical_keycode == KEY_C):
		_uses += 1


func _on_hit_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _alpha > 0.5:
		_uses += 1
		refocus()
		_hit.accept_event()


func _process(delta: float) -> void:
	var view := _canvas.get_viewport_rect().size
	var b: Rect2 = band.call() if band.is_valid() else Rect2(Vector2.ZERO, view)
	var p: Variant = _player_on_screen(view)
	var off := p != null and b.size.y > INSET * 2.0 and not b.has_point(p)
	_off = _off + delta if off else 0.0
	var showing := _off > SHOW_AFTER
	if b.size.y <= INSET * 2.0:
		_alpha = 0.0 # (hidden: black)
	else:
		_alpha = move_toward(_alpha, 1.0 if showing else 0.0, delta * FADE_RATE)
	if off:
		_place(p, b)
	_hit.visible = _alpha > 0.5
	_canvas.queue_redraw()


## His aim point in screen space (null: no level or camera yet).
func _player_on_screen(view: Vector2) -> Variant:
	if not is_instance_valid(level) or not is_instance_valid(level.player) or level.pixel_view == null:
		return null
	var cam := level.pixel_view.render_camera()
	if cam == null:
		return null
	var vs := cam.get_viewport().get_visible_rect().size
	return cam.unproject_position(level.player.global_position + Vector3.UP * AIM_UP) / vs * view


## On the edge of the band, on the line from its middle to him; the tip at
## him; the key and words on the side toward the middle.
func _place(p: Vector2, b: Rect2) -> void:
	var inner := b.grow(-INSET)
	var c := b.get_center()
	var d := p - c
	var t := INF
	if absf(d.x) > 0.001:
		t = minf(t, (inner.size.x * 0.5) / absf(d.x))
	if absf(d.y) > 0.001:
		t = minf(t, (inner.size.y * 0.5) / absf(d.y))
	if t == INF:
		return
	_at = (c + d * minf(t, 1.0)).round()
	var ang := (p - _at).angle()
	_turn = posmod(roundi(ang / TAU * TURNS), TURNS)
	_words_right = _at.x <= c.x
	var w := float(_key_width() + 2)
	if _uses < LEARNED_AFTER:
		w += 5.0 + _font().get_string_size(WORDS, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x
	var r := RADIUS + 2.0
	var x0 := _at.x - r if _words_right else _at.x - r - 6.0 - w
	var x1 := _at.x + r + 6.0 + w if _words_right else _at.x + r
	_hit.position = Vector2(x0, _at.y - r)
	_hit.size = Vector2(x1 - x0, r * 2.0)


func _paint() -> void:
	if _alpha <= 0.0:
		return
	var tint := Color(1, 1, 1, _alpha)
	var pin := _pin(_turn)
	var half := pin.get_size() * 0.5
	_canvas.draw_texture(pin, _at - half, tint)
	var font := _font()
	var fs := _font_size()
	var key := _key()
	var words := _uses < LEARNED_AFTER
	var words_w := font.get_string_size(WORDS, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if words else 0.0
	var block := key.get_width() + (5.0 + words_w if words else 0.0)
	var x := _at.x + RADIUS + 5.0 if _words_right else _at.x - RADIUS - 5.0 - block
	var kt := Vector2(x, _at.y - floorf(key.get_height() * 0.5))
	_canvas.draw_texture(key, kt, tint)
	var base := kt.y + 1.0 + font.get_ascent(fs) - 2.0
	_canvas.draw_string(font, Vector2(kt.x + 5.0, base), KEY, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UIPalette.TEXT_DARK, _alpha))
	if words:
		var wp := Vector2(kt.x + key.get_width() + 5.0, base)
		_canvas.draw_string_outline(font, wp, WORDS, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 2, Color(UIPalette.INK, _alpha))
		_canvas.draw_string(font, wp, WORDS, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UIPalette.FRAME_LIGHT, _alpha))


func _font() -> Font:
	return _canvas.get_theme_default_font()


func _font_size() -> int:
	return _canvas.get_theme_default_font_size()


func _key_width() -> int:
	return int(_font().get_string_size(KEY, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x) + 8


## The key: a light cap with rounded corners and a darker lip below, in a
## dark halo (its letters are drawn over it).
func _key() -> ImageTexture:
	if _key_tex:
		return _key_tex
	var w := _key_width()
	var h := 13
	var img := Image.create_empty(w + 2, h + 3, false, Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			if _in_rounded(x, y, img.get_width(), img.get_height(), 3):
				img.set_pixel(x, y, UIPalette.INK)
	for y in h + 1:
		for x in w:
			if _in_rounded(x, y, w, h + 1, 2):
				img.set_pixel(x + 1, y + 1, UIPalette.FRAME if y == h else UIPalette.FRAME_LIGHT)
	_key_tex = ImageTexture.create_from_image(img)
	return _key_tex


## Inside a w x h box whose corners are cut by `r` pixels (x + y < r).
static func _in_rounded(x: int, y: int, w: int, h: int, r: int) -> bool:
	var cx := mini(x, w - 1 - x)
	var cy := mini(y, h - 1 - y)
	return cx + cy >= r


## The pin turned to step `turn`: a ring (light) round a round portrait, a
## point toward him, all in a dark pixel outline.
func _pin(turn: int) -> ImageTexture:
	if _pins.has(turn):
		return _pins[turn]
	var s := int(ceilf(RADIUS + TIP)) * 2 + 6
	var c := Vector2(s, s) * 0.5 # (a pixel corner: an even, nub-free ring)
	var ang := float(turn) / TURNS * TAU
	var d := RADIUS + TIP
	var a := acos(RADIUS / d)
	var tri := PackedVector2Array([c + Vector2.from_angle(ang) * d,
		c + Vector2.from_angle(ang + a) * RADIUS, c + Vector2.from_angle(ang - a) * RADIUS])
	var mask := PackedByteArray()
	mask.resize(s * s)
	for y in s:
		for x in s:
			var q := Vector2(x + 0.5, y + 0.5)
			if q.distance_to(c) <= RADIUS or Geometry2D.is_point_in_polygon(q, tri):
				mask[y * s + x] = 1
	var img := Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	var at := func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < s and y < s and mask[y * s + x] == 1
	for y in s:
		for x in s:
			if at.call(x, y):
				var edge: bool = not (at.call(x + 1, y) and at.call(x - 1, y) and at.call(x, y + 1) and at.call(x, y - 1))
				img.set_pixel(x, y, UIPalette.FRAME_LIGHT if edge else UIPalette.BG)
			else:
				for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
						Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
					if at.call(x + o.x, y + o.y):
						img.set_pixel(x, y, UIPalette.INK)
						break
	if _portrait_img:
		var ps := _portrait_img.get_size()
		var o := Vector2i(c) - ps / 2
		for y in ps.y:
			for x in ps.x:
				var px := _portrait_img.get_pixel(x, y)
				if px.a > 0.0 and Vector2(o.x + x + 0.5, o.y + y + 0.5).distance_to(c) <= RADIUS - 2.2:
					img.set_pixel(o.x + x, o.y + y, Color(px, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_pins[turn] = tex
	return tex
