@tool
class_name LevelFigure
extends Node3D
## A standing figure on a hand-built level (an NPC): a pixel sprite at the
## world's texel size, lit like the player and villagers, with the dark 1 px
## outline and a blob shadow. PlayerControls lets the player hover and click
## it (sprite()); the level decides what a click does.
## A scenario can walk it about on the level's ground (walk_to), turn it
## (face_toward), flash it (a hit), pose it (play: a row of its sheet) and
## lay it down (`lying`).

## Walked to the end of a walk_to path.
signal arrived

## The figure's art: a sheet of `cell`-sized frames in rows (FigureSheet:
## row 0 the walk, the rows below poses) - or, with no `cell`, one frame or
## `frames` side by side (looped at `fps`).
@export var art: Texture2D:
	set(v):
		art = v
		_rebuild()
## Only this part of `art` (a figure out of a sheet); empty: all of it.
@export var art_region := Rect2i():
	set(v):
		art_region = v
		_rebuild()
@export_range(1, 16) var frames := 1:
	set(v):
		frames = v
		_rebuild()
@export var fps := 4.0
## The size of a frame in `art`, a sheet of rows (FigureSheet); zero: the
## art is a single row of `frames`.
@export var cell := Vector2i.ZERO:
	set(v):
		cell = v
		_rebuild()
## The sheet's rows by name, from the top ("walk" first): play() takes them.
@export var rows := PackedStringArray()
## More poses in a sheet of their own, in the same `cell`s (one scene's:
## the Emperor struck down), laid out under `art`'s rows; `more_rows` names
## its rows from the top, for play() as `rows` does.
@export var more_art: Texture2D:
	set(v):
		more_art = v
		_rebuild()
@export var more_rows := PackedStringArray()
## The frames are a walk loop (frame 0 also standing, the bob drawn in the
## art, as the player's on foot): they play only while it walks, a frame per
## WALK_STEP metres instead of at `fps`, and the sprite doesn't bob.
@export var walk_loop := false
@export var display_name := ""
## The player rides around it (a solid circle on the level's ground, where
## it stands in the scene: off for figures that walk about).
@export var solid := true
## Faces left instead of right (the art faces right).
@export var flip := false:
	set(v):
		flip = v
		if _sprite:
			_sprite.flip_h = flip
## Multiplies the art's colours: one sheet, several people.
@export var tint := Color.WHITE:
	set(v):
		tint = v
		if _sprite:
			_sprite.modulate = tint
## Lies on the ground (the art turned on its side): fallen, wounded.
@export var lying := false:
	set(v):
		lying = v
		_rebuild()
## Walking pace (walk_to), metres per second.
@export var speed := 1.3
## Drawn this many metres nearer the camera than it stands - the same spot
## on the screen (the view is orthographic), but in front of what it would
## cut into: someone on a seat, against a wall.
@export var nearer := 0.0

const WALK_STEP := 0.32

## The row it plays (play): "" while it walks and stands (row 0).
var pose := ""

var _sprite: Sprite3D
var _t := 0.0
var _stride := 0.0
var _path := PackedVector2Array()
var _path_i := 0
var _step := 0.0
var _ground: LevelGround
var _sheet: FigureSheet
## The built sheet's row where more_art's rows start.
var _more_from := -1
var _bob := 0.0
var _pose_row := 0
var _pose_t := 0.0
var _pose_fps := 4.0
var _pose_loop := true
var _pose_hold := -1


func _ready() -> void:
	add_to_group(&"ground_shape")
	_rebuild()


func add_to_ground(g: GridGround) -> void:
	if solid:
		g.add_solid_circle(map_position(), 0.35)


func sprite() -> Sprite3D:
	return _sprite


func map_position() -> Vector2:
	return Vector2(global_position.x, global_position.z)


## Plays the sheet's row named `p_pose` (`rows`): looped, or once and then
## held on its last frame; `p_fps` frames a second (0: `fps`). "": back to
## walking and standing (row 0), as walk_to also goes.
func play(p_pose: String, p_fps := 0.0, loop := true) -> void:
	var row := 0
	if p_pose != "":
		row = _row_of(p_pose)
		if not has_pose(p_pose):
			push_warning("%s: no pose \"%s\" in its sheet" % [name, p_pose])
			row = 0
	pose = p_pose if row > 0 else ""
	_pose_row = row
	_pose_t = 0.0
	_pose_fps = p_fps if p_fps > 0.0 else fps
	_pose_loop = loop
	_pose_hold = -1


## Shows frame `i` of the sheet's row `p_pose` and holds it (a scene times
## the frames itself: a wind-up held, then the strike).
func pose_frame(p_pose: String, i: int) -> void:
	play(p_pose)
	if pose != "":
		_pose_hold = i


## The figure's height in pixels as it stands (its sheet's walk row).
func height_px() -> int:
	if _sheet:
		return _sheet.figure.y
	return art.get_height() if art else 0


## Whether its sheet has a row named `p_pose`.
func has_pose(p_pose: String) -> bool:
	var row := _row_of(p_pose)
	return _sheet != null and row >= 0 and row < _sheet.counts.size()


## The built sheet's row named `p_pose` (`rows`, then `more_rows`), or -1.
func _row_of(p_pose: String) -> int:
	var row := rows.find(p_pose)
	if row < 0 and _more_from >= 0 and more_rows.has(p_pose):
		row = _more_from + more_rows.find(p_pose)
	return row


## Walks to map point p (on the floor at height `y`; NAN: the one it would
## reach from its own): around obstacles on the level's ground, or straight
## there if it has no path.
func walk_to(p: Vector2, y := NAN) -> void:
	if pose != "":
		play("")
	var g := _level_ground()
	if g is GridGround:
		var to_y := y if not is_nan(y) else (g as GridGround).height_near(p, global_position.y)
		_path = (g as GridGround).walk_path_between(global_position, Vector3(p.x, to_y, p.y))
	else:
		_path = g.walk_path(map_position(), p) if g else PackedVector2Array()
	if _path.is_empty():
		_path = PackedVector2Array([p])
	_path_i = 0


func is_walking() -> bool:
	return _path_i < _path.size()


func stop() -> void:
	_path = PackedVector2Array()
	_path_i = 0


## Puts it at map point p, on the ground there (the floor at height `y`;
## NAN: the one nearest its own).
func place(p: Vector2, y := NAN) -> void:
	stop()
	global_position = Vector3(p.x, _height(p, global_position.y if is_nan(y) else y), p.y)


## Turns it to face map point p (left or right on the screen).
func face_toward(p: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var d := p - map_position()
	var right := cam.global_basis.x
	var s := d.x * right.x + d.y * right.z
	if absf(s) > 0.05:
		flip = s < 0.0


## A flash of `color` fading back to its tint (a hit, a wind-up).
func flash(color: Color, time := 0.25) -> void:
	if _sprite == null:
		return
	_sprite.modulate = color
	create_tween().tween_property(_sprite, "modulate", tint, time)


## The ground's height at p for someone at height `ref`: its own floor
## (a GridGround's floors stack), not the player's.
func _height(p: Vector2, ref: float) -> float:
	var g := _level_ground()
	if g is GridGround:
		return (g as GridGround).height_near(p, ref)
	return g.height_at(p) if g else ref


func _level_ground() -> LevelGround:
	if _ground == null:
		var n := get_parent()
		while n and not n is Level:
			n = n.get_parent()
		if n:
			_ground = (n as Level).ground
	return _ground


func _rebuild() -> void:
	if not is_inside_tree() or art == null:
		return
	var img: Image
	var n := frames
	var v := 1
	_sheet = null
	_more_from = -1
	if cell.x > 0 and cell.y > 0:
		_sheet = FigureSheet.build(art, cell, rows.size())
		if more_art:
			_more_from = _sheet.counts.size()
			_sheet.add_rows(more_art)
		img = _sheet.image
		n = _sheet.columns
		v = _sheet.counts.size()
	else:
		var src := Villagers.rgba(art)
		if art_region.has_area():
			src = src.get_region(art_region)
		var fw := src.get_width() / frames
		var h := src.get_height()
		# Each frame with a pixel of room for the outline.
		img = Image.create_empty((fw + 2) * frames, h + 2, false, Image.FORMAT_RGBA8)
		for f in frames:
			img.blit_rect(src, Rect2i(f * fw, 0, fw, h), Vector2i(f * (fw + 2) + 1, 1))
		img = Villagers.outlined(img, fw + 2, h + 2)
	if lying:
		# On its side, head to the left (one frame: the first).
		img = img.get_region(Rect2i(0, 0, img.get_width() / n, img.get_height() / v))
		img.rotate_90(COUNTERCLOCKWISE)
		n = 1
		v = 1
	# One sprite for good (rebuilt in place: outlines and the like may hold
	# on to it - a fresh one would leave them a freed one).
	var fresh := _sprite == null or not is_instance_valid(_sprite)
	if fresh:
		_sprite = Sprite3D.new()
		_sprite.name = "Sprite"
	_sprite.texture = ImageTexture.create_from_image(img)
	_sprite.frame = 0
	_sprite.hframes = n
	_sprite.vframes = v
	_sprite.pixel_size = CameraController.SPRITE_PIXEL
	_sprite.centered = false
	_sprite.offset = Vector2(-floorf(img.get_width() / float(n) * 0.5), -1)
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.shaded = true
	_sprite.double_sided = true
	_sprite.flip_h = flip
	_sprite.modulate = tint
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if fresh:
		Villagers.lit(_sprite)
		add_child(_sprite)
		add_child(Villagers.blob_shadow(1.4))


func _process(delta: float) -> void:
	if _sprite == null:
		return
	_t += delta
	if not lying:
		_sprite.frame = _frame_now(delta)
	if Engine.is_editor_hint():
		return
	if is_walking():
		_walk(delta)
	else:
		_bob = 0.0
	var cam := get_viewport().get_camera_3d()
	var toward := cam.global_basis.z * nearer if cam and nearer != 0.0 else Vector3.ZERO
	_sprite.position = toward + Vector3.UP * _bob


## The frame to show: the pose's (once: held on its last), else walking
## (a walk loop: by the metres walked) or standing.
func _frame_now(delta: float) -> int:
	if _sheet == null:
		if frames <= 1:
			return 0
		if walk_loop:
			return int(_stride / WALK_STEP) % frames if is_walking() else 0
		return int(_t * fps) % frames
	if _pose_row > 0 and _pose_row < _sheet.counts.size():
		if _pose_hold >= 0:
			return _sheet.frame(_pose_row, _pose_hold)
		_pose_t += delta
		var i := int(_pose_t * _pose_fps)
		return _sheet.frame(_pose_row, i % _sheet.counts[_pose_row] if _pose_loop else i)
	var n := _sheet.counts[0]
	if walk_loop:
		return int(_stride / WALK_STEP) % n if is_walking() else 0
	return int(_t * fps) % n


## A step along the path, on the ground, bobbing.
func _walk(delta: float) -> void:
	var at := map_position()
	var to := _path[_path_i] - at
	var step := speed * delta
	if to.length() <= step:
		at = _path[_path_i]
		_path_i += 1
	else:
		at += to.normalized() * step
		face_toward(_path[_path_i])
	global_position = Vector3(at.x, _height(at, global_position.y), at.y)
	_stride += step
	_step += delta * speed * 6.0
	_bob = 0.0 if walk_loop else absf(sin(_step)) * 0.05
	if not is_walking():
		_bob = 0.0
		arrived.emit()
