class_name InstanceFader
extends Node
## MultiMesh instances (grass, trees, bushes, rocks) that go away over a
## moment instead of vanishing: grass is trampled flat, tall things (trees)
## tip over away from the site and sink, the rest sinks into the ground. They
## end hidden (zero scale, as Vegetation.hide_instances leaves them).
## A felled tree (LIE) tips over and stays lying, taken but shown, until
## sink() takes it away (cut into logs, Timber).
##
## Construction clears the ground bit by bit: per site, a plan of instances,
## each with a threshold on the build progress (0 = as soon as the site is
## laid out). progress() takes away what the work has reached, flush() the
## rest when the building is done, drop() forgets a cancelled site's plan.
## An instance's timing comes from its position only, so the two LOD copies
## of a tree (model and stand-in) fall together.

## Styles: FLATTEN (grass), AUTO (tall things fall, the rest sinks), SINK,
## LIE (tall things fall and stay lying, the rest sinks).
enum { FLATTEN, AUTO, SINK, LIE }
const FLATTEN_TIME := 0.45
const FALL_TIME := 0.9
const FALL_ANGLE := 1.466 # 84 degrees
const SINK_TIME := 0.45
## A lying tree shrinks away into its middle in this long (cut up).
const CUT_AWAY_TIME := 0.4
## World height from which a prop tips over instead of sinking in.
const TALL := 2.5
## Spread of the start times of what one step of progress clears (seconds).
const STAGGER := 0.8
const FLAT := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)

enum { _FLATTEN, _FALL, _SINK, _LIE, _SHRINK }

## [MultiMesh, index, Transform3D from, start time, style, fall axis (_SHRINK:
## the point it shrinks into), height]
var _items: Array = []
## MultiMesh -> {index: true}: fading or done.
var _taken := {}
## Site key -> {from: Vector2, items: [[MultiMesh, index, threshold, style], ...] by threshold}
var _plans := {}
var _clock := 0.0
## MultiMeshes whose instances' going is told (went): MultiMesh -> true.
var watched := {}

## Instance `i` of a watched MultiMesh starts to go.
signal went(mm: MultiMesh, i: int)


## Height of instance `i` of `mm` in world units (tall ones fall).
static func height_of(mm: MultiMesh, i: int) -> float:
	return (mm.mesh.get_aabb().end.y if mm.mesh else 1.0) * mm.get_instance_transform(i).basis.y.length()


## Every visible, not yet taken instance under `root` standing in `area`:
## [[MultiMesh, index, Vector2 position], ...].
func scan(root: Node, area: Rect2) -> Array:
	var out := []
	for node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := (node as MultiMeshInstance3D).multimesh
		if mm == null:
			continue
		var box := (node as MultiMeshInstance3D).global_transform * mm.get_aabb()
		if not Rect2(box.position.x, box.position.z, box.size.x, box.size.z).intersects(area):
			continue
		var taken: Dictionary = _taken.get(mm, {})
		for i in mm.instance_count:
			if taken.has(i):
				continue
			var xf := mm.get_instance_transform(i)
			var p := Vector2(xf.origin.x, xf.origin.z)
			if area.has_point(p) and xf.basis != FLAT:
				out.append([mm, i, p])
	return out


## Adds to `key`'s plan: `items` = [[MultiMesh, index, Vector2 position,
## threshold 0..1], ...]; tall props fall away from `from`. Threshold 0 goes
## at once, in a wave out from `from`.
func plan(key: Variant, items: Array, from: Vector2, style := AUTO) -> void:
	var p: Dictionary = _plans.get_or_add(key, {"from": from, "items": []})
	for it: Array in items:
		var mm: MultiMesh = it[0]
		if float(it[3]) <= 0.0:
			var d := (it[2] as Vector2).distance_to(from)
			fade(mm, it[1], minf(d * 0.06, 0.5), style, from)
		else:
			p.items.append([mm, it[1], float(it[3]), style])
	(p.items as Array).sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])


## The work on `key` reached `f` (0..1): everything planned up to there goes.
func progress(key: Variant, f: float) -> void:
	var p: Dictionary = _plans.get(key, {})
	if p.is_empty():
		return
	var items: Array = p.items
	var n := 0
	while n < items.size() and float(items[n][2]) <= f:
		n += 1
	for k in n:
		var it: Array = items[k]
		fade(it[0], it[1], _hash01(it[0], it[1]) * STAGGER, it[3], p.from)
	p.items = items.slice(n)


## The building is done: whatever its plan still holds goes now.
func flush(key: Variant) -> void:
	progress(key, INF)
	_plans.erase(key)


## The site was cancelled: what is gone stays gone, the rest stays.
func drop(key: Variant) -> void:
	_plans.erase(key)


## The map was rebuilt: forget everything (the instances are gone).
func clear() -> void:
	_items.clear()
	_taken.clear()
	_plans.clear()
	watched.clear()


## Instance `i` of `mm` is going or gone.
func is_taken(mm: MultiMesh, i: int) -> bool:
	return (_taken.get(mm, {}) as Dictionary).has(i)


## Fades instance `i` of `mm` out after `delay` seconds.
func fade(mm: MultiMesh, i: int, delay: float, style := AUTO, from := Vector2.ZERO) -> void:
	if not is_instance_valid(mm) or i >= mm.instance_count:
		return
	var taken: Dictionary = _taken.get_or_add(mm, {})
	if taken.has(i):
		return
	var xf := mm.get_instance_transform(i)
	if xf.basis == FLAT:
		return
	taken[i] = true
	if watched.has(mm):
		went.emit(mm, i)
	var height := (mm.mesh.get_aabb().end.y if mm.mesh else 1.0) * xf.basis.y.length()
	var s := _SINK
	if style == FLATTEN:
		s = _FLATTEN
	elif height > TALL and style == AUTO:
		s = _FALL
	elif height > TALL and style == LIE:
		s = _LIE
	var axis := Vector3.ZERO
	if s == _FALL or s == _LIE:
		var away := fall_dir(mm, i, from)
		axis = Vector3.UP.cross(Vector3(away.x, 0.0, away.y))
	_items.append([mm, i, xf, _clock + delay, s, axis, height])


## The direction instance `i` of `mm` falls in when felled from `from` (map
## space, unit): away from it - any way if it stands right there.
static func fall_dir(mm: MultiMesh, i: int, from: Vector2) -> Vector2:
	var o := mm.get_instance_transform(i).origin
	var away := Vector2(o.x, o.z) - from
	if away.length() < 0.01:
		away = Vector2.RIGHT.rotated(_hash01(mm, i) * TAU)
	return away.normalized()


## Takes away an instance left lying (LIE: a felled tree being cut into
## logs): it shrinks into `into` (world position, e.g. its trunk's middle).
func sink(mm: MultiMesh, i: int, into: Vector3, delay := 0.0) -> void:
	if not is_instance_valid(mm) or i >= mm.instance_count:
		return
	# Still coming down (cleared right after felling): from where it is now.
	_items = _items.filter(func(it: Array) -> bool: return not (it[0] == mm and it[1] == i))
	var xf := mm.get_instance_transform(i)
	if xf.basis == FLAT:
		return
	(_taken.get_or_add(mm, {}) as Dictionary)[i] = true
	_items.append([mm, i, xf, _clock + delay, _SHRINK, into, 0.0])


## Brings back an instance that went (a mushroom growing again): standing as
## `xf` and free to be found and taken again.
func restore(mm: MultiMesh, i: int, xf: Transform3D) -> void:
	if not is_instance_valid(mm) or i >= mm.instance_count:
		return
	(_taken.get(mm, {}) as Dictionary).erase(i)
	mm.set_instance_transform(i, xf)


func _process(delta: float) -> void:
	_clock += delta
	if _items.is_empty():
		return
	var keep := []
	for it: Array in _items:
		var mm: MultiMesh = it[0]
		if not is_instance_valid(mm):
			continue
		var t: float = _clock - float(it[3])
		if t < 0.0:
			keep.append(it)
			continue
		var xf: Transform3D = it[2]
		if it[4] == _LIE and t >= FALL_TIME:
			# Down: it stays lying as it landed (no longer animated).
			mm.set_instance_transform(it[1], _pose(xf, FALL_TIME, _FALL, it[5], it[6]))
			continue
		var out: Variant = _pose(xf, t, it[4], it[5], it[6])
		if out == null:
			mm.set_instance_transform(it[1], Transform3D(FLAT, xf.origin))
		else:
			mm.set_instance_transform(it[1], out)
			keep.append(it)
	_items = keep


## The instance's transform `t` seconds into its fade, null once it is gone.
static func _pose(xf: Transform3D, t: float, style: int, axis: Vector3, height: float) -> Variant:
	match style:
		_FLATTEN:
			var k := t / FLATTEN_TIME
			if k >= 1.0:
				return null
			k *= k
			return Transform3D(xf.basis * Basis.from_scale(Vector3(1.0 - 0.4 * k, 1.0 - k, 1.0 - 0.4 * k)), xf.origin)
		_FALL, _LIE:
			if t < FALL_TIME:
				var a := pow(t / FALL_TIME, 2.0) * FALL_ANGLE # speeding up as it goes
				return Transform3D(Basis(axis, a) * xf.basis, xf.origin)
			var k := (t - FALL_TIME) / SINK_TIME
			if k >= 1.0:
				return null
			return Transform3D(Basis(axis, FALL_ANGLE) * xf.basis * Basis.from_scale(Vector3.ONE * (1.0 - k)),
				xf.origin - Vector3(0.0, k * 0.3, 0.0))
		_SHRINK:
			var k := t / CUT_AWAY_TIME
			if k >= 1.0:
				return null
			var s := 1.0 - k * k
			return Transform3D(xf.basis * Basis.from_scale(Vector3.ONE * s), axis + (xf.origin - axis) * s)
		_:
			var k := t / SINK_TIME
			if k >= 1.0:
				return null
			return Transform3D(xf.basis * Basis.from_scale(Vector3.ONE * (1.0 - k * k)),
				xf.origin - Vector3(0.0, k * height * 0.3, 0.0))
	return null


## A plan threshold for something at `x` (0 at the site .. 1 at the far
## edge of what it clears): cleared from the site outward, a little uneven,
## all of it by 90 % of the work.
static func ring_threshold(x: float, p: Vector2) -> float:
	var jitter := (float(hash(Vector2i(roundi(p.x * 32.0), roundi(p.y * 32.0))) & 0xFFFF) / 65535.0 - 0.5) * 0.12
	return clampf(0.04 + 0.86 * clampf(x, 0.0, 1.0) + jitter, 0.02, 0.9)


## Farthest corner of `outline` from `center` (how far a cell reaches).
static func reach(outline: PackedVector2Array, center: Vector2) -> float:
	var r := 1.0
	for q in outline:
		r = maxf(r, q.distance_to(center))
	return r


## Stable 0..1 per instance position (the same for both LOD copies of a tree).
static func _hash01(mm: MultiMesh, i: int) -> float:
	var o := mm.get_instance_transform(i).origin
	return float(hash(Vector2i(roundi(o.x * 64.0), roundi(o.z * 64.0))) & 0xFFFF) / 65535.0
