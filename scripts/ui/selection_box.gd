class_name SelectionBox
extends Control
## The rubber band of a box selection (left-drag, window pixels): a frame in
## the hover outline's warm white over a faint fill, on the game's pixel
## grid (`grid` window pixels per low-res texel).

const LINE := Color(1.0, 0.94, 0.80, 0.9)
const FILL := Color(1.0, 0.94, 0.80, 0.07)

var grid := 4
var _from := Vector2.ZERO
var _to := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func show_box(from: Vector2, to: Vector2) -> void:
	_from = from
	_to = to
	visible = true
	queue_redraw()


func hide_box() -> void:
	visible = false


## The box (window pixels).
func box() -> Rect2:
	return Rect2(_from, Vector2.ZERO).expand(_to)


func _draw() -> void:
	var g := float(maxi(grid, 1))
	var r := box()
	var a := (r.position / g).floor() * g
	var b := (r.end / g).ceil() * g
	r = Rect2(a, b - a)
	draw_rect(r, FILL)
	var w := g * 0.5
	draw_rect(Rect2(r.position, Vector2(r.size.x, w)), LINE)
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - w), Vector2(r.size.x, w)), LINE)
	draw_rect(Rect2(r.position, Vector2(w, r.size.y)), LINE)
	draw_rect(Rect2(r.position + Vector2(r.size.x - w, 0), Vector2(w, r.size.y)), LINE)
