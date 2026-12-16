class_name LevelEscort
extends Node
## Someone's men at his heels on a hand-built level: LevelFigures keeping
## close behind `lead` as he goes about (the prologue: the lord's own men,
## Harl and Odo, behind the player). Each walks the way he went: to a point
## on his trail - where he has been, so always somewhere one can walk -
## his own distance behind him (BEHIND), once more than LEAVE from it, a
## little quicker the farther behind; standing, turned to him. With `lead`
## null they are left to themselves (stand, or walk where they are sent).
##   var e := LevelEscort.new()
##   e.men = [harl, odo]
##   level.add_child(e)
##   e.lead = level.player

## How far behind him each man keeps (m), by `men` order.
const BEHIND := [1.3, 2.4]
## A point of his trail this often (m walked), kept this long past the last
## man's spot.
const STEP := 0.25
const KEEP := 3.0
## A man walks on once his spot is LEAVE from him; on the way, his walk is
## planned again once the spot moved REPLAN.
const LEAVE := 0.9
const REPLAN := 0.8
## Pace: SPEED near him, CATCH_UP once FAR past his spot (lerped between).
const SPEED := 1.8
const CATCH_UP := 3.2
const FAR := 5.0
## Farther than this from his spot (a jump: a dev start), put there.
const LOST := 25.0

var men: Array[LevelFigure] = []
## Once `lead` is set they keep their posts until he walks off: `stir` m
## farther from the nearest of them than he has been since (so not while he
## comes up to have a word). 0: they fall in at once.
var stir := 0.0
## (Set `men` first: his trail starts from him through them, in order - so
## they close up from where they stand instead of running onto his feet.)
var lead: Node3D:
	set(v):
		lead = v
		_trail.clear()
		_goals.clear()
		_held = stir > 0.0
		_near = INF
		if lead != null and is_instance_valid(lead):
			_trail.append(lead.global_position)
			for m in men:
				if m != null and is_instance_valid(m):
					_trail.append(m.global_position)

## His trail, newest first (world positions).
var _trail: Array[Vector3] = []
## Where each man last set out for.
var _goals := {}
## Still at their posts (stir), and the closest he has come to them since.
var _held := false
var _near := INF


func _process(_delta: float) -> void:
	if lead == null or not is_instance_valid(lead):
		return
	var at := lead.global_position
	if _trail.is_empty() or _flat(_trail[0]).distance_to(_flat(at)) >= STEP:
		_trail.push_front(at)
		var far: float = BEHIND[BEHIND.size() - 1] + KEEP
		while _trail.size() > 2 and float(_trail.size()) * STEP > far * 1.5:
			_trail.pop_back()
	if _held:
		var near := INF
		for m in men:
			if m != null and is_instance_valid(m):
				near = minf(near, m.map_position().distance_to(_flat(at)))
		_near = minf(_near, near)
		if near < _near + stir:
			return
		_held = false
	for k in men.size():
		var m := men[k]
		if m == null or not is_instance_valid(m):
			continue
		var spot := _spot(float(BEHIND[mini(k, BEHIND.size() - 1)]))
		var d := m.map_position().distance_to(_flat(spot))
		if d > LOST:
			m.place(_flat(spot), spot.y)
			_goals.erase(m)
			continue
		m.speed = lerpf(SPEED, CATCH_UP, clampf((d - LEAVE) / FAR, 0.0, 1.0))
		var goal: Vector3 = _goals.get(m, Vector3.INF)
		if m.is_walking():
			if goal.distance_to(spot) > REPLAN:
				_go(m, spot)
		elif d > LEAVE:
			_go(m, spot)
		else:
			m.face_toward(_flat(at))


func _go(m: LevelFigure, spot: Vector3) -> void:
	_goals[m] = spot
	m.walk_to(_flat(spot), spot.y)


## The point of his trail `dist` m behind him (walked back along it; the
## oldest point kept if it is shorter).
func _spot(dist: float) -> Vector3:
	var left := dist
	var here := lead.global_position
	for p in _trail:
		var step := _flat(here).distance_to(_flat(p))
		if step >= left and step > 0.0:
			return here.lerp(p, left / step)
		left -= step
		here = p
	return here


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
