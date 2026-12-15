class_name CameraController
extends Node3D
## City-builder camera rig. The rig sits on the ground (following the terrain);
## the camera orbits it.
##
##   WASD / arrows / screen edge   pan          (Shift = faster)
##   Middle mouse drag             grab & drag the ground
##   Right mouse drag              rotate (horizontal) + tilt (vertical), once
##                                 past DRAG_SLOP (a right click gives orders)
##   Q / E                         rotate        R / F  tilt
##   Mouse wheel / + -             zoom toward the cursor in steps
##   Home                          reset view
##
## Regular zoom steps keep a low-res texel at TEXEL world units and change
## the integer upscale. The last step keeps the widest pixel scale and
## covers more world units per texel.

@export var pan_speed: float = 1.0           ## Fraction of zoom distance per second.
@export var fast_multiplier: float = 2.5
@export var rotate_speed: float = 1.8        ## Radians per second (keys).
@export var tilt_speed: float = 0.9          ## Radians per second (keys).
@export var drag_rotate_speed: float = 0.006 ## Radians per pixel.
@export var drag_tilt_speed: float = 0.004   ## Radians per pixel.
## Wheel and pinch sensitivity; 0.5 takes twice as much input per zoom step.
@export_range(0.1, 2.0, 0.1) var zoom_sensitivity: float = 0.5
## Trackpad: a two-finger scroll zooms as a mouse wheel does (zoom per unit
## of the gesture's delta); with Shift held it pans the map instead. Its
## steps come at most every TRACKPAD_STEP_MS: macOS keeps sending a flick's
## glide after the fingers lift, which would race through every step.
const TRACKPAD_ZOOM := 0.5
const TRACKPAD_STEP_MS := 110
var _pad_accum := 0.0
var _pad_last_ms := -100000
## World units per low-res texel. Keep equal to PIXEL in pixel.gdshaderinc.
const TEXEL := 0.09
## World units per pixel of the sprite art (rider, villagers): same as the
## world texel, so sprite pixels line up with everything else.
const SPRITE_PIXEL := TEXEL
const FAR_ZOOM_MULTIPLIER := 1.3
const FAR_ZOOM_FADE_RATE := 6.0
@export_range(1, 16) var scale_min: int = 1
@export_range(1, 64) var scale_max: int = 22
## View height limit for regular steps (set by Main from the map size).
var max_view_height: float = INF
## Current integer upscale factor (window pixels per texel). Read by PixelView.
var pixel_scale: int:
	get:
		return maxi(_zoom_step, _scale_floor)
## View height of the widest regular step.
var overview_zoom: float:
	get:
		return zoom_for_scale(_scale_floor)
var target_zoom: float:
	get:
		return _target_zoom
var zoom_min: float = 12.0
var zoom_max: float = 260.0
var _wheel_accum := 0.0
var _scale_floor := 1
## The extra-wide step sits one below the smallest regular pixel scale.
var _zoom_step := 4
var _far_zoom_blend := 0.0
@export var pitch_min_deg: float = 15.0
@export var pitch_max_deg: float = 85.0
@export var edge_scroll: bool = true
@export var edge_margin: float = 6.0
@export var smoothing: float = 12.0
## Pan is clamped to this radius around the origin (set by Main).
@export var bounds_radius: float = 100.0

var camera: Camera3D
## Terrain height lookup (Callable(Vector2) -> float); the rig rides on it.
var ground_height: Callable

## Following survives rotation / zoom; manually panning releases it.
var follow_target: Node3D
var following := false
## A talk being framed (frame()): the camera looks past _frame_at so it sits
## _frame_low (fraction of the view height) below the middle of the screen.
var _framing := false
var _frame_at := Vector2.ZERO
var _frame_low := 0.0
## Panned away by hand during a talk: no framing until unframe().
var _frame_let_go := false

var _target_pos := Vector3.ZERO
var _last_tick := 0
var _target_yaw := 0.0
var _target_zoom := 120.0
## Pitch is zoom-driven by default; tilting adds a manual offset.
var _target_tilt := 0.0
var _yaw := 0.0
var _zoom := 120.0
var _tilt := 0.0
var _rotating := false
var _panning := false
## Where the right button went down (-1: up): the view turns only once the
## cursor moved DRAG_SLOP window pixels from there, so a right click (Main:
## orders) never nudges it.
var _rmb_from := Vector2(-1, -1)
const DRAG_SLOP := 6.0 # (Main.CLICK_SLOP)
var _home := {}


func _ready() -> void:
	camera = get_node_or_null("Camera3D")
	if camera == null:
		camera = Camera3D.new()
		camera.name = "Camera3D"
		add_child(camera)

	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 20.0
	camera.near = 0.3
	camera.far = 2000.0

	_target_pos = position
	_target_yaw = rotation.y
	_yaw = _target_yaw
	_update_zoom_range()
	_zoom = _target_zoom
	_far_zoom_blend = _far_zoom_target()
	get_viewport().size_changed.connect(_update_zoom_range)
	_apply()


## View height (world units) at an integer pixel scale.
func zoom_for_scale(s: int) -> float:
	return TEXEL * get_viewport().get_visible_rect().size.y / float(s)


## Shared amount for the clouds and wind at distant zooms.
func far_zoom_blend() -> float:
	return _far_zoom_blend


## Zoom fraction within the regular steps, from close-up to overview.
func regular_zoom_fraction(zoom: float) -> float:
	if _scale_floor == scale_max:
		return 1.0
	return clampf(inverse_lerp(zoom_min, overview_zoom, zoom), 0.0, 1.0)


func _far_zoom_target() -> float:
	var fade_start := zoom_for_scale(mini(_scale_floor + 1, scale_max))
	return smoothstep(fade_start, zoom_max, _zoom)


## Nearest integer pixel scale for a view height.
func scale_for_zoom(zoom: float) -> int:
	var s := roundi(TEXEL * get_viewport().get_visible_rect().size.y / maxf(zoom, 0.01))
	return clampi(s, _scale_floor, scale_max)


func _update_zoom_range() -> void:
	# Widest regular step: the smallest pixel scale whose view still fits
	# max_view_height (depends on the window height).
	var at_extra_step := _zoom_step < _scale_floor
	var h := get_viewport().get_visible_rect().size.y
	var s_min := scale_min
	if max_view_height < INF:
		s_min = maxi(s_min, ceili(TEXEL * h / max_view_height))
	_scale_floor = mini(s_min, scale_max)
	zoom_min = zoom_for_scale(scale_max)
	zoom_max = overview_zoom * FAR_ZOOM_MULTIPLIER
	_zoom_step = _scale_floor - 1 if at_extra_step else clampi(_zoom_step, _scale_floor, scale_max)
	_target_zoom = _zoom_for_step(_zoom_step)


func _zoom_for_step(step: int) -> float:
	return zoom_max if step < _scale_floor else zoom_for_scale(step)


## Called by Main when the map size changes.
func set_max_view_height(h: float) -> void:
	max_view_height = h
	_update_zoom_range()


func set_view(pos: Vector3, yaw: float, zoom: float, snap := true) -> void:
	following = false
	_target_pos = Vector3(pos.x, 0.0, pos.z)
	_target_yaw = yaw
	var extra_wide := zoom > (overview_zoom + zoom_max) * 0.5
	_zoom_step = _scale_floor - 1 if extra_wide else scale_for_zoom(zoom)
	_target_zoom = _zoom_for_step(_zoom_step)
	_target_tilt = 0.0
	_home = {"pos": _target_pos, "yaw": yaw, "scale": pixel_scale, "extra_wide": extra_wide}
	if snap:
		position = _target_pos
		_yaw = _target_yaw
		_zoom = _target_zoom
		_far_zoom_blend = _far_zoom_target()
		_tilt = 0.0
		_apply()


func follow(target: Node3D) -> void:
	follow_target = target
	following = is_instance_valid(target)
	if following:
		_target_pos = Vector3(target.position.x, 0.0, target.position.z)


## Frames a talk: the camera eases over to look past `at` (map space), so it
## sits `low` (fraction of the view height) below the middle of the screen -
## room above for a speech bubble. Call every frame while it lasts;
## unframe() ends it (back to following, if it was). Panning by hand lets go
## of it.
func frame(at: Vector2, low: float) -> void:
	if _frame_let_go:
		return
	_framing = true
	_frame_at = at
	_frame_low = low


func unframe() -> void:
	_framing = false
	_frame_let_go = false


## The view was panned off a framing by hand (until unframe()).
func panned_off() -> bool:
	return _frame_let_go


func _let_go() -> void:
	if _framing:
		_framing = false
		_frame_let_go = true


func reset_view() -> void:
	following = false
	if _home.is_empty():
		return
	_target_pos = _home.pos
	_target_yaw = _home.yaw
	var step: int = _scale_floor - 1 if _home.extra_wide else maxi(_home.scale, _scale_floor)
	_set_zoom_step(step, get_viewport().get_visible_rect().size * 0.5)
	_target_tilt = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					_wheel(mb.position, mb.factor if mb.factor > 0.0 else 1.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					_wheel(mb.position, -(mb.factor if mb.factor > 0.0 else 1.0))
			MOUSE_BUTTON_MIDDLE:
				_panning = mb.pressed
			MOUSE_BUTTON_RIGHT:
				_rmb_from = mb.position if mb.pressed else Vector2(-1, -1)
				_rotating = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _rmb_from.x >= 0.0 and not _rotating and mm.position.distance_to(_rmb_from) > DRAG_SLOP:
			_rotating = true
		if _rotating:
			_target_yaw -= mm.relative.x * drag_rotate_speed
			_target_tilt += mm.relative.y * drag_tilt_speed
		elif _panning and mm.relative != Vector2.ZERO:
			following = false
			_let_go()
			# Grab the ground: move exactly as far as the cursor moved on the map.
			var k := _world_per_pixel()
			_target_pos += _ground_basis() * Vector3(-mm.relative.x * k, 0.0, -mm.relative.y * k / sin(_pitch()))
	elif event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		_wheel(mg.position, (mg.factor - 1.0) * 8.0)
	elif event is InputEventPanGesture:
		var pg := event as InputEventPanGesture
		if not pg.shift_pressed:
			_pad_zoom(pg.position, -pg.delta.y * TRACKPAD_ZOOM)
			return
		if pg.delta != Vector2.ZERO:
			following = false
			_let_go()
		var k := _world_per_pixel() * 8.0
		_target_pos += _ground_basis() * Vector3(pg.delta.x * k, 0.0, pg.delta.y * k)
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			match key.physical_keycode:
				KEY_HOME:
					reset_view()
				KEY_EQUAL, KEY_KP_ADD:
					_set_zoom_step(_zoom_step + 1, get_viewport().get_visible_rect().size * 0.5)
				KEY_MINUS, KEY_KP_SUBTRACT:
					_set_zoom_step(_zoom_step - 1, get_viewport().get_visible_rect().size * 0.5)


## Wheel / trackpad input accumulates until it is worth one zoom step.
func _wheel(screen_pos: Vector2, amount: float) -> void:
	_wheel_accum += amount * zoom_sensitivity
	while absf(_wheel_accum) >= 1.0:
		var step := signi(int(signf(_wheel_accum)))
		_wheel_accum -= step
		_set_zoom_step(_zoom_step + step, screen_pos)


## A two-finger scroll's share of zoom (TRACKPAD_ZOOM): one step once it
## adds up to one, but no more often than TRACKPAD_STEP_MS - meanwhile at
## most one step waits, so a long glide doesn't pile up. Turning back
## starts afresh.
func _pad_zoom(screen_pos: Vector2, amount: float) -> void:
	if amount == 0.0:
		return
	if signf(amount) != signf(_pad_accum):
		_pad_accum = 0.0
	_pad_accum += amount * zoom_sensitivity
	if absf(_pad_accum) < 1.0:
		return
	var now := Time.get_ticks_msec()
	if now - _pad_last_ms < TRACKPAD_STEP_MS:
		_pad_accum = clampf(_pad_accum, -1.0, 1.0)
		return
	_pad_last_ms = now
	var step := 1 if _pad_accum > 0.0 else -1
	_pad_accum -= step
	_set_zoom_step(_zoom_step + step, screen_pos)


## Switch zoom steps, keeping the ground point under the cursor in place.
func _set_zoom_step(step: int, screen_pos: Vector2) -> void:
	step = clampi(step, _scale_floor - 1, scale_max)
	if step == _zoom_step:
		return
	_zoom_step = step
	var old_zoom := _target_zoom
	_target_zoom = _zoom_for_step(step)
	if following:
		return # Zoom around the character while locked.
	var hit: Variant = _ground_point(screen_pos)
	if hit == null:
		return
	var p: Vector3 = hit
	var f := (old_zoom - _target_zoom) / _zoom
	_target_pos += Vector3(p.x - position.x, 0.0, p.z - position.z) * f

## Cursor ray intersected with the horizontal plane through the rig.
func _ground_point(screen_pos: Vector2) -> Variant:
	var o := camera.project_ray_origin(screen_pos)
	var d := camera.project_ray_normal(screen_pos)
	if d.y > -1e-3:
		return null
	var t := (position.y - o.y) / d.y
	return o + d * t


func _world_per_pixel() -> float:
	var vh := get_viewport().get_visible_rect().size.y
	return camera.size / maxf(vh, 1.0)

func _process(scaled_delta: float) -> void:
	# Real time: the camera must not speed up (or freeze) with the game speed.
	# The engine's delta, unscaled, rather than the clock: it is smoothed to
	# the display's frame interval, while the clock between two _process
	# calls jitters with the work done in each frame - moving the camera by
	# that made it advance unevenly from one shown frame to the next (stutter
	# while panning). Paused (time scale 0) there is no engine delta: clock.
	var now := Time.get_ticks_usec()
	var delta := 0.016
	if Engine.time_scale > 0.0:
		delta = scaled_delta / Engine.time_scale
	elif _last_tick > 0:
		delta = (now - _last_tick) / 1e6
	delta = clampf(delta, 0.0, 0.1)
	_last_tick = now
	var input := Vector2.ZERO
	if _held(KEY_W) or _held(KEY_UP):
		input.y -= 1.0
	if _held(KEY_S) or _held(KEY_DOWN):
		input.y += 1.0
	if _held(KEY_A) or _held(KEY_LEFT):
		input.x -= 1.0
	if _held(KEY_D) or _held(KEY_RIGHT):
		input.x += 1.0
	if edge_scroll and not DevConsole.is_open() and not _panning and not _rotating and _window_has_mouse():
		var mp := get_viewport().get_mouse_position()
		var sz := get_viewport().get_visible_rect().size
		if mp.x <= edge_margin:
			input.x -= 1.0
		elif mp.x >= sz.x - edge_margin:
			input.x += 1.0
		if mp.y <= edge_margin:
			input.y -= 1.0
		elif mp.y >= sz.y - edge_margin:
			input.y += 1.0
	var fast := fast_multiplier if _held(KEY_SHIFT) else 1.0
	if _held(KEY_Q):
		_target_yaw += rotate_speed * delta
	if _held(KEY_E):
		_target_yaw -= rotate_speed * delta
	if _held(KEY_R):
		_target_tilt += tilt_speed * delta
	if _held(KEY_F):
		_target_tilt -= tilt_speed * delta
	if input != Vector2.ZERO:
		following = false
		_let_go()
		input = input.normalized() * _zoom * pan_speed * fast * delta
		_target_pos += _ground_basis() * Vector3(input.x, 0.0, input.y)

	if following and is_instance_valid(follow_target):
		_target_pos = Vector3(follow_target.position.x, 0.0, follow_target.position.z)
	if _framing:
		# Ground straight ahead (screen up) shows sin(pitch) as tall on screen.
		var ahead := _frame_low * _target_zoom / maxf(sin(_pitch()), 0.1)
		_target_pos = Vector3(_frame_at.x, 0.0, _frame_at.y) + _ground_basis() * Vector3(0.0, 0.0, -ahead)

	var flat := Vector2(_target_pos.x, _target_pos.z)
	if flat.length() > bounds_radius:
		flat = flat.normalized() * bounds_radius
		_target_pos = Vector3(flat.x, 0.0, flat.y)
	# Keep the tilt offset inside the allowed pitch range.
	var base := _base_pitch(_target_zoom)
	# Ease into the new zoom level, then land exactly on it (pixel-perfect).
	if absf(_zoom - _target_zoom) < _target_zoom * 0.002:
		_zoom = _target_zoom
	_target_tilt = clampf(_target_tilt, deg_to_rad(pitch_min_deg) - base, deg_to_rad(pitch_max_deg) - base)

	var w := 1.0 - exp(-smoothing * delta)
	var ground_y := position.y
	if ground_height.is_valid():
		ground_y = _ground_level(Vector2(position.x, position.z))
	var goal := Vector3(_target_pos.x, ground_y, _target_pos.z)
	position = position.lerp(goal, w)
	_yaw = lerp_angle(_yaw, _target_yaw, w)
	_zoom = lerpf(_zoom, _target_zoom, w)
	var far_zoom_target := _far_zoom_target()
	_far_zoom_blend = lerpf(_far_zoom_blend, far_zoom_target, 1.0 - exp(-FAR_ZOOM_FADE_RATE * delta))
	if absf(_far_zoom_blend - far_zoom_target) < 0.001:
		_far_zoom_blend = far_zoom_target
	_tilt = lerpf(_tilt, _target_tilt, w)
	_apply()


## The height the rig rides at: the ground averaged over a patch around it
## (scaled with the view), not the single point under it - over banks and
## bumps the point jumps, and every jump moved the whole view up or down
## while panning.
func _ground_level(at: Vector2) -> float:
	var r := clampf(_zoom * 0.12, 1.5, 12.0)
	var sum := 0.0
	for o: Vector2 in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r),
			Vector2(r, r) * 0.7, Vector2(-r, r) * 0.7, Vector2(r, -r) * 0.7, Vector2(-r, -r) * 0.7]:
		sum += maxf(ground_height.call(at + o), 0.0)
	return sum / 9.0


## Key k is held - and the dev console isn't taking the keys.
static func _held(k: Key) -> bool:
	return Input.is_physical_key_pressed(k) and not DevConsole.is_open()


func _window_has_mouse() -> bool:
	if not DisplayServer.window_is_focused():
		return false
	var mp := get_viewport().get_mouse_position()
	return get_viewport().get_visible_rect().has_point(mp)


func _ground_basis() -> Basis:
	return Basis(Vector3.UP, _yaw)


## Default pitch for a zoom level: low and cinematic up close, map-like far out.
## Screenshots / dev: tilt the camera to `deg` above the ground at the
## current zoom, as if tilted with R/F.
func set_pitch_deg(deg: float) -> void:
	_target_tilt = deg_to_rad(deg) - _base_pitch(_target_zoom)
	_tilt = _target_tilt
	_apply()


func _base_pitch(zoom: float) -> float:
	var t := regular_zoom_fraction(zoom)
	return deg_to_rad(lerpf(28.0, 55.0, sqrt(t)))


func _pitch() -> float:
	return clampf(_base_pitch(_zoom) + _tilt, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))


func _apply() -> void:
	rotation = Vector3(0.0, _yaw, 0.0)
	var pitch := _pitch()
	camera.position = Vector3(0.0, sin(pitch), cos(pitch)) * 300.0
	camera.rotation = Vector3(-pitch, 0.0, 0.0)
	camera.size = _zoom
