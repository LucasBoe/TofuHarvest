extends Control
## A great beast's health, wide across the top of the view: its name, and the
## bar in the enemies' colour. What a blow takes stays pale a moment, then
## drains. Slides in when the fight begins, away when it is over.
## show_fight() every frame while it lasts.

const WIDE := 440.0
const TALL := 16.0
## Below the resource bar and the sky clock hanging from it (SkyClock).
const TOP := 62.0
const PALE_WAIT := 0.45
const PALE_SPEED := 0.5 # shares of the bar a second
## It stays this long after the last show_fight().
const LINGER := 1.6

var _title := ""
var _share := 1.0
var _pale := 1.0
var _wait := 0.0
var _left := 0.0
var _in := 0.0
var _hit := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	visible = false


func show_fight(title: String, share: float) -> void:
	if _in <= 0.0 or title != _title:
		_share = share
		_pale = share
	if share < _share - 0.0001:
		_wait = PALE_WAIT
		_hit = 1.0
	_title = title
	_share = clampf(share, 0.0, 1.0)
	_pale = maxf(_pale, _share)
	_left = LINGER


func _process(delta: float) -> void:
	_left -= delta
	_in = move_toward(_in, 1.0 if _left > 0.0 else 0.0, delta * 3.0)
	visible = _in > 0.0
	if not visible:
		return
	_hit = move_toward(_hit, 0.0, delta * 5.0)
	_wait -= delta
	if _wait <= 0.0:
		_pale = move_toward(_pale, _share, PALE_SPEED * delta)
	queue_redraw()


func _draw() -> void:
	var ease_in := 1.0 - pow(1.0 - _in, 3.0)
	modulate.a = ease_in
	var at := Vector2(roundf((size.x - WIDE) * 0.5), roundf(TOP - 14.0 * (1.0 - ease_in)))
	var font := get_theme_default_font()
	var px := get_theme_default_font_size()
	var w := font.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var base := at + Vector2(roundf((WIDE - w) * 0.5), font.get_ascent(px))
	draw_string_outline(font, base, _title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, UIPalette.INK)
	draw_string(font, base, _title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, UIPalette.TEXT)
	var r := Rect2(at + Vector2(0, ceilf(font.get_height(px)) + 2.0), Vector2(WIDE, TALL))
	draw_rect(r.grow(3), UIPalette.INK)
	draw_rect(r.grow(2), UIPalette.FRAME)
	draw_rect(r.grow(1), UIPalette.FRAME_DARK)
	draw_rect(r, UIPalette.SLOT)
	var fill := roundf(WIDE * _share)
	if _share > 0.0:
		fill = maxf(fill, 1.0)
	draw_rect(Rect2(r.position, Vector2(roundf(WIDE * _pale), TALL)), UIPalette.FRAME_LIGHT)
	var col := UIPalette.ENEMY.lerp(Color.WHITE, _hit * 0.35)
	draw_rect(Rect2(r.position, Vector2(fill, TALL)), col)
	draw_rect(Rect2(r.position, Vector2(fill, 3)), col.lightened(0.25))
	draw_rect(Rect2(r.position + Vector2(0, TALL - 3), Vector2(fill, 3)), col.darkened(0.3))
	# Quarters, so one sees how far it is.
	for i in range(1, 4):
		draw_rect(Rect2(r.position + Vector2(roundf(WIDE * i / 4.0), 0), Vector2(1, TALL)), Color(UIPalette.INK, 0.55))
	# The frame's ends.
	for x: float in [r.position.x - 4.0, r.end.x + 4.0]:
		var c := Vector2(x, r.position.y + TALL * 0.5)
		for k in [[7.0, UIPalette.INK], [5.5, UIPalette.FRAME], [3.0, UIPalette.ENEMY.darkened(0.2)]]:
			var d: float = k[0]
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)]), k[1])
