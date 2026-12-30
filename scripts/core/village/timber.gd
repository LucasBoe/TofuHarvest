class_name Timber
extends Node3D
## Felled trees and what becomes of them, in three phases (the woodcutters'
## work, Villagers):
##   1 felled  the tree lies where it fell - the prop's own instance, laid
##             down by InstanceFader (LIE) - and a stump stands at its foot;
##   2 cut     chopped into logs lying along where the trunk was (the tree
##             itself shrinks away);
##             - its lower half kept as one trunk where a saw wants it (LogDrive),
##             only what is cut off above it then being plain wood;
##   3 carried off, a load at a time (LOADS a log), until only the stump is
##     left.
## Builders clearing a site only fell (phase 1): their trees stay lying for
## the woodcutters, who take a felled tree before felling a standing one.
## Logs and stumps are one MultiMesh each (two draw calls), refilled when
## something changes; they carry the tree's bark color (custom data).

## Logs are cut about this long (world units); a tree gives MIN..MAX_LOGS.
const LOG_LEN := 0.75
const MIN_LOGS := 2
const MAX_LOGS := 4
## Loads a log gives on average, thinner with each taken (the user,
## 2026-12-22: "and woo capacity of trees should be x2.5").
const LOADS := 2.5
const THINNER := 0.85
## Gap left between two logs (the cuts).
const CUT_GAP := 0.07
## Stretch of the fallen tree the logs come from: from this far past the
## stump to this share of its height (the crown's thin top is left to rot).
const LOGS_FROM := 0.28
const LOGS_TO := 0.8


class Felled:
	## Where it stood: the stump (claims and lookups go by it, map space).
	var base := Vector2.ZERO
	## The way it fell (unit, map space), its height, trunk radius and bark
	## color (custom data as the props have it: alpha 0 = default bark).
	var dir := Vector2.RIGHT
	var length := 1.0
	var radius := 0.1
	var bark := Color(0, 0, 0, 0)
	var cut := false
	## Until cut: the lying tree ([MultiMesh, index] - every LOD copy).
	var lying: Array = []
	## After the cut: the logs still lying.
	var logs: Array[Transform3D] = []
	## The trunk kept whole for a saw (cut_trunk), as a log's; null: none.
	var trunk: Variant = null
	## Loads left in each of them.
	var loads: Array[int] = []

	## A point this far along the fallen trunk (share of its height, map space).
	func along(share: float) -> Vector2:
		return base + dir * length * share


var fader: InstanceFader
var gen: LandGenerator
var _felled: Array[Felled] = []
## [Transform3D, bark Color] per stump; they stay when the wood is gone.
var _stumps: Array = []
var _logs_mmi: MultiMeshInstance3D
var _stumps_mmi: MultiMeshInstance3D


func _ready() -> void:
	_logs_mmi = _make_mmi("Logs", TreeCards.cut_log_mesh())
	_stumps_mmi = _make_mmi("Stumps", TreeCards.stump_mesh())


func _make_mmi(n: String, mesh: Mesh) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	var mmi := MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	mmi.material_override = TreeCards.log_material()
	# No shadows from the fire light, like the trees (Land.LAYER_PROPS).
	mmi.layers = Land.LAYER_PROPS
	add_child(mmi)
	return mmi


## The map was rebuilt: everything felled is gone with the old props.
func clear() -> void:
	_felled.clear()
	_stumps.clear()
	_refill()


## Phase 1 done: a tree fell at `base` in direction `dir` (InstanceFader is
## laying down its instances `lying`); `height` and `bark` are the tree's.
func add(base: Vector2, dir: Vector2, height: float, bark: Color, lying: Array) -> Felled:
	var f := Felled.new()
	f.base = base
	f.dir = dir
	f.length = height
	f.radius = clampf(height * 0.045, 0.08, 0.2)
	f.bark = bark
	f.lying = lying
	_felled.append(f)
	# Taller than wide, the cut top small (a broad pale disc reads as a
	# mushroom).
	var r := f.radius * 1.1
	var h := r * (2.6 + _jitter(base, 3.0, 0.5))
	var basis := Basis(Vector3.UP, _jitter(base, 7.0, PI)).scaled(Vector3(r, h, r))
	_stumps.append([Transform3D(basis, _ground3(base)), bark])
	_refill()
	return f


func alive(f: Felled) -> bool:
	return f != null and _felled.has(f)


## The felled trees (not yet carried off) whose stump is within `radius` of
## `center`, nearest first.
func find(center: Vector2, radius: float) -> Array[Felled]:
	var out: Array[Felled] = []
	for f in _felled:
		if f.base.distance_to(center) <= radius:
			out.append(f)
	out.sort_custom(func(a: Felled, b: Felled) -> bool:
		return a.base.distance_squared_to(center) < b.base.distance_squared_to(center))
	return out


## The felled tree whose stump is at `base`, null if there is none.
func at(base: Vector2) -> Felled:
	for f in _felled:
		if f.base.distance_to(base) < 0.05:
			return f
	return null


## Where to stand to cut it up: beside the middle of the trunk, on the side
## of `from`.
func cut_spot(f: Felled, from: Vector2) -> Vector2:
	var side := Vector2(-f.dir.y, f.dir.x) * (f.radius + 0.4)
	var m := f.along(0.45)
	return m + side if (m + side).distance_to(from) < (m - side).distance_to(from) else m - side


## Phase 2: cut into logs (the lying tree shrinks away into its trunk). False
## if it is gone (cleared away meanwhile).
func cut(f: Felled, whole := false) -> bool:
	if not alive(f):
		return false
	if f.cut:
		return true
	var mid := _ground3(f.along(0.45))
	for it: Array in f.lying:
		fader.sink(it[0], it[1], mid)
	f.lying.clear()
	f.cut = true
	var from := LOGS_FROM
	if whole:
		_cut_trunk(f)
		_refill()
		return true
	var to := maxf(LOGS_TO * f.length, from + MIN_LOGS * 0.5)
	var n := clampi(roundi((to - from) / LOG_LEN), MIN_LOGS, MAX_LOGS)
	var seg := (to - from) / n
	var side := Vector2(-f.dir.y, f.dir.x)
	for k in n:
		var d0 := from + seg * k + CUT_GAP * 0.5
		var d1 := from + seg * (k + 1) - CUT_GAP * 0.5
		var key := f.base + Vector2(k * 1.7, k * 0.9)
		# Each a little askew, as it rolled off the cut.
		var dir := f.dir.rotated(_jitter(key, 2.0, 0.22))
		var c := f.base + f.dir * (d0 + d1) * 0.5 + side * _jitter(key, 5.0, 0.07)
		var half := dir * (d1 - d0) * 0.5
		var r := f.radius * (1.0 - 0.12 * k) # thinner toward the top
		# Lying on the ground at both ends (slopes).
		var a := _ground3(c - half) + Vector3(0, r * 0.85, 0)
		var e := _ground3(c + half) + Vector3(0, r * 0.85, 0)
		var x := e - a
		var z := x.cross(Vector3.UP).normalized()
		var y := z.cross(x).normalized()
		var basis := Basis(x, y * r, z * r) * Basis(Vector3.RIGHT, _jitter(key, 9.0, PI))
		f.logs.append(Transform3D(basis, (a + e) * 0.5))
		f.loads.append(roundi(LOADS * n * (k + 1) / n) - roundi(LOADS * n * k / n))
	_refill()
	return true


## A trunk kept whole is this long (m), as far as the tree goes; this share of
## the tree's wood is cut off above it (the user, 2026-12-30: "only the cut-off
## wood (50%) is being used as normal wood").
const TRUNK_LEN := Vector2(1.2, 1.75)
const CUT_OFF := 0.5


## The lower part stays one trunk, the rest above it lies in one or two pieces.
func _cut_trunk(f: Felled) -> void:
	var to := maxf(LOGS_TO * f.length, LOGS_FROM + MIN_LOGS * 0.5)
	var n := clampi(roundi((to - LOGS_FROM) / LOG_LEN), MIN_LOGS, MAX_LOGS)
	var long := clampf((to - LOGS_FROM) * 0.6, TRUNK_LEN.x, TRUNK_LEN.y)
	f.trunk = _lying_log(f, LOGS_FROM, LOGS_FROM + long, f.radius, f.base)
	var rest := LOGS_FROM + long + CUT_GAP * 2.0
	var tip := maxf(f.length * 0.92, rest + 0.5)
	var pieces := clampi(roundi((tip - rest) / LOG_LEN), 1, 2)
	var loads := maxi(roundi(LOADS * n * CUT_OFF), pieces)
	for k in pieces:
		var seg := (tip - rest) / pieces
		f.logs.append(_lying_log(f, rest + seg * k, rest + seg * (k + 1) - CUT_GAP, f.radius * (0.72 - 0.16 * k), f.base + Vector2(k * 1.7 + 0.6, k * 0.9)))
		f.loads.append(loads * (k + 1) / pieces - loads * k / pieces)


## A piece of the fallen trunk from `d0` to `d1` along it, on the ground.
func _lying_log(f: Felled, d0: float, d1: float, r: float, key: Vector2) -> Transform3D:
	var dir := f.dir.rotated(_jitter(key, 2.0, 0.12))
	var c := f.base + f.dir * (d0 + d1) * 0.5
	var half := dir * (d1 - d0) * 0.5
	var a := _ground3(c - half) + Vector3(0, r * 0.85, 0)
	var e := _ground3(c + half) + Vector3(0, r * 0.85, 0)
	var x := e - a
	var z := x.cross(Vector3.UP).normalized()
	return Transform3D(Basis(x, z.cross(x).normalized() * r, z * r), (a + e) * 0.5)


## The trunk is dragged off: {xf, bark}, {} if there is none.
func take_trunk(f: Felled) -> Dictionary:
	if not alive(f) or f.trunk == null:
		return {}
	var out := {"xf": f.trunk, "bark": f.bark}
	f.trunk = null
	if f.logs.is_empty():
		_felled.erase(f)
	_refill()
	return out


## No saw wants the trunk any more: it is cut in two for plain wood.
func chop_trunk(f: Felled) -> void:
	if not alive(f) or f.trunk == null:
		return
	var xf: Transform3D = f.trunk
	f.trunk = null
	for s: float in [-0.25, 0.25]:
		f.logs.append(Transform3D(xf.basis * Basis.from_scale(Vector3(0.46, 1, 1)), xf.origin + xf.basis.x * s))
		f.loads.append(2)
	_refill()


## The log of `f` nearest to `from` (map space), INF if there is none.
func next_log(f: Felled, from: Vector2) -> Vector2:
	var best := Vector2.INF
	if not alive(f):
		return best
	for xf in f.logs:
		var p := Vector2(xf.origin.x, xf.origin.z)
		if best == Vector2.INF or p.distance_to(from) < best.distance_to(from):
			best = p
	return best


## Phase 3: the log at `p` (as next_log gave it) is picked up. False if it
## is gone. The last one taken, the tree is done (only the stump stays).
func take_log(f: Felled, p: Vector2) -> bool:
	if not alive(f):
		return false
	for i in f.logs.size():
		var o := f.logs[i].origin
		if Vector2(o.x, o.z).distance_to(p) < 0.05:
			f.loads[i] -= 1
			if f.loads[i] > 0:
				var b := f.logs[i].basis # (along x: the log's length)
				f.logs[i].basis = Basis(b.x, b.y * THINNER, b.z * THINNER)
				_refill()
				return true
			f.logs.remove_at(i)
			f.loads.remove_at(i)
			if f.logs.is_empty() and f.trunk == null:
				_felled.erase(f)
			_refill()
			return true
	return false


## A building went up on `poly` (map space): the felled trees, logs and
## stumps lying on it go.
func clear_in(poly: PackedVector2Array) -> void:
	if poly.size() < 3:
		return
	var changed := false
	for f in _felled.duplicate():
		var on := false
		for share in [0.0, 0.45, 0.8]:
			if Geometry2D.is_point_in_polygon(f.along(share), poly):
				on = true
		if not on:
			continue
		var mid := _ground3(f.along(0.45))
		for it: Array in f.lying:
			fader.sink(it[0], it[1], mid)
		_felled.erase(f)
		changed = true
	var keep := []
	for s: Array in _stumps:
		var o: Vector3 = (s[0] as Transform3D).origin
		if Geometry2D.is_point_in_polygon(Vector2(o.x, o.z), poly):
			changed = true
		else:
			keep.append(s)
	_stumps = keep
	if changed:
		_refill()


## Logs and stumps into their MultiMeshes.
func _refill() -> void:
	if _logs_mmi == null:
		return
	var logs := []
	for f in _felled:
		for xf in f.logs:
			logs.append([xf, f.bark])
		if f.trunk != null:
			logs.append([f.trunk, f.bark])
	_fill(_logs_mmi.multimesh, logs)
	_fill(_stumps_mmi.multimesh, _stumps)


static func _fill(mm: MultiMesh, items: Array) -> void:
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i][0])
		mm.set_instance_custom_data(i, items[i][1])


func _ground3(p: Vector2) -> Vector3:
	return Vector3(p.x, gen.surface_at(p) if gen else 0.0, p.y)


## Stable -amount..amount from a map position (and a salt).
static func _jitter(p: Vector2, salt: float, amount: float) -> float:
	var h := hash(Vector3i(roundi(p.x * 37.0), roundi(p.y * 37.0), roundi(salt * 13.0)))
	return (float(h & 0xFFFF) / 65535.0 * 2.0 - 1.0) * amount
