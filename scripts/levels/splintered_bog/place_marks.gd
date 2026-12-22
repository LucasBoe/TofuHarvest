extends CanvasLayer
## Markers for the settlements of Chapter II (opening.gd), so the player
## knows which way each lies: over a place in view its name, with a diamond
## under it; out of view a small pin on the edge of the screen, its name
## beside it and its point toward it. Gold: a quest leads there. Click on
## one: the view goes there. Seen through the dark (people have told him where
## they are).

const LIFT := 5.0
const INSET := 14.0
## Kept free of pins: the quests' list (its width), the lord's portrait and
## the compass in the right corners.
const LIST_W := 280.0
const PORTRAIT := Vector2(44, 48)
const COMPASS := Vector2(58, 64)
const FADE := 5.0
const SIZE := 5.0

class Mark:
	var title := ""
	var at := Vector3.ZERO
	var wanted := false
	var alpha := 0.0
	var pos := Vector2.ZERO
	var aim := Vector2.ZERO # (ZERO: in view)
	var box := Rect2()

var level: Level
## The view between the bars; what of it the quests' list leaves free below it.
var room: Callable
var below: Callable
var _marks := {}
var _canvas: Control


func setup(p_level: Level, p_room: Callable, p_below: Callable) -> void:
	level = p_level
	room = p_room
	below = p_below


func _init() -> void:
	name = "PlaceMarks"
	layer = 7 # (with the prompts: over the level's UI, under the bars)
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_paint)
	add_child(_canvas)


func put(title: String, at: Vector3, wanted := false) -> void:
	var m: Mark = _marks.get(title)
	if m == null:
		m = Mark.new()
		m.title = title
		_marks[title] = m
	m.at = at
	m.wanted = wanted


func has(title: String) -> bool:
	return _marks.has(title)


func _process(delta: float) -> void:
	var b: Rect2 = room.call()
	var live := level.controls.enabled and b.size.y > 0.0
	var inner := b.grow(-INSET) if b.size.x > INSET * 2.0 and b.size.y > INSET * 2.0 else Rect2()
	live = live and inner.has_area()
	var cam := level.rig.camera
	var scale := get_viewport().get_visible_rect().size / cam.get_viewport().get_visible_rect().size
	var font := _canvas.get_theme_default_font()
	var fs := _canvas.get_theme_default_font_size()
	for m: Mark in _marks.values():
		m.alpha = move_toward(m.alpha, 1.0 if live else 0.0, delta * FADE)
		var p: Vector2 = cam.unproject_position(m.at + Vector3.UP * LIFT) * scale
		var w := font.get_string_size(m.title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if inner.has_point(p):
			m.aim = Vector2.ZERO
			m.pos = p.round()
			m.box = Rect2(m.pos + Vector2(-w * 0.5 - 4.0, -24.0), Vector2(w + 8.0, 30.0))
		elif live:
			var c := inner.get_center()
			var d := p - c
			m.aim = d.normalized()
			var k := minf(inner.size.x * 0.5 / maxf(absf(d.x), 0.01), inner.size.y * 0.5 / maxf(absf(d.y), 0.01))
			m.pos = (c + d * k).round()
			var left := m.pos.x > c.x
			m.box = Rect2(m.pos + Vector2(-w - 14.0 if left else -8.0, -9.0), Vector2(w + 22.0, 18.0))
	# Off the corners that are taken, along the edge.
	var list: float = (below.call() as Rect2).position.y - b.position.y
	var taken: Array[Rect2] = [Rect2(b.position, Vector2(LIST_W, list)) if list > 4.0 else Rect2(),
		Rect2(Vector2(b.end.x - PORTRAIT.x, b.position.y), PORTRAIT), Rect2(b.end - COMPASS, COMPASS)]
	for m: Mark in _marks.values():
		for r in taken:
			if m.aim == Vector2.ZERO or not r.has_area() or not m.box.intersects(r):
				continue
			var on_side := m.pos.x <= inner.position.x + 1.0 or m.pos.x >= inner.end.x - 1.0
			var by := Vector2.ZERO
			if on_side:
				by.y = r.position.y - m.box.end.y if r.position.y > b.get_center().y else r.end.y - m.box.position.y
			else:
				by.x = r.position.x - m.box.end.x if r.position.x > b.get_center().x else r.end.x - m.box.position.x
			m.pos += by.round()
			m.box.position += by.round()
	# Pins that fall on one another step aside along the edge.
	var placed: Array[Mark] = []
	for m: Mark in _marks.values():
		for o in placed:
			if m.aim != Vector2.ZERO and o.aim != Vector2.ZERO and m.box.intersects(o.box):
				var dy := o.box.end.y + 1.0 - m.box.position.y
				if m.pos.y + dy > inner.end.y:
					dy = o.box.position.y - 1.0 - m.box.end.y
				m.pos.y += dy
				m.box.position.y += dy
		placed.append(m)
	_canvas.queue_redraw()


func _paint() -> void:
	var font := _canvas.get_theme_default_font()
	var fs := _canvas.get_theme_default_font_size()
	for m: Mark in _marks.values():
		if m.alpha <= 0.0:
			continue
		var tint := Color(UIPalette.GOLD if m.wanted else UIPalette.TEXT, m.alpha)
		var ink := Color(UIPalette.INK, m.alpha)
		var w := font.get_string_size(m.title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at: Vector2
		var shape: PackedVector2Array
		if m.aim == Vector2.ZERO:
			shape = PackedVector2Array([Vector2(0, -SIZE), Vector2(SIZE, 0), Vector2(0, SIZE), Vector2(-SIZE, 0)])
			at = m.pos + Vector2(roundf(-w * 0.5), -10.0)
		else:
			var s := m.aim.orthogonal()
			shape = PackedVector2Array([m.aim * (SIZE + 3.0), s * SIZE - m.aim * 2.0, -m.aim * 5.0, -s * SIZE - m.aim * 2.0])
			at = m.pos + Vector2(-w - 12.0 if m.pos.x > get_viewport().get_visible_rect().size.x * 0.5 else 12.0, 4.0)
		var grown := PackedVector2Array()
		var pts := PackedVector2Array()
		for q in shape:
			grown.append(m.pos + q + q.normalized() * 2.5)
			pts.append(m.pos + q)
		_canvas.draw_colored_polygon(grown, ink)
		_canvas.draw_colored_polygon(pts, tint)
		_canvas.draw_string_outline(font, at.round(), m.title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, ink)
		_canvas.draw_string(font, at.round(), m.title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tint)


## A click on one: there (Space brings the view back to the lord).
func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT or not level.controls.enabled:
		return
	for m: Mark in _marks.values():
		if m.aim != Vector2.ZERO and m.box.has_point(mb.position):
			level.rig.following = false
			level.rig._target_pos = Vector3(m.at.x, 0.0, m.at.z)
			get_viewport().set_input_as_handled()
			return
