class_name FollowLines
extends Node2D
## Who follows whom, while the follower is selected: a dashed gold line on
## the low-res image from his feet to those of the one he follows, the
## dashes marching toward the one followed. Pixel by pixel (one low-res
## pixel wide, an ink pixel under each), in true colors over the scene
## (PixelView.add_overlay, no tonemap). Placed where the render camera is as
## the frame is drawn, so it never lags the image.
##   var l := FollowLines.new()
##   l.view = pixel_view
##   l.pairs = func() -> Array: return [[from_world, to_world], ...]
##   pixel_view.add_overlay(l)

## Dash and gap (low-res pixels), and how fast the dashes march (pixels/s).
const DASH := 3
const GAP := 2
const SPEED := 10.0
## Left clear at each end, around the feet.
const TRIM := 3.0
const GOLD := Color("eab53e") # UIPalette.GOLD
const INK := Color("120c10") # UIPalette.INK

var view: PixelView
## Returns the lines to draw: [[Vector3 from, Vector3 to], ...] (world, feet).
var pairs: Callable
var _lines: Array = [] # [[Vector2, Vector2], ...] on the low-res image
## How far the dashes have marched (pixels, real time).
var _march := 0.0


func _ready() -> void:
	RenderingServer.frame_pre_draw.connect(_place)


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_place):
		RenderingServer.frame_pre_draw.disconnect(_place)


func _place() -> void:
	var lines: Array = []
	var cam := view.render_camera() if view else null
	if cam and pairs.is_valid():
		for pr: Array in pairs.call():
			var a: Vector3 = pr[0]
			var b: Vector3 = pr[1]
			if cam.is_position_behind(a) or cam.is_position_behind(b):
				continue
			lines.append([cam.unproject_position(a).round(), cam.unproject_position(b).round()])
	if lines.is_empty() and _lines.is_empty():
		return
	_lines = lines
	_march = fmod(Time.get_ticks_msec() * 0.001 * SPEED, float(DASH + GAP))
	queue_redraw()


func _draw() -> void:
	for ln: Array in _lines:
		var a: Vector2 = ln[0]
		var b: Vector2 = ln[1]
		var len := a.distance_to(b)
		if len <= TRIM * 2.0 + 1.0:
			continue
		# One pixel per step along the longer axis; the pattern counts back
		# from the one followed, so the dashes march toward him.
		var steps := int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
		for k in range(steps + 1):
			var t := float(k) / maxf(steps, 1)
			var along := t * len
			if along < TRIM or along > len - TRIM:
				continue
			var phase := fposmod(len - along + _march, float(DASH + GAP))
			if phase >= DASH:
				continue
			var p := (a + (b - a) * t).floor()
			draw_rect(Rect2(p + Vector2(0, 1), Vector2.ONE), INK)
			draw_rect(Rect2(p, Vector2.ONE), GOLD)
