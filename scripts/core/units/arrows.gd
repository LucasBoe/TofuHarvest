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

static var _mesh: BoxMesh
static var _streak: BoxMesh

var _flying: Array[Arrow] = []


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
	if a.stop.is_valid() and a.t > 0.0 and bool(a.stop.call(at)):
		_flying.erase(a)
		a.node.queue_free()
		return
	if a.t < 1.0:
		return
	_flying.erase(a)
	if a.hit.is_valid():
		a.hit.call()
	if a.sticks:
		get_tree().create_timer(STUCK, false).timeout.connect(a.node.queue_free)
	else:
		a.node.queue_free()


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
