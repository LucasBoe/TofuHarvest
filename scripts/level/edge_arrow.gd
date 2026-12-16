class_name EdgeArrow
extends Control
## Where the way goes on past the view: a small pixel arrow just inside the
## view's edge, where a route (e.g. the road ahead) leaves the view, aimed
## along it - so the way stays readable where the ground hides it. Shown
## only while part of the route lies beyond the view (all of it in view, or
## no route: none), the controls are on (no cutscene, no talk) and the view
## band is open; it fades in and out and bobs along its aim.
##   arrow = EdgeArrow.add_to(level, prompts)          # (any CanvasLayer)
##   arrow.route = func() -> PackedVector3Array: ...   # world points, in order
##   arrow.route = Callable()                          # off
## Several can want it (quests running side by side): each owner sets its
## own way and takes only its own away; the newest shows, the one under it
## comes back once it goes. `route =` is the owner "story"'s.
##   arrow.push("jon", func() -> PackedVector3Array: ...)
##   arrow.release("jon")
## A way to a bare spot (open ground, nothing labelled there: the way out
## at Chapter I's end) can ask for its end to be marked: once all of it is
## in view, the arrow hangs over its end, pointing down, until the player is
## there (push(owner, way, true)).

## Kept this far inside the view band (px).
const INSET := 22.0
## Over a marked end (mark_end): its tip this far over the spot (px); gone
## once the player is this near it (m).
const END_LIFT := 4.0
const END_NEAR := 5.0
## Its shape (pointing +x, px), the outline round it, colors.
const HEAD := [Vector2(11, 0), Vector2(-6, -10), Vector2(-2, 0), Vector2(-6, 10)]
const OUTLINE := 2.0
const FILL := Color("f2e4c4")
const EDGE := Color("1a1310")
## The bob along its aim: how far (px), how fast (rad/s).
const BOB := 3.0
const BOB_SPEED := 6.0
const FADE_RATE := 6.0

var level: Level
## Where the scene shows (StoryHud.view_band); unset: the whole view.
var band: Callable
## The way to point along: world points in order from where the player is
## (empty / invalid: no arrow) - the newest owner's (push); set, the owner
## "story"'s.
var route: Callable:
	get:
		return _routes[_routes.size() - 1][1] if not _routes.is_empty() else Callable()
	set(value):
		if value.is_valid():
			push("story", value)
		else:
			release("story")

## The ways by owner, in the order they came ([owner, Callable, mark_end]).
var _routes: Array = []

var _at := Vector2.ZERO
var _aim := Vector2.RIGHT
var _alpha := 0.0
var _t := 0.0


static func add_to(p_level: Level, layer: CanvasLayer, p_band := Callable()) -> EdgeArrow:
	var a := EdgeArrow.new()
	a.name = "EdgeArrow"
	a.level = p_level
	a.band = p_band
	a.mouse_filter = MOUSE_FILTER_IGNORE
	a.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	layer.add_child(a)
	return a


## `owner`'s way (the newest owner's shows); an owner that sets it again
## keeps its place. `mark_end`: with all of it in view, the arrow points
## down at its end.
func push(owner: String, way: Callable, mark_end := false) -> void:
	for r: Array in _routes:
		if r[0] == owner:
			r[1] = way
			r[2] = mark_end
			return
	_routes.append([owner, way, mark_end])


## `owner`'s way taken away (the one under it shows again).
func release(owner: String) -> void:
	for k in _routes.size():
		if _routes[k][0] == owner:
			_routes.remove_at(k)
			return


## Another owner than `owner` has a way up.
func taken_by_other(owner: String) -> bool:
	for r: Array in _routes:
		if r[0] != owner:
			return true
	return false


func _process(delta: float) -> void:
	_t += delta
	var view := get_viewport().get_visible_rect().size
	var b: Rect2 = band.call() if band.is_valid() else Rect2(Vector2.ZERO, view)
	var found := false
	if is_instance_valid(level) and level.controls.enabled and b.size.y > INSET * 3.0 and route.is_valid():
		var pts: PackedVector3Array = route.call()
		found = _find(pts, b.grow(-INSET))
		if not found and not pts.is_empty() and bool(_routes[_routes.size() - 1][2]):
			found = _over_end(pts[pts.size() - 1], b.grow(-INSET))
	_alpha = move_toward(_alpha, 1.0 if found else 0.0, delta * FADE_RATE)
	visible = _alpha > 0.0
	modulate.a = _alpha
	queue_redraw()


## Where the route first leaves `inner` after being in it (from the
## middle, if it starts outside): the arrow there, aimed that way.
func _find(pts: PackedVector3Array, inner: Rect2) -> bool:
	if pts.size() < 2 or level.rig == null or level.rig.camera == null:
		return false
	var prev: Variant = null
	for w in pts:
		var s := _screen(w)
		if inner.has_point(s):
			prev = s
			continue
		var from: Vector2 = prev if prev != null else inner.get_center()
		if from.distance_to(s) < 0.5:
			return false
		_at = _exit(from, s, inner)
		_aim = (s - from).normalized()
		return true
	return false


## The way's end `w` in `inner` and the player not there yet: the arrow over
## it, pointing down.
func _over_end(w: Vector3, inner: Rect2) -> bool:
	var s := _screen(w)
	if not inner.has_point(s) or level.player == null:
		return false
	if level.player.map_position().distance_to(Vector2(w.x, w.z)) < END_NEAR:
		return false
	_aim = Vector2.DOWN
	_at = s - Vector2(0.0, HEAD[0].x + END_LIFT + BOB)
	return true


## Screen point of world point w (as WorldPrompts: the unsnapped camera).
func _screen(w: Vector3) -> Vector2:
	var cam := level.rig.camera
	var vs := cam.get_viewport().get_visible_rect().size
	return cam.unproject_position(w) / vs * get_viewport().get_visible_rect().size


## Where the segment a (inside r) -> e leaves r.
static func _exit(a: Vector2, e: Vector2, r: Rect2) -> Vector2:
	var d := e - a
	var t := 1.0
	if d.x > 0.0:
		t = minf(t, (r.end.x - a.x) / d.x)
	elif d.x < 0.0:
		t = minf(t, (r.position.x - a.x) / d.x)
	if d.y > 0.0:
		t = minf(t, (r.end.y - a.y) / d.y)
	elif d.y < 0.0:
		t = minf(t, (r.position.y - a.y) / d.y)
	return a + d * clampf(t, 0.0, 1.0)


func _draw() -> void:
	if _alpha <= 0.0:
		return
	var c := (_at + _aim * sin(_t * BOB_SPEED) * BOB).round()
	var rot := _aim.angle()
	var fill := PackedVector2Array()
	var edge := PackedVector2Array()
	var mid := Vector2(0.5, 0.0)
	for p: Vector2 in HEAD:
		fill.append(c + p.rotated(rot))
		edge.append(c + (p + (p - mid).normalized() * OUTLINE).rotated(rot))
	draw_colored_polygon(edge, EDGE)
	draw_colored_polygon(fill, FILL)
