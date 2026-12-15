class_name ClickGuide
extends Node
## Click tutorials: a lesson walks the player through a few clicks, one step
## at a time - each step a prompt right on the thing to click (WorldPrompts)
## and that thing pulsing in gold: a world one (a building, a figure, a fire)
## in the selected outline (PixelView.set_guide_outlines), a UI one (a list
## row, a button) in a gold frame round it (as the build ring frames a
## wanted building). Off screen, the edge arrow points the way to a world one
## (while the story's own arrow isn't up).
## A lesson shows the first time only (over the session: learn / learned);
## the story keeps its short bottom hint for the times after - and leaves it
## off while a step shows. One lesson at a time (quests overlap): a lesson
## takes the guide (take) and lets it go once through (release); another
## that finds it taken shows its hint meanwhile and waits.
##   guide.point("[RMB] Ride here", storage.node, 1.5)        # pulses it
##   guide.point("[LMB] Select Harl", harl.sprite, 1.9)       # a figure
##   guide.point("[RMB] Put it out", fire, 2.2, ruin_node)     # pulses another
##   guide.point_ui("[LMB] Take an apprentice", func() -> Rect2: return r)
##   guide.clear()
##   if not ClickGuide.learned("load") and guide.take("load"): ...
##   guide.release("load"); ClickGuide.learn("load")

## The prompt's key (one step shows at a time).
const KEY := "click_guide"
## The pulse: on for ON_SHARE of each beat, BEATS a second; the UI frame
## fades in and out with it.
const BEATS := 1.4
const ON_SHARE := 0.6
## The UI frame: this many px out from the thing.
const FRAME_OUT := 2.0
## The arrow's way is worked out again this often (s).
const ROUTE_EVERY := 1.5

static var _learned := {}

var level: Level
var prompts: WorldPrompts
var arrow: EdgeArrow
## The way from the player to a world point: (Vector3) -> PackedVector3Array
## (unset: no arrow).
var route_to: Callable

## The lesson that has the guide ("": free).
var lesson := ""
var _target: Node3D
var _pulse: Node3D
var _rect := Callable()
var _t := 0.0
var _route := PackedVector3Array()
var _route_wait := 0.0
var _arrow_route: Callable
var _layer: CanvasLayer
var _frame: Control


## The lesson `key` has been shown through once (this session).
static func learned(key: String) -> bool:
	return _learned.has(key)


static func learn(key: String) -> void:
	_learned[key] = true


func setup(p_level: Level, p_prompts: WorldPrompts, p_arrow: EdgeArrow = null, p_route_to := Callable()) -> void:
	level = p_level
	prompts = p_prompts
	arrow = p_arrow
	route_to = p_route_to
	_arrow_route = _way
	_layer = CanvasLayer.new()
	_layer.layer = 7 # (with the prompts)
	add_child(_layer)
	_frame = Control.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.visible = false
	_frame.draw.connect(_draw_frame)
	_layer.add_child(_frame)


## The guide for lesson `key`: true if it is free (taken now) or already
## its own.
func take(key: String) -> bool:
	if lesson == "" or lesson == key:
		lesson = key
		return true
	return false


## Lesson `key` is done with the guide (its step goes).
func release(key: String) -> void:
	if lesson == key:
		clear()
		lesson = ""


## A step on a world thing: `text` over `target` (`lift` m above it), and
## `pulse` (else the target) pulsing - a Sprite3D in its outline, anything
## else by its meshes.
func point(text: String, target: Node3D, lift := 2.0, pulse: Node3D = null) -> void:
	_rect = Callable()
	if target != _target:
		_target = target
		_route = PackedVector3Array()
		_route_wait = 0.0
	_pulse = pulse if pulse else target
	prompts.put(KEY, text, target, lift)


## A step on a UI thing: `rect` gives its screen Rect2 (empty: not shown
## now); the prompt beside it, a gold frame round it.
func point_ui(text: String, rect: Callable) -> void:
	_drop_world()
	_rect = rect
	prompts.beside(KEY, text, rect)


## No step shows.
func clear() -> void:
	_drop_world()
	_rect = Callable()
	_frame.visible = false
	if prompts.has(KEY):
		prompts.remove(KEY)


func showing() -> bool:
	return _target != null or _rect.is_valid()


func _drop_world() -> void:
	_target = null
	_pulse = null
	_route = PackedVector3Array()
	_outline(false)
	if arrow:
		arrow.release(KEY)


func _exit_tree() -> void:
	_drop_world()


func _process(delta: float) -> void:
	if level == null:
		return
	_t += delta
	var live := level.controls.enabled
	var on := fmod(_t * BEATS, 1.0) < ON_SHARE
	if _target and not is_instance_valid(_target):
		clear()
	_outline(on and live and _pulse != null and is_instance_valid(_pulse) and _pulse.is_visible_in_tree())
	# The UI frame.
	var r: Variant = _rect.call() if _rect.is_valid() else null
	_frame.visible = live and r is Rect2 and (r as Rect2).has_area()
	if _frame.visible:
		var g := (r as Rect2).grow(FRAME_OUT)
		_frame.position = g.position.round()
		_frame.size = g.size.round()
		_frame.modulate.a = 0.35 + 0.65 * (0.5 + 0.5 * sin(_t * BEATS * TAU))
		_frame.queue_redraw()
	# The arrow to a world thing off screen.
	if arrow == null or not route_to.is_valid():
		return
	if _target:
		_route_wait -= delta
		if _route_wait <= 0.0:
			_route_wait = ROUTE_EVERY
			_route = route_to.call(_target.global_position)
		if not arrow.taken_by_other(KEY):
			arrow.push(KEY, _arrow_route)
	else:
		arrow.release(KEY)


func _way() -> PackedVector3Array:
	return _route


func _outline(on: bool) -> void:
	var pv := level.pixel_view if level else null
	if pv == null:
		return
	if not on:
		pv.set_guide_outlines([], [])
	elif _pulse is Sprite3D:
		pv.set_guide_outlines([], [_pulse])
	else:
		pv.set_guide_outlines([_pulse], [])


## The frame: a gold line round the thing, ink on both sides (the ring's).
func _draw_frame() -> void:
	var sz := _frame.size
	var edges: Array[Rect2] = [Rect2(0, 0, sz.x, 1), Rect2(0, sz.y - 1, sz.x, 1),
		Rect2(0, 0, 1, sz.y), Rect2(sz.x - 1, 0, 1, sz.y)]
	for e in edges:
		_frame.draw_rect(e.grow(1.0), UIPalette.INK)
	for e in edges:
		_frame.draw_rect(e, UIPalette.GOLD)
