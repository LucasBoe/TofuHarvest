class_name WorldStorageVisit
extends Node
## The lord looks into a storage: a right click on it while he is selected
## (Main) rides him to its door,
## and once he is there a speech bubble (SpeechBubble) opens over it with
## what it holds - per material its icon, the count and the name - and keeps
## up as haulers bring things in and take them out. Riding off closes it.
## Clicking a row takes one item of that material into the lord's pack (up
## to PlayerRider.CARRY_MAX items): it flies off the top of its stack on the
## deck onto the horse's back (PlayerRider.carry).

## He is there this close to the door - or once he stops this close to it,
## if that is as near as he gets; this far off closes the bubble.
const NEAR := 2.5
const STOPPED_NEAR := 4.0
const FAR := 4.5
## The bubble's tail this many pixels over the storage's deck: clear of the
## goods stacked on it (WorldStorage: up to MAX_STACK icons, STEP apart).
const LIFT_PX := 26.0
## An item's flight onto the horse: seconds, and how high it arcs (world units).
const FLY_TIME := 0.45
const FLY_ARC := 0.9
## What taking out shows as in the resource bar's tooltip.
const ACTIVITY := "Lord's pack"

var _storage: WorldStorage
var _lord: PlayerRider
var _render_cam: Camera3D
var _rig: CameraController
var _view_cam: Camera3D
var _bubble: SpeechBubble
## The storage he rides to / looks into (null: none), and what its bubble
## shows ({resource: units}).
var _target: WorldBuilding
var _shown := {}
var _icons := {}
## Items taken out and still in the air (they count against the pack's room).
var _flying := 0


## `render_cam`: the low-res image's camera; `hud`: where the bubble goes,
## placed with the `rig`'s camera on the world's pixel grid (as
## WorldHamletFolk places its bubbles).
func setup(storage: WorldStorage, lord: PlayerRider, render_cam: Camera3D, rig: CameraController,
		hud: CanvasLayer) -> void:
	_storage = storage
	_lord = lord
	_render_cam = render_cam
	_rig = rig
	_view_cam = rig.camera
	# After PixelView (100) has snapped its camera this frame: the bubble's
	# grid follows the low-res image without lagging a frame.
	process_priority = 101
	_bubble = SpeechBubble.new()
	_bubble.name = "StorageBubble"
	_bubble.voice = 0.0 # a storage does not mumble
	# An interface, not someone talking: its text in the world's pixels, so
	# it zooms with the world like the bubble's shape.
	_bubble.pixel_text = true
	_bubble.visible = false
	_bubble.picked.connect(_take)
	hud.add_child(_bubble)


## Rides the lord to storage b's door to look in.
func visit(b: WorldBuilding) -> void:
	end()
	_target = b
	_lord.walk_to(WorldStorage.door(b))


## No more looking (he was sent elsewhere): the bubble closes.
func end() -> void:
	_target = null
	_shown = {}
	if _bubble:
		_bubble.visible = false


func _process(_delta: float) -> void:
	if _target == null:
		return
	if not is_instance_valid(_target.node) or not _storage.storages().has(_target):
		end() # gone (a new map)
		return
	var d := _lord.map_position().distance_to(WorldStorage.door(_target))
	var held := _storage.contents(_target)
	if _bubble.visible:
		if d > FAR:
			end()
			return
		if held != _shown:
			_show(held)
	elif d < NEAR or (not _lord.is_moving() and d < STOPPED_NEAR):
		_show(held)
		_bubble.visible = true
	else:
		return
	_place()


## What the bubble lists: per material its icon, count and name.
func _show(held: Dictionary) -> void:
	_shown = held
	if held.is_empty():
		_bubble.say("Empty", PackedStringArray())
		return
	var rows: Array = []
	for r: String in held:
		rows.append([_icon(r), str(held[r]), r.capitalize()])
	_bubble.show_items(rows)


## Row i clicked: one item of that material into the lord's pack, if it has
## room - out of the storage (and the settlement's stock) now, flying onto
## the horse.
func _take(i: int) -> void:
	if _target == null or i < 0 or i >= _shown.size():
		return
	if _lord.carried() + _flying >= PlayerRider.CARRY_MAX:
		return # the pack is full
	var res: String = _shown.keys()[i]
	var flyer := _storage.lift_item(_target, res)
	if not _storage.withdraw(_target, res, 1, false, ACTIVITY):
		if flyer:
			flyer.queue_free()
		return
	if flyer == null:
		_lord.carry(res, 1)
		return
	_flying += 1
	# Off the deck in an arc, onto the horse's back wherever he is by then;
	# packed when it lands.
	var from := flyer.global_position
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		if not is_instance_valid(flyer):
			return # a new map
		var to := _lord.back_position()
		flyer.global_position = from.lerp(to, k * k * (3.0 - 2.0 * k)) + Vector3.UP * sin(k * PI) * FLY_ARC,
		0.0, 1.0, FLY_TIME)
	tw.tween_callback(func() -> void:
		_flying -= 1
		if is_instance_valid(flyer):
			flyer.queue_free()
			_lord.carry(res, 1))


## The resource's icon (as the resource bar shows it), null if it has none.
func _icon(res: String) -> Texture2D:
	if not _icons.has(res):
		var path := WorldStorage.ICON % WorldStorage.ICON_FILE.get(res, res)
		_icons[res] = load(path) if ResourceLoader.exists(path) else null
	return _icons[res]


## Over the storage's top, on the world's pixel grid: the low-res image's
## texels on screen, found from a point both cameras see (this runs after
## PixelView snapped its camera, so they agree).
func _place() -> void:
	var s := _rig.pixel_scale
	var box := _target.local_box
	var c := box.get_center()
	var top := _target.node.global_transform * Vector3(c.x, box.end.y, c.z)
	_bubble.unit = s
	_bubble.grid = _view_cam.unproject_position(top) - _render_cam.unproject_position(top) * float(s)
	top += _view_cam.global_basis.y * LIFT_PX * CameraController.SPRITE_PIXEL
	_bubble.anchor = _view_cam.unproject_position(top).round()
