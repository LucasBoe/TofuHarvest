class_name Arrows
extends Node3D
## Arrows in the air (the archers', Spearmen; their recruits' at practice):
## each flies in a high arc to its mark - following it while it moves -
## strikes there, and stays stuck for a moment where it hit something that
## stands still (a dummy, a hive).

## One is loosed (map world points).
signal loosed(from: Vector3, to: Vector3)

const SPEED := 11.0
## The arc's height per map unit of the way.
const ARC := 0.3
## An arrow's length (map units); one pixel thick.
const LENGTH := 0.42
const SHAFT := Color(0.8, 0.66, 0.42)
## The pale streak behind one in the air: how long (map units).
const STREAK := 1.1
const STREAK_COLOR := Color(1.0, 0.96, 0.82, 0.35)
## Seconds an arrow stays where it stuck.
const STUCK := 5.0
## (FightMotion.juice:) in the ground where it missed, in a man or his shield
## (a dead man keeps his), how many in one man, how many lie about in all.
const STUCK_GROUND := 40.0
const STUCK_MAN := 8.0
const IN_ONE := 3
const LYING := 80
const GROUP := &"stuck_arrows"
const PIC := 17
const FEATHER := Color("e8dcc0")

static var _mesh: BoxMesh
static var _streak: BoxMesh
static var _stuck_pics := {}

var _flying: Array[Arrow] = []
## Set by whoever is hit (Spearmen._impact): the figure this arrow stays in.
var into: Sprite3D = null
var _lying: Array[Node3D] = []


class Arrow:
	var node: MeshInstance3D
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	## Where the mark is now (-> Vector3; null: gone, the arrow flies on to
	## where it was last). Unset: it stands still.
	var mark: Callable
	## Called as it strikes (unset: nothing).
	var hit: Callable
	## Asked all the way (its place now, world -> bool): something caught it,
	## it ends there (unset: nothing does).
	var stop: Callable
	var t := 0.0
	var sticks := false
	## Its mark is gone: it comes down on the ground there.
	var missed := false


## Looses an arrow from `from` at `to` (world). `mark`, `hit`, `stop`: see Arrow.
func shoot(from: Vector3, to: Vector3, mark := Callable(), hit := Callable(), stop := Callable()) -> void:
	loosed.emit(from, to)
	var a := Arrow.new()
	a.from = from
	a.to = to
	a.mark = mark
	a.hit = hit
	a.stop = stop
	a.sticks = not mark.is_valid()
	a.node = MeshInstance3D.new()
	a.node.mesh = _arrow_mesh()
	a.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tail := MeshInstance3D.new()
	tail.name = "Streak"
	tail.mesh = _streak_mesh()
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a.node.add_child(tail)
	add_child(a.node)
	_flying.append(a)
	_fly(a, 0.0)


func _process(delta: float) -> void:
	for a: Arrow in _flying.duplicate():
		_fly(a, delta)


func _fly(a: Arrow, delta: float) -> void:
	if a.mark.is_valid():
		var now: Variant = a.mark.call()
		if now != null:
			a.to = now
		else:
			a.hit = Callable()
			a.mark = Callable()
			if FightMotion.juice:
				a.missed = true
				a.to += Vector3(randf_range(-0.5, 0.5), -6.0 * CameraController.SPRITE_PIXEL, randf_range(-0.5, 0.5))
	var way := maxf(a.from.distance_to(a.to), 0.01)
	a.t = minf(a.t + delta * SPEED / way, 1.0)
	var at := _point(a, a.t)
	var ahead := _point(a, a.t + 0.02) - at
	a.node.position = at
	# (No longer than the way it has come: it doesn't reach behind the bow.)
	var tail := a.node.get_child(0) as MeshInstance3D
	var long := minf(STREAK, way * a.t)
	tail.visible = a.t < 1.0 and long > 0.05
	tail.scale.z = maxf(long / STREAK, 0.01)
	tail.position.z = (LENGTH + long) * 0.5
	if ahead.length() > 0.0001:
		a.node.basis = Basis.looking_at(ahead.normalized(), Vector3.RIGHT if absf(ahead.normalized().y) > 0.98 else Vector3.UP)
	into = null
	if a.stop.is_valid() and a.t > 0.0 and bool(a.stop.call(at)):
		_flying.erase(a)
		_stay_in(a, 4.0)
		return
	if a.t < 1.0:
		return
	_flying.erase(a)
	if a.hit.is_valid():
		a.hit.call()
	if a.missed:
		_stay_in_ground(a)
	elif into != null:
		_stay_in(a, 1.0)
	elif a.sticks:
		get_tree().create_timer(STUCK, false).timeout.connect(a.node.queue_free)
	else:
		a.node.queue_free()


## It stays in the figure it struck (`into`; none: it is gone), `out` px of
## the way back it came from his middle; for STUCK_MAN s.
func _stay_in(a: Arrow, out: float) -> void:
	var man := into
	into = null
	var cam := get_viewport().get_camera_3d()
	a.node.queue_free()
	if man == null or not is_instance_valid(man) or cam == null or not FightMotion.juice:
		return
	var had := man.get_children().filter(func(c: Node) -> bool: return c.is_in_group(GROUP))
	if had.size() >= IN_ONE:
		had[0].queue_free()
	var back := _back(a, cam)
	var n := _planted(back)
	n.add_to_group(GROUP)
	n.offset = (back * out + Vector2(0.0, randf_range(4.0, 9.0))).round()
	man.add_child(n)
	n.position = cam.global_basis.z * 0.12
	# (Its own tween: it goes with the man, if he goes first.)
	var gone := n.create_tween()
	gone.tween_interval(STUCK_MAN)
	gone.tween_callback(n.queue_free)
	n.set_meta("gone", gone)


## The arrows in the figure `man`, who has just come to lie on the ground:
## they stay in him, upright.
static func settle(man: Sprite3D) -> void:
	for c in man.get_children():
		if c.is_in_group(GROUP):
			var n := c as Sprite3D
			if n.has_meta("gone"):
				(n.get_meta("gone") as Tween).kill()
				n.remove_meta("gone")
			n.texture = _planted_pic(Vector2.from_angle(randf_range(0.9, 2.2)))
			Villagers.lit(n)
			n.offset = Vector2(randi_range(-4, 4), 3)


func _stay_in_ground(a: Arrow) -> void:
	var cam := get_viewport().get_camera_3d()
	a.node.queue_free()
	if cam == null:
		return
	var n := _planted(_back(a, cam))
	add_child(n)
	n.position = a.to
	_lying.append(n)
	if _lying.size() > LYING:
		var old: Node3D = _lying.pop_front()
		old.queue_free()
	var gone := n.create_tween()
	gone.tween_interval(STUCK_GROUND)
	gone.tween_callback(func() -> void:
		_lying.erase(n)
		n.queue_free())


## The way back it came, on screen (y up; it flies along its -z).
static func _back(a: Arrow, cam: Camera3D) -> Vector2:
	var z := a.node.global_basis.z
	var v := Vector2(z.dot(cam.global_basis.x), z.dot(cam.global_basis.y))
	return v.normalized() if v.length() > 0.1 else Vector2.UP * -1.0


static func _planted(back: Vector2) -> Sprite3D:
	var n := Sprite3D.new()
	n.texture = _planted_pic(back)
	n.pixel_size = CameraController.SPRITE_PIXEL
	n.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	n.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	n.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Villagers.lit(n)
	return n


## An arrow sticking out along `back` (screen, y up) from the picture's
## middle: short, not to be taken for a spear, its end pale, outlined as the figures are.
static func _planted_pic(back: Vector2) -> ImageTexture:
	var step := roundi(rad_to_deg(back.angle()) / 15.0)
	if not _stuck_pics.has(step):
		var img := Image.create_empty(PIC, PIC, false, Image.FORMAT_RGBA8)
		var d := Vector2.from_angle(-deg_to_rad(step * 15.0))
		var mid := Vector2.ONE * (PIC / 2)
		for i in 5:
			img.set_pixelv(Vector2i((mid + d * i).round()), FEATHER if i > 2 else SHAFT)
		_stuck_pics[step] = ImageTexture.create_from_image(Villagers.outlined(img, PIC, PIC))
	return _stuck_pics[step]


static func _point(a: Arrow, t: float) -> Vector3:
	return a.from.lerp(a.to, t) + Vector3.UP * (sin(clampf(t, 0.0, 1.1) * PI) * a.from.distance_to(a.to) * ARC)


static func _streak_mesh() -> BoxMesh:
	if _streak == null:
		_streak = BoxMesh.new()
		_streak.size = Vector3(CameraController.SPRITE_PIXEL, CameraController.SPRITE_PIXEL, STREAK)
		var m := StandardMaterial3D.new()
		m.albedo_color = STREAK_COLOR
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_streak.material = m
	return _streak


static func _arrow_mesh() -> BoxMesh:
	if _mesh == null:
		_mesh = BoxMesh.new()
		_mesh.size = Vector3(CameraController.SPRITE_PIXEL, CameraController.SPRITE_PIXEL, LENGTH)
		var m := StandardMaterial3D.new()
		m.albedo_color = SHAFT
		_mesh.material = m
	return _mesh
