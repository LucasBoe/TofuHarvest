class_name FightFx
extends Node3D
## What a fight leaves about it (both sides': Spearmen, Outlaws): drops
## thrown off by a hit, dust where a man falls, the stain under him, and
## the fallen themselves - knocked off their feet, then lying where they
## fell. Every dead body decays very slowly, over DECAY_DAYS in-game days
## (`decay`; the user, 2026-12-22: "Let all dead bodies slowly decay... But
## very slowly like 7 days or something"); an eaten one is gone at once
## (`gone`).

## Drops a hit throws, how fast (map units per second), how long they fly.
## Someone falls dead (fall: just before).
signal falls(sprite: Sprite3D, frame: int, dir: Vector2)

const DROPS := 7
const DROP_SPEED := Vector2(1.2, 3.0)
const DROP_TIME := 0.45
const GRAVITY := 9.0
const BLOOD := [Color(0.42, 0.04, 0.05), Color(0.6, 0.08, 0.07), Color(0.28, 0.02, 0.04)]
const WOOD := [Color(0.62, 0.48, 0.3), Color(0.45, 0.32, 0.2), Color(0.8, 0.66, 0.42)]
const DUST := [Color(0.5, 0.42, 0.3), Color(0.4, 0.33, 0.24), Color(0.6, 0.52, 0.4)]
## The stain: its size in pixels, seconds to spread.
const STAIN_PX := Vector2i(15, 8)
const STAIN_TIME := 2.5
## Once a body is `gone` (eaten), it fades after this long.
const LIE_TIME := 40.0
const FADE_TIME := 2.0
const BODY_PX := 6.0
## In-game days until nothing is left of a body (each up to DECAY_VARY
## sooner or later, so that those of one fight don't go all at once), and by
## which share of it at a time its look moves on. The blood goes by the
## share STAIN_GONE, its shadow with the last of it.
const DECAY_DAYS := 7.0
const DECAY_VARY := 0.1
const DECAY_STEP := 1.0 / 280.0
const STAIN_GONE := 0.6
## An axeman's swing: seconds the blade takes round, how long its trail is.
const SWING_TIME := 0.22
const SWING_TRAIL := 2.2
const SWING_FRAMES := 6
## A thrust's streak (jab): seconds it is there (times FightMotion.power).
const JAB_TIME := 0.09
const PALE := Color(0.93, 0.92, 0.85)

class Drop:
	var node: MeshInstance3D
	var v := Vector3.ZERO
	var t := DROP_TIME

class Fallen:
	var sprite: Sprite3D
	var motion: FightMotion
	var frame := 0
	var t := 0.0
	var down := false
	var stain: MeshInstance3D
	## Taken away (eaten): fades out (t past LIE_TIME). The rest decay.
	var gone := false

## A dead body decaying, whoever keeps it (decay).
class Rot:
	var sprite: Sprite3D
	var stain: MeshInstance3D
	## In-game days it takes; the share done, and shown so far.
	var days := DECAY_DAYS
	var done := 0.0
	var shown := 0.0
	## Called once nothing is left of it.
	var over := Callable()

## A picture there for a moment, then its next (jab).
class Flick:
	var node: Sprite3D
	var pics: Array[ImageTexture] = []
	var time := 0.1
	var t := 0.0

class Swing:
	var node: MeshInstance3D
	var mat: StandardMaterial3D
	var t := 0.0

var gen: LandGenerator
## The hour (0..1; set by the level): the bodies decay by it.
var time_of_day := -1.0
var _last_tod := -1.0
var _rots: Array[Rot] = []
var _swings: Array[Swing] = []
static var _arcs := {}
var _flicks: Array[Flick] = []
static var _pics := {}
var _drops: Array[Drop] = []
var _fallen: Array[Fallen] = []
static var _cube: BoxMesh
static var _mats := {}


## A hit on someone standing at `at` (world, his feet), struck along map
## direction `dir`.
func blood(at: Vector3, dir: Vector2) -> void:
	_throw(at + Vector3.UP * BODY_PX * CameraController.SPRITE_PIXEL, dir, BLOOD,
		roundi(DROPS * FightMotion.power) if FightMotion.juice else DROPS, 1.0)


## The streak of a spear thrust by the man drawn as `man`, `angle` degrees
## above level: from his hand to the point.
func jab(man: Sprite3D, angle: float) -> void:
	if not FightMotion.juice:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or not man.is_visible_in_tree():
		return
	var n := _flick([_jab(roundi(angle), 0), _jab(roundi(angle), 1)], JAB_TIME * FightMotion.power,
		man.global_position + cam.global_basis.y * (BODY_PX + 1.0) * CameraController.SPRITE_PIXEL)
	n.flip_h = man.flip_h


func _flick(pics: Array, time: float, at: Vector3) -> Sprite3D:
	var f := Flick.new()
	f.pics.assign(pics)
	f.time = time
	f.node = Sprite3D.new()
	f.node.texture = pics[0]
	f.node.pixel_size = CameraController.SPRITE_PIXEL
	f.node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	f.node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	f.node.modulate = Color.WHITE.darkened(0.6 * (1.0 - FightMotion.glare))
	f.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cam := get_viewport().get_camera_3d()
	f.node.position = at + cam.global_basis.z * 0.6 # (before the men there)
	add_child(f.node)
	_flicks.append(f)
	return f.node


## The thrust's streak, `angle` degrees above level, its picture's middle at
## his shoulder: three lines thick at the point, thin at his hand; `f` 1: what
## is left of it.
static func _jab(angle: int, f: int) -> ImageTexture:
	var key := Vector4(angle, f, FightMotion.power, 1)
	if not _pics.has(key):
		var n := 53
		var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
		var d := Vector2.from_angle(-deg_to_rad(angle))
		for y in n:
			for x in n:
				var p := Vector2(x + 0.5, y + 0.5) - Vector2.ONE * n * 0.5 - Vector2(4, 0)
				var along := p.dot(d)
				var off := absf(p.dot(d.orthogonal()))
				var k := (along - 3.0) / minf(8.0 + 6.0 * FightMotion.power, 19.0)
				if k < 0.0 or k > 1.0:
					continue
				# (A long leaf: widest two thirds out, a point at its end.)
				var wide := 1.5 * minf(FightMotion.power, 1.4) * (k / 0.66 if k < 0.66 else (1.0 - k) / 0.34)
				if off <= wide and (f == 0 or (k > 0.4 and off > wide - 1.0)):
					img.set_pixel(x, y, Color(PALE, 0.85 if f == 0 else 0.45))
		_pics[key] = ImageTexture.create_from_image(img)
	return _pics[key]


## Splinters off a shield that stopped an arrow coming along `dir`.
func splinters(at: Vector3, dir: Vector2) -> void:
	_throw(at + Vector3.UP * BODY_PX * CameraController.SPRITE_PIXEL, -dir, WOOD, 5, 0.8)


## The streak of a blade swung all round a man standing at `at` (`r` map
## units far; `left`: he faces left - it starts there).
func swing(at: Vector3, r: float, left: bool) -> void:
	var s := Swing.new()
	s.mat = StandardMaterial3D.new()
	s.mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.mat.albedo_texture = _arc(r, 0)
	s.mat.albedo_color = Color.WHITE.darkened((0.55 if FightMotion.juice else 0.75) * (1.0 - FightMotion.glare))
	s.node = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.orientation = PlaneMesh.FACE_Y
	q.size = Vector2.ONE * r * 2.0
	q.material = s.mat
	s.node.mesh = q
	s.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.node.position = at + Vector3.UP * BODY_PX * 0.7 * CameraController.SPRITE_PIXEL
	var cam := get_viewport().get_camera_3d()
	if cam:
		s.node.rotation.y = cam.global_rotation.y + (PI if left else 0.0)
	add_child(s.node)
	_swings.append(s)


## The streak's picture `f` of SWING_FRAMES for a swing `r` far, in sprite
## pixels: bright at the blade, thinning out behind it.
static func _arc(r: float, f: int) -> ImageTexture:
	var key := Vector3(r, f, FightMotion.power if FightMotion.juice else 0.0)
	if not _arcs.has(key):
		var n := roundi(r * 2.0 / CameraController.SPRITE_PIXEL)
		var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
		var head := TAU * (f + 1.0) / SWING_FRAMES
		for y in n:
			for x in n:
				var p := Vector2(x + 0.5, y + 0.5) - Vector2.ONE * n * 0.5
				var back := head - fposmod(p.angle(), TAU)
				var d := n * 0.5 - p.length()
				if back < 0.0 or back > SWING_TRAIL or d < 0.0:
					continue
				var k := 1.0 - back / SWING_TRAIL
				# (With `juice` a thick crescent, thin at its tail.)
				if FightMotion.juice:
					if d < 1.0 + 6.0 * FightMotion.power * k * k:
						img.set_pixel(x, y, Color(PALE, 0.9 if d < 2.0 or k > 0.75 else 0.5))
				elif d < 0.8 + 2.6 * k:
					img.set_pixel(x, y, Color(0.93, 0.92, 0.85, snappedf(0.15 + 0.7 * k, 0.2)))
		_arcs[key] = ImageTexture.create_from_image(img)
	return _arcs[key]


func dust(at: Vector3) -> void:
	for i in 8:
		_throw(at + Vector3.UP * 0.05, Vector2.from_angle(i * TAU / 8.0), DUST, 1, 0.5)


func _throw(at: Vector3, dir: Vector2, colors: Array, n: int, up: float) -> void:
	for i in n:
		var d := Drop.new()
		d.node = MeshInstance3D.new()
		if _cube == null:
			_cube = BoxMesh.new()
			_cube.size = Vector3.ONE * CameraController.SPRITE_PIXEL
		d.node.mesh = _cube
		d.node.material_override = _mat(colors[randi() % colors.size()])
		d.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d.node.position = at
		add_child(d.node)
		var way := dir.normalized().rotated(randf_range(-0.7, 0.7)) * randf_range(DROP_SPEED.x, DROP_SPEED.y)
		d.v = Vector3(way.x, randf_range(1.0, 2.6) * up, way.y)
		d.t = DROP_TIME * randf_range(0.7, 1.3)
		_drops.append(d)


static func _mat(c: Color) -> StandardMaterial3D:
	if not _mats.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 1.0
		_mats[c] = m
	return _mats[c]


## The stain under a fallen man at `at`, spreading (the caller frees it).
func stain(at: Vector3) -> MeshInstance3D:
	var img := Image.create_empty(STAIN_PX.x, STAIN_PX.y, false, Image.FORMAT_RGBA8)
	var mid := Vector2(STAIN_PX) * 0.5
	for y in STAIN_PX.y:
		for x in STAIN_PX.x:
			var r := ((Vector2(x, y) + Vector2(0.5, 0.5) - mid) / mid).length()
			if r + randf() * 0.35 < 1.0:
				var c: Color = BLOOD[2] if r < 0.6 else BLOOD[0]
				img.set_pixel(x, y, Color(c, 0.75))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	var q := QuadMesh.new()
	q.orientation = PlaneMesh.FACE_Y
	q.size = Vector2(STAIN_PX) * CameraController.SPRITE_PIXEL * Vector2(1.0, 1.4)
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at + Vector3.UP * 0.02
	mi.scale = Vector3.ONE * 0.15
	add_child(mi)
	mi.create_tween().tween_property(mi, "scale", Vector3.ONE, STAIN_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	return mi


## A man dead at his post: `sprite` (his own, taken over - already drawn as
## he stood) is knocked off his feet along `dir`, lies there as sheet frame
## `frame`, and decays.
func fall(sprite: Sprite3D, frame: int, dir: Vector2) -> void:
	falls.emit(sprite, frame, dir)
	sprite.reparent(self)
	var f := Fallen.new()
	f.sprite = sprite
	f.frame = frame
	f.motion = FightMotion.new(sprite)
	f.motion.topple(dir, get_viewport().get_camera_3d())
	_fallen.append(f)


## A villager dead where they lay (`sprite` drawn lying): a copy of how they
## look now stays on the ground like the fallen.
func lay(sprite: Sprite3D) -> void:
	var s := Sprite3D.new()
	for k: String in ["texture", "hframes", "vframes", "frame", "flip_h", "offset", "centered", "pixel_size",
			"billboard", "texture_filter", "alpha_cut", "shaded", "double_sided", "modulate"]:
		s.set(k, sprite.get(k))
	if sprite.has_meta("who"):
		s.set_meta("who", sprite.get_meta("who"))
	Villagers.lit(s)
	s.add_child(Villagers.blob_shadow(0.7))
	add_child(s)
	s.global_position = sprite.global_position
	var f := Fallen.new()
	f.sprite = s
	f.frame = s.frame
	f.motion = FightMotion.new(s)
	f.down = true
	_fallen.append(f)
	_decay_fallen(f)


## Starts the decay of a dead body lying there: `sprite` (drawn lying, lit by
## Villagers.lit), `stain` the blood under it (null: none). Once nothing is
## left it is hidden and `over` called (whoever keeps it lets go of it).
func decay(sprite: Sprite3D, stain_under: MeshInstance3D = null, over := Callable()) -> void:
	var mat := sprite.material_override as ShaderMaterial
	if mat == null:
		return
	var r := Rot.new()
	r.sprite = sprite
	r.stain = stain_under
	r.days = DECAY_DAYS * randf_range(1.0 - DECAY_VARY, 1.0 + DECAY_VARY)
	r.over = over
	mat.set_shader_parameter("body_seed", randf() * 10.0)
	_rots.append(r)


func _decay_fallen(f: Fallen) -> void:
	decay(f.sprite, f.stain, func() -> void:
		_fallen.erase(f)
		f.sprite.queue_free())


## The bodies' decay moves on by `days` in-game days (the console's `decay`
## too).
func age(days: float) -> void:
	for r: Rot in _rots.duplicate():
		if not is_instance_valid(r.sprite) or r.sprite.is_queued_for_deletion():
			_rots.erase(r) # (eaten, or its keeper took it away)
			continue
		r.done = minf(r.done + days / r.days, 1.0)
		if r.done - r.shown >= DECAY_STEP or r.done >= 1.0:
			_show_decay(r)
		if r.done >= 1.0:
			_rots.erase(r)
			r.sprite.visible = false
			if is_instance_valid(r.stain):
				r.stain.queue_free()
			if r.over.is_valid():
				r.over.call()


func _show_decay(r: Rot) -> void:
	r.shown = r.done
	var s := r.sprite
	var cell := (s.texture.get_size() / Vector2(s.hframes, s.vframes)).floor()
	var at := Vector2(s.frame_coords) * cell
	var mat := s.material_override as ShaderMaterial
	mat.set_shader_parameter("body", Vector4(at.x, at.y, cell.x, cell.y))
	mat.set_shader_parameter("body_foot", cell.y - 1.0 + roundf(s.offset.y))
	mat.set_shader_parameter("decay", r.done)
	if is_instance_valid(r.stain):
		# The blood dries and soaks away.
		var k := clampf(r.done / STAIN_GONE, 0.0, 1.0)
		var dry := 1.0 - 0.5 * k
		((r.stain.mesh as QuadMesh).material as StandardMaterial3D).albedo_color = Color(dry, dry, dry, 1.0 - k * k)
	var shadow := s.get_node_or_null("Shadow") as MeshInstance3D
	if shadow:
		((shadow.mesh as QuadMesh).material as StandardMaterial3D).albedo_color.a = 0.5 * (1.0 - smoothstep(0.55, 0.95, r.done))


## In-game days since the last frame (0 on the first one, and when the clock
## was set by hand: as Villagers._days_passed).
func _days_passed() -> float:
	var d := fposmod(time_of_day - _last_tod, 1.0)
	var first := _last_tod < 0.0
	_last_tod = time_of_day
	return 0.0 if first or d >= 0.5 else d


## The fallen lying there now (not those still in the air).
func lying() -> Array[Fallen]:
	return _fallen.filter(func(f: Fallen) -> bool: return f.down)


func clear() -> void:
	for c in get_children():
		c.queue_free()
	_drops.clear()
	_swings.clear()
	_flicks.clear()
	_fallen.clear()
	_rots.clear()


func _process(delta: float) -> void:
	if time_of_day >= 0.0:
		age(_days_passed())
	for s: Swing in _swings.duplicate():
		s.t += delta
		if s.t >= SWING_TIME:
			_swings.erase(s)
			s.node.queue_free()
		else:
			s.mat.albedo_texture = _arc(snappedf(s.node.mesh.size.x * 0.5, 0.01), int(s.t / SWING_TIME * SWING_FRAMES))
	for k: Flick in _flicks.duplicate():
		k.t += delta
		if k.t >= k.time:
			_flicks.erase(k)
			k.node.queue_free()
		else:
			k.node.texture = k.pics[int(k.t / k.time * k.pics.size())]
	for d: Drop in _drops.duplicate():
		d.t -= delta
		d.v.y -= GRAVITY * delta
		d.node.position += d.v * delta
		if gen:
			var floor_y := gen.walk_at(Vector2(d.node.position.x, d.node.position.z)) + 0.03
			if d.node.position.y < floor_y:
				d.node.position.y = floor_y
				d.v = Vector3.ZERO
		if d.t <= 0.0:
			_drops.erase(d)
			d.node.queue_free()
	for f: Fallen in _fallen.duplicate():
		f.t += delta
		f.motion.tick(delta)
		if not f.down and not f.motion.falling():
			f.down = true
			f.sprite.frame = f.frame
			Arrows.settle(f.sprite)
			dust(f.sprite.position)
			f.stain = stain(f.sprite.position)
			_decay_fallen(f)
		if not f.gone:
			f.t = minf(f.t, LIE_TIME)
		elif f.t > LIE_TIME:
			var k := (f.t - LIE_TIME) / FADE_TIME
			var mat := f.sprite.material_override as ShaderMaterial
			if mat:
				mat.set_shader_parameter("fade", k)
			if f.stain:
				f.stain.transparency = clampf(k, 0.0, 1.0)
			if k >= 1.0:
				_fallen.erase(f)
				f.sprite.queue_free()
				if f.stain:
					f.stain.queue_free()
