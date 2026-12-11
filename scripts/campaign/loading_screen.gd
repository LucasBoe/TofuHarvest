class_name LoadingScreen
extends CanvasLayer
## Black, with what is loading ("Prologue - The End of an Age") and a bar
## under it, over a scene swap (Campaign.open): the running scene goes at
## once, the next one loads on a thread while the bar fills, then is built
## and added behind the screen. The screen stays until the new scene runs
## smoothly (its first frames build meshes and compile shaders), then fades.
##   LoadingScreen.swap("res://scenes/levels/prologue.tscn", "Prologue - The End of an Age")

## The bar's share for loading the files; building the scene fills the rest.
const LOAD_SHARE := 0.8
const BAR := Vector2i(160, 3)
## Frames in a row this quick (ms) count as running smoothly ...
const SMOOTH_MS := 40.0
const SMOOTH_FRAMES := 4
## ... and the screen goes after this long (s) at the latest.
const SETTLE_MAX := 3.0
const FADE := 0.4

const P := preload("res://scripts/ui/ui_palette.gd")

enum { LOADING, BUILDING, SETTLING, DONE }

var _path := ""
var _title := ""
var _state := LOADING
var _shown := 0.0 # the bar's fill, easing toward _target
var _target := 0.0
var _settled := 0
var _settle_time := 0.0
var _frame_at := 0
var _fill: ColorRect
var _root: Control


## Drops the running scene and loads the one at `path` behind the screen.
## Call deferred (Campaign.open does): not from inside the scene that goes.
static func swap(path: String, title := "") -> void:
	var s := LoadingScreen.new()
	s._path = path
	s._title = title
	(Engine.get_main_loop() as SceneTree).root.add_child(s)


func _ready() -> void:
	layer = 100
	process_mode = PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP # (nothing below takes a click)
	add_child(_root)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(black)
	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.text = _title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	title.offset_top = -20
	title.offset_bottom = -2
	_root.add_child(title)
	var track := ColorRect.new()
	track.color = P.FRAME_DARK
	track.set_anchors_preset(Control.PRESET_CENTER)
	track.offset_left = -BAR.x / 2
	track.offset_right = BAR.x / 2
	track.offset_top = 6
	track.offset_bottom = 6 + BAR.y
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(track)
	_fill = ColorRect.new()
	_fill.color = P.GOLD
	_fill.size = Vector2(0, BAR.y)
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(_fill)

	var tree := get_tree()
	tree.paused = false
	Engine.time_scale = 1.0
	var old := tree.current_scene
	if old:
		old.free() # its story's awaits go with it
	if ResourceLoader.load_threaded_request(_path) != OK:
		_fail()


func _process(delta: float) -> void:
	match _state:
		LOADING:
			var progress := []
			var status := ResourceLoader.load_threaded_get_status(_path, progress)
			if status == ResourceLoader.THREAD_LOAD_LOADED:
				# Full to its share at once: building blocks, this frame stays up.
				_target = LOAD_SHARE
				_shown = LOAD_SHARE
				_state = BUILDING
				_frame_at = Engine.get_process_frames() # (one frame to show the bar first)
			elif status in [ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE]:
				_fail()
				return
			elif not progress.is_empty():
				_target = float(progress[0]) * LOAD_SHARE
		BUILDING:
			if Engine.get_process_frames() > _frame_at + 1:
				var scene := ResourceLoader.load_threaded_get(_path) as PackedScene
				var node := scene.instantiate() if scene else null
				if node == null:
					_fail()
					return
				get_tree().root.add_child(node)
				get_tree().current_scene = node
				_target = 0.95
				_state = SETTLING
		SETTLING:
			_settle_time += delta
			_settled = _settled + 1 if delta * 1000.0 < SMOOTH_MS else 0
			if _settled >= SMOOTH_FRAMES or _settle_time > SETTLE_MAX:
				_target = 1.0
				_state = DONE
				var t := create_tween()
				t.tween_interval(0.1)
				t.tween_property(_root, "modulate:a", 0.0, FADE)
				t.tween_callback(queue_free)
	_shown = move_toward(_shown, _target, delta * 2.5) if _target > _shown else _target
	_fill.size.x = roundi(_shown * BAR.x)


## Loading failed: said, and the plain way tried instead (which says why).
func _fail() -> void:
	push_error("LoadingScreen: could not load %s." % _path)
	_state = DONE
	get_tree().change_scene_to_file(_path)
	queue_free()
