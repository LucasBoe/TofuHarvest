class_name Boulders
extends RefCounted
## The larger boulders lying about the highlands (Vegetation): walkers and
## beasts go round them (WalkPaths) for as long as they stand - one that
## construction, a palisade or a story place clears away is open ground again.
## The small stones are stepped over.

## From this width on a boulder is in the way.
const MIN_WIDTH := 1.2
## Walkers keep this far off its foot.
const MARGIN := 0.12
## Side of the squares they are looked up by.
const BIN := 8.0

var fader: InstanceFader
## [outline (map space), its bounding box, MultiMesh, index]
var _all: Array = []
## square -> indices into _all
var _bins: Dictionary[Vector2i, PackedInt32Array] = {}
## mesh -> the corners of its hull seen from above, at its own height
static var _corners: Dictionary = {}


func clear() -> void:
	_all.clear()
	_bins.clear()


## The boulders of `mm`, standing as `rocks` (Transform3D, in its order).
func add(mm: MultiMesh, rocks: Array) -> void:
	var pts: PackedVector3Array = _corners.get_or_add(mm.mesh, mm.mesh.get_faces())
	for i in rocks.size():
		var xf: Transform3D = rocks[i]
		if xf.basis.x.length() < MIN_WIDTH:
			continue
		var flat := PackedVector2Array()
		for p in pts:
			var q := xf * p
			flat.append(Vector2(q.x, q.z))
		var grown := Geometry2D.offset_polygon(Geometry2D.convex_hull(flat), MARGIN)
		if grown.is_empty():
			continue
		var shape: PackedVector2Array = grown[0]
		var box := Rect2(shape[0], Vector2.ZERO)
		for q in shape:
			box = box.expand(q)
		var b0 := Vector2i((box.position / BIN).floor())
		var b1 := Vector2i((box.end / BIN).floor())
		for y in range(b0.y, b1.y + 1):
			for x in range(b0.x, b1.x + 1):
				var key := Vector2i(x, y)
				var list: PackedInt32Array = _bins.get(key, PackedInt32Array())
				list.append(_all.size())
				_bins[key] = list
		_all.append([shape, box, mm, i])


## The outlines of those standing in `area` (map space).
func shapes_in(area: Rect2) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for k in _in(area):
		out.append(_all[k][0])
	return out


## The bounding boxes of those standing in `area`.
func boxes_in(area: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for k in _in(area):
		out.append(_all[k][1])
	return out


## The bounding box of boulder `i` of `mm` (none: too small to be in the way).
func box_of(mm: MultiMesh, i: int, at: Vector2) -> Rect2:
	for k in _bins.get(Vector2i((at / BIN).floor()), PackedInt32Array()):
		if _all[k][2] == mm and _all[k][3] == i:
			return _all[k][1]
	return Rect2()


func _in(area: Rect2) -> PackedInt32Array:
	var out := PackedInt32Array()
	if _all.is_empty():
		return out
	var seen := {}
	var b0 := Vector2i((area.position / BIN).floor())
	var b1 := Vector2i((area.end / BIN).floor())
	for y in range(b0.y, b1.y + 1):
		for x in range(b0.x, b1.x + 1):
			for k in _bins.get(Vector2i(x, y), PackedInt32Array()):
				if not seen.has(k) and (_all[k][1] as Rect2).intersects(area):
					seen[k] = true
					if _stands(_all[k]):
						out.append(k)
	return out


func _stands(b: Array) -> bool:
	if not is_instance_valid(b[2]):
		return false
	var mm: MultiMesh = b[2]
	if fader != null and fader.is_taken(mm, b[3]):
		return false
	return mm.get_instance_transform(b[3]).basis != InstanceFader.FLAT
