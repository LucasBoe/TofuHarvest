class_name PixelCursor
extends RefCounted
## The pixel mouse cursors (sprites/ui/cursor-*.png), at 2x (nearest): the
## OS cursor is in logical points, so HiDPI screens double it already.
## The arrow shows what a right click would do under it - the left button
## only ever selects:
##   PixelCursor.show(&"talk")      # over someone with something to say
##   PixelCursor.show(&"pointer")   # back to the plain arrow
##   PixelCursor.show(&"none")      # hidden (a cutscene)
## Buttons (Control.CURSOR_POINTING_HAND) get the pixel hand.

## Each kind: its image and its hotspot (image pixels).
const KINDS := {
	&"pointer": ["res://sprites/ui/cursor-pixel.png", Vector2i(0, 0)],
	&"attack": ["res://sprites/ui/cursor-sword.png", Vector2i(1, 1)],
	&"walk": ["res://sprites/ui/cursor-walk.png", Vector2i(5, 12)],
	&"talk": ["res://sprites/ui/cursor-talk.png", Vector2i(9, 9)],
	&"stone": ["res://sprites/ui/cursor-stone.png", Vector2i(11, 4)],
	&"follow": ["res://sprites/ui/cursor-follow.png", Vector2i(11, 6)],
	&"hand": ["res://sprites/ui/cursor-hand.png", Vector2i(4, 1)],
	&"look": ["res://sprites/ui/cursor-look.png", Vector2i(4, 5)],
	&"no": ["res://sprites/ui/cursor-no.png", Vector2i(6, 6)],
	&"guard": ["res://sprites/ui/cursor-guard.png", Vector2i(5, 6)],
	# A boat selected (Chapter I): sail there - the pennant, aimed with the
	# pole's foot (as the shoe aims with its sole).
	&"sail": ["res://sprites/ui/cursor-sail.png", Vector2i(2, 13)],
	# Over a building peg (Chapter I): the mallet raised; striking while the
	# left button is down. Both aim with the head's face.
	&"build": ["res://sprites/ui/cursor-build.png", Vector2i(1, 8)],
	&"build_down": ["res://sprites/ui/cursor-build-down.png", Vector2i(4, 9)],
}
const SCALE := 2

## The kind the arrow shows now.
static var _shown := &""
## Kind -> its image at SCALE (Images, not textures: a static cache outlives
## the RenderingServer at exit, and textures there count as leaked).
static var _images := {}
## The editor heard this run's mouse mode (_tell_editor).
static var _told_editor := false


## The plain arrow, and the hand for buttons (a level starting).
static func setup() -> void:
	_tell_editor()
	_shown = &""
	show(&"pointer")
	Input.set_custom_mouse_cursor(_image(&"hand"), Input.CURSOR_POINTING_HAND, _hotspot(&"hand"))


## The arrow as `kind` (one of KINDS; &"none": hidden; unknown: the
## pointer). Cheap when it stays the same: call it every frame.
static func show(kind: StringName) -> void:
	var mode := Input.MOUSE_MODE_HIDDEN if kind == &"none" else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode
	if kind == &"none":
		_shown = kind
		return
	if not KINDS.has(kind):
		kind = &"pointer"
	if kind == _shown:
		return
	_shown = kind
	Input.set_custom_mouse_cursor(_image(kind), Input.CURSOR_ARROW, _hotspot(kind))


## The kind the arrow shows now.
static func shown() -> StringName:
	return _shown


## Run inside the editor's Game tab (embedded), the editor keeps the last
## mouse mode a run sent, past its end, and brings it back whenever the
## game view takes focus: a run stopped in a cutscene (hidden) left the next
## one without a cursor - that run starts visible and so never says so.
## Hidden, then visible again, once per run, tells it (Godot 4.5).
static func _tell_editor() -> void:
	if _told_editor:
		return
	_told_editor = true
	if DisplayServer.get_name() != "embedded":
		return
	var mode := Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.mouse_mode = mode


static func _image(kind: StringName) -> Image:
	if not _images.has(kind):
		var img: Image = (load(KINDS[kind][0]) as Texture2D).get_image()
		img.resize(img.get_width() * SCALE, img.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
		_images[kind] = img
	return _images[kind]


static func _hotspot(kind: StringName) -> Vector2:
	return Vector2(KINDS[kind][1] * SCALE)
